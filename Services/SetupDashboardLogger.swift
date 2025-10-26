// SetupDashboardLogger.swift
// Hybrid dashboard logging system - eliminates redundancy while providing flexible logging

import Foundation

class SetupDashboardLogger {
    static let shared = SetupDashboardLogger()
    
    private let userProfileService = UserProfileService.shared
    private let schoolDataService = SchoolDataService.shared
    
    private init() {}
    
    // MARK: - Main Dashboard Function (called at app launch, setup complete)
    
    func logFullDashboard(context: String, changedItem: String? = nil) {
            printHeader(context: context, changedItem: changedItem)
            logDistrictInfo()
            print("")
            logUserProfile()
            printFooter()
        }
        
        // MARK: - Focused Lunch Logging
        
        /// Logs the periods when ONLY the lunch period has been changed from Settings
    func logLunchBlockOnly(oldLunchId: String?, newLunchId: String?) {
        print("")
        print("🍽️  LUNCH PERIOD UPDATE")
        if let old = oldLunchId, let new = newLunchId {
            print("   Ã°Å¸â€â€ž Period \(old) → Period \(new)")
        }
        print("============================================================")
        
        // Show the FULL schedule with classes (not just lunch block)
        logPeriodSummary()
        
        print("")
        print("   🍽️ Lunch: Period \(newLunchId ?? "Unknown")")
        
        print("============================================================")
        print("")
    }
        
    private func logLunchBlock() {
        let profile = userProfileService.currentProfile
        let assignments = profile.periodAssignments
        
        // Get only the lunch block periods
        let displayPeriods = ScheduleService.shared.displayPeriods
        let (_, lunchBlock, _) = groupPeriods(displayPeriods)
        
        if lunchBlock.isEmpty {
            print("   Ã¢Å¡Â Ã¯Â¸Â  No lunch periods found in schedule")
            return
        }
        
        print("📅 LUNCH CONFIGURATION:")
        print("")
        print("   🍽️  Lunch Block:")
        
        for period in lunchBlock {
            printPeriod(period, assignments: assignments, indent: "      ")
        }
    }
    
    private func validateLunchBlockIntegrity() {
        let displayPeriods = ScheduleService.shared.displayPeriods
        let assignments = userProfileService.currentProfile.periodAssignments
        
        print("   Ã°Å¸â€Â Validating merged period integrity...")
        
        var hasIssues = false
        for period in displayPeriods where period.id.contains("-") {
            let parts = period.id.split(separator: "-").map(String.init)
            let locations = parts.compactMap { id in
                assignments.first(where: { $0.periodId == id })?.locationId
            }
            
            if Set(locations).count > 1 {
                print("   Ã¢Å¡Â Ã¯Â¸Â  \(period.displayName): mismatched locations \(locations)")
                hasIssues = true
            }
        }
        
        if !hasIssues {
            print("   ✅ All merged periods have consistent locations")
        }
    }
    
    // MARK: - Step-specific Logging (called during setup flow)
    
    /// Log a setup step update with proper formatting
    /// Creates consistent header/footer spacing for step-by-step setup logging
    func logSetupStep(_ stepName: String, content: () -> Void) {
        print("")
        print("📊 [\(stepName.uppercased())]")
        content()
        print("")
    }
    
    func logDistrictSelection(_ districtId: String) {
        logDistrictInfo()
        print("") // Line break to separate sections
    }
    
    /// Log comprehensive district overview (called when district is first loaded)
    func logDistrictOverview(context: String = "DISTRICT_LOADED") {
        print("")
        print("🏫 [\(context)] DISTRICT OVERVIEW")
        print("============================================================")
        
        guard let district = schoolDataService.currentDistrictData else {
            print("❌ District: Not loaded")
            print("============================================================")
            return
        }
        
        // Basic district info
        print("🏫 District: \(district.districtName)")
        print("   📍 Location: \(district.state?.uppercased() ?? "Unknown")")
        print("   🏗️¸ Structure: \(getStructureType())")
        print("   📅 Calendar: \(getCalendarYear())")
        print("")
        
        // Available schools
        let schools = district.allSchools
        print("🏢 AVAILABLE SCHOOLS (\(schools.count)):")
        for school in schools {
            print("   • \(school.name)")
            if let campuses = school.campuses, !campuses.isEmpty {
                print("     Campuses: \(campuses.map { $0.name }.joined(separator: ", "))")
            }
        }
        print("")
        
        // Bell schedules (if available)
        logSchedules(filter: .all, showEngines: false)
        print("")
        
        // Lunch configuration (if available)
        if let lunchConfig = getLunchEngineName() {
            print("🍽️ LUNCH CONFIGURATION:")
            print("   Engine: \(lunchConfig)")
            
            // Get lunch options if wave-split
            let lunchOptions = WaveSplitLunchEngine.getLunchOptions(for: district.districtId)
            if !lunchOptions.isEmpty {
                print("   Options: \(lunchOptions.map { $0.displayName }.joined(separator: ", "))")
            }
            print("")
        }
        
        print("============================================================")
        print("")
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
        print("   📍 Location: \(district.state?.uppercased() ?? "Unknown")")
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
    
    // MARK: - Lunch Engine Display Helper
    
    private func getLunchEngineDisplay(for schedule: BellSchedule, districtId: String) -> String {
        let lunchGroupId = schedule.effectiveLunchGroupId
        
        // Try to load the lunch configuration from JSON
        guard let url = Bundle.main.url(forResource: districtId, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let lunchConfig = json["lunchConfiguration"] as? [String: Any] else {
            return ""
        }
        
        // Determine which configuration to use
        var engineType: String?
        
        if lunchGroupId == "standard" || lunchGroupId == "default" {
            // Use default configuration
            if let defaultConfig = lunchConfig["default"] as? [String: Any] {
                engineType = defaultConfig["engine"] as? String
            }
        } else {
            // Look in groups
            if let groups = lunchConfig["groups"] as? [String: Any],
               let groupConfig = groups[lunchGroupId] as? [String: Any] {
                engineType = groupConfig["engine"] as? String
            } else if let defaultConfig = lunchConfig["default"] as? [String: Any] {
                // Fallback to default if group not found
                engineType = defaultConfig["engine"] as? String
            }
        }
        
        // Convert engine type to display string
        guard let engine = engineType?.lowercased() else {
            return ""
        }
        
        switch engine {
        case "simple":
            return " → 🚂 Simple lunch engine"
        case "wavesplit":
            return " → 🚂 WaveSplit lunch engine"
        case "bookend":
            return " → 🚂 Bookend lunch engine"
        case "staggered":
            return " → 🚂 Staggered lunch engine"
        default:
            return " → 🚂 \(engine.capitalized) lunch engine"
        }
    }
    
    // MARK: - Unified Schedule Display
    
    enum ScheduleFilter {
        case all            // Show all schedules (for setup/overview)
        case applicable     // Show only schedules applicable to selected schools (for app launch)
    }
    
    private func logSchedules(filter: ScheduleFilter, showEngines: Bool = false) {
        guard let district = schoolDataService.currentDistrictData,
              let bellSchedules = district.bellSchedules,
              let schoolLevel = schoolDataService.currentSchoolLevel else {
            return
        }
        
        // Get schedules for the current school level
        guard let levelSchedules = bellSchedules[schoolLevel] else {
            return
        }
        
        // Filter schedules based on mode
        let schedules: [(key: String, value: BellSchedule)]
        switch filter {
        case .all:
            // Show all schedules in the district
            schedules = Array(levelSchedules)
            
        case .applicable:
            // Filter to schedules that apply to the selected schools
            let selectedSchools = schoolDataService.selectedSchools
            schedules = levelSchedules.compactMap { (key, value) in
                let isApplicable = selectedSchools.isEmpty || selectedSchools.contains { school in
                    value.appliesTo?.contains(school.id) ?? true
                }
                return isApplicable ? (key, value) : nil
            }
        }
        
        // Sort by order field
        let sortedSchedules = schedules.sorted { first, second in
            let firstOrder = first.value.order ?? 999
            let secondOrder = second.value.order ?? 999
            return firstOrder < secondOrder
        }
        
        // Print the schedules
        if sortedSchedules.isEmpty {
            print("   📅 Schedules: None applicable")
        } else if sortedSchedules.count == 1 {
            let schedule = sortedSchedules[0].value
            let primaryMark = (!showEngines && (schedule.isPrimary ?? false)) ? " (Primary)" : ""
            let engineInfo = showEngines ? getLunchEngineDisplay(for: schedule, districtId: district.districtId) : ""
            print("   📅 Schedule: \(schedule.name)\(primaryMark)\(engineInfo)")
        } else {
            print("   📅 Schedules:")
            for (_, schedule) in sortedSchedules {
                let primaryMark = (!showEngines && (schedule.isPrimary ?? false)) ? " (Primary)" : ""
                let engineInfo = showEngines ? getLunchEngineDisplay(for: schedule, districtId: district.districtId) : ""
                print("      • \(schedule.name)\(primaryMark)\(engineInfo)")
            }
        }
    }
    
        
    // MARK: - UPDATED: Fixed Period Summary Method

    func logPeriodSummary() {
        let profile = userProfileService.currentProfile
        let assignments = profile.periodAssignments
        let classes = profile.teachingClasses
        
        if assignments.isEmpty {
            print("   📅 Period Assignments: None")
            return
        }
        
        // Get display periods with lunch engine transformation applied
        let bellPeriods = BellScheduleService.shared.getDisplayPeriodsForPeriodSelection()
        let displayPeriods = bellPeriods.map { $0.toDisplayPeriod() }
        
        if displayPeriods.isEmpty {
            print("   📅 Period Assignments: No schedule loaded")
            return
        }
        
        // Group periods into pre-lunch, lunch block, and post-lunch
        let (preLunch, lunchBlock, postLunch) = groupPeriods(displayPeriods)
        
        // Print Pre-Lunch periods
        if !preLunch.isEmpty {
            print("   Pre-Lunch Periods:")
            for period in preLunch {
                printPeriodWithClass(period, assignments: assignments, classes: classes, indent: "      ")
            }
            print("")
        }
        
        // Print Lunch Block periods
        if !lunchBlock.isEmpty {
            print("   Lunch Block:")
            for period in lunchBlock {
                printPeriodWithClass(period, assignments: assignments, classes: classes, indent: "      ")
            }
            print("")
        }
        
        // Print Post-Lunch periods
        if !postLunch.isEmpty {
            print("   Post-Lunch Periods:")
            for period in postLunch {
                printPeriodWithClass(period, assignments: assignments, classes: classes, indent: "      ")
            }
        }
    }

    func logLunchChange() {
        print("")
        print("🍽️ Lunch period changed:")
        print("")
        
        // Get only the lunch block periods
        let displayPeriods = ScheduleService.shared.displayPeriods
        let (_, lunchBlock, _) = groupPeriods(displayPeriods)
        
        if !lunchBlock.isEmpty {
            print("   Lunch Block:")
            let profile = userProfileService.currentProfile
            let assignments = profile.periodAssignments
            
            for period in lunchBlock {
                printPeriod(period, assignments: assignments, indent: "      ")
            }
        }
        
        print("")
    }

    // MARK: - Helper Methods for Logging

    private func getLunchEngineName() -> String? {
        guard let districtId = schoolDataService.currentDistrictData?.districtId,
              let url = Bundle.main.url(forResource: districtId, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let lunchConfig = json["lunchConfiguration"] as? [String: Any],
              let engine = lunchConfig["engine"] as? String else {
            return nil
        }
        
        return engine
    }

    private func groupPeriods(_ periods: [DisplayPeriod]) -> (preLunch: [DisplayPeriod], lunchBlock: [DisplayPeriod], postLunch: [DisplayPeriod]) {
        var preLunch: [DisplayPeriod] = []
        var lunchBlock: [DisplayPeriod] = []
        var postLunch: [DisplayPeriod] = []
        
        // Find the first and last lunch-related period
        // Lunch-related = isLunch OR has linkedId OR is a merged period with "-" in ID
        let firstLunchIndex = periods.firstIndex { period in
            period.isLunch ||
            period.linkedId != nil ||
            (period.id.contains("-") && !period.id.starts(with: "lunch"))
        }
        
        let lastLunchIndex = periods.lastIndex { period in
            period.isLunch ||
            period.linkedId != nil ||
            (period.id.contains("-") && !period.id.starts(with: "lunch"))
        }
        
        // If no lunch block found, all periods are pre-lunch
        guard let firstLunch = firstLunchIndex, let lastLunch = lastLunchIndex else {
            return (periods, [], [])
        }
        
        // Split into three sections based on the lunch block range
        for (index, period) in periods.enumerated() {
            if index < firstLunch {
                preLunch.append(period)
            } else if index >= firstLunch && index <= lastLunch {
                lunchBlock.append(period)
            } else {
                postLunch.append(period)
            }
        }
        
        return (preLunch, lunchBlock, postLunch)
    }

    private func isLunchPeriodId(_ periodId: String) -> Bool {
        // Get lunch configuration to see which periods are lunch periods
        guard let districtId = schoolDataService.currentDistrictData?.districtId,
              let url = Bundle.main.url(forResource: districtId, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let lunchConfig = json["lunchConfiguration"] as? [String: Any],
              let affectedPeriods = lunchConfig["affectedPeriods"] as? [String] else {
            return false
        }
        
        return affectedPeriods.contains(periodId)
    }

    private func printPeriod(_ period: DisplayPeriod, assignments: [UserPeriod], indent: String) {
        // Check if user is assigned to this period
        let isAssigned = assignments.contains { assignment in
            assignment.isAssigned && (
                assignment.periodId == period.id ||
                // Handle merged periods - check if any constituent period is assigned
                period.id.split(separator: "-").contains(where: { assignment.periodId == String($0) })
            )
        }
        
        let icon: String
        let locationText: String
        var displayName = period.displayName
        
        if period.isOptional {
            icon = "❌"
            locationText = "Unassigned"
        } else if period.isLunch {
            // For lunch periods, show which period they're in
            icon = "✅"
            if let lunchPeriodId = getLunchPeriodId() {
                displayName = "Period \(lunchPeriodId) (🍽️ Lunch)"
            } else {
                displayName = "Lunch (🍽️)"
            }
            // Find the location from the lunch period assignment
            if let lunchPeriodId = getLunchPeriodId(),
               let assignment = assignments.first(where: { $0.periodId == lunchPeriodId && $0.isAssigned }),
               let location = assignment.locationId {
                let locationName = getLocationDisplayName(location)
                locationText = locationName
            } else {
                locationText = "Assigned"
            }
        } else if isAssigned {
            icon = "✅"
            // Find the location from any assigned constituent period
            if let constituentPeriod = period.id.split(separator: "-").first,
               let assignment = assignments.first(where: { $0.periodId == String(constituentPeriod) && $0.isAssigned }),
               let location = assignment.locationId {
                let locationName = getLocationDisplayName(location)
                locationText = locationName
            } else {
                locationText = "Assigned"
            }
        } else {
            icon = "❌"
            locationText = "Unassigned"
        }
        
        print("\(indent)\(icon) \(displayName): \(locationText)")
    }

    private func getLunchPeriodId() -> String? {
        let profile = userProfileService.currentProfile
        
        // Get the first lunch selection (assumes single lunch group for now)
        if let firstLunch = profile.selectedLunches.values.first {
            return firstLunch
        }
        
        return nil
    }

    private func getLocationDisplayName(_ locationId: String) -> String {
        // Check campuses
        if let campus = schoolDataService.selectedCampuses.first(where: { $0.id == locationId }) {
            return campus.effectiveAbbreviation
        }
        
        // Check schools
        if let school = schoolDataService.selectedSchools.first(where: { $0.id == locationId }) {
            return school.abbreviation
        }
        
        return locationId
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
            let (_, periodId) = selectedLunches.first!
            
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
        logSchedules(filter: .applicable, showEngines: true)
        print("") // Line break to separate sections
        logPeriodSummary()
        print("") // Line break to separate sections
        logLunchSelection()
        print("") // Line break to separate sections
        print("✅ Setup Complete")
    }
    
    private func printPeriodWithClass(_ period: DisplayPeriod, assignments: [UserPeriod], classes: [TeachingClass], indent: String) {
        // Get constituent period IDs
        let periodIds: [String]
        if period.id.contains("-") {
            // Handle both "lunch-5" and "4-6" formats
            let components = period.id.split(separator: "-").map(String.init)
            
            // If first component is "lunch", extract the actual period ID
            if components.first == "lunch" {
                periodIds = Array(components.dropFirst())
            } else {
                periodIds = components
            }
        } else {
            periodIds = [period.id]
        }
        
        // Check if period is assigned - try both direct ID match and constituent IDs
        let periodStatus: PeriodStatus
        
        // First, try direct match with the period's ID (handles consolidated periods like "7-8")
        if let directMatch = assignments.first(where: { $0.periodId == period.id }) {
            periodStatus = getPeriodStatus(for: directMatch)
        } else {
            // Fall back to checking constituent period IDs
            // Check if ALL constituent periods are assigned
            let allAssigned = periodIds.allSatisfy { id in
                assignments.first(where: { $0.periodId == id })?.isAssigned ?? false
            }
            
            if !allAssigned {
                periodStatus = .unpaid
            } else {
                // Get location from first assigned constituent period
                if let firstAssignedId = periodIds.first(where: { id in
                    assignments.first(where: { $0.periodId == id })?.isAssigned ?? false
                }),
                   let firstPeriod = assignments.first(where: { $0.periodId == firstAssignedId }) {
                    periodStatus = getPeriodStatus(for: firstPeriod)
                } else {
                    periodStatus = .unpaid
                }
            }
        }
        
        let checkmark = periodStatus.icon
        let location = periodStatus.locationText(profile: userProfileService.currentProfile)
        
        // Find matching teaching class - CHECK BOTH direct match AND linkedId match
        let matchingClass = classes.first { teachingClass in
            // Direct match: constituent periods exactly match this period's IDs
            if Set(teachingClass.constituentPeriods) == Set(periodIds) {
                return true
            }
            
            // LinkedId match: this period is part of a split class
            if let linkedId = period.linkedId {
                // Extract the period IDs from the linkedId (e.g., "4-6" -> ["4", "6"])
                let linkedPeriodIds = linkedId.split(separator: "-").map(String.init)
                
                // Check if the teaching class contains these linked periods
                if Set(teachingClass.constituentPeriods) == Set(linkedPeriodIds) {
                    return true
                }
            }
            
            return false
        }
        
        // Build the output line
        var output = "\(indent)\(checkmark) "
        
        if period.isLunch {
            // Format: ✅ Period 5: WCCHS → 🍽️ Lunch
            if let lunchPeriodId = periodIds.first {
                output += "Period \(lunchPeriodId): \(location) → 🍽️ Lunch"
            } else {
                output += "\(period.displayName): \(location) → 🍽️ Lunch"
            }
        } else {
            output += "\(period.displayName): \(location)"
            
            // Add class name if there's a matching class
            if let teachingClass = matchingClass {
                output += " → \(teachingClass.name)"
            }
        }
        
        print(output)
    }
    
    // MARK: - Formatting Helpers
    
    private func printHeader(context: String, changedItem: String? = nil) {
        
        print("")
        print("🏫 [\(context)] DASHBOARD")
        
        // If something specific changed, highlight it
        if let changed = changedItem {
            print("   Ã°Å¸â€â€ž \(changed)")
        }
        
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
        guard let schedule = BellScheduleService.shared.currentBellSchedule,
              let optionalPeriods = schedule.optionalPeriods,
              !optionalPeriods.isEmpty else {
            return false
        }
        return true
    }
    
    private func getOptionalPeriodName() -> String {
        guard let schedule = BellScheduleService.shared.currentBellSchedule,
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
        if let schedule = BellScheduleService.shared.currentBellSchedule,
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
                return "Ã°Å¸Å¡â€”"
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
