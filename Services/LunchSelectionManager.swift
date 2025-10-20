// LunchSelectionManager.swift
// NEW FILE: Create this as a new service file

import Foundation

class LunchSelectionManager {
    static let shared = LunchSelectionManager()
    
    private let schoolDataService = SchoolDataService.shared
    private let userProfileService = UserProfileService.shared
    
    private init() {}
    
    // MARK: - Lunch Group Detection

    /// Get all unique lunch groups for the current district/school
    func getLunchGroups() -> [LunchGroup] {
        guard let schedules = getSchedulesForCurrentSchool() else {
            return []
        }
        
        // Track both the group data and schedule order information
        var groupMap: [String: (group: LunchGroup, minOrder: Int, scheduleInfo: [(name: String, key: String, order: Int)])] = [:]
        
        for (scheduleKey, schedule) in schedules {
            let groupId = schedule.effectiveLunchGroupId
            let order = schedule.order ?? 999
            
            // Only include schedules that have lunch periods
            guard hasLunchPeriods(schedule) else { continue }
            
            if groupMap[groupId] == nil {
                // Create new group
                let newGroup = LunchGroup(
                    id: groupId,
                    scheduleNames: [schedule.name],  // Will be replaced after sorting
                    scheduleKeys: [scheduleKey],      // Will be replaced after sorting
                    lunchOptions: getLunchOptions(for: schedule)
                )
                groupMap[groupId] = (
                    group: newGroup,
                    minOrder: order,
                    scheduleInfo: [(name: schedule.name, key: scheduleKey, order: order)]
                )
            } else {
                // Add to existing group
                var existingEntry = groupMap[groupId]!
                existingEntry.scheduleInfo.append((name: schedule.name, key: scheduleKey, order: order))
                existingEntry.minOrder = min(existingEntry.minOrder, order)
                groupMap[groupId] = existingEntry
            }
        }
        
        // Build final groups with sorted schedule names
        return groupMap.values
            .sorted { $0.minOrder < $1.minOrder }  // Sort groups by minimum order
            .map { entry in
                // Sort schedules within each group by their order
                let sortedSchedules = entry.scheduleInfo.sorted { $0.order < $1.order }
                
                var group = entry.group
                group.scheduleNames = sortedSchedules.map { $0.name }
                group.scheduleKeys = sortedSchedules.map { $0.key }
                return group
            }
    }
    
    /// Get available lunch options for a group, filtered by user's selected periods
    func getAvailableLunchOptions(for group: LunchGroup) -> [LunchOption] {
        let profile = userProfileService.currentProfile
        let selectedPeriods = Set(profile.periodAssignments
            .filter { $0.isAssigned }
            .map { $0.periodId })
        
        // Filter to only show lunch periods that are in user's workday
        return group.lunchOptions.filter { option in
            selectedPeriods.contains(option.id)
        }
    }

    /// Get unavailable lunch options (periods not in user's workday)
    func getUnavailableLunchOptions(for group: LunchGroup) -> [LunchOption] {
        let profile = userProfileService.currentProfile
        let selectedPeriods = Set(profile.periodAssignments
            .filter { $0.isAssigned }
            .map { $0.periodId })
        
        // Return lunch periods that are NOT in user's workday
        return group.lunchOptions.filter { option in
            !selectedPeriods.contains(option.id)
        }
    }
    
    /// Check if lunch selection is required (always true if lunch groups exist)
    var isLunchSelectionRequired: Bool {
        // Always show lunch selection if configuration exists
        // Don't skip based on period selection - user needs to see "None" option
        return !getLunchGroups().isEmpty
    }
    
    /// Check if user has selected lunch for all required groups
    var hasSelectedLunch: Bool {
        let groups = getLunchGroups()
        guard !groups.isEmpty else { return true }
        
        let profile = userProfileService.currentProfile
        return profile.hasCompletedLunchSelection(forGroups: groups)
    }
    
    // MARK: - Lunch Options

    /// Get lunch options for a specific schedule
    func getLunchOptions(for schedule: BellSchedule) -> [LunchOption] {
        
        // Try engine-based approach first
        if let engineOptions = getLunchOptionsFromEngine(for: schedule), !engineOptions.isEmpty {
            return engineOptions
        }
        
        // Fallback to existing approach (from periods marked isLunch)
        let periods = schedule.getPeriods()
        
        return periods
            .filter { $0.isLunch }
            .map { period in
                LunchOption(
                    id: period.id,
                    displayName: period.displayName,
                    description: "",
                    startTime: period.startTime,
                    endTime: period.endTime
                )
            }
    }
    
    /// Get the lunch period ID for a specific schedule
    func getLunchPeriod(forSchedule schedule: BellSchedule) -> String? {
        let groupId = schedule.effectiveLunchGroupId
        let profile = userProfileService.currentProfile
        return profile.selectedLunches[groupId]
    }
    
    // MARK: - Helper Methods
    
    func getSchedulesForCurrentSchool() -> [String: BellSchedule]? {
        guard let district = schoolDataService.currentDistrictData,
              let schoolLevel = schoolDataService.currentSchoolLevel,
              let levelSchedules = district.bellSchedules?[schoolLevel] else {
            return nil
        }
        
        return levelSchedules
    }
    
    private func hasLunchPeriods(_ schedule: BellSchedule) -> Bool {
        return schedule.getPeriods().contains { $0.isLunch }
    }
}

extension LunchSelectionManager {
    
    /// Get lunch options for a specific schedule using the appropriate engine
    /// This replaces/enhances your existing getLunchOptions(for schedule:) method
    func getLunchOptionsUsingEngine(for schedule: BellSchedule) -> [LunchOption] {
        
        // First, try the engine-based approach
        if let engineOptions = getLunchOptionsFromEngine(for: schedule), !engineOptions.isEmpty {
            return engineOptions
        }
        
        // Fallback to your existing approach (from periods marked isLunch)
        let periods = schedule.getPeriods()
        
        return periods
            .filter { $0.isLunch }
            .map { period in
                LunchOption(
                    id: period.id,
                    displayName: period.displayName,
                    description: "",
                    startTime: period.startTime,
                    endTime: period.endTime
                )
            }
    }
    
    /// Get lunch options using the lunch engine system
    private func getLunchOptionsFromEngine(for schedule: BellSchedule) -> [LunchOption]? {
        guard let districtData = schoolDataService.currentDistrictData,
              let lunchConfig = loadLunchConfigDictionary(for: districtData.districtId),
              let _ = lunchConfig["engine"] as? String else {
            return nil
        }
        
        // Get lunch options from the configuration
        guard let lunchOptionsDict = lunchConfig["lunchOptions"] as? [String: String] else {
            return nil
        }
        
        // Get actual periods to find timing
        let periods = schedule.getPeriods()
        let periodMap = Dictionary(uniqueKeysWithValues: periods.map { ($0.id, $0) })
        
        // Build LunchOption array
        return lunchOptionsDict.map { key, displayName in
            // Try to find the corresponding period for timing
            if let period = periodMap[key] {
                return LunchOption(
                    id: key,
                    displayName: displayName,
                    description: "Lunch during period \(key)",
                    startTime: period.startTime,
                    endTime: period.endTime
                )
            } else {
                // Period not found, use placeholder times
                return LunchOption(
                    id: key,
                    displayName: displayName,
                    description: "Lunch during period \(key)",
                    startTime: "00:00",
                    endTime: "00:00"
                )
            }
        }.sorted { $0.id < $1.id }
    }
    
    /// Load lunch configuration from JSON
    private func loadLunchConfigDictionary(for districtId: String) -> [String: Any]? {
        guard let url = Bundle.main.url(forResource: districtId, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let lunchConfig = json["lunchConfiguration"] as? [String: Any] else {
            return nil
        }
        
        return lunchConfig
    }
}
