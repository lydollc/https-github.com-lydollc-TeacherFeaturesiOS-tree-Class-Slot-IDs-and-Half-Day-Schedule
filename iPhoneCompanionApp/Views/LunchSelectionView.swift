// LunchSelectionView.swift
// Updated to dynamically detect lunch configuration without hardcoding
// UPDATED: Legacy UserDefaults code removed

import SwiftUI

struct LunchSelectionView: View {
    @StateObject private var userProfileService = UserProfileService.shared
    @StateObject private var schoolDataService = SchoolDataService.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedLunchId: String? = nil
    
    private let lunchManager = LunchSelectionManager.shared

    // Coordinator callbacks
    let onComplete: (() -> Void)?
    let onBack: () -> Void
    let canGoBack: Bool
    let canCancel: Bool
    let onCancel: () -> Void

    // Additional parameters
    let isFromSettings: Bool
    let isLunchBeforePeriods: Bool

    // Single flexible initializer with defaults
    init(
        onComplete: (() -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        canGoBack: Bool = false,
        canCancel: Bool = false,
        onCancel: (() -> Void)? = nil,
        isFromSettings: Bool = false,
        isLunchBeforePeriods: Bool = false
    ) {
        self.onComplete = onComplete
        self.onBack = onBack ?? {}
        self.canGoBack = canGoBack
        self.canCancel = canCancel
        self.onCancel = onCancel ?? {}
        self.isFromSettings = isFromSettings
        self.isLunchBeforePeriods = isLunchBeforePeriods
    }
    
    // MARK: - Body
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                VStack(alignment: .leading, spacing: 12) {
                    Text("Select Your Lunch Period")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    Text("Choose which period you have lunch")
                        .font(.body)
                        .foregroundColor(.secondary)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                
                // Lunch options list
                if lunchOptions.isEmpty {
                    emptyStateView
                } else {
                    List {
                        ForEach(lunchOptions) { option in
                            LunchOptionRow(
                                option: option,
                                isSelected: selectedLunchId == option.id,
                                onTap: {
                                    selectedLunchId = option.id
                                }
                            )
                        }
                    }
                    .listStyle(InsetGroupedListStyle())
                }
            }
            .navigationTitle("Lunch Selection")
            .navigationBarTitleDisplayMode(.large)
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
                
                ToolbarItem(placement: .bottomBar) {
                    Button("Continue") {
                        saveLunchSelection()
                    }
                    .fontWeight(.semibold)
                    .disabled(selectedLunchId == nil)
                }
            }
        }
        .onAppear {
            loadExistingSelection()
        }
    }
    
    // MARK: - Data
    
    /// Dynamically get lunch options from district configuration
    private var lunchOptions: [LunchOption] {
        guard let districtData = schoolDataService.currentDistrictData else {
            return []
        }
        
        // Get lunch options using static convenience method
        return WaveSplitLunchEngine.getLunchOptions(for: districtData.districtId)
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundColor(.orange)
            
            Text("No lunch configuration")
                .font(.headline)
            
            Text("This district doesn't have lunch options configured")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxHeight: .infinity)
    }
    
    // MARK: - Actions
    
    private func loadExistingSelection() {
        // Load existing lunch selection from user profile
        let groups = lunchManager.getLunchGroups()
        let groupId = groups.first?.id ?? "default"
        
        let profile = userProfileService.currentProfile
        selectedLunchId = profile.selectedLunches[groupId]
    }
    
    private func saveLunchSelection() {
        guard let lunchId = selectedLunchId else { return }
        Task { @MainActor in
            
            // Update user profile
            let groups = lunchManager.getLunchGroups()
            let groupId = groups.first?.id ?? "default"
            
            userProfileService.updateCurrentProfile { profile in
                profile.selectedLunches[groupId] = lunchId
            }
            
            print("💾 Saved lunch selection: Period \(lunchId) for group: \(groupId)")
            
            // Log the lunch selection
            SetupDashboardLogger.shared.logSetupStep("Lunch Selection") {
                SetupDashboardLogger.shared.logLunchSelection()
            }
            
            // Call coordinator callback if present
            onComplete?()
        }
    }
}

// MARK: - Supporting Views

struct LunchOptionRow: View {
    let option: LunchOption
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(option.displayName)
                        .font(.body)
                        .foregroundColor(.primary)
                    
                    if !option.description.isEmpty {
                        Text(option.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.blue)
                }
            }
            .padding(.vertical, 8)
        }
        .buttonStyle(PlainButtonStyle())
    }
}
