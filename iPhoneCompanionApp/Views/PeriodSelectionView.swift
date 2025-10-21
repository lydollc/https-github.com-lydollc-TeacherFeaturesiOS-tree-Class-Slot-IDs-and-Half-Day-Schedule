// PeriodSelectionView.swift
// Updated with smart defaults - all non-optional periods pre-selected

import SwiftUI

struct PeriodSelectionView: View {
    let onPeriodsSelected: ([String]) -> Void
    let onBack: () -> Void
    let isFromSettings: Bool
    
    @StateObject private var schoolDataService = SchoolDataService.shared
    @StateObject private var userProfileService = UserProfileService.shared
    @State private var availablePeriods: [BellPeriod] = []
    @State private var selectedPeriodIds: [String] = []
    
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
                                        
                                        if period.isOptional {
                                            Text("Optional")
                                                .font(.caption)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color(.systemGray5))
                                                .foregroundColor(.secondary)
                                                .cornerRadius(4)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: selectedPeriodIds.contains(period.id) ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(selectedPeriodIds.contains(period.id) ? .blue : .gray)
                                    }
                                    .padding(.horizontal)
                                    .padding(.vertical, 12)  // Change this from .padding() to .padding(.vertical, 12)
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
                            onPeriodsSelected(selectedPeriodIds)
                        }) {
                            Text(isFromSettings ? "Done" : "Continue")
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
                    Button("Back") {
                        onBack()
                    }
                }
            }
            .onAppear {
                loadPeriods()
            }
        }
    }
    
    private func loadPeriods() {
        guard let schedule = BellScheduleService.shared.currentBellSchedule else {
            print("⚠️ No bell schedule available")
            return
        }
        
        availablePeriods = schedule.getPeriods()
        
        // Load existing selections if available
        let profile = userProfileService.currentProfile
        let existingSelections = profile.periodAssignments
            .filter { $0.isAssigned }
            .map { $0.periodId }
        
        if !existingSelections.isEmpty {
            // Use existing selections
            selectedPeriodIds = existingSelections
        } else {
            // Smart defaults: Pre-select all non-optional periods
            let optionalPeriodIds = Set(schedule.optionalPeriods ?? [])
            selectedPeriodIds = availablePeriods
                .filter { !optionalPeriodIds.contains($0.id) }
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
