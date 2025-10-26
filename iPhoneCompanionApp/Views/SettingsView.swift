// SettingsView.swift
// REFACTORED: Main settings UI structure only
// Display and helper logic moved to specialized services

/*
    A) SettingsView.swift (Core - ~200 lines)
        Keep only the main settings structure:

            Main Form layout
            Navigation to sub-views
            Basic settings rows
            Sheet presentations

    B) SettingsDisplayHelper.swift (New - ~200 lines)
        Extract all display logic:

            getSchoolCampusDisplay()
            getIncludedPeriodsDisplay()
            getCurrentVariantDisplay()
            getVariantSettingLabel()
            All formatting helpers

    C) SettingsPeriodHelper.swift (New - ~150 lines)
        Extract period-related logic:

            getDefaultPeriods()
            getAllAvailablePeriods()
            extractBasePeriod()
            Period validation

    D) TimezoneSelectionView.swift (Already separate - Good!)
        This is correctly separated
 */
 

import SwiftUI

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
        case .periods: return 4
        case .locationAssignment: return 5
        case .lunch: return 6
        }
    }
    
    // Return SetupStep enum for dynamic flow
    var setupStep: SetupStep {
        switch self {
        case .district: return .district
        case .schoolCampus: return .school
        case .periods: return .period
        case .locationAssignment: return .location
        case .lunch: return .lunch
        }
    }
}

struct SettingsView: View {
    @StateObject private var schoolDataService = SchoolDataService.shared
    @StateObject private var setupCoordinator: SetupFlowCoordinator
    @State private var setupStartPoint: SetupStartPoint?
    @State private var showingDistrictChange = false
    @State private var showingSchoolSelection = false
    @State private var showingSingleSchoolAlert = false
    @State private var showingPeriodSelection = false
    @State private var showingSetup = false
    @State private var refreshID = UUID()
    
    @Environment(\.dismiss) private var dismiss
    
    private let displayHelper = SettingsDisplayHelper.shared
    
    init() {
        // Initialize coordinator with services
        _setupCoordinator = StateObject(wrappedValue: SetupFlowCoordinator(
            userProfileService: UserProfileService.shared,
            schoolDataService: SchoolDataService.shared
        ))
    }
    
    var body: some View {
        NavigationView {
            Form {
                // School Settings Section
                Section("School Settings") {
                    // District Row
                    Button(action: {
                        showingDistrictChange = true
                    }) {
                        HStack {
                            Text("District")
                            Spacer()
                            Text(displayHelper.getDistrictDisplay())
                                .foregroundColor(.gray)
                        }
                    }
                    .foregroundColor(.primary)
                    
                    // School/Campus Row
                    Button(action: {
                        handleSchoolSelection()
                    }) {
                        HStack {
                            Text(displayHelper.getSchoolCampusLabel())
                            Spacer()
                            Text(displayHelper.getSchoolCampusDisplay())
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    .foregroundColor(.primary)
                    
                    // Conditional Row Order: Lunch before Periods for WaveSplit districts
                    if usesWaveSplitLunch() {
                        // Lunch Period Row (BEFORE periods for WaveSplit)
                        if LunchSelectionManager.shared.isLunchSelectionRequired {
                            Button(action: {
                                print("USER: Clicked Lunch Period, launching setup at step 6")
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
                        
                        // Period Row (AFTER lunch for WaveSplit)
                        Button(action: {
                            print("USER: Clicked Included Periods, launching setup at step 3")
                            setupStartPoint = .periods
                        }) {
                            HStack {
                                Text("Included Periods")
                                Spacer()
                                Text(displayHelper.getIncludedPeriodsDisplay())
                                    .foregroundColor(.gray)
                                    .id(refreshID)
                            }
                        }
                        .foregroundColor(.primary)
                    } else {
                        // Standard Order: Periods before Lunch for non-WaveSplit districts
                        
                        // Period Row (BEFORE lunch for standard districts)
                        Button(action: {
                            print("USER: Clicked Included Periods, launching setup at step 3")
                            setupStartPoint = .periods
                        }) {
                            HStack {
                                Text("Included Periods")
                                Spacer()
                                Text(displayHelper.getIncludedPeriodsDisplay())
                                    .foregroundColor(.gray)
                                    .id(refreshID)
                            }
                        }
                        .foregroundColor(.primary)
                        
                        // Lunch Period Row (AFTER periods for standard districts)
                        if LunchSelectionManager.shared.isLunchSelectionRequired {
                            Button(action: {
                                print("USER: Clicked Lunch Period, launching setup at step 6")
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
                    
                    // Location Assignment Row (always after periods/lunch)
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
                }
                
                Section("Developer Testing") {
                    Button(action: {
                        quickResetForTesting()
                    }) {
                        HStack {
                            Image(systemName: "arrow.counterclockwise.circle.fill")
                                .foregroundColor(.orange)
                            Text("Quick Reset to Fresh Launch")
                                .foregroundColor(.orange)
                        }
                    }
                }
                
                // About Section
                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
                           let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String {
                            Text("\(version) (\(build))")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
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
                SetupFlowView(
                    coordinator: setupCoordinator,
                    startingAtStep: startPoint.setupStep
                )
                .onDisappear {
                    setupStartPoint = nil
                    refreshID = UUID()
                }
            }
            .alert(item: $setupCoordinator.alertState) { alertState in
                Alert(
                    title: Text(alertState.title),
                    message: Text(alertState.message),
                    dismissButton: .default(Text("OK"))
                )
            }
            .sheet(isPresented: $showingSchoolSelection) {
                SchoolSelectionView(
                    onSchoolsSelected: { _ in
                    },
                    onBack: {
                        dismiss()
                    },
                    isFromSettings: true
                )
            }
            .sheet(isPresented: $showingPeriodSelection) {
                PeriodSelectionView(
                    onPeriodsSelected: { periods in
                        // Save the periods and refresh display
                        UserDefaults.standard.set(periods, forKey: "selectedTeachingPeriods")
                        refreshID = UUID()
                    },
                    onBack: {
                        dismiss()
                    },
                    isFromSettings: true
                )
            }
            .alert("Change District?", isPresented: $showingDistrictChange) {
                Button("Cancel", role: .cancel) { }
                Button("Change District", role: .destructive) {
                    // Use Task to defer state updates to the next run loop
                    Task { @MainActor in
                        print("USER: Confirmed district change, clearing data")
                        
                        // Clear all district-specific data
                        UserProfileService.shared.clearDistrictSpecificData()
                        SchoolDataService.shared.resetAllDistrictSpecificData()
                        
                        // Show setup flow starting from district
                        setupStartPoint = .district
                    }
                }
            } message: {
                Text("Changing districts will clear all your settings. You'll need to go through setup again.")
            }
            .alert("Cannot Change School", isPresented: $showingSingleSchoolAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("This is the only school in the district. To change the district, select the \"District\" option above.")
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func handleSchoolSelection() {
        guard let district = schoolDataService.currentDistrictData else { return }
        
        let allSchools = district.allSchools
        
        if allSchools.count == 1 {
            showingSingleSchoolAlert = true
        } else {
            showingSchoolSelection = true
        }
    }
    
    private func shouldShowLocationAssignment() -> Bool {
        return schoolDataService.isMultiLocation
    }
    
    /// Check if current district uses WaveSplit lunch engine
    private func usesWaveSplitLunch() -> Bool {
        guard let districtData = schoolDataService.currentDistrictData else {
            return false
        }
        return WaveSplitLunchEngine.hasLunchConfiguration(for: districtData.districtId)
    }
    
    private func getIncludedPeriodsDisplay() -> String {
        let profile = UserProfileService.shared.currentProfile
        let assignedCount = profile.periodAssignments.filter { $0.isAssigned }.count
        
        if assignedCount == 0 {
            return "Not Set"
        }
        
        return "\(assignedCount) period\(assignedCount == 1 ? "" : "s")"
    }

    private func getLocationAssignmentDisplay() -> String {
        let profile = UserProfileService.shared.currentProfile
        let assignments = profile.periodAssignments.filter { $0.isAssigned }
        
        if assignments.isEmpty {
            return "Not Set"
        }
        
        let uniqueLocations = Set(assignments.compactMap { $0.locationId })
        if uniqueLocations.count == 1 {
            return "Single Location"
        }
        
        return "\(uniqueLocations.count) Locations"
    }
    
    private func getLunchDisplay() -> String {
        let profile = UserProfileService.shared.currentProfile
        let lunches = profile.selectedLunches
        
        if lunches.isEmpty {
            return "Not Set"
        }
        
        // For single lunch (most common case)
        if let firstLunch = lunches.values.first {
            return "Period \(firstLunch)"
        }
        
        return "Set"
    }
    
    private func quickResetForTesting() {
        print("🔄 QUICK RESET: Resetting app to fresh state for testing")
        
        // Clear all data
        UserProfileService.shared.clearDistrictSpecificData()
        SchoolDataService.shared.resetAllDistrictSpecificData()
        
        print("✅ Reset complete - dismiss Settings to see setup flow")
        
        // Dismiss settings view - ContentView will detect incomplete setup and show setup flow
        dismiss()
    }
}

// MARK: - Setup Flow View

struct SetupFlowView: View {
    @ObservedObject var coordinator: SetupFlowCoordinator
    @Environment(\.dismiss) var dismiss
    let startingAtStep: SetupStep
    
    var body: some View {
        Color.clear
            .onAppear {
                coordinator.startSetup(at: startingAtStep)
            }
            .sheet(item: $coordinator.activeSheet) { sheet in
                sheetView(for: sheet)
                    .onDisappear {
                        // When a sheet closes, check if flow is complete
                        if coordinator.activeSheet == nil {
                            dismiss()
                        }
                    }
            }
    }
    
    @ViewBuilder
    private func sheetView(for sheet: SetupFlowCoordinator.SetupSheet) -> some View {
        switch sheet {
        case .district:
            DistrictSelectionView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .school:
            SchoolSelectionView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .campus:
            CampusSelectionView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .lunch:
            LunchSelectionView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .period:
            PeriodSelectionView(
                onPeriodsSelected: { _ in coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .location:
            LocationAssignmentView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
        }
    }
}

#Preview {
    SettingsView()
}
