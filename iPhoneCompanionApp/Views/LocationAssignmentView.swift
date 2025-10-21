// LocationAssignmentView.swift
// Complete version with validation and warnings

import SwiftUI

struct LocationAssignmentView: View {
    let selectedPeriodIds: [String]
    let selectedCampusIds: [String]
    let onAssignmentsComplete: ([String: String]) -> Void
    let onBack: () -> Void
    let isFromSettings: Bool
    
    @StateObject private var schoolDataService = SchoolDataService.shared
    @State private var periodAssignments: [String: String] = [:]
    @State private var showingConsecutiveWarning = false
    @State private var pendingCompletion = false
    
    // Special ID for flexible periods
    private let flexibleId = "flexible"
    
    // Get the actual campus/location names with Flexible in the middle
    private var availableLocations: [(id: String, name: String)] {
        var locations: [(String, String)] = []
        
        // Add actual campuses/schools
        for campusId in selectedCampusIds {
            // Try to find as a campus first
            var found = false
            for school in schoolDataService.currentDistrictData?.allSchools ?? [] {
                if let campus = school.campuses?.first(where: { $0.id == campusId }) {
                    locations.append((campusId, campus.name))
                    found = true
                    break
                }
            }
            
            // If not found as campus, treat as school ID
            if !found {
                if let school = schoolDataService.currentDistrictData?.allSchools.first(where: { $0.id == campusId }) {
                    locations.append((campusId, school.effectiveDisplayName))
                }
            }
        }
        
        // Insert "Flexible" in the middle if we have exactly 2 locations
        if locations.count == 2 {
            locations.insert((flexibleId, "Flexible"), at: 1)
        } else if locations.count > 0 {
            // For single location, add Flexible at the end
            locations.append((flexibleId, "Flexible"))
        }
        
        return locations
    }
    
    private func getPeriodName(for periodId: String) -> String {
        if let schedule = BellScheduleService.shared.currentBellSchedule,
           let period = schedule.periods.first(where: { $0.period == periodId }) {
            return period.name
        }
        
        if let district = schoolDataService.currentDistrictData,
           let schedules = district.bellSchedules {
            for (_, schoolSchedules) in schedules {
                for (_, schedule) in schoolSchedules {
                    if let period = schedule.periods.first(where: { $0.period == periodId }) {
                        return period.name
                    }
                }
            }
        }
        
        return periodId
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Skip view if only one actual location (not counting flexible)
                if selectedCampusIds.count == 1 {
                    VStack(spacing: 20) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.largeTitle)
                            .foregroundColor(.green)
                        
                        Text("Single Location")
                            .font(.headline)
                        
                        Text("All periods assigned to:")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        if let location = availableLocations.first(where: { $0.id != flexibleId }) {
                            Text(location.name)
                                .font(.body)
                                .fontWeight(.medium)
                        }
                    }
                    .frame(maxHeight: .infinity)
                    .onAppear {
                        autoAssignSingleLocation()
                    }
                } else {
                    // Multiple locations - show assignment interface
                    ScrollView {
                        VStack(spacing: 12) {
                            Text("Assign each period to a location")
                                .font(.headline)
                                .padding(.top)
                            
                            Text("Select 'Flexible' for periods with no location requirement")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            // Period assignment rows
                            ForEach(selectedPeriodIds, id: \.self) { periodId in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(getPeriodName(for: periodId))
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    
                                    HStack(spacing: 8) {
                                        ForEach(availableLocations, id: \.id) { location in
                                            LocationButton(
                                                locationName: location.name,
                                                isSelected: periodAssignments[periodId] == location.id,
                                                isFlexible: location.id == flexibleId,
                                                action: {
                                                    periodAssignments[periodId] = location.id
                                                }
                                            )
                                        }
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                        .padding(.vertical)
                    }
                }
            }
            .navigationTitle("Location Assignment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Back") { onBack() }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isFromSettings ? "Done" : "Next") {
                        handleNextButton()
                    }
                    .disabled(!allPeriodsAssigned || !hasAtLeastOneRealLocation)
                }
            }
            .alert("Travel Time Warning", isPresented: $showingConsecutiveWarning) {
                Button("Cancel", role: .cancel) { }
                Button("Continue Anyway") {
                    proceedWithAssignments()
                }
            } message: {
                Text("You have assigned consecutive periods to different locations. This may not allow enough time to travel between campuses. Are you sure you want to continue?")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !hasAtLeastOneRealLocation && allPeriodsAssigned {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("At least one period must be assigned to an actual location")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color(.systemBackground))
            }
        }
        .onAppear {
            setupInitialAssignments()
        }
    }
    
    private var allPeriodsAssigned: Bool {
        selectedPeriodIds.allSatisfy { periodAssignments[$0] != nil }
    }
    
    private var hasAtLeastOneRealLocation: Bool {
        periodAssignments.values.contains { $0 != "flexible" }
    }
    
    private var hasConsecutiveDifferentLocations: Bool {
        // Check if any consecutive periods are assigned to different non-flexible locations
        for i in 0..<(selectedPeriodIds.count - 1) {
            let currentPeriod = selectedPeriodIds[i]
            let nextPeriod = selectedPeriodIds[i + 1]
            
            guard let currentLocation = periodAssignments[currentPeriod],
                  let nextLocation = periodAssignments[nextPeriod] else {
                continue
            }
            
            // Skip if either is flexible
            if currentLocation == "flexible" || nextLocation == "flexible" {
                continue
            }
            
            // Check if periods are consecutive in the actual schedule
            if arePeriodsConsecutive(currentPeriod, nextPeriod) && currentLocation != nextLocation {
                return true
            }
        }
        
        return false
    }
    
    private func arePeriodsConsecutive(_ period1: String, _ period2: String) -> Bool {
        // Get the schedule to check if periods are actually consecutive
        guard let schedule = BellScheduleService.shared.currentBellSchedule else {
            return false
        }
        
        guard let index1 = schedule.periods.firstIndex(where: { $0.period == period1 }),
              let index2 = schedule.periods.firstIndex(where: { $0.period == period2 }) else {
            return false
        }
        
        return index2 == index1 + 1
    }
    
    private func handleNextButton() {
        // Check for consecutive different locations
        if hasConsecutiveDifferentLocations {
            showingConsecutiveWarning = true
        } else {
            onAssignmentsComplete(periodAssignments)
        }
    }
    
    private func proceedWithAssignments() {
        showingConsecutiveWarning = false
        onAssignmentsComplete(periodAssignments)
    }
    
    private func setupInitialAssignments() {
        if selectedCampusIds.count == 1 {
            autoAssignSingleLocation()
        }
    }
    
    private func autoAssignSingleLocation() {
        // For single location, assign all to that location (not flexible)
        if let firstRealLocation = selectedCampusIds.first {
            for periodId in selectedPeriodIds {
                periodAssignments[periodId] = firstRealLocation
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                onAssignmentsComplete(periodAssignments)
            }
        }
    }
}

struct LocationButton: View {
    let locationName: String
    let isSelected: Bool
    let isFlexible: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(locationName)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(
                    isSelected ? 
                    (isFlexible ? Color.orange : Color.accentColor) : 
                    Color(.systemGray5)
                )
                .foregroundColor(isSelected ? .white : .primary)
                .cornerRadius(8)
        }
    }
}
