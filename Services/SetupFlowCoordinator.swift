// SetupFlowCoordinator.swift
// Complete version with starting step support for Settings view edits

import SwiftUI

enum SetupSheet: Identifiable {
    case district
    case school
    case campus
    case period
    case location
    case lunch
    
    var id: String {
        switch self {
        case .district: return "district"
        case .school: return "school"
        case .campus: return "campus"
        case .period: return "period"
        case .location: return "location"
        case .lunch: return "lunch"
        }
    }
}

struct SetupFlowCoordinator: View {
    // Optional completion callback
    var onComplete: (() -> Void)? = nil
    
    // NEW: Allow starting at a specific step (for Settings view edits)
    var startingAtStep: Int? = nil
    
    @StateObject private var schoolDataService = SchoolDataService.shared
    @ObservedObject private var userProfileService = UserProfileService.shared
    @Environment(\.dismiss) private var dismiss
    
    // Step tracking
    @State private var currentStep = 1
    
    // Data collected at each step
    @State private var selectedDistrictId = ""
    @State private var selectedSchoolIds: [String] = []
    @State private var selectedCampusIds: [String] = []
    @State private var userPeriods: [UserPeriod] = []
    @State private var locationAssignments: [String: String] = [:]
    @State private var selectedPeriodIds: Set<String> = []
    @State private var selectedLunches: [String: String] = [:]  // NEW: Track lunch in state
    
    // Single sheet presentation state
    @State private var activeSheet: SetupSheet?
    
    // Computed property for selected school objects
    private var selectedSchoolObjects: [School] {
        guard let district = schoolDataService.currentDistrictData else {
            return []
        }
        return district.allSchools.filter { selectedSchoolIds.contains($0.id) }
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                        // Header
                        Text("Teacher Setup")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .padding(.top)
                        
                        Spacer()
                        
                        // Action buttons (only show on first step for fresh setup)
                        if currentStep == 1 && startingAtStep == nil {
                            Button(action: {
                                activeSheet = .district
                            }) {
                                Text("Select District")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.blue)
                                    .cornerRadius(10)
                            }
                            .padding(.horizontal)
                            
                            Button(action: {
                                dismiss()
                            }) {
                                Text("Cancel")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.horizontal)
                        }
                    }
            .padding()
            .navigationBarHidden(true)
        }
        .onAppear {
            handleOnAppear()
        }
        .interactiveDismissDisabled(currentStep > 1)
        
        // Single sheet modifier with enum
        .sheet(item: $activeSheet) { sheet in
            // Determine if we're coming from Settings (startingAtStep != nil)
            let fromSettings = startingAtStep != nil
            
            switch sheet {
            case .district:
                TestableDistrictSelectionView(
                    onDistrictSelected: { districtId, districtName in
                        handleDistrictSelection(districtId)
                    },
                    onCancel: {
                        activeSheet = nil
                    }
                )
                
            case .school:
                SchoolSelectionView(
                    onSchoolsSelected: handleSchoolSelection,
                    onBack: {
                        currentStep = 1
                        activeSheet = nil
                    },
                    isFromSettings: fromSettings
                )
                
            case .campus:
                CampusSelectionView(
                    selectedSchools: selectedSchoolObjects,
                    onCampusesSelected: handleCampusSelection,
                    onBack: {
                        currentStep = 2
                        activeSheet = nil
                    },
                    isFromSettings: fromSettings
                )

            case .period:
                PeriodSelectionView(
                    onPeriodsSelected: { periodIds in
                        selectedPeriodIds = Set(periodIds)
                        
                        // Clean up location assignments
                        locationAssignments = locationAssignments.filter { periodId, _ in
                            periodIds.contains(periodId)
                        }
                        
                        var tempAssignments: [UserPeriod] = []
                        
                        // Get all periods from schedule to maintain order
                        if let schedule = schoolDataService.currentBellSchedule {
                            let allPeriodIds = schedule.getPeriods().map { $0.id }
                            
                            for periodId in allPeriodIds {
                                if periodIds.contains(periodId) {
                                    let locationId = locationAssignments[periodId] ?? selectedCampusIds.first ?? "unassigned"
                                    tempAssignments.append(UserPeriod(
                                        periodId: periodId,
                                        isAssigned: true,
                                        locationId: locationId
                                    ))
                                } else {
                                    tempAssignments.append(UserPeriod(
                                        periodId: periodId,
                                        isAssigned: false,
                                        locationId: nil
                                    ))
                                }
                            }
                        }
                        
                        // Save to profile so lunch selection can see them
                        var updatedProfile = UserProfileService.shared.currentProfile
                        updatedProfile.periodAssignments = tempAssignments
                        UserProfileService.shared.currentProfile = updatedProfile
                        UserProfileService.shared.saveProfile()
                        
                        
                        // NOW clear lunch
                        selectedLunches = [:]
                        updatedProfile.selectedLunches = [:]
                        UserProfileService.shared.currentProfile = updatedProfile
                        UserProfileService.shared.saveProfile()
                        
                        // Auto-assign locations for single campus
                        if selectedCampusIds.count == 1, let campus = selectedCampusIds.first {
                            var assignments: [String: String] = [:]
                            for periodId in periodIds {
                                assignments[periodId] = campus
                            }
                            locationAssignments = assignments
                        }
                        
                        // Determine next step
                        let needsLocationAssignment = selectedCampusIds.count > 1
                        
                        if needsLocationAssignment {
                            currentStep = 5
                            activeSheet = .location
                        } else {
                            if LunchSelectionManager.shared.isLunchSelectionRequired {
                                currentStep = 6
                                activeSheet = .lunch
                            } else {
                                activeSheet = nil
                                completeFlow()
                            }
                        }
                    },
                    onBack: {
                        currentStep = 3
                        activeSheet = nil
                    },
                    isFromSettings: fromSettings
                )
                
            case .location:
                let sortedIds = getSortedPeriodIds()
                LocationAssignmentView(
                    selectedPeriodIds: sortedIds,
                    selectedCampusIds: selectedCampusIds,
                    onAssignmentsComplete: handleLocationAssignments,
                    onBack: {
                        currentStep = 4
                        activeSheet = nil
                    },
                    isFromSettings: fromSettings
                )
                
            case .lunch:
                LunchSelectionView(
                    onComplete: {
                        activeSheet = nil
                        // Only log full dashboard if this was a complete setup flow
                        // If starting from Settings (step 6), don't complete the flow
                        if startingAtStep == nil || startingAtStep! < 6 {
                            completeFlow()
                        } else {
                            // Just dismiss without logging full dashboard
                            dismiss()
                            onComplete?()
                        }
                    },
                    isFromSettings: fromSettings
                )
            }
        }
    }
    
    // MARK: - Initialization
    
    private func handleOnAppear() {
        if let startStep = startingAtStep {
            
            // Load existing data from profile FIRST
            loadExistingSelections()
            
            // Set the current step
            currentStep = startStep
            
            // Determine which sheet to show based on the starting step
            switch startStep {
            case 1:
                activeSheet = .district
                
            case 2:
                activeSheet = .school
                
            case 3:
                activeSheet = .campus
                
            case 4:
                activeSheet = .period
                
            case 5:
                if selectedCampusIds.count > 1 && !selectedPeriodIds.isEmpty {
                    activeSheet = .location
                } else if selectedCampusIds.count == 1 {
                    currentStep = 6
                    if LunchSelectionManager.shared.isLunchSelectionRequired {
                        activeSheet = .lunch
                    } else {
                        completeFlow()
                    }
                } else {
                    activeSheet = .period
                }
                
            case 6:
                if LunchSelectionManager.shared.isLunchSelectionRequired {
                    activeSheet = .lunch
                } else {
                    completeFlow()
                }
                
            default:
                activeSheet = .district
            }
        } else {
            // Fresh setup - start from beginning
            currentStep = 1
            activeSheet = .district
        }
    }

    private func loadExistingSelections() {
        let profile = userProfileService.currentProfile
        
        // Load district
        selectedDistrictId = profile.districtId
        
        // Load schools
        selectedSchoolIds = profile.selectedSchoolIds
        
        // Load campuses
        selectedCampusIds = profile.campusIds
        
        // Load period assignments and extract IDs
        let assignments = profile.periodAssignments
        selectedPeriodIds = Set(assignments.filter { $0.isAssigned }.map { $0.periodId })
        
        // Load location assignments from period assignments
        locationAssignments = Dictionary(
            uniqueKeysWithValues: assignments
                .filter { $0.isAssigned && $0.locationId != nil }
                .map { ($0.periodId, $0.locationId!) }
        )
        
        // ⭐️ FIX: Load lunch selections from profile
        selectedLunches = profile.selectedLunches
    }
    
    // MARK: - Step Handlers

    private func handleDistrictSelection(_ districtId: String) {
        selectedDistrictId = districtId
        
        guard let district = schoolDataService.currentDistrictData else {
            currentStep = 2
            activeSheet = .school
            return
        }
        
        let allSchools = district.allSchools
        
        // Auto-select if single school
        if allSchools.count == 1 {
            let schoolId = allSchools[0].id
            handleSchoolSelection([schoolId])
        } else {
            currentStep = 2
            activeSheet = .school
        }
    }

    private func handleSchoolSelection(_ schoolIds: [String]) {
        // Check if schools actually changed
        let oldSchoolIds = Set(selectedSchoolIds)
        let newSchoolIds = Set(schoolIds)
        let schoolsChanged = oldSchoolIds != newSchoolIds
        
        selectedSchoolIds = schoolIds
        
        // Only clear downstream if schools actually changed
        if schoolsChanged {
            
            // Clear downstream in LOCAL STATE
            selectedCampusIds = []
            selectedPeriodIds = []
            locationAssignments = [:]
            selectedLunches = [:]
            
            // Clear downstream in PROFILE (using cascade method)
            var profile = UserProfileService.shared.currentProfile
            profile.clearDownstreamFromSchools()
            UserProfileService.shared.currentProfile = profile
            UserProfileService.shared.saveProfile()
        } else {
        }
        
        // Update SchoolDataService immediately and capture selected school objects
        var selectedSchoolObjects: [School] = []
        if let district = schoolDataService.currentDistrictData {
            selectedSchoolObjects = district.allSchools.filter {
                schoolIds.contains($0.id)
            }
            schoolDataService.selectedSchools = selectedSchoolObjects
        }
        
        // Get all available campuses for selected schools
        let allCampuses = selectedSchoolObjects.flatMap { $0.effectiveCampuses }
        
        // Check if all selected schools are single-campus schools (no explicit campuses property)
        let allAreSingleCampus = selectedSchoolObjects.allSatisfy { school in
            school.campuses == nil || school.campuses?.isEmpty == true
        }
        
        // Auto-select and skip campus selection if:
        // 1. Only one campus total, OR
        // 2. All schools are single-campus
        if allCampuses.count == 1 || allAreSingleCampus {
            
            // Auto-select all campuses
            let campusIds = allCampuses.map { $0.id }
            handleCampusSelection(campusIds)
        } else {
            // Multiple campuses - need user to select
            currentStep = 3
            activeSheet = .campus
        }
    }

    private func handleCampusSelection(_ campusIds: [String]) {
        let oldCampusCount = selectedCampusIds.count
        let newCampusCount = campusIds.count
        let oldCampusSet = Set(selectedCampusIds)
        let newCampusSet = Set(campusIds)
        
        selectedCampusIds = campusIds
        
        // Determine what to do based on campus change pattern
        switch (oldCampusCount, newCampusCount) {
        case (1, 1):
            // Case 1: Single to different single campus
            if oldCampusSet != newCampusSet {
                let newCampus = campusIds[0]
                for periodId in selectedPeriodIds {
                    locationAssignments[periodId] = newCampus
                }
            } else {
            }
            // Clear lunch (campus changed or might have changed)
            if oldCampusSet != newCampusSet {
                selectedLunches = [:]
                var profile = UserProfileService.shared.currentProfile
                profile.selectedLunches = [:]
                UserProfileService.shared.currentProfile = profile
                UserProfileService.shared.saveProfile()
                
            
            }
            
        case (1, let n) where n > 1:
            // Case 2: Single to multiple - clear assignments, user must choose
            locationAssignments = [:]
            selectedLunches = [:]
            
            var profile = UserProfileService.shared.currentProfile
            profile.selectedLunches = [:]
            UserProfileService.shared.currentProfile = profile
            UserProfileService.shared.saveProfile()
            
        case (let n, 1) where n > 1:
            // Case 3: Multiple to single - reassign all to single campus
            let newCampus = campusIds[0]
            locationAssignments = [:]
            for periodId in selectedPeriodIds {
                locationAssignments[periodId] = newCampus
            }
            selectedLunches = [:]
            
            var profile = UserProfileService.shared.currentProfile
            profile.selectedLunches = [:]
            UserProfileService.shared.currentProfile = profile
            UserProfileService.shared.saveProfile()
            
        case (let old, let new) where old > 1 && new > 1:
            // Case 4: Multiple to multiple
            if oldCampusSet == newCampusSet {
                // Validate and keep only valid assignments
                locationAssignments = locationAssignments.filter { _, campusId in
                    campusIds.contains(campusId)
                }
            } else {
                // Different campuses - clear all
                locationAssignments = [:]
            }
            // Always clear lunch when campuses change
            selectedLunches = [:]
            
            var profile = UserProfileService.shared.currentProfile
            profile.selectedLunches = [:]
            UserProfileService.shared.currentProfile = profile
            UserProfileService.shared.saveProfile()
            
        default:
            print("\nWhat should be put here?\n")
        }
        
        // Ensure SchoolDataService is updated for schedule lookup
        if let district = schoolDataService.currentDistrictData {
            let selectedSchoolObjects = district.allSchools.filter {
                selectedSchoolIds.contains($0.id)
            }
            schoolDataService.selectedSchools = selectedSchoolObjects
            schoolDataService.updateCurrentSchedule()
        }
        
        // Proceed to period selection
        currentStep = 4
        activeSheet = .period
    }

    private func handleLocationAssignments(_ assignments: [String: String]) {
        locationAssignments = assignments
        
        // Always clear lunch when location assignments change
        selectedLunches = [:]
        var profile = UserProfileService.shared.currentProfile
        profile.selectedLunches = [:]
        UserProfileService.shared.currentProfile = profile
        UserProfileService.shared.saveProfile()
        
        
        let manager = LunchSelectionManager.shared
        
        let groups = manager.getLunchGroups()
        
        for (_, _) in groups.enumerated() {
        }
        
        // Check if lunch selection is needed
        if manager.isLunchSelectionRequired {
            currentStep = 6
            activeSheet = .lunch
        } else {
            activeSheet = nil
            completeFlow()
        }
        print("=================================\n")
    }
    
    // MARK: - Flow Completion

    private func completeFlow() {
        saveToUserDefaults()
        updateUserProfile()
        currentStep = 7
        
        // Log dashboard for newly completed setup
        SetupDashboardLogger.shared.logFullDashboard(context: "SETUP_COMPLETE")
        
        dismiss()
        onComplete?()
    }
    
    private func getSortedPeriodIds() -> [String] {
        guard let district = schoolDataService.currentDistrictData,
              let schoolLevel = schoolDataService.currentSchoolLevel,
              let levelSchedules = district.bellSchedules?[schoolLevel],
              let schedule = levelSchedules.values.first(where: { $0.isPrimary == true }) ?? levelSchedules.values.first else {
            return Array(selectedPeriodIds)
        }
        
        let allPeriods = schedule.periods
        return allPeriods.map { $0.id }.filter { selectedPeriodIds.contains($0) }
    }
    
    // MARK: - Persistence
    
    private func saveToUserDefaults() {
        // NOTE: This is kept for backward compatibility, but UserProfile is the primary storage
    }
    
    private func updateUserProfile() {
        // 1. Update district
        if !selectedDistrictId.isEmpty {
            userProfileService.updateDistrict(selectedDistrictId)
        }
        
        // 2. Update schools
        if !selectedSchoolIds.isEmpty {
            userProfileService.updateSchools(selectedSchoolIds)
        }
        
        // 3. Update campuses
        if !selectedCampusIds.isEmpty {
            userProfileService.updateCampuses(selectedCampusIds)
        }
        
        // 4. Build UserPeriod array from selectedPeriodIds and locationAssignments
        guard let district = schoolDataService.currentDistrictData,
              let schoolLevel = schoolDataService.currentSchoolLevel,
              let levelSchedules = district.bellSchedules?[schoolLevel],
              let schedule = levelSchedules.values.first(where: { $0.isPrimary == true }) ?? levelSchedules.values.first else {
            print("⚠️ Could not load bell schedule to save period assignments")
            userProfileService.updateInitialSetupCompleted(true)
            return
        }
        
        var userPeriods: [UserPeriod] = []
        let allPeriodIds = schedule.periods.map { $0.id }
        
        for periodId in allPeriodIds {
            if selectedPeriodIds.contains(periodId) {
                // Selected periods: assigned with location
                // Use locationAssignments if available, otherwise fall back to first campus
                let locationId = locationAssignments[periodId] ?? selectedCampusIds.first ?? "unassigned"
                userPeriods.append(UserPeriod(
                    periodId: periodId,
                    isAssigned: true,
                    locationId: locationId.isEmpty ? nil : locationId
                ))
            } else {
                // Deselected periods: unpaid/not part of workday
                userPeriods.append(UserPeriod(
                    periodId: periodId,
                    isAssigned: false,
                    locationId: nil
                ))
            }
        }
        
        userProfileService.updatePeriodAssignments(userPeriods)
        
        // 5. Mark initial setup as complete
        userProfileService.updateInitialSetupCompleted(true)
    }
    
    // MARK: - Cascade Clearing (when user makes changes)
    
    private func clearDownstreamFromSchools() {
        // Clear periods, locations, lunch when schools change
        selectedCampusIds = []
        selectedPeriodIds = []
        locationAssignments = [:]
        selectedLunches = [:]  // Clear lunch from state
        
        // Clear in profile
        UserProfileService.shared.updatePeriodAssignments([])
        UserProfileService.shared.updateCampuses([])
        var profile = UserProfileService.shared.currentProfile
        profile.selectedLunches = [:]
        UserProfileService.shared.currentProfile = profile
        UserProfileService.shared.saveProfile()
        
        print("ðŸ—‘ï¸ Cleared campuses, periods, locations, and lunch due to school change")
    }
    
    private func clearDownstreamFromCampuses() {
        // Clear periods, locations, lunch when campuses change
        selectedPeriodIds = []
        locationAssignments = [:]
        selectedLunches = [:]  // Clear lunch from state
        
        // Clear in profile
        UserProfileService.shared.updatePeriodAssignments([])
        var profile = UserProfileService.shared.currentProfile
        profile.selectedLunches = [:]
        UserProfileService.shared.currentProfile = profile
        UserProfileService.shared.saveProfile()
        
        print("ðŸ—‘ï¸ Cleared periods, locations, and lunch due to campus change")
    }
}
