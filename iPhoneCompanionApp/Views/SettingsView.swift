// SettingsView.swift
// REFACTORED: Main settings UI structure only
// Display and helper logic moved to specialized services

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
        case .periods: return 4  // Step 4 is period selection in SetupFlowCoordinator
        case .locationAssignment: return 5
        case .lunch: return 6
        }
    }
    
    var stepNumber: Int { id }
}

struct SettingsView: View {
    @StateObject private var schoolDataService = SchoolDataService.shared
    @State private var setupStartPoint: SetupStartPoint?
    @State private var showingDistrictChange = false
    @State private var showingSchoolSelection = false
    @State private var showingSingleSchoolAlert = false
    @State private var showingPeriodSelection = false
    @State private var refreshID = UUID()
    
    @Environment(\.dismiss) private var dismiss
    
    private let displayHelper = SettingsDisplayHelper.shared
    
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
                    
                    // Period Row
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
                    
                    // Lunch Period Row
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
                SetupFlowCoordinator(
                    onComplete: {
                        setupStartPoint = nil
                        refreshID = UUID()
                    },
                    startingAtStep: startPoint.stepNumber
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
                    UserProfileService.shared.clearDistrictSpecificData()
                    dismiss()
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
}

#Preview {
    SettingsView()
}
