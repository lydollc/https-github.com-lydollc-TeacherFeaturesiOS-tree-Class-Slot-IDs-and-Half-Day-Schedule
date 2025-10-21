// UserProfileDataModel.swift
// Complete version with clearing methods and teaching locations

import Foundation

struct UserProfile: Codable, Equatable {
    let id: UUID
    var districtId: String
    var selectedSchoolIds: [String]
    var campusIds: [String]
    var periodAssignments: [UserPeriod]
    var selectedLunch: String
    var hasCompletedInitialSetup: Bool
    var manualScheduleOverride: String?
    var teachingClasses: [TeachingClass] = []
    
    // Multiple lunch selections by group
    var selectedLunches: [String: String] = [:]
    
    // QuickSelection preferences
    var teachesOptionalPeriod: Bool?
    var worksPartTime: Bool
    
    init() {
        self.id = UUID()
        self.districtId = ""
        self.selectedSchoolIds = []
        self.campusIds = []
        self.periodAssignments = []
        self.selectedLunch = ""
        self.hasCompletedInitialSetup = false
        self.manualScheduleOverride = nil
        self.teachesOptionalPeriod = nil
        self.worksPartTime = false
    }
    
    var hasCampusSelection: Bool {
        return !campusIds.isEmpty
    }
    
    var hasSchoolSelection: Bool {
        return !selectedSchoolIds.isEmpty
    }
    
    // Helper to get lunch for a specific schedule
    func getLunch(forSchedule schedule: BellSchedule) -> String? {
        let groupId = schedule.effectiveLunchGroupId
        return selectedLunches[groupId]
    }
        
    // Check if user has completed lunch selection for all required groups
    func hasCompletedLunchSelection(forGroups groups: [LunchGroup]) -> Bool {
        guard !groups.isEmpty else { return true }
            
        for group in groups {
            if selectedLunches[group.id] == nil {
                return false
            }
        }
        return true
    }
    
    // MARK: - Simple Update Methods
    
    mutating func updateSchools(_ newSchoolIds: [String]) {
        guard newSchoolIds != selectedSchoolIds else { return }
        selectedSchoolIds = newSchoolIds
    }
    
    mutating func updateCampuses(_ newCampusIds: [String]) {
        guard newCampusIds != campusIds else { return }
        campusIds = newCampusIds
    }
    
    mutating func updatePeriodAssignments(_ assignments: [UserPeriod]) {
        guard assignments != periodAssignments else { return }
        periodAssignments = assignments
    }
    
    mutating func updateSelectedLunch(_ lunch: String) {
        selectedLunch = lunch
    }
    
    mutating func updateInitialSetupCompleted(_ completed: Bool) {
        hasCompletedInitialSetup = completed
    }
    
    mutating func updateManualScheduleOverride(_ override: String?) {
        manualScheduleOverride = override
    }
    
    mutating func updateQuickSelectionPreferences(teachesOptional: Bool?, partTime: Bool) {
        teachesOptionalPeriod = teachesOptional
        worksPartTime = partTime
    }
}

// MARK: - Clearing Methods Extension

extension UserProfile {
    
    // MARK: - Pattern 1: Full District Reset (Clear EVERYTHING)
    
    /// Called when switching districts - clears ALL settings
    mutating func resetForNewDistrict() {
        // ⭐️ FIX: Clear the district ID first
        districtId = ""
        
        // Clear ALL district-specific data
        selectedSchoolIds = []
        campusIds = []
        periodAssignments = []
        selectedLunches = [:]
        
        // Clear legacy/deprecated fields
        selectedLunch = ""
        
        // Clear UI state
        manualScheduleOverride = nil
        
        // Reset flags and preferences
        hasCompletedInitialSetup = false
        teachesOptionalPeriod = nil
        worksPartTime = false
        
    }
    
    // MARK: - Pattern 2: Cascade Clearing (Clear ONLY downstream)
    
    /// Called when schools change - clear downstream only (campuses, periods, lunch)
    mutating func clearDownstreamFromSchools() {
        campusIds = []
        periodAssignments = []
        selectedLunches = [:]
    }
    
    /// Called when campuses change - clear downstream only (periods, lunch)
    mutating func clearDownstreamFromCampuses() {
        periodAssignments = []
        selectedLunches = [:]
        print("🗑️ CASCADE: Cleared periods, lunch")
    }
    
    /// Called when periods change - clear downstream only (lunch)
    mutating func clearDownstreamFromPeriods() {
        selectedLunches = [:]
        print("🗑️ CASCADE: Cleared lunch")
    }
    
    /// Called when location assignments change - clear downstream only (lunch)
    mutating func clearDownstreamFromLocationAssignments() {
        selectedLunches = [:]
        print("🗑️ CASCADE: Cleared lunch")
    }
    
    // MARK: - Update Methods
    
    /// Update district ID with appropriate clearing
    mutating func updateDistrict(_ newDistrictId: String) {
        let oldDistrictId = districtId
        
        guard newDistrictId != oldDistrictId else {
            print("✅ Same district ID - no change needed")
            return
        }
        
        districtId = newDistrictId
        
        // If switching districts (not initial setup), clear everything
        if !oldDistrictId.isEmpty && !newDistrictId.isEmpty {
            resetForNewDistrict()
        }
    }
    
    // MARK: - Backward Compatibility
    
    /// Legacy method - redirects to full reset
    mutating func clearDistrictSpecificData() {
        resetForNewDistrict()
    }
}

// MARK: - Teaching Locations Extension

extension UserProfile {
    
    /// Teaching Locations Array - The single source of truth for where the user works
    /// Computed from period assignments, provides clean display logic
    var teachingLocations: [String] {
        // Get unique location IDs from assigned periods
        let locationIds = periodAssignments
            .filter { $0.isAssigned }
            .compactMap { $0.locationId }
            .filter { !$0.isEmpty && $0 != "unassigned" }
        
        // Remove duplicates while preserving order
        var uniqueLocations: [String] = []
        var seen = Set<String>()
        
        for locationId in locationIds {
            if !seen.contains(locationId) {
                uniqueLocations.append(locationId)
                seen.insert(locationId)
            }
        }
        
        return uniqueLocations
    }
    
    /// Primary teaching location (first in array)
    var primaryTeachingLocation: String? {
        return teachingLocations.first
    }
    
    /// Check if teacher works at multiple locations
    var teachesAtMultipleLocations: Bool {
        return teachingLocations.count > 1
    }
    
    /// Get teaching locations with display names for dashboard
    func getTeachingLocationDisplayNames() -> [String] {
        return teachingLocations.compactMap { locationId in
            getLocationDisplayName(for: locationId)
        }
    }
    
    /// Summary for dashboard: "X periods at Location1, Y periods at Location2"
    func getLocationSummary() -> String {
        let locationBreakdown = getLocationBreakdown()
        
        if locationBreakdown.isEmpty {
            return "No assigned locations"
        }
        
        if locationBreakdown.count == 1 {
            let (location, _) = locationBreakdown.first!
            let totalAssigned = periodAssignments.filter { $0.isAssigned }.count
            let displayName = getLocationDisplayName(for: location) ?? location.uppercased()
            return "\(totalAssigned) period\(totalAssigned == 1 ? "" : "s") at \(displayName)"
        }
        
        // Multiple locations - show breakdown
        let parts = locationBreakdown.map { location, count in
            let displayName = getLocationDisplayName(for: location) ?? location.uppercased()
            return "\(count) at \(displayName)"
        }
        return parts.joined(separator: ", ")
    }
    
    /// Get breakdown of how many periods at each location
    func getLocationBreakdown() -> [(location: String, count: Int)] {
        var counts: [String: Int] = [:]
        
        for period in periodAssignments where period.isAssigned {
            if let locationId = period.locationId, !locationId.isEmpty, locationId != "unassigned" {
                counts[locationId, default: 0] += 1
            }
        }
        
        // Sort by count (descending)
        return counts.sorted { $0.value > $1.value }
            .map { (location: $0.key, count: $0.value) }
    }
    
    /// Get display name for a location ID
    func getLocationDisplayName(for locationId: String) -> String? {
        if locationId == "flexible" {
            return "Flexible"
        }
        return locationId.uppercased()
    }
}
