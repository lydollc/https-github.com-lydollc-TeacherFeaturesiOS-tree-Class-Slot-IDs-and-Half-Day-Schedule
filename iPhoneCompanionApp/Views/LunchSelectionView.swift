// LunchSelectionView.swift
import SwiftUI

struct LunchSelectionView: View {
    
    @StateObject private var userProfileService = UserProfileService.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var selections: [String: String] = [:]  // [groupId: periodId]
    @State private var expandedGroups: Set<String> = []  // Track which sections are expanded
    
    private let lunchManager = LunchSelectionManager.shared
    
    let onComplete: (() -> Void)?
    let isFromSettings: Bool
    
    init(onComplete: (() -> Void)? = nil, isFromSettings: Bool = false) {
        self.onComplete = onComplete
        self.isFromSettings = isFromSettings
    }
    
    var lunchGroups: [LunchGroup] {
        return lunchManager.getLunchGroups()
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    if lunchGroups.isEmpty {
                        // No lunch selection needed
                        VStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 60))
                                .foregroundColor(.green)
                            
                            Text("No lunch selection needed")
                                .font(.headline)
                            
                            Text("This school doesn't require lunch period selection")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding()
                    } else {
                        // Header instruction
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Select Your Lunch Periods")
                                .font(.title2)
                                .fontWeight(.bold)
                            
                            if lunchGroups.count > 1 {
                                // Multiple schedules
                                Text("Your schedule has different lunch times on different days. Select your lunch for each schedule type below.")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            } else {
                                // Single schedule
                                Text("Select which lunch period you have during the day.")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top)
                        
                        // Accordion sections for each lunch group
                        ForEach(lunchGroups) { group in
                            if lunchGroups.count == 1 {
                                // SINGLE SCHEDULE: Simpler display
                                SimpleLunchSection(
                                    group: group,
                                    selectedPeriodId: selections[group.id] ?? nil,
                                    onSelectPeriod: { periodId in
                                        selections[group.id] = periodId
                                    },
                                    onSelectNone: {
                                        selections[group.id] = nil
                                    }
                                )
                            } else {
                                // MULTIPLE SCHEDULES: Accordion display
                                LunchGroupSection(
                                    group: group,
                                    selectedPeriodId: selections[group.id] ?? nil,
                                    isExpanded: expandedGroups.contains(group.id),
                                    onToggleExpanded: {
                                        if expandedGroups.contains(group.id) {
                                            expandedGroups.remove(group.id)
                                        } else {
                                            expandedGroups.insert(group.id)
                                        }
                                    },
                                    onSelectPeriod: { periodId in
                                        selections[group.id] = periodId
                                        expandedGroups.remove(group.id)
                                    },
                                    onSelectNone: {
                                        selections[group.id] = nil
                                        expandedGroups.remove(group.id)
                                    }
                                )
                            }
                        }
                    }
                }
                .padding(.bottom, 20)
            }
            .navigationTitle("Lunch Selection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isFromSettings ? "Done" : "Continue") {
                        saveLunchSelections()
                        onComplete?()
                        dismiss()
                    }
                    .disabled(!allSelectionsComplete)
                }
            }
        }
        .onAppear {
            loadExistingSelections()
            
            // For multiple schedules: start with all sections closed
            // For single schedule: expandedGroups doesn't matter (always open)
            expandedGroups = []
        }
    }
    
    private var allSelectionsComplete: Bool {
        lunchGroups.allSatisfy { group in
            // Must have an entry (even if nil means "none")
            selections.keys.contains(group.id)
        }
    }
    
    private func loadExistingSelections() {
        let profile = userProfileService.currentProfile
        selections = profile.selectedLunches
    }
    
    // In LunchSelectionView.swift, update the saveLunchSelections() method:

    private func getLunchPeriodId() -> String? {
        // Get the first lunch selection from the selections dictionary
        // For single-schedule districts, there's only one entry
        return selections.values.first
    }
    
    private func saveLunchSelections() {
        // Capture OLD lunch from the SAVED profile (before we modify it)
        let oldLunch = userProfileService.currentProfile.selectedLunches.values.first
        
        // Now save the NEW selections
        userProfileService.currentProfile.selectedLunches = selections
        userProfileService.saveProfile()
        
        // CRITICAL: Force ScheduleService to update display periods with new lunch choice
        // This must happen BEFORE regenerateTeachingClasses() so it uses the correct periods
        ScheduleService.shared.updateSchedule()
        
        // Regenerate teaching classes based on new lunch engine output
        regenerateTeachingClasses()
        
        // If coming from Settings (step 6), log only the lunch block
        if isFromSettings {
            // Get NEW lunch from our local state (what we just saved)
            let newLunch = selections.values.first
            SetupDashboardLogger.shared.logLunchBlockOnly(
                oldLunchId: oldLunch,
                newLunchId: newLunch
            )
        }
        
        onComplete?()
        dismiss()
    }

    // MARK: - Teaching Class Regeneration

    private func regenerateTeachingClasses() {
        // Get the NEW display periods from lunch engine
        let displayPeriods = ScheduleService.shared.displayPeriods
        
        // Get existing teaching classes (to preserve UUIDs and names)
        var existingClasses = userProfileService.currentProfile.teachingClasses
        
        // Filter to only assigned, non-lunch, non-optional class periods
        let assignedClassPeriods = displayPeriods.filter { period in
            // Skip lunch
            if period.isLunch { return false }
            
            // Skip optional periods
            if period.isOptional { return false }
            
            // Check if any constituent period is assigned
            let periodIds: [String]
            if period.id.contains("-") {
                // Handle both "lunch-5" and "4-6" formats
                let components = period.id.split(separator: "-").map(String.init)
                
                // If first component is "lunch", extract the actual period ID
                if components.first == "lunch" {
                    periodIds = Array(components.dropFirst())
                } else {
                    periodIds = components
                }
            } else {
                periodIds = [period.id]
            }
            
            let isAssigned = periodIds.contains { periodId in
                userProfileService.currentProfile.periodAssignments
                    .first(where: { $0.periodId == periodId })?.isAssigned ?? false
            }
            
            return isAssigned
        }
        
        // Group periods by linkedId (for split classes) or by their own ID
        var periodGroups: [String: [DisplayPeriod]] = [:]
        
        for period in assignedClassPeriods {
            let groupKey: String
            
            if let linkedId = period.linkedId {
                // Use linkedId for split classes (e.g., "4-6" links Period 4 and Period 6)
                groupKey = linkedId
            } else if period.id.contains("-") {
                // Adjacent periods already merged (e.g., "5-6" or "7-8")
                groupKey = period.id
            } else {
                // Single period
                groupKey = period.id
            }
            
            if periodGroups[groupKey] == nil {
                periodGroups[groupKey] = []
            }
            periodGroups[groupKey]?.append(period)
        }
        
        // Create/update teaching classes for each group
        var updatedClasses: [TeachingClass] = []
        var usedClassIds = Set<UUID>()
        
        // Create a map of periodId to existing class for matching
        let periodToClassMap: [String: TeachingClass] = {
            var map: [String: TeachingClass] = [:]
            for existingClass in existingClasses {
                for periodId in existingClass.constituentPeriods {
                    map[periodId] = existingClass
                }
            }
            return map
        }()
        
        for (_, periods) in periodGroups.sorted(by: { $0.key < $1.key }) {
            // Extract all unique period IDs from this group
            var uniquePeriodIds: [String] = []
            for period in periods {
                if period.id.contains("-") {
                    // Handle both "lunch-5" and "4-6" formats
                    let components = period.id.split(separator: "-").map(String.init)
                    
                    // If first component is "lunch", extract the actual period ID
                    if components.first == "lunch" {
                        uniquePeriodIds.append(contentsOf: Array(components.dropFirst()))
                    } else {
                        uniquePeriodIds.append(contentsOf: components)
                    }
                } else {
                    uniquePeriodIds.append(period.id)
                }
            }
            
            // Remove duplicates and sort
            uniquePeriodIds = Array(Set(uniquePeriodIds)).sorted()
            
            // Try to find existing class that matches these periods
            var matchedClass: TeachingClass?
            for periodId in uniquePeriodIds {
                if let existingClass = periodToClassMap[periodId],
                   !usedClassIds.contains(existingClass.id) {
                    matchedClass = existingClass
                    break
                }
            }
            
            if var teachingClass = matchedClass {
                // Update the constituent periods
                teachingClass.constituentPeriods = uniquePeriodIds
                updatedClasses.append(teachingClass)
                usedClassIds.insert(teachingClass.id)
            } else {
                // This shouldn't happen, but create a new class if needed
                let locationId = userProfileService.currentProfile.periodAssignments
                    .first(where: { $0.periodId == uniquePeriodIds.first })?.locationId ?? ""
                
                let newClass = TeachingClass(
                    name: "Class \(updatedClasses.count + 1)",
                    constituentPeriods: uniquePeriodIds,
                    locationId: locationId
                )
                updatedClasses.append(newClass)
            }
        }
        
        // Update period assignments to link to the correct classes
        var updatedPeriods = userProfileService.currentProfile.periodAssignments
        for teachingClass in updatedClasses {
            for periodId in teachingClass.constituentPeriods {
                if let index = updatedPeriods.firstIndex(where: { $0.periodId == periodId }) {
                    updatedPeriods[index].classSectionId = teachingClass.id
                }
            }
        }
        
        // Clear classSectionId for periods no longer in any class
        let allClassPeriods = Set(updatedClasses.flatMap { $0.constituentPeriods })
        for index in updatedPeriods.indices {
            if !allClassPeriods.contains(updatedPeriods[index].periodId) {
                updatedPeriods[index].classSectionId = nil
            }
        }
        
        // Save everything
        userProfileService.updateTeachingClasses(updatedClasses)
        userProfileService.updatePeriodAssignments(updatedPeriods)
    }
    
    private func getPrimaryScheduleName() -> String {
        guard let firstGroup = lunchGroups.first,
              let firstScheduleKey = firstGroup.scheduleKeys.first,
              let districtData = SchoolDataService.shared.currentDistrictData,
              let schoolLevel = SchoolDataService.shared.currentSchoolLevel,
              let levelSchedules = districtData.bellSchedules?[schoolLevel],
              let schedule = levelSchedules[firstScheduleKey] else {
            return "Lunch Period"
        }
        return schedule.name
    }
}

// MARK: - Lunch Group Section (Accordion)

struct LunchGroupSection: View {
    let group: LunchGroup
    let selectedPeriodId: String?
    let isExpanded: Bool
    let onToggleExpanded: () -> Void
    let onSelectPeriod: (String) -> Void
    let onSelectNone: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            headerButton
            
            if isExpanded {
                expandedContent
            }
        }
        .background(Color(.systemBackground))
        .cornerRadius(10)
        .padding(.horizontal)
    }
    
    // MARK: - Subviews
    
    private var headerButton: some View {
        Button(action: onToggleExpanded) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(group.displayName)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(statusText)
                        .font(.subheadline)
                        .foregroundColor(statusColor)
                }
                
                Spacer()
                
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .foregroundColor(.secondary)
            }
            .padding()
            .background(Color(.systemBackground))
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var statusText: String {
        if let selectedId = selectedPeriodId {
            if selectedId.isEmpty {
                return "None selected"
            } else if let selectedOption = group.lunchOptions.first(where: { $0.id == selectedId }) {
                return selectedOption.displayName
            } else {
                return "No selection"
            }
        }
        return "No selection"
    }
    
    private var statusColor: Color {
        if let selectedId = selectedPeriodId {
            return selectedId.isEmpty || !group.lunchOptions.contains(where: { $0.id == selectedId }) ? .secondary : .secondary
        }
        return .red
    }
    
    private var expandedContent: some View {
        VStack(spacing: 12) {
            ForEach(group.lunchOptions) { period in
                Button(action: { onSelectPeriod(period.id) }) {
                    HStack {
                        Text(period.displayName)
                            .font(.body)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        if selectedPeriodId == period.id {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .foregroundColor(.blue)
                        }
                    }
                    .padding()
                    .background(selectedPeriodId == period.id ?
                        Color.blue.opacity(0.1) : Color(.systemGray6))
                    .cornerRadius(8)
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            // "None" button
            // "None" option
            Button(action: onSelectNone) {
                HStack {
                    Text("None – no subdivided periods")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    // Only show checkmark if EXPLICITLY empty string
                    if let periodId = selectedPeriodId, periodId.isEmpty {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .foregroundColor(.blue)
                    }
                }
                .padding()
                .background((selectedPeriodId == "") ? Color.blue.opacity(0.1) : Color(.systemGray6))
                .cornerRadius(8)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal)
        .padding(.bottom)
    }
}

// MARK: - Simple Lunch Section (Single Schedule Display)

struct SimpleLunchSection: View {
    let group: LunchGroup
    let selectedPeriodId: String?
    let onSelectPeriod: (String) -> Void
    let onSelectNone: () -> Void
    
    private let lunchManager = LunchSelectionManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 12) {
                // Calculate once, not in the ForEach
                let availableOptions = lunchManager.getAvailableLunchOptions(for: group)
                let availableIds = Set(availableOptions.map { $0.id })
                
                // Show ALL lunch options in period order
                ForEach(group.lunchOptions) { option in
                    if availableIds.contains(option.id) {
                        // Available - clickable button
                        Button(action: { onSelectPeriod(option.id) }) {
                            HStack {
                                Text(option.displayName)
                                    .font(.body)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                if selectedPeriodId == option.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.title3)
                                        .foregroundColor(.blue)
                                }
                            }
                            .padding()
                            .background(selectedPeriodId == option.id ? Color.blue.opacity(0.1) : Color(.systemGray6))
                            .cornerRadius(8)
                        }
                        .buttonStyle(PlainButtonStyle())
                    } else {
                        // Unavailable - warning display
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text(option.displayName)
                                    .font(.headline)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }
                            Text("This lunch period is not in your schedule. If this is your lunch period, go back to Period Selection and include it.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                    }
                }
                
                // "None" option
                Button(action: onSelectNone) {
                    HStack {
                        Text("None – no subdivided periods")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        if selectedPeriodId == "" {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .foregroundColor(.blue)
                        }
                    }
                    .padding()
                    .background(selectedPeriodId == "" ? Color.blue.opacity(0.1) : Color(.systemGray6))
                    .cornerRadius(8)
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding()
            .background(Color(.systemBackground))
        }
        .cornerRadius(10)
        .padding(.horizontal)
    }
}

// MARK: - Lunch Option Row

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
                    
                    Text("\(option.startTime) - \(option.endTime)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.blue)
                }
            }
            .padding()
            .background(isSelected ? Color.blue.opacity(0.1) : Color(.systemGray6))
            .cornerRadius(8)
        }
        .buttonStyle(PlainButtonStyle())
    }
}
