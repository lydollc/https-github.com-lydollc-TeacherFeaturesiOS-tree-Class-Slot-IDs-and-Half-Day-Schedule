import SwiftUI

struct PeriodAssignmentView: View {
    @StateObject private var schoolDataService = SchoolDataService.shared
    @StateObject private var periodAssignmentManager = PeriodAssignmentManager()
    @Environment(\.dismiss) private var dismiss
    
    @State private var assignmentContext: AssignmentContext?
    @State private var showingValidationAlert = false
    @State private var validationErrors: [PeriodAssignmentManager.ValidationError] = []
    @State private var showingLunchSelection = false
    
    var body: some View {
        NavigationView {
            Group {
                if let context = assignmentContext {
                    PeriodListView(
                        context: context,
                        assignmentManager: periodAssignmentManager
                    )
                } else {
                    EmptyStateView()
                }
            }
            .navigationTitle(getNavigationTitle())
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveAssignments()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .onAppear {
            loadAssignmentContext()
        }
        .alert("Assignment Issues", isPresented: $showingValidationAlert) {
            Button("OK") { }
        } message: {
            Text(validationErrors.map { $0.description }.joined(separator: "\n"))
        }
        .sheet(isPresented: $showingLunchSelection) {
            LunchSelectionView()
                .onDisappear {
                    // When lunch selection is done, complete setup and dismiss
                    if LunchSelectionManager.shared.hasSelectedLunch {
                        print("🎯 Setup complete with lunch selection - dismissing")
                        UserProfileService.shared.updateInitialSetupCompleted(true)
                        dismiss()
                    }
                }
        }
    }
    
    // MARK: - Data Loading
    
    private func loadAssignmentContext() {
        assignmentContext = AssignmentContext.build(
            selectedSchools: schoolDataService.selectedSchools,
            currentSchedule: BellScheduleService.shared.getPrimaryScheduleForPeriodAssignmentView()
        )
        
        if let context = assignmentContext {
            let optionalPeriodIds = getOptionalPeriodIds(from: context)
            let defaultLocation = getInitialAssignmentLocation()
            
            periodAssignmentManager.loadUserPeriods(
                for: context.periods,
                optionalPeriodIds: optionalPeriodIds,
                defaultLocationId: defaultLocation
            )
        }
    }
    
    private func getOptionalPeriodIds(from context: AssignmentContext) -> [String] {
        guard let primarySchedule = BellScheduleService.shared.getPrimaryScheduleForPeriodAssignmentView() else { 
            return [] 
        }
        return primarySchedule.optionalPeriods ?? []
    }
    
    // MARK: - Helper Methods
    
    private func getInitialAssignmentLocation() -> String {
        let userProfile = UserProfileService.shared.currentProfile
        
        // Priority 1: Use primary teaching location if available
        if let primaryLocation = userProfile.primaryTeachingLocation {
            return primaryLocation
        }
        
        // Priority 2: Use first available campus/school from SchoolDataService
        let campuses = schoolDataService.selectedCampuses
        let schools = schoolDataService.selectedSchools
        
        if !campuses.isEmpty {
            return campuses[0].id
        }
        
        if !schools.isEmpty {
            return schools[0].id
        }
        
        return "unassigned"
    }
    
    private func getNavigationTitle() -> String {
        guard let context = assignmentContext else { return "Period Assignment" }
        return context.isMultiLocation ? "Location Assignment" : "Period Selection"
    }
    
    // MARK: - Actions
    
    private func saveAssignments() {
        let errors = periodAssignmentManager.validateUserPeriods()
        
        if errors.isEmpty {
            periodAssignmentManager.saveToStorage()
            
            // Check if lunch selection is required before completing setup
            if LunchSelectionManager.shared.isLunchSelectionRequired && !LunchSelectionManager.shared.hasSelectedLunch {
                showingLunchSelection = true
            } else {
                // Period assignment is the end of the setup flow - complete setup and dismiss
                print("🎯 Setup complete - no lunch selection needed, dismissing")
                UserProfileService.shared.updateInitialSetupCompleted(true)
                dismiss()
            }
        } else {
            validationErrors = errors
            showingValidationAlert = true
        }
    }
}

// MARK: - Period List View

struct PeriodListView: View {
    let context: AssignmentContext
    @ObservedObject var assignmentManager: PeriodAssignmentManager
    
    @StateObject private var schoolDataService = SchoolDataService.shared
    
    private var sortedPeriods: [BellPeriod] {
        return context.periods.enumerated().sorted { entry1, entry2 in
            return entry1.offset < entry2.offset
        }.map { $0.element }
    }
    
    private var optionalPeriodIds: Set<String> {
        guard let primarySchedule = BellScheduleService.shared.getPrimaryScheduleForPeriodAssignmentView() else {
            return Set()
        }
        return Set(primarySchedule.optionalPeriods ?? [])
    }
    
    var body: some View {
        List {
            Section {
                ForEach(sortedPeriods, id: \.id) { period in
                    PeriodAssignmentRow(
                        period: period,
                        userPeriod: assignmentManager.getUserPeriod(for: period.id),
                        context: context,
                        defaultLocation: getInitialAssignmentLocation(),
                        onAssignmentChanged: { isAssigned in
                            let defaultLoc = getInitialAssignmentLocation()
                            assignmentManager.updateUserPeriod(
                                periodId: period.id, 
                                isAssigned: isAssigned, 
                                locationId: isAssigned ? defaultLoc : nil
                            )
                        },
                        onLocationChanged: { locationId in
                            assignmentManager.updateUserPeriod(
                                periodId: period.id, 
                                isAssigned: true, 
                                locationId: locationId
                            )
                        }
                    )
                }
            } header: {
                Text(getSectionHeaderText())
            } footer: {
                Text(getSectionFooterText())
            }
        }
        .listStyle(.insetGrouped)
    }
    
    // MARK: - Helper Methods
    
    private func getInitialAssignmentLocation() -> String {
        let userProfile = UserProfileService.shared.currentProfile
        
        // Priority 1: Use primary teaching location if available
        if let primaryLocation = userProfile.primaryTeachingLocation {
            return primaryLocation
        }
        
        // Priority 2: Use first available campus/school from SchoolDataService
        let campuses = schoolDataService.selectedCampuses
        let schools = schoolDataService.selectedSchools
        
        if !campuses.isEmpty {
            return campuses[0].id
        }
        
        if !schools.isEmpty {
            return schools[0].id
        }
        
        return "unassigned"
    }
    
    private func getSectionHeaderText() -> String {
        if context.isMultiLocation {
            return "Assign Teaching Locations"
        } else {
            return "Select Your Teaching Periods"
        }
    }
    
    private func getSectionFooterText() -> String {
        if context.isMultiLocation {
            return "Select which periods you teach and where you teach them. You can teach different periods at different locations."
        } else {
            return "Select the periods during which you teach classes. Optional periods are marked and can be skipped if you don't teach during those times."
        }
    }
}

// MARK: - Period Assignment Row

struct PeriodAssignmentRow: View {
    let period: BellPeriod
    let userPeriod: UserPeriod?
    let context: AssignmentContext
    let defaultLocation: String
    let onAssignmentChanged: (Bool) -> Void
    let onLocationChanged: (String) -> Void
    
    @StateObject private var schoolDataService = SchoolDataService.shared
    
    private var isAssigned: Bool {
        return userPeriod?.isAssigned ?? false
    }
    
    private var selectedLocationId: String {
        return userPeriod?.locationId ?? defaultLocation
    }
    
    private var isOptional: Bool {
        guard let primarySchedule = BellScheduleService.shared.getPrimaryScheduleForPeriodAssignmentView() else {
            return false
        }
        let optionalPeriods = Set(primarySchedule.optionalPeriods ?? [])
        return optionalPeriods.contains(period.id)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(action: {
                    onAssignmentChanged(!isAssigned)
                }) {
                    Image(systemName: isAssigned ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(isAssigned ? .accentColor : .gray)
                        .imageScale(.large)
                }
                .buttonStyle(PlainButtonStyle())
                
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(period.period)
                            .font(.body)
                            .fontWeight(isAssigned ? .medium : .regular)
                        
                        if isOptional {
                            Text("Optional")
                                .font(.caption)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color(.systemGray5))
                                .foregroundColor(.secondary)
                                .cornerRadius(4)
                        }
                        
                        Spacer()
                        
                        if let timeRange = formatTimeRange(period) {
                            Text(timeRange)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            
            // Show location selection for multi-location contexts when period is assigned
            if context.isMultiLocation && isAssigned {
                LocationSelectionView(
                    availableLocations: context.availableLocations,
                    selectedLocationId: selectedLocationId,
                    onLocationChanged: onLocationChanged
                )
            }
        }
        .opacity(isAssigned ? 1.0 : 0.6)
    }
    
    private func formatTimeRange(_ period: BellPeriod) -> String? {
        // BellPeriod startTime and endTime are already strings in "HH:mm" format
        let startTime = period.startTime
        let endTime = period.endTime
        
        // Convert from "HH:mm" to "h:mm a" format
        let inputFormatter = DateFormatter()
        inputFormatter.dateFormat = "HH:mm"
        
        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "h:mm a"
        
        guard let start = inputFormatter.date(from: startTime),
              let end = inputFormatter.date(from: endTime) else {
            // If conversion fails, just return the raw times
            return "\(startTime) - \(endTime)"
        }
        
        let startStr = outputFormatter.string(from: start)
        let endStr = outputFormatter.string(from: end)
        
        // Clean up redundant AM/PM (if both times are in same period)
        if startStr.hasSuffix("AM") && endStr.hasSuffix("AM") {
            return "\(startStr.dropLast(3)) - \(endStr)"
        } else if startStr.hasSuffix("PM") && endStr.hasSuffix("PM") {
            return "\(startStr.dropLast(3)) - \(endStr)"
        }
        
        return "\(startStr) - \(endStr)"
    }
}

// MARK: - Location Selection View

struct LocationSelectionView: View {
    let availableLocations: [AssignmentLocation]
    let selectedLocationId: String
    let onLocationChanged: (String) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Teaching Location:")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(availableLocations, id: \.id) { location in
                        LocationChip(
                            location: location,
                            isSelected: selectedLocationId == location.id,
                            onTap: {
                                onLocationChanged(location.id)
                            }
                        )
                    }
                }
                .padding(.horizontal, 1)
            }
        }
        .padding(.leading, 32)
    }
}

// MARK: - Location Chip

struct LocationChip: View {
    let location: AssignmentLocation
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            Text(location.displayName)
                .font(.caption)
                .fontWeight(.medium)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Color.accentColor : Color(.systemGray5))
                .foregroundColor(isSelected ? .white : .primary)
                .cornerRadius(16)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Empty State View

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.circle")
                .font(.system(size: 64))
                .foregroundColor(.gray)
            
            Text("No Schedule Available")
                .font(.title2)
                .fontWeight(.medium)
            
            Text("Unable to load the schedule for period assignment. Please check your school selection and try again.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
    }
}

#Preview {
    PeriodAssignmentView()
}
