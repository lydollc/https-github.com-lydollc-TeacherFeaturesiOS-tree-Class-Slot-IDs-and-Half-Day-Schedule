// SetupDashboardLogger.swift
// Hybrid dashboard logging system - eliminates redundancy while providing flexible logging

import Foundation

class SetupDashboardLogger {
    static let shared = SetupDashboardLogger()
    
    private let userProfileService = UserProfileService.shared
    private let schoolDataService = SchoolDataService.shared
    
    private init() {}
    
    // MARK: - Main Dashboard Function (called at app launch, setup complete)
    
    func logFullDashboard(context: String) {
        printHeader(context: context)
        logDistrictInfo()
        print("") // Line break to separate sections
        logUserProfile()
        printFooter()
    }
    
    // MARK: - Step-specific Logging (called during setup flow)
    
    func logDistrictSelection(_ districtId: String) {
        logDistrictInfo()
        print("") // Line break to separate sections
    }
    
    func logSchoolSelection() {
        logSelectedSchools()
    }
    
    func logCampusAssignment() {
        logSelectedCampuses()
    }
    
    func logPeriodAssignment() {
        logPeriodSummary()
        print("") // Line break to separate sections
    }
    
    // MARK: - Modular Dashboard Components (SINGLE SOURCE OF TRUTH)
    
    private func logDistrictInfo() {
        guard let district = schoolDataService.currentDistrictData else {
            print("🏫 District: Not loaded")
            return
        }
        
        print("🏫 District: \(district.districtName)")
        print("   📍 Location: \(district.state?.uppercased() ?? "Unknown")")
        print("   🏗️ Structure: \(getStructureType())")
        print("   🏢 Schools: \(district.allSchools.count)")
        print("   📅 Calendar: \(getCalendarYear())")
    }
    
    func logSelectedSchools() {
        let schools = schoolDataService.selectedSchools
        if schools.isEmpty {
            print("   🏢 School: None")
        } else if schools.count == 1 {
            print("   🏢 School: \(schools[0].effectiveDisplayName)")
        } else {
            let names = schools.map { $0.effectiveDisplayName }.joined(separator: ", ")
            print("   🏢 Schools: \(names)")
        }
    }
    
    func logSelectedCampuses() {
        let profile = userProfileService.currentProfile
        
        // Filter out "flexible" from teaching locations for display
        let teachingLocations = profile.teachingLocations.filter { $0 != "flexible" }
        
        if teachingLocations.isEmpty {
            print("   📍 Assigned Campuses:")
            return
        }
        
        // Get display names for the filtered locations
        let displayNames = teachingLocations.compactMap { locationId in
            profile.getLocationDisplayName(for: locationId)
        }
        
        if displayNames.count == 1 {
            print("   📍 Campus: \(displayNames[0])")
        } else if displayNames.count > 1 {
            print("   📍 Campuses: \(displayNames.joined(separator: ", "))")
        } else {
            // Fallback if display names couldn't be resolved
            print("   📍 Assigned Campuses:")
        }
    }
    
    private func logApplicableSchedules() {
        guard let district = schoolDataService.currentDistrictData,
              let bellSchedules = district.bellSchedules,
              let schoolLevel = schoolDataService.currentSchoolLevel else {
            return
        }
        
        // Get schedules for the current school level
        guard let levelSchedules = bellSchedules[schoolLevel] else {
            return
        }
        
        // Filter schedules that apply to the selected schools
        let selectedSchools = schoolDataService.selectedSchools
        var applicableSchedules: [(key: String, schedule: BellSchedule)] = []
        
        for (key, schedule) in levelSchedules {
            let isApplicable = selectedSchools.isEmpty || selectedSchools.contains { school in
                schedule.appliesTo?.contains(school.id) ?? true
            }
            
            if isApplicable {
                applicableSchedules.append((key: key, schedule: schedule))
            }
        }
        
        // Sort by order field
        applicableSchedules.sort { first, second in
            let firstOrder = first.schedule.order ?? 999
            let secondOrder = second.schedule.order ?? 999
            return firstOrder < secondOrder
        }
        
        // Print the schedules
        if applicableSchedules.isEmpty {
            print("   📅 Schedules: None applicable")
        } else if applicableSchedules.count == 1 {
            print("   📅 Schedule: \(applicableSchedules[0].schedule.name)")
        } else {
            print("   📅 Schedules:")
            for (_, schedule) in applicableSchedules {
                print("      • \(schedule.name)")
            }
        }
    }
    
    // MARK: - UPDATED: Fixed Period Summary Method
    private func logPeriodSummary() {
        let profile = userProfileService.currentProfile
        let assignments = profile.periodAssignments
        
        if assignments.isEmpty {
            // Add this right before "🕒 Period Assignments: None"
            print("📍 DEBUG: teachingPeriods = \(UserDefaults.standard.dictionary(forKey: "teachingPeriods") ?? [:])")
            print("   🕒 Period Assignments: None")
            
            return
        }
        
        let assignedCount = assignments.filter { $0.isAssigned }.count
        let totalCount = assignments.count
        
        // Use the new teachingLocations array for display
        let locations = profile.teachingLocations
        
        if locations.isEmpty {
            // User has period assignments but no specific locations
            print("   🕒 Period Assignments: \(assignedCount)/\(totalCount) assigned")
            print("   📍 Locations: Not location-specific")
        } else {
            // Show the clean summary using our new computed properties
            let locationSummary = profile.getLocationSummary()
            print("   🕒 Period Assignments:")
        }
        
        // Show individual periods with status and location
        for assignment in assignments {
            let periodName = getPeriodDisplayName(assignment.periodId)
            let status = getPeriodStatus(for: assignment)
            print("      \(status.icon) \(periodName): \(status.locationText(profile: profile))")
        }
    }

    func logLunchSelection() {
        let profile = userProfileService.currentProfile
        
        // Check if lunch selection is required for this district
        let manager = LunchSelectionManager.shared
        if !manager.isLunchSelectionRequired {
            return // No lunch selection needed, skip logging
        }
        
        let selectedLunches = profile.selectedLunches
        
        if selectedLunches.isEmpty {
            print("   🍽️ Lunch: Not selected")
            return
        }
        
        // Single lunch selection (only one schedule with lunch)
        if selectedLunches.count == 1 {
            let (groupId, periodId) = selectedLunches.first!
            
            // Get the display name for the period
            let periodName = getPeriodDisplayName(periodId)
            
            print("   🍽️ Lunch: \(periodName)")
        } else {
            // Multiple lunch selections - print EACH schedule individually
            print("   🍽️ Lunch:")
            
            // Get all schedules sorted by order
            guard let schedules = manager.getSchedulesForCurrentSchool() else { return }
            
            // Sort schedules by their order field
            let sortedSchedules = schedules
                .sorted { first, second in
                    let firstOrder = first.value.order ?? 999
                    let secondOrder = second.value.order ?? 999
                    return firstOrder < secondOrder
                }
            
            // Print each schedule individually with its lunch selection
            for (_, schedule) in sortedSchedules {
                let groupId = schedule.effectiveLunchGroupId
                
                // Only show schedules that have lunch periods
                guard schedule.getPeriods().contains(where: { $0.isLunch }),
                      let periodId = selectedLunches[groupId] else {
                    continue
                }
                
                let periodName = getPeriodDisplayName(periodId)
                print("      📅 \(schedule.name): \(periodName)")
            }
        }
    }
    
    func logUserProfile() {
        print("📊 USER PROFILE:")
        logSelectedSchools()
        logSelectedCampuses()
        logApplicableSchedules()
        print("") // Line break to separate sections
        logPeriodSummary()
        print("") // Line break to separate sections
        logLunchSelection()
        print("") // Line break to separate sections
        print("✅ Setup Complete")
    }
    
    // MARK: - Formatting Helpers
    
    private func printHeader(context: String) {
        print("\n🏫 [\(context)] DASHBOARD")
        print("============================================================")
    }
    
    private func printFooter() {
        print("============================================================")
    }
    
    // MARK: - Helper Methods
    
    private func getStructureType() -> String {
        guard let district = schoolDataService.currentDistrictData else { return "Unknown" }
        let schools = district.allSchools
        
        if schools.count == 1 {
            return schools[0].hasMultipleCampuses ? "Single school, multiple campuses" : "Single school"
        } else {
            let hasMulti = schools.contains { $0.hasMultipleCampuses }
            return hasMulti ? "Multiple schools with campuses" : "Multiple schools"
        }
    }
    
    private func getCalendarYear() -> String {
        return schoolDataService.currentCalendarData?.schoolYear ?? "Unknown"
    }
    
    private func hasOptionalPeriods() -> Bool {
        guard let schedule = schoolDataService.currentBellSchedule,
              let optionalPeriods = schedule.optionalPeriods,
              !optionalPeriods.isEmpty else {
            return false
        }
        return true
    }
    
    private func getOptionalPeriodName() -> String {
        guard let schedule = schoolDataService.currentBellSchedule,
              let optionalPeriods = schedule.optionalPeriods,
              let firstOptionalId = optionalPeriods.first else {
            return "optional period"
        }
        
        let periods = schedule.getPeriods()
        if let optionalPeriod = periods.first(where: { $0.id == firstOptionalId }) {
            return optionalPeriod.displayName
        }
        
        return "optional period"
    }
    
    private func getCampusObjects(from campusIds: [String]) -> [Campus] {
        var campusObjects: [Campus] = []
        
        for school in schoolDataService.selectedSchools {
            if let campuses = school.campuses {
                for campus in campuses {
                    if campusIds.contains(campus.id) {
                        campusObjects.append(campus)
                    }
                }
            }
        }
        
        return campusObjects
    }
    
    private func getPeriodDisplayName(_ periodId: String) -> String {
        if let schedule = schoolDataService.currentBellSchedule,
           let period = schedule.getPeriods().first(where: { $0.id == periodId }) {
            return period.displayName
        }
        
        if let number = Int(periodId) {
            return "Period \(number)"
        }
        return periodId.capitalized
    }
    
    private enum PeriodStatus {
        case unpaid                    // isAssigned = false
        case flexible                  // locationId = "flexible"
        case assigned(location: String) // specific school/campus
        
        var icon: String {
            switch self {
            case .unpaid:
                return "❌"
            case .flexible:
                return "🚗"
            case .assigned:
                return "✅"
            }
        }
        
        func locationText(profile: UserProfile) -> String {
            switch self {
            case .unpaid:
                return "Unpaid"
            case .flexible:
                return "Flexible"
            case .assigned(let locationId):
                return profile.getLocationDisplayName(for: locationId) ?? locationId.uppercased()
            }
        }
    }

    private func getPeriodStatus(for period: UserPeriod) -> PeriodStatus {
        guard period.isAssigned else {
            return .unpaid
        }
        
        guard let locationId = period.locationId, !locationId.isEmpty else {
            return .flexible  // No location specified = flexible
        }
        
        if locationId == "flexible" {
            return .flexible
        }
        
        return .assigned(location: locationId)
    }

}
