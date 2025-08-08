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
        let periods = schedule.getPeriods()
        
        return periods
            .filter { $0.isLunch }
            .map { period in
                LunchOption(
                    id: period.id,
                    displayName: period.displayName,
                    description: "",  // Can be enhanced later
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
