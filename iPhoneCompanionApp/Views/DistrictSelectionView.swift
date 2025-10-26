// DistrictSelectionView.swift
// District selection view with coordinator support

import SwiftUI

struct DistrictSelectionView: View {
    @StateObject private var schoolDataService = SchoolDataService.shared
    @StateObject private var userProfileService = UserProfileService.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var searchText = ""
    @State private var selectedDistrictId = ""
    @State private var isLoading = false
    @State private var errorMessage = ""
    @State private var showingError = false
    
    // Coordinator callbacks
    let onComplete: () -> Void
    let onBack: () -> Void
    let canGoBack: Bool
    let canCancel: Bool
    let onCancel: () -> Void
    
    // MARK: - Initializer
    
    init(
        onComplete: @escaping () -> Void,
        onBack: @escaping () -> Void,
        canGoBack: Bool,
        canCancel: Bool,
        onCancel: @escaping () -> Void
    ) {
        self.onComplete = onComplete
        self.onBack = onBack
        self.canGoBack = canGoBack
        self.canCancel = canCancel
        self.onCancel = onCancel
    }
    
    // MARK: - Body
    
    var body: some View {
        NavigationView {
            VStack {
                // Search bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search districts...", text: $searchText)
                }
                .padding(8)
                .background(Color(.systemGray6))
                .cornerRadius(8)
                .padding()
                
                if isLoading {
                    Spacer()
                    ProgressView("Loading district...")
                    Spacer()
                } else {
                    List {
                        ForEach(filteredStates, id: \.self) { state in
                            StateSectionView(
                                state: state,
                                districts: districtsForState(state),
                                selectedDistrictId: selectedDistrictId,
                                onDistrictTap: { districtId in
                                    selectedDistrictId = districtId
                                }
                            )
                        }
                    }
                    .listStyle(InsetGroupedListStyle())
                }
            }
            .navigationTitle("Select District")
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
                        confirmSelection()
                    }
                    .fontWeight(.semibold)
                    .disabled(selectedDistrictId.isEmpty || isLoading)
                }
            }
            .alert("Error", isPresented: $showingError) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    // MARK: - Data
    
    private var allDistricts: [DistrictIndex] {
        let grouped = schoolDataService.getDistrictsByState()
        return grouped.values.flatMap { $0 }
    }
    
    private var groupedDistricts: [String: [DistrictIndex]] {
        schoolDataService.getDistrictsByState()
    }
    
    private var filteredStates: [String] {
        if searchText.isEmpty {
            return groupedDistricts.keys.sorted()
        }
        
        let searchLower = searchText.lowercased()
        return groupedDistricts.keys.filter { state in
            state.lowercased().contains(searchLower) ||
            (groupedDistricts[state] ?? []).contains { $0.name.lowercased().contains(searchLower) }
        }.sorted()
    }
    
    private func districtsForState(_ state: String) -> [DistrictIndex] {
        let districts = groupedDistricts[state] ?? []
        
        if searchText.isEmpty {
            return districts
        }
        
        return districts.filter { $0.name.lowercased().contains(searchText.lowercased()) }
    }
    
    // MARK: - Actions
    
    private func confirmSelection() {
        guard !selectedDistrictId.isEmpty else { return }
        isLoading = true
        
        // Use Task to defer state updates to the next run loop
        Task { @MainActor in
            
            // Load the district
            if schoolDataService.loadDistrict(byId: selectedDistrictId) != nil {
                // Save to user profile
                userProfileService.updateDistrict(selectedDistrictId)
                
                // Log comprehensive district overview
                SetupDashboardLogger.shared.logDistrictOverview(context: "DISTRICT_LOADED")
                
                // Call coordinator callback
                onComplete()
            } else {
                print("Failed to load district data")
                errorMessage = "Failed to load district data. Please try again."
                showingError = true
                isLoading = false
            }
        }
    }
}

// MARK: - Supporting Views

private struct StateSectionView: View {
    let state: String
    let districts: [DistrictIndex]
    let selectedDistrictId: String
    let onDistrictTap: (String) -> Void
    
    var body: some View {
        Section(header: Text(state)) {
            ForEach(districts, id: \.id) { district in
                DistrictRow(
                    district: district,
                    isSelected: selectedDistrictId == district.id,
                    onTap: {
                        onDistrictTap(district.id)
                    }
                )
            }
        }
    }
}

private struct DistrictRow: View {
    let district: DistrictIndex
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(district.name)
                        .foregroundColor(.primary)
                        .lineLimit(2)
                        .font(.body)
                    
                    Text("ID: \(district.id)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.accentColor)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(PlainButtonStyle())
    }
}
