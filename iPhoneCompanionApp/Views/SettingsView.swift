// SettingsView.swift
// COMPLETE FILE - Replace your entire SettingsView.swift with this

import SwiftUI

// Use an enum to ensure the step value is captured correctly
enum SetupStartPoint: Identifiable {
    case district
    case schoolCampus
    case periods
    case locationAssignment
    case lunch
    
    var id: Int {
        switch self {
        case .district: return 1
        case .schoolCampus: return 2
        case .periods: return 3
        case .locationAssignment: return 5
        case .lunch: return 6
        }
    }
    
    var stepNumber: Int { id }
}

struct SettingsView: View {
    @StateObject private var schoolDataService = SchoolDataService.shared
    @State private var setupStartPoint: SetupStartPoint?
    @State private var showingDistrictResetWarning = false
    @State private var showingSingleSchoolAlert = false
    @State private var refreshID = UUID()
    @State private var showingSchoolSelection = false
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            Form {
                Section("School Settings") {
                    // District Row
                    Button(action: {
                        showingDistrictResetWarning = true
                    }) {
                        HStack {
                            Text("District")
                            Spacer()
                            Text(getDistrictDisplay())
                                .foregroundColor(.gray)
                        }
                    }
                    .foregroundColor(.primary)
                    
                    // School/Campus Row
                    Button(action: {
                        if schoolCampusStructure.allowsSchoolChange {
                            showingSchoolSelection = true
                        } else {
                            // Show alert for single school districts
                            showingSingleSchoolAlert = true
                        }
                    }) {
                        HStack {
                            Text(schoolCampusRowLabel)
                            Spacer()
                            Text(getSchoolCampusDisplay())
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    .foregroundColor(.primary)
                    
                    // Period Row
                    Button(action: {
                        print("USER: Clicked Included Periods, launching setup at step 3")
                        setupStartPoint = .periods
                    }) {
                        HStack {
                            Text("Included Periods")
                            Spacer()
                            Text(getIncludedPeriodsDisplay())
                                .foregroundColor(.gray)
                                .id(refreshID)
                        }
                    }
                    .foregroundColor(.primary)
                    
                    // Location Assignment Row
                    if shouldShowLocationAssignment() {
                        Button(action: {
                            print("USER: Clicked Location Assignment, launching setup at step 5")
                            setupStartPoint = .locationAssignment
                        }) {
                            HStack {
                                Text("Location Assignment")
                                Spacer()
                                Text(getLocationAssignmentDisplay())
                                    .foregroundColor(.gray)
                                    .id(refreshID)
                            }
                        }
                        .foregroundColor(.primary)
                    }
                    
                    // Lunch Row
                    if LunchSelectionManager.shared.isLunchSelectionRequired {
                        Button(action: {
                            print("USER: Clicked Lunch, launching setup at step 6")
                            setupStartPoint = .lunch
                        }) {
                            HStack {
                                Text("Lunch Period")
                                Spacer()
                                Text(getLunchDisplay())
                                    .foregroundColor(.gray)
                                    .id(refreshID)
                            }
                        }
                        .foregroundColor(.primary)
                    }
                }
                
                Section("App Info") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown")
                            .foregroundColor(.gray)
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(item: $setupStartPoint) { startPoint in
                SetupFlowCoordinator(
                    onComplete: {
                        print("SETTINGS: Setup completed from step \(startPoint.stepNumber)")
                        setupStartPoint = nil
                        refreshID = UUID()
                    },
                    startingAtStep: startPoint.stepNumber
                )
            }
            .sheet(isPresented: $showingSchoolSelection) {
                // Determine the appropriate starting step based on district structure
                let structure = schoolCampusStructure
                let startStep: Int
                
                switch structure {
                case .singleLevelSingleSchoolMultiCampus:
                    // Single school, multiple campuses - skip directly to campus selection (step 3)
                    startStep = 3
                    
                default:
                    // All other cases - start at school selection (step 2)
                    startStep = 2
                }
                
                return SetupFlowCoordinator(
                    onComplete: {
                        showingSchoolSelection = false
                        refreshID = UUID()
                    },
                    startingAtStep: startStep
                )
            }
            .alert("Reset District", isPresented: $showingDistrictResetWarning) {
                Button("Cancel", role: .cancel) { }
                Button("Continue", role: .destructive) {
                    
                    // Step 1: Clear UserProfile data
                    var profile = UserProfileService.shared.currentProfile
                    profile.resetForNewDistrict()
                    UserProfileService.shared.currentProfile = profile
                    UserProfileService.shared.saveProfile()
                    
                    // Step 2: Also clear SchoolDataService state
                    schoolDataService.resetAllDistrictSpecificData()
                    
                    // Step 3: Launch setup from district selection
                    setupStartPoint = .district
                }
            } message: {
                Text("This will reset all your settings. You'll need to go through setup again.")
            }
            .alert("Cannot Change School", isPresented: $showingSingleSchoolAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("This is the only school in the district. To change the district, select the \"District\" option above.")
            }
        }
    }
    
    // MARK: - School Settings
    
    private var schoolCampusStructure: SchoolCampusStructure {
        guard let district = schoolDataService.currentDistrictData else {
            return .complex
        }
        return SchoolCampusStructure.detect(schools: district.allSchools)
    }

    private var schoolCampusRowLabel: String {
        let structure = schoolCampusStructure
        let profile = UserProfileService.shared.currentProfile
        
        switch structure {
        case .singleLevelSingleSchoolSingleCampus:
            return "School"
            
        case .singleLevelSingleSchoolMultiCampus:
            let campusCount = profile.campusIds.count
            return campusCount == 1 ? "Campus" : "Campuses"
            
        case .singleLevelMultiSchoolSingleCampus, .multiLevelMultiSchoolSingleCampus:
            let schoolCount = profile.selectedSchoolIds.count
            return schoolCount == 1 ? "School" : "Schools"
            
        case .complex:
            // Inspect actual selections
            return determineComplexLabel(profile: profile)
        }
    }

    private func determineComplexLabel(profile: UserProfile) -> String {
        // Check if selections are all single-campus or all multi-campus
        let selectedSchools = schoolDataService.currentDistrictData?.allSchools.filter {
            profile.selectedSchoolIds.contains($0.id)
        } ?? []
        
        let selectionCount = max(profile.selectedSchoolIds.count, profile.campusIds.count)
        return selectionCount == 1 ? "School" : "Schools"
    }
    
    //MARK: - School Settings Helper Methods
    
    private func getSchoolCampusDisplay() -> String {
        let structure = schoolCampusStructure
        let profile = UserProfileService.shared.currentProfile
        
        guard let district = schoolDataService.currentDistrictData else {
            return "Not selected"
        }
        
        switch structure {
        case .singleLevelSingleSchoolSingleCampus:
            // Case 1: Show school's displayName
            if let school = district.allSchools.first {
                return school.effectiveDisplayName
            }
            return "Not selected"
            
        case .singleLevelSingleSchoolMultiCampus:
            // Case 2: Show "Abbreviation CampusName" for each campus
            return formatMultiCampusDisplay(profile: profile, district: district)
            
        case .singleLevelMultiSchoolSingleCampus, .multiLevelMultiSchoolSingleCampus:
            // Cases 3 & 4: Show school displayName(s)
            return formatMultiSchoolDisplay(profile: profile, district: district)
            
        case .complex:
            // Case 5: Inspect selections and format accordingly
            return formatComplexDisplay(profile: profile, district: district)
        }
    }

    private func formatMultiCampusDisplay(profile: UserProfile, district: DistrictData) -> String {
        guard let school = district.allSchools.first else {
            return "Not selected"
        }
        
        let selectedCampuses = school.effectiveCampuses.filter { campus in
            profile.campusIds.contains(campus.id)
        }
        
        if selectedCampuses.isEmpty {
            return "Not selected"
        }
        
        return selectedCampuses.map { campus in
            "\(school.abbreviation) \(campus.name)"
        }.joined(separator: "\n")
    }

    private func formatMultiSchoolDisplay(profile: UserProfile, district: DistrictData) -> String {
        let selectedSchools = district.allSchools.filter { school in
            profile.selectedSchoolIds.contains(school.id)
        }
        
        if selectedSchools.isEmpty {
            return "Not selected"
        }
        
        return selectedSchools.map { $0.effectiveDisplayName }.joined(separator: "\n")
    }

    private func formatComplexDisplay(profile: UserProfile, district: DistrictData) -> String {
        let selectedSchools = district.allSchools.filter { school in
            profile.selectedSchoolIds.contains(school.id)
        }
        
        if selectedSchools.isEmpty {
            return "Not selected"
        }
        
        var lines: [String] = []
        
        for school in selectedSchools {
            if school.hasMultipleCampuses {
                // Multi-campus school: Show "Abbreviation CampusName"
                let schoolCampuses = school.effectiveCampuses.filter { campus in
                    profile.campusIds.contains(campus.id)
                }
                
                for campus in schoolCampuses {
                    lines.append("\(school.abbreviation) \(campus.name)")
                }
            } else {
                // Single-campus school: Show displayName
                lines.append(school.effectiveDisplayName)
            }
        }
        
        return lines.joined(separator: "\n")
    }
    
    // MARK: - Display Logic
    
    private func getDistrictDisplay() -> String {
        guard let district = schoolDataService.currentDistrictData else {
            return "Not selected"
        }
        return district.shortDistrictName ?? district.districtName
    }
    
    private func getIncludedPeriodsDisplay() -> String {
        let profile = UserProfileService.shared.currentProfile
        let assignedCount = profile.periodAssignments.filter { $0.isAssigned }.count
        
        if assignedCount == 0 {
            return "Not selected"
        }
        
        return "\(assignedCount) periods"
    }
    
    private func shouldShowLocationAssignment() -> Bool {
        let profile = UserProfileService.shared.currentProfile
        let locations = profile.teachingLocations.filter { $0 != "flexible" }
        return locations.count > 1
    }
    
    private func getLocationAssignmentDisplay() -> String {
            let profile = UserProfileService.shared.currentProfile
            let assignments = profile.periodAssignments.filter { $0.isAssigned && $0.locationId != nil && $0.locationId != "flexible" }
            
            if assignments.isEmpty {
                return "Not assigned"
            }
            
            // Validate: at least one period must be assigned to a real location
            let hasRealLocation = assignments.contains { $0.locationId != "flexible" }
            if !hasRealLocation {
                return "Not assigned"
            }
            
            // Group periods by location
            var locationGroups: [String: [String]] = [:]
            for assignment in assignments {
                guard let locationId = assignment.locationId, locationId != "flexible" else { continue }
                if locationGroups[locationId] == nil {
                    locationGroups[locationId] = []
                }
                locationGroups[locationId]?.append(assignment.periodId)
            }
            
            // Sort locations by earliest period number
            let sortedLocations = locationGroups.keys.sorted { loc1, loc2 in
                let periods1 = locationGroups[loc1] ?? []
                let periods2 = locationGroups[loc2] ?? []
                
                let earliest1 = getNumericValue(for: periods1.first ?? "") ?? Int.max
                let earliest2 = getNumericValue(for: periods2.first ?? "") ?? Int.max
                
                return earliest1 < earliest2
            }
            
            // Build display lines
            var lines: [String] = []
            for locationId in sortedLocations {
                guard let periodIds = locationGroups[locationId] else { continue }
                
                // Get location name
                let locationName = getLocationShortName(for: locationId)
                
                // Sort periods by their order in the schedule
                let sortedPeriods = sortPeriodsByScheduleOrder(periodIds)
                
                // Format period ranges
                let periodDisplay = formatPeriodRanges(sortedPeriods)
                
                lines.append("\(locationName): \(periodDisplay)")
            }
            
            return lines.joined(separator: "\n")
        }
        
        private func getLocationShortName(for locationId: String) -> String {
            // Try to find the campus
            guard let district = schoolDataService.currentDistrictData else {
                return locationId
            }
            
            for school in district.allSchools {
                // Check if it's a campus - use name property
                if let campuses = school.campuses {
                    if let campus = campuses.first(where: { $0.id == locationId }) {
                        return campus.name
                    }
                }
                
                // Check if it's a single-campus school (using school ID as location) - use shortName
                if school.id == locationId {
                    return school.displayName ?? school.abbreviation
                }
            }
            
            return locationId
        }
        
        private func getNumericValue(for periodId: String) -> Int? {
            // Extract first number from period ID for sorting
            let digits = periodId.filter { $0.isNumber }
            return Int(digits)
        }
        
        private func sortPeriodsByScheduleOrder(_ periodIds: [String]) -> [String] {
            // Get the current schedule to determine period order
            guard let schedule = schoolDataService.currentBellSchedule else {
                return periodIds.sorted()
            }
            
            // Create a map of period ID to order
            var orderMap: [String: Int] = [:]
            for (index, period) in schedule.periods.enumerated() {
                orderMap[period.period] = index
            }
            
            // Sort by schedule order
            return periodIds.sorted { p1, p2 in
                let order1 = orderMap[p1] ?? Int.max
                let order2 = orderMap[p2] ?? Int.max
                return order1 < order2
            }
        }
        
        private func formatPeriodRanges(_ periodIds: [String]) -> String {
            if periodIds.isEmpty {
                return ""
            }
            
            // Check if periods are consecutive in the schedule (not just numerically)
            var ranges: [String] = []
            var currentRangeStart: String? = nil
            var currentRangeEnd: String? = nil
            var lastIndex: Int? = nil
            
            guard let schedule = schoolDataService.currentBellSchedule else {
                // Fallback if no schedule - just list them
                return periodIds.map { getPeriodDisplayLabel(for: $0) }.joined(separator: ", ")
            }
            
            // Create index map
            var indexMap: [String: Int] = [:]
            for (index, period) in schedule.periods.enumerated() {
                indexMap[period.period] = index
            }
            
            for periodId in periodIds {
                guard let currentIndex = indexMap[periodId] else { continue }
                
                if let last = lastIndex, currentIndex == last + 1 {
                    // Consecutive - extend the range
                    // Only update end if this period is numeric
                    if Int(periodId) != nil {
                        currentRangeEnd = periodId
                    }
                } else {
                    // Not consecutive - save previous range and start new one
                    if let start = currentRangeStart {
                        ranges.append(formatRangeFromStartEnd(start: start, end: currentRangeEnd ?? start))
                    }
                    currentRangeStart = periodId
                    currentRangeEnd = Int(periodId) != nil ? periodId : nil
                }
                
                lastIndex = currentIndex
            }
            
            // Add final range
            if let start = currentRangeStart {
                ranges.append(formatRangeFromStartEnd(start: start, end: currentRangeEnd ?? start))
            }
            
            return ranges.joined(separator: ", ")
        }
        
        private func formatRangeFromStartEnd(start: String, end: String) -> String {
            let startLabel = getPeriodDisplayLabel(for: start)
            let endLabel = getPeriodDisplayLabel(for: end)
            
            if start == end {
                return startLabel
            } else {
                return "\(startLabel)-\(endLabel)"
            }
        }
        
        private func getPeriodDisplayLabel(for periodId: String) -> String {
            // If completely numeric, use the period ID
            if Int(periodId) != nil {
                return periodId
            }
            
            // Otherwise, get the period name from the schedule
            guard let schedule = schoolDataService.currentBellSchedule,
                  let period = schedule.periods.first(where: { $0.period == periodId }) else {
                return periodId
            }
            
            return period.name
        }
    
    private func getLunchDisplay() -> String {
        let profile = UserProfileService.shared.currentProfile
        let lunchCount = profile.selectedLunches.count
        
        if lunchCount == 0 {
            return "Not selected"
        } else if lunchCount == 1 {
            // Single selection - show the period name
            if let periodId = profile.selectedLunches.values.first {
                return getPeriodDisplayName(for: periodId)
            }
            return "Selected"
        } else {
            return "\(lunchCount) selected"
        }
    }
    
    private func getPeriodDisplayName(for periodId: String) -> String {
        // Try to get the display name from the lunch groups
        let lunchGroups = LunchSelectionManager.shared.getLunchGroups()
        
        for group in lunchGroups {
            if let option = group.lunchOptions.first(where: { $0.id == periodId }) {
                return option.displayName
            }
        }
        
        // Fallback: just return the period ID formatted nicely
        if let periodNumber = Int(periodId) {
            return "Period \(periodNumber)"
        }
        return periodId.capitalized
    }

}
