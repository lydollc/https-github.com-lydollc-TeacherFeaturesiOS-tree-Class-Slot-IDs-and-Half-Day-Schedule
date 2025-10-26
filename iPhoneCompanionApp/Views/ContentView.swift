// ContentView.swift
// Enhanced with robust schedule selection, class names, and period display

import SwiftUI
import Combine

struct ContentView: View {
    @EnvironmentObject var schedule: ScheduleService
    @StateObject private var userProfileService = UserProfileService.shared
   
    @State private var showingSettings = false
    @State private var showingScheduleSelector = false
    @State private var refreshID = UUID()
    
    // Setup flow state
    @StateObject private var setupCoordinator = SetupFlowCoordinator(
        userProfileService: UserProfileService.shared,
        schoolDataService: SchoolDataService.shared
    )
    @State private var showingSetupFlow = false
    @State private var hasCheckedSetup = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Top Bar with Settings button only
                HStack {
                    Spacer()
                    
                    // Settings Button
                    Button(action: {
                        showingSettings = true
                    }) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.blue)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 10)
                .padding(.bottom, 5)
                
                // Header with clickable schedule badge
                VStack(spacing: 6) {
                    // School Name
                    Text(schedule.currentSchool?.effectiveDisplayName ?? "No School Selected")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    // Schedule Badge (clickable)
                    Button(action: {
                        showingScheduleSelector = true
                    }) {
                        HStack(spacing: 4) {
                            Text(ConsolidatedScheduleManager.shared.currentScheduleDisplayName)
                                .font(.subheadline)
                            Image(systemName: "chevron.down")
                                .font(.caption)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.blue.opacity(0.1))
                        .foregroundColor(.blue)
                        .cornerRadius(8)
                    }
                }
                .padding(.vertical, 8)
                
                Divider()
                
                // Timer Section
                TimerSection()
                    .padding(.vertical, 20)
                
                Divider()
                
                // Schedule List
                ScheduleListView()
                    .id(refreshID)
            }
            .navigationBarHidden(true)
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showingScheduleSelector) {
            ScheduleSelectorView()
        }
        .sheet(isPresented: $showingSetupFlow) {
            FirstLaunchSetupView(coordinator: setupCoordinator)
        }
        .onChange(of: setupCoordinator.activeSheet) { oldValue, newValue in
            // When all sheets are dismissed (activeSheet becomes nil), setup is complete
            if oldValue != nil && newValue == nil && showingSetupFlow {
                showingSetupFlow = false
                hasCheckedSetup = true
                schedule.updateSchedule()
                refreshID = UUID()
            }
        }
        .task {
            // Check if initial setup is needed
            if !hasCheckedSetup {
                await checkSetupStatus()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .scheduleDidChange)) { _ in
            refreshID = UUID()
        }
    }
    
    private func checkSetupStatus() async {
        let profile = userProfileService.currentProfile
        
        if !profile.hasCompletedInitialSetup {
            await MainActor.run {
                showingSetupFlow = true
            }
        }
        
        await MainActor.run {
            hasCheckedSetup = true
        }
    }
}

// MARK: - Timer Section

struct TimerSection: View {
    @EnvironmentObject var schedule: ScheduleService
    
    var body: some View {
        VStack(spacing: 12) {
            // Current event label
            Text(schedule.watchCurrentEvent)
                .font(.caption)
                .foregroundColor(.secondary)
            
            // Time remaining
            Text(schedule.watchTimeRemaining)
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .monospacedDigit()
            
            // Next event (if any)
            if let next = schedule.watchNextEvent {
                Text("Next: \(next)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Schedule List

struct ScheduleListView: View {
    @EnvironmentObject var schedule: ScheduleService
    @StateObject private var userProfileService = UserProfileService.shared
    
    // Filter to only show assigned periods
    private var assignedPeriods: [DisplayPeriod] {
        let periodAssignments = userProfileService.currentProfile.periodAssignments
        let assignedPeriodIds = Set(periodAssignments.filter { $0.isAssigned }.map { $0.periodId })
        
        return schedule.displayPeriods.filter { period in
            // First, check if the period ID itself is directly assigned
            if assignedPeriodIds.contains(period.id) {
                return true
            }
            
            // For combined periods, also check constituent period IDs
            if period.id.contains("-") {
                let components = period.id.split(separator: "-").map(String.init)
                // Filter out "lunch" prefix if present
                let periodIds: [String]
                if components.first == "lunch" {
                    periodIds = Array(components.dropFirst())
                } else {
                    periodIds = components
                }
                
                // Show the period if ANY of its constituent periods are assigned
                return periodIds.contains(where: { assignedPeriodIds.contains($0) })
            }
            
            return false
        }
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(assignedPeriods) { period in
                    EnhancedPeriodRow(
                        period: period,
                        className: getClassName(for: period)
                    )
                    
                    if period.id != assignedPeriods.last?.id {
                        Divider()
                            .padding(.leading, 16)
                    }
                }
            }
        }
    }
    
    // Get class name for a period
    private func getClassName(for period: DisplayPeriod) -> String? {
        // If it's a lunch period, return nil (we'll show "Lunch" instead)
        if period.isLunch {
            return nil
        }
        
        // Get constituent period IDs
        let periodIds: [String]
        if period.id.contains("-") {
            let components = period.id.split(separator: "-").map(String.init)
            // Filter out "lunch" prefix if present
            if components.first == "lunch" {
                periodIds = Array(components.dropFirst())
            } else {
                periodIds = components
            }
        } else {
            periodIds = [period.id]
        }
        
        // Find the teaching class that contains any of these period IDs
        let teachingClasses = userProfileService.currentProfile.teachingClasses
        
        for teachingClass in teachingClasses {
            // Check if any constituent period matches
            if periodIds.contains(where: { teachingClass.constituentPeriods.contains($0) }) {
                return teachingClass.name
            }
        }
        
        return nil
    }
}

// MARK: - Enhanced Period Row

struct EnhancedPeriodRow: View {
    let period: DisplayPeriod
    let className: String?
    @State private var currentTime = Date()
    
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            // Left side: Combined period number and class name
            Text(getRowLabel())
                .font(.body)
                .fontWeight(period.isLunch ? .semibold : .regular)
                .foregroundColor(period.isLunch ? .blue : .primary)
            
            Spacer()
            
            // Right side: Time range and active indicator
            HStack(spacing: 8) {
                // Time Range (single line with dash) - 12-hour format
                Text("\(format12Hour(period.startTime)) - \(format12Hour(period.endTime))")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                // Active Indicator
                if period.isCurrentlyActive {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .opacity(isPast(period) ? 0.5 : 1.0)
    }
    
    // Convert 24-hour time string to 12-hour format
    private func format12Hour(_ time24: String) -> String {
        let formatter24 = DateFormatter()
        formatter24.dateFormat = "HH:mm"
        
        let formatter12 = DateFormatter()
        formatter12.dateFormat = "h:mm a"
        
        if let date = formatter24.date(from: time24) {
            return formatter12.string(from: date)
        }
        
        return time24 // Fallback to original if parsing fails
    }
    
    // Get the complete row label following the formula
    private func getRowLabel() -> String {
        // Handle lunch periods specially - get the actual lunch period from user profile
        if period.isLunch {
            if let lunchPeriodId = getLunchPeriodId() {
                return "\(lunchPeriodId) Lunch"
            }
            return "Lunch" // Fallback if we can't determine the period
        }
        
        // Check if period ID is purely numeric
        if let _ = Int(period.id) {
            // Format: {number} {class name}
            return "\(period.id) \(className ?? "Free Period")"
        }
        
        // Check if it's a merged numeric period like "4-5" or "5-6"
        if period.id.contains("-") {
            let components = period.id.split(separator: "-")
            
            // If all components are numeric, format as "X/Y Class Name"
            if components.count >= 2 && components.allSatisfy({ Int($0) != nil }) {
                let periodNumbers = components.joined(separator: "/")
                return "\(periodNumbers) \(className ?? "Free Period")"
            }
        }
        
        // For non-numeric IDs (like "den"), the displayName becomes the label
        // Format: {display name}
        return period.displayName
    }
    
    // Get the lunch period ID from user profile
    private func getLunchPeriodId() -> String? {
        let profile = UserProfileService.shared.currentProfile
        
        // Get the first selected lunch (for single-schedule districts)
        if let selectedLunch = profile.selectedLunches.values.first, !selectedLunch.isEmpty {
            return selectedLunch
        }
        
        return nil
    }
    
    private func isPast(_ period: DisplayPeriod) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let now = formatter.string(from: Date())
        return period.endTime < now
    }
}

// MARK: - Schedule Selector View

struct ScheduleSelectorView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var scheduleManager = ConsolidatedScheduleManager.shared
    @StateObject private var schoolDataService = SchoolDataService.shared
    
    @State private var selectedKey: String = ""
    
    var availableSchedules: [(key: String, schedule: BellSchedule)] {
        guard let districtData = schoolDataService.currentDistrictData,
              let currentSchool = schoolDataService.currentSchool else {
            return []
        }
        
        // Get the school level (high, middle, elementary)
        let schoolLevel = schoolDataService.getSchoolLevel(for: currentSchool) ?? "high"
        
        // Get schedules for this level
        guard let levelSchedules = districtData.bellSchedules?[schoolLevel] else {
            return []
        }
        
        // Filter schedules that apply to this school and sort by order
        return levelSchedules
            .filter { _, schedule in
                schedule.appliesTo?.contains(currentSchool.id) ?? true  // If appliesTo is nil, include it
            }
            .sorted { $0.value.order ?? 999 < $1.value.order ?? 999 }
            .map { (key: $0.key, schedule: $0.value) }
    }
    
    var body: some View {
        NavigationView {
            List {
                Section {
                    // Automatic option
                    Button(action: {
                        selectedKey = "automatic"
                    }) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Automatic")
                                    .foregroundColor(.primary)
                                    .font(.body)
                                Text(getAutomaticScheduleDescription())
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if selectedKey == "automatic" {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                } header: {
                    Text("Schedule Selection")
                } footer: {
                    Text("Automatic selection uses your calendar. Manual selection lasts until midnight.")
                }
                
                Section("Available Schedules") {
                    ForEach(availableSchedules, id: \.key) { item in
                        Button(action: {
                            selectedKey = item.key
                        }) {
                            HStack {
                                Text(item.schedule.name)
                                    .foregroundColor(.primary)
                                Spacer()
                                if selectedKey == item.key {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Select Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        scheduleManager.selectSchedule(selectedKey)
                        ScheduleService.shared.updateSchedule()
                        dismiss()
                    }
                }
            }
            .onAppear {
                selectedKey = scheduleManager.selectedScheduleKey
            }
        }
    }
    
    // Get description for automatic schedule option
    private func getAutomaticScheduleDescription() -> String {
        // Get the schedule that would be automatically selected
        let automaticScheduleKey = scheduleManager.getAutomaticScheduleType()
        
        // Find the schedule name
        if let scheduleItem = availableSchedules.first(where: { $0.key == automaticScheduleKey }) {
            return "Currently: \(scheduleItem.schedule.name)"
        }
        
        return "Use calendar to determine schedule"
    }
}

// MARK: - Notification Extension

extension Notification.Name {
    static let scheduleDidChange = Notification.Name("scheduleDidChange")
}

// MARK: - Preview

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(ScheduleService.shared)
    }
}
