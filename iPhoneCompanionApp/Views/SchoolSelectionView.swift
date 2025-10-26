// TestSchoolSelectionViewV2.swift
// Test implementation of school selection with auto-selection for single schools
// Updated to enforce single-level selection only

import SwiftUI

struct SchoolSelectionView: View {
    @StateObject private var schoolDataService = SchoolDataService.shared
    @StateObject private var userProfileService = UserProfileService.shared
    @Environment(\.dismiss) private var dismiss
    
    // Coordinator callbacks
    let onComplete: () -> Void
    let onBack: () -> Void
    let canGoBack: Bool
    let canCancel: Bool
    let onCancel: () -> Void
    
    // Legacy support
    let onSchoolsSelected: (([String]) -> Void)?
    let legacyOnBack: (() -> Void)?
    let isFromSettings: Bool

    @State private var selectedLevel: String? = nil
    @State private var selectedSchoolIds: Set<String> = []
    @State private var showingLevelFilter = true
    @State private var hasLoadedInitialState = false
    @State private var userHasChosenLevel = false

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
        self.onSchoolsSelected = nil
        self.legacyOnBack = nil
        self.isFromSettings = canCancel // If can cancel, it's from settings
        _showingLevelFilter = State(initialValue: true)
    }
    
    // Legacy initializer
    init(onSchoolsSelected: @escaping ([String]) -> Void, onBack: @escaping () -> Void, isFromSettings: Bool) {
        self.onSchoolsSelected = onSchoolsSelected
        self.legacyOnBack = onBack
        self.isFromSettings = isFromSettings
        // Dummy coordinator values
        self.onComplete = {}
        self.onBack = onBack
        self.canGoBack = true
        self.canCancel = isFromSettings
        self.onCancel = {}
        
        // Set initial showingLevelFilter based on whether coming from Settings
        if isFromSettings {
            let profile = UserProfileService.shared.currentProfile
            let hasExistingSchools = !profile.selectedSchoolIds.isEmpty
            _showingLevelFilter = State(initialValue: !hasExistingSchools)
        } else {
            _showingLevelFilter = State(initialValue: true)
        }
    }
    
    private var availableSchools: [School] {
        schoolDataService.currentDistrictData?.allSchools ?? []
    }
    
    private var isSingleSchoolDistrict: Bool {
        availableSchools.count == 1
    }
    
    private var availableLevels: [String] {
        let levels = Set(availableSchools.map { getSchoolLevel($0) })
        return ["high", "middle", "elementary", "other"].filter { levels.contains($0) }
    }
    
    private var hasMultipleLevels: Bool {
        availableLevels.count > 1
    }
    
    private var filteredSchools: [School] {
        guard let level = selectedLevel else {
            return availableSchools
        }
        return availableSchools.filter { school in
            getSchoolLevel(school) == level
        }
    }
    
    var body: some View {
        let _ = Self.logBodyRender(
                showingLevelFilter: showingLevelFilter,
                selectedLevel: selectedLevel,
                selectedSchoolIds: selectedSchoolIds,
                filteredSchoolsCount: filteredSchools.count
            )
        
        NavigationView {
            VStack {
                if !isSingleSchoolDistrict && hasMultipleLevels && showingLevelFilter {
                    levelFilterView
                } else {
                    schoolSelectionView
                        .onAppear {
                            setupInitialState()
                        }
                }
            }
            .navigationTitle(navigationTitle)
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
                        proceedWithSelection()
                    }
                    .disabled(
                        showingLevelFilter && hasMultipleLevels 
                            ? selectedLevel == nil 
                            : selectedSchoolIds.isEmpty
                    )
                }
            }
        }
    }
    
    private var navigationTitle: String {
        if isSingleSchoolDistrict {
            return "Confirm School"
        } else if showingLevelFilter && hasMultipleLevels {
            return "Select Level"
        } else {
            return "Select Schools"
        }
    }
    
    // MARK: - Initial Setup
    
    private func setupInitialState() {
        // Only run once
        guard !hasLoadedInitialState else {
            print("ðŸš« setupInitialState already ran, skipping")
            return
        }
        hasLoadedInitialState = true
        
        print("🏫 setupInitialState called")
        
        if isFromSettings {
            let profile = UserProfileService.shared.currentProfile
            let existingSchoolIds = Set(profile.selectedSchoolIds)
            
            print("   Existing school IDs from profile: \(existingSchoolIds)")
            
            if !existingSchoolIds.isEmpty {
                selectedSchoolIds = existingSchoolIds
                
                if let firstSchoolId = existingSchoolIds.first,
                   let school = availableSchools.first(where: { $0.id == firstSchoolId }) {
                    selectedLevel = getSchoolLevel(school)
                    userHasChosenLevel = true  // They have a level from settings
                    print("   Set selectedLevel to: \(selectedLevel ?? "nil")")
                }
                
                showingLevelFilter = false
                print("   Set showingLevelFilter to: false")
                
                return
            }
        }
        
        print("   Falling through to default logic")
        
        if isSingleSchoolDistrict {
            selectedSchoolIds = Set([availableSchools[0].id])
            showingLevelFilter = false
        }
        
        if !hasMultipleLevels || isSingleSchoolDistrict {
            selectedLevel = availableLevels.first
            showingLevelFilter = false
            userHasChosenLevel = true
        }
    }
    
    // MARK: - Level Filter View
    
    private var levelFilterView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Instructions
            VStack(alignment: .leading, spacing: 12) {
                Text("What level do you teach?")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("Select school level.")
                    .font(.body)
                    .foregroundColor(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemGray6))
            
            // Level options
            List {
                ForEach(availableLevels, id: \.self) { level in
                    LevelSelectionRow(
                        level: level,
                        isSelected: selectedLevel == level,
                        schoolCount: schoolCountForLevel(level),
                        onToggle: {
                            selectLevel(level)
                        }
                    )
                }
            }
            .listStyle(InsetGroupedListStyle())
        }
    }
    
    // MARK: - School Selection View
    
    private var schoolSelectionView: some View {
        VStack(spacing: 0) {
            // Instructions
            if !isSingleSchoolDistrict {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Select your schools")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    Text("Choose all schools where you teach.")
                        .font(.body)
                        .foregroundColor(.secondary)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Confirm your school")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    Text("This district has one school.")
                        .font(.body)
                        .foregroundColor(.secondary)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
            }
            
            // School list
            List {
                // Level indicator if coming from level filter
                if hasMultipleLevels && !isSingleSchoolDistrict {
                    Section {
                        HStack {
                            if selectedLevel != nil {
                                Text("Showing: \(formattedLevels)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("Change Level") {
                                // Clear selections and go back to level filter
                                selectedSchoolIds.removeAll()
                                showingLevelFilter = true
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                        }
                    }
                }
                
                // Schools
                Section {
                    ForEach(filteredSchools, id: \.id) { school in
                        SchoolSelectionRow(
                            school: school,
                            isSelected: selectedSchoolIds.contains(school.id),
                            isSingleSchool: isSingleSchoolDistrict,
                            isDisabled: !selectedSchoolIds.contains(school.id) && selectedSchoolIds.count >= 2,
                            onToggle: {
                                if !isSingleSchoolDistrict {
                                    toggleSchool(school.id)
                                }
                            }
                        )
                    }
                } header: {
                    if !isSingleSchoolDistrict {
                        if filteredSchools.count <= 2 {
                            if !selectedSchoolIds.isEmpty {
                                Text("\(selectedSchoolIds.count) selected")
                            }
                        } else {
                            if selectedSchoolIds.count >= 2 {
                                Text("Maximum 2 schools selected")
                                    .foregroundColor(.orange)
                            } else if !selectedSchoolIds.isEmpty {
                                Text("\(selectedSchoolIds.count) selected (max 2)")
                            } else {
                                Text("Select up to 2 schools")
                            }
                        }
                    }
                }
            }
            .listStyle(InsetGroupedListStyle())
        }
    }
    
    // MARK: - Helper Methods
    
    private func getSchoolLevel(_ school: School) -> String {
        if let type = school.type?.lowercased() {
            if type.contains("high") { return "high" }
            if type.contains("middle") { return "middle" }
            if type.contains("elementary") { return "elementary" }
        }
        
        let name = school.name.lowercased()
        if name.contains("high") || name.contains("hs") {
            return "high"
        } else if name.contains("middle") || name.contains("ms") {
            return "middle"
        } else if name.contains("elementary") {
            return "elementary"
        }
        
        return "other"
    }
    
    private func schoolCountForLevel(_ level: String) -> Int {
        availableSchools.filter { getSchoolLevel($0) == level }.count
    }
    
    private var formattedLevels: String {
        guard let level = selectedLevel else { return "" }
        switch level {
        case "high": return "High School"
        case "middle": return "Middle School"
        case "elementary": return "Elementary"
        default: return level.capitalized
        }
    }

    private func proceedWithSelection() {
        let schoolIds = Array(selectedSchoolIds)
        
        // Use Task to defer state updates to the next run loop
        Task { @MainActor in
            
            // CRITICAL: Update the SchoolDataService with selected schools
            if let district = schoolDataService.currentDistrictData {
                let selectedSchoolObjects = district.schools.allSchools.filter {
                    schoolIds.contains($0.id)
                }
                
                // Update the service with selected schools
                schoolDataService.updateSelectedSchools(selectedSchoolObjects)
            }
            
            // Save to user profile
            userProfileService.updateSchools(schoolIds)
            
            // Log the school selection
            SetupDashboardLogger.shared.logSetupStep("School Selection") {
                SetupDashboardLogger.shared.logSelectedSchools()
            }
            
            // Call legacy callback if present
            if let legacyCallback = onSchoolsSelected {
                legacyCallback(schoolIds)
            } else {
                // Call coordinator callback
                onComplete()
            }
        }
    }
    
    // MARK: - Actions
    
    private func selectLevel(_ level: String) {
        print("ðŸ¯ selectLevel called with: \(level)")
        print("   Current selectedLevel: \(selectedLevel ?? "nil")")
        
        selectedLevel = level
        userHasChosenLevel = true  // User explicitly chose this level
        selectedSchoolIds.removeAll()
        
        print("   After update - selectedLevel: \(selectedLevel ?? "nil")")
        
        // Check if this level has only one school
        let schoolsInLevel = availableSchools.filter { getSchoolLevel($0) == level }
        
        if schoolsInLevel.count == 1 {
            // Auto-select the single school
            let singleSchool = schoolsInLevel[0]
            selectedSchoolIds.insert(singleSchool.id)
            print("   🤖 Auto-selected single school in level: \(singleSchool.name)")
        }
        
        // Remove the DispatchQueue delay - just set it directly
        print("   Setting showingLevelFilter to false")
        showingLevelFilter = false
    }
    
    private func toggleSchool(_ schoolId: String) {
        if selectedSchoolIds.contains(schoolId) {
            selectedSchoolIds.remove(schoolId)
        } else {
            // Check if we're at the 2-school limit
            if selectedSchoolIds.count >= 2 {
                print("Ã¢Å¡Â Ã¯Â¸Â Maximum of 2 schools can be selected")
                return
            }
            selectedSchoolIds.insert(schoolId)
        }
    }
    
    private static func logBodyRender(showingLevelFilter: Bool, selectedLevel: String?, selectedSchoolIds: Set<String>, filteredSchoolsCount: Int) -> Void {
        print("Ã°Å¸â€œÂ± SchoolSelectionView body rendering")
        print("   showingLevelFilter: \(showingLevelFilter)")
        print("   selectedLevel: \(selectedLevel ?? "nil")")
        print("   selectedSchoolIds: \(selectedSchoolIds)")
        print("   filteredSchools count: \(filteredSchoolsCount)")
    }
}

// MARK: - School Selection Row

struct SchoolSelectionRow: View {
    let school: School
    let isSelected: Bool
    let isSingleSchool: Bool
    let isDisabled: Bool
    let onToggle: () -> Void
    
    var body: some View {
        Button(action: onToggle) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(school.name)
                        .font(.body)
                        .foregroundColor(.primary)
                    
                    if !school.abbreviation.isEmpty {
                        Text(school.abbreviation)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                if isSingleSchool {
                    // Pre-selected and grayed out for single school
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.accentColor)
                        .opacity(0.6)
                } else {
                    // Normal selection for multi-school
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(isSelected ? .accentColor : .secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isSingleSchool)  // Disable interaction for single school
    }
}



// MARK: - Level Selection Row

struct LevelSelectionRow: View {
    let level: String
    let isSelected: Bool
    let schoolCount: Int
    let onToggle: () -> Void
    
    private var levelDisplayName: String {
        switch level {
        case "high": return "High School"
        case "middle": return "Middle School"
        case "elementary": return "Elementary"
        default: return "Other"
        }
    }
    
    private var levelIcon: String {
        switch level {
        case "high": return "graduationcap.fill"
        case "middle": return "book.fill"
        case "elementary": return "pencil.and.outline"
        default: return "building.2.fill"
        }
    }
    
    var body: some View {
        Button(action: onToggle) {
            HStack {
                Image(systemName: levelIcon)
                    .foregroundColor(isSelected ? .accentColor : .secondary)
                    .font(.title2)
                    .frame(width: 40)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(levelDisplayName)
                        .font(.body)
                        .foregroundColor(.primary)
                    
                    Text("\(schoolCount) school\(schoolCount == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .accentColor : .secondary)
                    .imageScale(.large)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}
