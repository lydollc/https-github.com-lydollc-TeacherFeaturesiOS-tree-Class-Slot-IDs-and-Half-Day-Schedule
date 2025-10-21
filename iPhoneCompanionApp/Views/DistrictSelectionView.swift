// TestDistrictSelectionView.swift
// Test harness to verify manual district selection works correctly

import SwiftUI

struct DistrictSelectionView: View {
    @State private var showingDistrictSelection = false
    @State private var selectedDistrictId = ""
    @State private var districtName = ""
    @State private var consoleOutput: [String] = []
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Current State Display
                GroupBox("Current State") {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("District ID: \(selectedDistrictId.isEmpty ? "None" : selectedDistrictId)", 
                              systemImage: "building.columns")
                        Label("District Name: \(districtName.isEmpty ? "None" : districtName)", 
                              systemImage: "text.quote")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                }
                
                // Test Actions
                GroupBox("Test Actions") {
                    VStack(spacing: 12) {
                        Button(action: {
                            showingDistrictSelection = true
                            addLog("Opening district selection...")
                        }) {
                            Label("Test District Selection", systemImage: "play.circle.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        
                        Button(action: clearSelection) {
                            Label("Clear Selection", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .foregroundColor(.red)
                    }
                    .padding()
                }
                
                // Console Output
                GroupBox("Console Output") {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(consoleOutput.enumerated()), id: \.offset) { index, log in
                                Text("\(index + 1). \(log)")
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 200)
                    .padding()
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("Test: District Selection")
            .sheet(isPresented: $showingDistrictSelection) {
                TestableDistrictSelectionView(
                    onDistrictSelected: { districtId, name in
                        selectedDistrictId = districtId
                        districtName = name
                        addLog("✅ Selected: \(name) (ID: \(districtId))")
                        showingDistrictSelection = false
                    },
                    onCancel: {
                        addLog("❌ Cancelled district selection")
                        showingDistrictSelection = false
                    }
                )
            }
        }
    }
    
    private func clearSelection() {
        selectedDistrictId = ""
        districtName = ""
        addLog("🗑️ Cleared district selection")
    }
    
    private func addLog(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), 
                                                      dateStyle: .none, 
                                                      timeStyle: .medium)
        consoleOutput.append("[\(timestamp)] \(message)")
    }
}

// MARK: - State Section View
private struct StateSectionView: View {
    let state: String
    let districts: [DistrictIndex]
    let selectedDistrictId: String
    let onDistrictTap: (String) -> Void
    
    var body: some View {
        Section(header: Text(state)) {
            ForEach(districts, id: \.id) { district in
                DistrictTestRow(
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

// MARK: - Simplified District Selection for Testing

struct TestableDistrictSelectionView: View {
    @StateObject private var schoolDataService = SchoolDataService.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var searchText = ""
    @State private var selectedDistrictId = ""
    @State private var isLoading = false
    @State private var errorMessage = ""
    @State private var showingError = false
    
    let onDistrictSelected: (String, String) -> Void
    let onCancel: () -> Void
    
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
                    Button("Cancel") {
                        onCancel()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Select") {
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
        
        // Test loading the district
        if schoolDataService.loadDistrict(byId: selectedDistrictId) != nil {
            
            // Find the district name
            let districtName = allDistricts.first { $0.id == selectedDistrictId }?.name ?? "Unknown"
            
            // Success callback
            onDistrictSelected(selectedDistrictId, districtName)
        } else {
            print("❌ TEST: Failed to load district data")
            errorMessage = "Failed to load district data. Please try again."
            showingError = true
            isLoading = false
        }
    }
}

// MARK: - Simple District Row for Testing

struct DistrictTestRow: View {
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
