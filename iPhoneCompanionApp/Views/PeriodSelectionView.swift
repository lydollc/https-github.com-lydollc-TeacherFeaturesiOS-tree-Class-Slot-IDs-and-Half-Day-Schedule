// PeriodSelectionView.swift
// Updated with smart defaults - all non-optional periods pre-selected

import SwiftUI

struct PeriodSelectionView: View {
    // Coordinator callbacks (note: uses onPeriodsSelected not onComplete)
    let onPeriodsSelected: ([String]) -> Void
    let onBack: () -> Void
    let canGoBack: Bool
    let canCancel: Bool
    let onCancel: () -> Void
    
    // Legacy support
    let isFromSettings: Bool
    
    @StateObject private var schoolDataService = SchoolDataService.shared
    @StateObject private var userProfileService = UserProfileService.shared
    @State private var availablePeriods: [BellPeriod] = []
    @State private var selectedPeriodIds: [String] = []
    
    // Coordinator initializer
    init(
        onPeriodsSelected: @escaping ([String]) -> Void,
        onBack: @escaping () -> Void,
        canGoBack: Bool,
        canCancel: Bool,
        onCancel: @escaping () -> Void
    ) {
        self.onPeriodsSelected = onPeriodsSelected
        self.onBack = onBack
        self.canGoBack = canGoBack
        self.canCancel = canCancel
        self.onCancel = onCancel
        self.isFromSettings = canCancel
    }
    
    // Legacy initializer
    init(
        onPeriodsSelected: @escaping ([String]) -> Void,
        onBack: @escaping () -> Void,
        isFromSettings: Bool
    ) {
        self.onPeriodsSelected = onPeriodsSelected
        self.onBack = onBack
        self.isFromSettings = isFromSettings
        // Dummy coordinator values
        self.canGoBack = true
        self.canCancel = isFromSettings
        self.onCancel = {}
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if availablePeriods.isEmpty {
                    Text("No periods loaded")
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding()
                } else {
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(availablePeriods, id: \.id) { period in
                                Button(action: { togglePeriod(period.id) }) {
                                    HStack {
                                        Text(period.name)
                                            .font(.body)
                                            .foregroundColor(.primary)
                                        
                                        Spacer()
                                        
                                        Image(systemName: selectedPeriodIds.contains(period.id) ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(selectedPeriodIds.contains(period.id) ? .blue : .gray)
                                    }
                                    .padding(.horizontal)
                                    .padding(.vertical, 12)
                                    .background(Color(.systemBackground))
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        
                        // Footer note
                        Text("Part-time teachers should deselect the periods not in their schedule.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding()
                    }
                    
                    // Continue button
                    VStack(spacing: 0) {
                        Divider()
                        
                        Button(action: {
                            print("🔍 CONTINUE: selectedPeriodIds = \(selectedPeriodIds)")
                            // Convert selected period IDs to UserPeriod assignments
                            let periodAssignments = selectedPeriodIds.map { periodId in
                                UserPeriod(
                                    periodId: periodId,
                                    isAssigned: true,
                                    locationId: nil
                                )
                            }
                            
                            // Save to user profile
                            userProfileService.updatePeriodAssignments(periodAssignments)
                            
                            // Call callback with selected IDs
                            onPeriodsSelected(selectedPeriodIds)
                        }) {
                            Text("Continue")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(selectedPeriodIds.isEmpty ? Color.gray : Color.blue)
                                .cornerRadius(10)
                        }
                        .disabled(selectedPeriodIds.isEmpty)
                        .padding()
                    }
                    .background(Color(.systemBackground))
                }
            }
            .navigationTitle("Select Teaching Periods")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if canGoBack {
                        Button("Back") {
                            onBack()
                        }
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if canCancel {
                        Button("Cancel") {
                            onCancel()
                        }
                    }
                }
            }
            .onAppear {
                loadPeriods()
            }
        }
    }
    
    private func loadPeriods() {
        // Use the new method that handles lunch engine transformation
        availablePeriods = BellScheduleService.shared.getDisplayPeriodsForPeriodSelection()
        
        if availablePeriods.isEmpty {
            return
        }
        
        // Load smart defaults for selected periods
        loadSmartDefaults()
    }
    
    private func loadSmartDefaults() {
        // Load existing selections if available
        let profile = userProfileService.currentProfile
        let existingSelections = profile.periodAssignments
            .filter { $0.isAssigned }
            .map { $0.periodId }
        
        if !existingSelections.isEmpty {
            selectedPeriodIds = existingSelections
        } else {
            // Smart defaults: Pre-select all non-optional periods (including lunch)
            selectedPeriodIds = availablePeriods
                .filter { !$0.isOptional }
                .map { $0.id }
        }
    }
    
    private func togglePeriod(_ periodId: String) {
        if selectedPeriodIds.contains(periodId) {
            selectedPeriodIds.removeAll { $0 == periodId }
        } else {
            selectedPeriodIds.append(periodId)
        }
    }
}
