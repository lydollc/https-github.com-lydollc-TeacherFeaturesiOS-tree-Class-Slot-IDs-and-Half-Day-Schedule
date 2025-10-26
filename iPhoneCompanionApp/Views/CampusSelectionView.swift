// CampusSelectionView.swift
// Fixed version that accepts School objects directly

import SwiftUI

struct CampusSelectionView: View {
    @StateObject private var schoolDataService = SchoolDataService.shared
    @StateObject private var userProfileService = UserProfileService.shared
    
    // Coordinator callbacks
    let onComplete: () -> Void
    let onBack: () -> Void
    let canGoBack: Bool
    let canCancel: Bool
    let onCancel: () -> Void
    
    // Legacy support
    let selectedSchools: [School]?
    let legacyOnCampusesSelected: (([String]) -> Void)?
    let legacyOnBack: (() -> Void)?
    let isFromSettings: Bool
    
    @State private var selectedCampusIds: Set<String> = []
    
    // Computed property to get schools from service if not provided
    private var schools: [School] {
        if let providedSchools = selectedSchools {
            return providedSchools
        }
        return schoolDataService.selectedSchools
    }
    
    // Coordinator initializer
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
        self.selectedSchools = nil
        self.legacyOnCampusesSelected = nil
        self.legacyOnBack = nil
        self.isFromSettings = canCancel
    }
    
    // Legacy initializer
    init(
        selectedSchools: [School],
        onCampusesSelected: @escaping ([String]) -> Void,
        onBack: @escaping () -> Void,
        isFromSettings: Bool
    ) {
        self.selectedSchools = selectedSchools
        self.legacyOnCampusesSelected = onCampusesSelected
        self.legacyOnBack = onBack
        self.isFromSettings = isFromSettings
        // Dummy coordinator values
        self.onComplete = {}
        self.onBack = onBack
        self.canGoBack = true
        self.canCancel = isFromSettings
        self.onCancel = {}
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if schools.isEmpty {
                    emptyStateView
                } else {
                    campusListView
                }
            }
            .navigationTitle("Select Campuses")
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
            let profile = userProfileService.currentProfile
            let existingCampusIds = Set(profile.campusIds)
            
            if !existingCampusIds.isEmpty {
                selectedCampusIds = existingCampusIds
                return  // Don't auto-select if we loaded existing selections
            }
        }
        
        // Auto-select single-campus schools (virtual campuses)
        for school in schools {
            // For single-campus schools, use the school ID directly (not virtual_)
            if school.campuses?.isEmpty ?? true {
                selectedCampusIds.insert(school.id)
            }
        }
        
        // Also auto-select if there's only one real campus total across all schools
        var realCampuses: [String] = []
        for school in schools {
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
            ForEach(schools, id: \.id) { school in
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
            displayName: school.displayName,
            abbreviation: school.abbreviation,
            address: "",
            phone: ""
        )
        
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(virtualCampus.effectiveDisplayName)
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
            print("Ã¢Å¡Â Ã¯Â¸Â Cannot toggle virtual campus - it's always selected")
            return
        }
        
        if selectedCampusIds.contains(campusId) {
            selectedCampusIds.remove(campusId)
        } else {
            if selectedCampusIds.count >= 2 {
                print("Ã¢Å¡Â Ã¯Â¸Â Maximum of 2 campuses can be selected")
                return
            }
            selectedCampusIds.insert(campusId)
        }
    }
    
    private func proceedWithSelection() {
        let campusArray = Array(selectedCampusIds)
        
        // Use Task to defer state updates to the next run loop
        Task { @MainActor in
            
            // Save to user profile
            userProfileService.updateCampuses(campusArray)
            
            // Log the campus selection
            SetupDashboardLogger.shared.logSetupStep("Campus Selection") {
                SetupDashboardLogger.shared.logSelectedCampuses()
            }
            
            // Call legacy callback if present
            if let legacyCallback = legacyOnCampusesSelected {
                legacyCallback(campusArray)
            } else {
                // Call coordinator callback
                onComplete()
            }
        }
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
                    Text(campus.effectiveDisplayName)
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
