// CampusSelectionView.swift
// Fixed version that accepts School objects directly

import SwiftUI

struct CampusSelectionView: View {
    let selectedSchools: [School]
    let onCampusesSelected: ([String]) -> Void
    let onBack: () -> Void
    let isFromSettings: Bool
    
    @State private var selectedCampusIds: Set<String> = []
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if selectedSchools.isEmpty {
                    emptyStateView
                } else {
                    campusListView
                }
            }
            .navigationTitle("Select Campuses")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Back") {
                        onBack()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isFromSettings ? "Done" : "Next") {
                        proceedWithSelection()
                    }
                    .disabled(selectedCampusIds.isEmpty)
                }
            }
        }
        .onAppear {
            autoSelectSingleCampuses()
        }
    }
    
    private func autoSelectSingleCampuses() {
        // First, if coming from Settings, load existing campus selections
        if isFromSettings {
            let profile = UserProfileService.shared.currentProfile
            let existingCampusIds = Set(profile.campusIds)
            
            if !existingCampusIds.isEmpty {
                selectedCampusIds = existingCampusIds
                return  // Don't auto-select if we loaded existing selections
            }
        }
        
        // Auto-select single-campus schools (virtual campuses)
        for school in selectedSchools {
            // For single-campus schools, use the school ID directly (not virtual_)
            if school.campuses?.isEmpty ?? true {
                selectedCampusIds.insert(school.id)
            }
        }
        
        // Also auto-select if there's only one real campus total across all schools
        var realCampuses: [String] = []
        for school in selectedSchools {
            if let campuses = school.campuses, !campuses.isEmpty {
                realCampuses.append(contentsOf: campuses.map { $0.id })
            }
        }
        
        if realCampuses.count == 1 {
            selectedCampusIds.insert(realCampuses[0])
            print("Auto-selected single real campus: \(realCampuses[0])")
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundColor(.orange)
            
            Text("No schools found")
                .font(.headline)
            
            Text("Debug: No schools were passed to this view")
                .font(.caption)
                .foregroundColor(.secondary)
            
            Button("Dismiss") {
                onBack()
            }
            .foregroundColor(.blue)
        }
        .frame(maxHeight: .infinity)
    }
    
    private var campusListView: some View {
        List {
            ForEach(selectedSchools, id: \.id) { school in
                schoolSection(for: school)
            }
        }
    }
    
    @ViewBuilder
    private func schoolSection(for school: School) -> some View {
        Section(header: Text(school.name)) {
            if let campuses = school.campuses, !campuses.isEmpty {
                ForEach(campuses, id: \.id) { campus in
                    let isAtLimit = !selectedCampusIds.contains(campus.id) && selectedCampusIds.count >= 2
                    
                    CampusRow(
                        campus: campus,
                        isSelected: selectedCampusIds.contains(campus.id),
                        onToggle: {
                            if !isAtLimit {
                                toggleCampus(campus.id)
                            }
                        }
                    )
                    .opacity(isAtLimit ? 0.5 : 1.0)
                }
            } else {
                virtualCampusRow(for: school)
            }
        }
    }
    
    @ViewBuilder
    private func virtualCampusRow(for school: School) -> some View {
        let virtualId = "virtual_\(school.id)"
        
        let virtualCampus = Campus(
            id: virtualId,
            name: school.name,
            shortName: school.abbreviation.isEmpty ? String(school.name.prefix(10)) : school.abbreviation,
            address: "",
            phone: ""
        )
        
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(virtualCampus.name)
                    .font(.body)
                Text("Single campus")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.secondary)
                .opacity(0.6)
        }
        .padding(.vertical, 8)
        .padding(.horizontal)
        .contentShape(Rectangle())
        .allowsHitTesting(false)
    }
    
    private func toggleCampus(_ campusId: String) {
        if campusId.hasPrefix("virtual_") {
            print("⚠️ Cannot toggle virtual campus - it's always selected")
            return
        }
        
        if selectedCampusIds.contains(campusId) {
            selectedCampusIds.remove(campusId)
        } else {
            if selectedCampusIds.count >= 2 {
                print("⚠️ Maximum of 2 campuses can be selected")
                return
            }
            selectedCampusIds.insert(campusId)
        }
    }
    
    private func proceedWithSelection() {
        let campusArray = Array(selectedCampusIds)
        onCampusesSelected(campusArray)
    }
}

struct CampusRow: View {
    let campus: Campus
    let isSelected: Bool
    let onToggle: () -> Void
    
    var body: some View {
        Button(action: onToggle) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(campus.name)
                        .font(.body)
                        .foregroundColor(.primary)
                }
                
                Spacer()
                
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .blue : .gray)
            }
        }
    }
}
