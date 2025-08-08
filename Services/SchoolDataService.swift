// SchoolDataService.swift
// Consolidated version - Main service with dynamic school level detection
// UPDATED: Fixed emoji encoding issues in console output

import Foundation
import Combine

// MARK: - Supporting Data Structures
// Note: DistrictStructureType is defined in ScheduleSetupCoordinator.swift

class SchoolDataService: ObservableObject {
    static let shared = SchoolDataService()
    
    private let userProfileService = UserProfileService.shared
    
    @Published var currentDistrictData: DistrictData?
    @Published var currentBellSchedule: BellSchedule?
    @Published var currentCalendarData: CalendarData?
    @Published var selectedSchools: [School] = []
    
    private init() {}
    
    // MARK: - Core Data Loading

    func loadDistrict(byId id: String) -> DistrictData? {
        guard let url = Bundle.main.url(forResource: id, withExtension: "json") else {
            print("Ã¢ÂÅ’ File not found: \(id).json")
            print("Ã°Å¸â€Â Available JSON files in bundle:")
            if let bundlePath = Bundle.main.resourcePath {
                let files = try? FileManager.default.contentsOfDirectory(atPath: bundlePath)
                let jsonFiles = files?.filter { $0.hasSuffix(".json") } ?? []
                if jsonFiles.isEmpty {
                    print("   Ã¢â‚¬Â¢ No JSON files found")
                } else {
                    jsonFiles.forEach { print("   Ã¢â‚¬Â¢ \($0)") }
                }
            }
            return nil
        }
        
        guard let data = try? Data(contentsOf: url) else {
            print("Ã¢ÂÅ’ Failed to read data from file")
            return nil
        }
        
        do {
            let district = try JSONDecoder().decode(DistrictData.self, from: data)
            currentDistrictData = district
            loadCalendarData(for: id)
            
            // REMOVED: userProfileService.updateDistrict(id)
            // The caller should handle updating the profile when it's a user action
            
            return district
        } catch {
            print("Ã¢ÂÅ’ JSON decoding failed: \(error)")
            
            // Try to get more specific error info
            if let decodingError = error as? DecodingError {
                switch decodingError {
                case .keyNotFound(let key, let context):
                    print("   Missing key: \(key.stringValue) at \(context.codingPath)")
                case .typeMismatch(let type, let context):
                    print("   Type mismatch for \(type) at \(context.codingPath)")
                case .valueNotFound(let type, let context):
                    print("   Value not found for \(type) at \(context.codingPath)")
                case .dataCorrupted(let context):
                    print("   Data corrupted at \(context.codingPath)")
                @unknown default:
                    print("   Unknown decoding error")
                }
            }
            return nil
        }
    }
    
    private func loadCalendarData(for districtId: String) {
        let calendarResourceName = "calendar_\(districtId)_2025_2026"
//        Pre-dashboard logging:
//        print("Ã°Å¸â€œâ€¦ Looking for calendar file: \(calendarResourceName).json")
        
        guard let url = Bundle.main.url(forResource: calendarResourceName, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let calendar = try? JSONDecoder().decode(CalendarData.self, from: data) else {
            print("Ã¢Å¡ Ã¯Â¸Â Calendar not found for district: \(districtId)")
            currentCalendarData = nil
            return
        }
        
//        Pre-dashboard logging:
//        print("Ã¢Å“â€¦ Calendar loaded successfully for \(districtId)")
        currentCalendarData = calendar
    }
    
    // MARK: - District Management
    
    /// Get all available districts grouped by state
    func getAvailableDistricts() -> [String: [AvailableDistrict]] {
        // This would typically load from a districts index file
        // For now, return hardcoded list based on project knowledge
        let districts = [
            AvailableDistrict(id: "il_westchicago_94", name: "West Chicago Community High School District 94", shortName: "West Chicago 94", state: "Illinois"),
            AvailableDistrict(id: "il_glenbard_87", name: "Glenbard Township High School District 87", shortName: "Glenbard 87", state: "Illinois"),
            AvailableDistrict(id: "il_stcharles_303", name: "St. Charles Community Unit School District 303", shortName: "St. Charles 303", state: "Illinois"),
            AvailableDistrict(id: "il_lyons_204", name: "Lyons Township High School District 204", shortName: "Lyons 204", state: "Illinois"),
            AvailableDistrict(id: "ks_springhill_230", name: "Spring Hill Unified School District 230", shortName: "Spring Hill 230", state: "Kansas")
        ]
        
        // Group by state
        var grouped: [String: [AvailableDistrict]] = [:]
        for district in districts {
            let state = district.state ?? "Unknown"
            if grouped[state] == nil {
                grouped[state] = []
            }
            grouped[state]?.append(district)
        }
        
        return grouped
    }
    
    // MARK: - School Selection
    
    var currentSchool: School? {
        return selectedSchools.first
    }
    
    var primarySchool: School? {
        return selectedSchools.first
    }
    
    func selectSchools(_ schools: [School]) {
        let schoolNames = schools.map { $0.name }
        selectedSchools = schools
        userProfileService.updateSchools(schools.map { $0.id })
        updateCurrentSchedule()
    }

    func updateSelectedSchools(_ schools: [School]) {
        // Save school IDs to UserDefaults for persistence
        let schoolIds = schools.map { $0.id }
        UserDefaults.standard.set(schoolIds, forKey: "selectedSchoolIds")
        
        // If single school, also save to singular key for backward compatibility
        if schools.count == 1 {
            UserDefaults.standard.set(schools.first?.id, forKey: "selectedSchoolId")
        }
        
        // Trigger schedule update
        updateCurrentSchedule()
        
        // Note: Campus selection will be handled by the campus selection view
    }
    
    /// Auto-selects the school if there's only one school in the district
    func autoSelectSchool() {
        guard let district = currentDistrictData else { return }
        
        let allSchools = district.allSchools
        
        if allSchools.count == 1 && selectedSchools.isEmpty {
            let school = allSchools[0]
            selectedSchools = [school]
            userProfileService.updateSchools([school.id])
            updateCurrentSchedule()
            print("Ã°Å¸Å½Â¯ Auto-selected single school: \(school.name)")
        }
    }
    
    // MARK: - Dynamic School Level Detection
    
    /// Dynamically determines the school level for a given school by checking which array it belongs to
    func getSchoolLevel(for school: School) -> String? {
        guard let district = currentDistrictData else { return nil }
        
        // Check high schools
        if let highSchools = district.schools.high,
           highSchools.contains(where: { $0.id == school.id }) {
            return "high"
        }
        
        // Check middle schools
        if let middleSchools = district.schools.middle,
           middleSchools.contains(where: { $0.id == school.id }) {
            return "middle"
        }
        
        // Check elementary schools
        if let elementarySchools = district.schools.elementary,
           elementarySchools.contains(where: { $0.id == school.id }) {
            return "elementary"
        }
        
        return nil // School not found in any level
    }
    
    /// Get all available school levels in the current district
    func getAvailableSchoolLevels() -> [String] {
        guard let district = currentDistrictData else { return [] }
        
        var levels: [String] = []
        
        if !(district.schools.high?.isEmpty ?? true) {
            levels.append("high")
        }
        if !(district.schools.middle?.isEmpty ?? true) {
            levels.append("middle")
        }
        if !(district.schools.elementary?.isEmpty ?? true) {
            levels.append("elementary")
        }
        
        return levels
    }
    
    /// Get the current school level dynamically
    var currentSchoolLevel: String? {
        guard let school = selectedSchools.first else { return nil }
        return getSchoolLevel(for: school)
    }
    
    /// Get the first available school level from the district (for fallback scenarios)
    func getFirstAvailableSchoolLevel() -> String? {
        return getAvailableSchoolLevels().first
    }
    
    // MARK: - Campus Management
    
    var selectedCampuses: [Campus] {
        return selectedSchools.flatMap { $0.effectiveCampuses }
    }
    
    /// Select campuses for multi-campus scenarios
    func selectCampuses(_ campuses: [Campus]) {
        let campusNames = campuses.map { $0.name }
        SelectionProgressLogger.shared.logCampusAssignment(isAutomatic: false)
        let campusIds = campuses.map { $0.id }
        userProfileService.updateCampuses(campusIds)
        
        // Update the current schedule based on new campus selection
        updateCurrentSchedule()
    }
    
    /// Auto-assigns campuses without user action logging
    func autoAssignCampuses(_ campuses: [Campus]? = nil) {
        let campusesToAssign = campuses ?? selectedSchools.flatMap { $0.effectiveCampuses }
        
        guard !campusesToAssign.isEmpty else { return }
        
        let campusNames = campusesToAssign.map { $0.name }
        let campusIds = campusesToAssign.map { $0.id }
        
        userProfileService.updateCampuses(campusIds)
        updateCurrentSchedule()
    }
    
    // MARK: - Schedule Management (Updated for Hierarchical Structure)
    
    /// Main schedule update method using primary schedule logic
    func updateCurrentSchedule() {
        currentBellSchedule = getPrimaryScheduleForPeriodAssignment()
    }
    
    /// Gets the primary schedule for the current school level
    /// This ensures consistent period structure regardless of daily schedule variations
    func getPrimaryScheduleForPeriodAssignment() -> BellSchedule? {
        
        guard let district = currentDistrictData else {
            print("   Ã¢ÂÅ’ No district data")
            return nil
        }
        
        guard let hierarchicalSchedules: [String: [String: BellSchedule]] = district.bellSchedules else {
            print("   Ã¢ÂÅ’ No bell schedules in district")
            return nil
        }
        
        guard let schoolLevel = currentSchoolLevel else {
            return nil
        }
        
        guard let levelSchedules = hierarchicalSchedules[schoolLevel] else {
            print("   Ã¢ÂÅ’ No schedules for level '\(schoolLevel)'")
            return nil
        }
        
        // Filter schedules that apply to selected schools
        var applicableSchedules: [String: BellSchedule] = [:]
        
        for (key, schedule) in levelSchedules {
            let isApplicable = selectedSchools.isEmpty || selectedSchools.contains { school in
                schedule.appliesTo?.contains(school.id) ?? true  // TODO: Fix appliesTo logic across app
            }
            
            if isApplicable {
                applicableSchedules[key] = schedule
            } else {
                print("   Ã¢ÂÅ’ Schedule '\(key)' does not apply (appliesTo: \(schedule.appliesTo ?? []))")
            }
        }
        
        // STEP 1: Look for primary schedule first
        for (key, schedule) in applicableSchedules {
            if schedule.isPrimary == true {
                return schedule
            }
        }
        
        // STEP 2: Fallback to priority-based selection if no primary found
        let priorityKeys = ["regular", "daily", "regular_hs", "monday_friday", "monday"]
        
        for key in priorityKeys {
            if let schedule = applicableSchedules[key] {
                print("   Ã°Å¸â€Â§ Using priority fallback: \(key)")
                return schedule
            }
        }
        
        // STEP 3: Final fallback to any applicable schedule
        if let (key, schedule) = applicableSchedules.first {
            print("   Ã°Å¸Å½Â² Using any available schedule: \(key)")
            return schedule
        }
        
        print("   Ã¢ÂÅ’ No applicable schedules found")
        return nil
    }
    
    // MARK: - Schedule Resolution
    
    /// Get schedule key for a specific date
    func getScheduleKey(for date: Date) -> String? {
        guard let calendar = currentCalendarData else {
            return getDefaultScheduleKey()
        }
        
        let schoolLevel = currentSchoolLevel
        let hierarchicalSchedules: [String: [String: BellSchedule]]? = currentDistrictData?.bellSchedules
        
        // Extract the level-specific schedules for the calendar method
        let levelSchedules: [String: BellSchedule]? = {
            guard let hierarchical = hierarchicalSchedules,
                  let level = schoolLevel else { return nil }
            return hierarchical[level]
        }()
        
        if let scheduleKey = calendar.getScheduleKeyWithHierarchy(for: date, schoolLevel: schoolLevel, bellSchedules: levelSchedules) {
            // Handle hierarchical keys like "high.regular" -> "regular"
            let rawValue = scheduleKey
            
            if rawValue.contains(".") {
                return String(rawValue.split(separator: ".")[1])
            }
            
            return rawValue
        } else {
            return getDefaultScheduleKey()
        }
    }
    
    /// Get schedule type for a specific date (legacy compatibility)
    func getScheduleType(for date: Date) -> String {
        return getScheduleKey(for: date) ?? "regular"
    }
    
    func hasSchool(on date: Date) -> Bool {
        guard !selectedSchools.isEmpty else { return false }
        return getScheduleKey(for: date) != nil
    }
    
    // MARK: - Helper Methods for Schedule Resolution
    
    private func getDefaultScheduleKey() -> String? {
        guard let district = currentDistrictData,
              let bellSchedules = district.bellSchedules else {
            return nil
        }
        
        guard let schoolLevel = currentSchoolLevel,
              let levelSchedules = bellSchedules[schoolLevel] else {
            // Fallback: return first schedule from any level
            for (_, levelSchedules) in bellSchedules {
                if let firstKey = levelSchedules.keys.first {
                    return firstKey
                }
            }
            return nil
        }
        
        // Look for a primary schedule for this school level
        for (key, schedule) in levelSchedules {
            if schedule.isPrimary == true,
               let appliesTo = schedule.appliesTo,
               let selectedSchool = selectedSchools.first,
               appliesTo.contains(selectedSchool.id) {
                return key
            }
        }
        
        // Look for common schedule names
        let commonNames = ["regular", "daily", "normal", "standard"]
        for name in commonNames {
            if levelSchedules.keys.contains(name) {
                return name
            }
        }
        
        // Return first available schedule
        return levelSchedules.keys.first
    }
    
    // MARK: - Period Display Methods
    
    /// Get display name for a period ID - required by PeriodAssignmentAccessor
    func getPeriodDisplayName(for periodId: String) -> String {
        guard let schedule = currentBellSchedule else {
            return formatGenericPeriodName(periodId)
        }
        
        let periods = schedule.getPeriods()
        if let period = periods.first(where: { $0.id == periodId }) {
            return period.displayName
        }
        
        return formatGenericPeriodName(periodId)
    }
    
    /// Helper method for formatting generic period names
    private func formatGenericPeriodName(_ periodId: String) -> String {
        // Handle common period ID formats
        if periodId.lowercased().contains("den") {
            return "Den Time"
        } else if let periodNumber = Int(periodId) {
            return "Period \(periodNumber)"
        } else {
            return periodId.capitalized
        }
    }
    
    // MARK: - Multi-Location Logic
    
    /// Determines if the current setup requires multi-location period assignment
    var isMultiLocation: Bool {
        guard let district = currentDistrictData else { return false }
        let allSchools = district.allSchools
        
        if allSchools.count == 1 {
            // Single school - multi-location if multiple campuses selected
            return selectedCampuses.count > 1
        } else {
            // Multiple schools - always multi-location if multiple schools or campuses selected
            return selectedSchools.count > 1 || selectedCampuses.count > 1
        }
    }
    
    // MARK: - District Structure Analysis
    
    /// Legacy compatibility - maps to the expected DistrictStructureType
    var districtStructureType: DistrictStructureType? {
        guard let district = currentDistrictData else { return nil }
        let allSchools = district.allSchools
        
        if allSchools.count == 1 {
            return allSchools[0].hasMultipleCampuses ? .singleSchoolMultiCampus : .singleSchoolSingleCampus
        } else {
            let hasAnyMultiCampus = allSchools.contains { $0.hasMultipleCampuses }
            return hasAnyMultiCampus ? .multiSchoolMultiCampus : .multiSchoolSingleCampus
        }
    }
    
    // MARK: - School Timezone Support
    
    func getSchoolTimezone() -> TimeZone {
        // Check if current school has a specific timezone
        if let school = selectedSchools.first,
           let timezoneIdentifier = school.timeZone,
           let timezone = TimeZone(identifier: timezoneIdentifier) {
            return timezone
        }
        
        // Check district timezone
        if let district = currentDistrictData,
           let timezone = TimeZone(identifier: district.timezone) {
            return timezone
        }
        
        // Fallback to Central Time for Illinois districts
        return TimeZone(identifier: "America/Chicago") ?? TimeZone.current
    }
    
    // MARK: - Convenience Methods
    
    /// Get today's schedule key - required by ConsolidatedScheduleManager
    func getTodaysScheduleKey() -> String {
        return getScheduleKey(for: Date()) ?? getDefaultScheduleKey() ?? ""
    }
    
    // MARK: - District Summary Logging
    
    /// Convert DistrictStructureType to display string
    private func structureTypeDisplayName(_ type: DistrictStructureType) -> String {
        switch type {
        case .singleSchoolSingleCampus:
            return "Single School, Single Campus"
        case .singleSchoolMultiCampus:
            return "Single School, Multiple Campuses"
        case .multiSchoolSingleCampus:
            return "Multiple Schools, Single Campus Each"
        case .multiSchoolMultiCampus:
            return "Multiple Schools, Mixed Campus Structure"
        }
    }
    
    // MARK: - Data Reset
    
    func resetAllDistrictSpecificData() {
        currentDistrictData = nil
        currentBellSchedule = nil
        currentCalendarData = nil
        selectedSchools = []
        userProfileService.clearDistrictSpecificData()
    }
    
    func switchToDistrictWithCleanState(districtId: String) -> DistrictData? {
        print("📍 USER ACTION: Switched to district \(districtId)")
        resetAllDistrictSpecificData()
        return loadDistrict(byId: districtId)
    }
}
