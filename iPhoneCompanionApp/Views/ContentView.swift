// ContentView.swift
// Using modern .task modifier for setup check

import SwiftUI
import Combine

struct ContentView: View {
    @EnvironmentObject var schedule: ScheduleService
    @State private var showingSettings = false
    @State private var showingScheduleSelector = false
    @State private var refreshID = UUID()
    
    // Setup flow state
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
                    Text(schedule.currentSchool?.effectiveDisplayName ?? "Select School")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    // Location
                    if let school = schedule.currentSchool,
                       let address = school.address {
                        Text(extractLocation(from: address))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    // Schedule Type Badge - Now a button
                    Button(action: {
                        showingScheduleSelector = true
                    }) {
                        HStack {
                            Image(systemName: "calendar")
                            Text(schedule.currentScheduleName)
                        }
                        .font(.system(size: 14, weight: .medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.blue.opacity(0.1))
                        .foregroundColor(.blue)
                        .cornerRadius(12)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal)
                .padding(.bottom)
                
                // Timer/Current Period
                TimerSection()
                    .padding()
                
                Divider()
                
                // Schedule List
                ScheduleListView()
            }
            .navigationBarHidden(true)
            .id(refreshID)
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showingScheduleSelector) {
            ConsolidatedScheduleSelectorView()
                .onDisappear {
                    // Force refresh when schedule selector closes
                    refreshID = UUID()
                }
        }
        .sheet(isPresented: $showingSetupFlow) {
            SetupFlowCoordinator(
                onComplete: {
                    showingSetupFlow = false
                    refreshID = UUID()
                }
            )
        }
        
        .task {
            // Only check once per app launch
            guard !hasCheckedSetup else { return }
            hasCheckedSetup = true
            
            // Check if user needs to complete initial setup
            if !UserProfileService.shared.currentProfile.hasCompletedInitialSetup {
                showingSetupFlow = true
            }
        }
    }
    
    private func extractLocation(from address: String) -> String {
        // Generic location extraction - works for any address format
        let components = address.split(separator: ",")
        if components.count >= 2 {
            // Get city and state (if present)
            let city = String(components[1]).trimmingCharacters(in: .whitespaces)
            if components.count >= 3 {
                let stateZip = String(components[2]).trimmingCharacters(in: .whitespaces)
                if let state = stateZip.split(separator: " ").first {
                    return "\(city), \(state)"
                }
            }
            return city
        }
        return ""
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
    
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(schedule.displayPeriods) { period in
                    PeriodRow(period: period)
                    
                    if period.id != schedule.displayPeriods.last?.id {
                        Divider()
                            .padding(.leading, 16)
                    }
                }
            }
        }
    }
}

struct PeriodRow: View {
    let period: DisplayPeriod
    @State private var currentTime = Date()
    
    var body: some View {
        HStack {
            // Period Info
            VStack(alignment: .leading, spacing: 2) {
                Text(period.displayName)
                    .font(.body)
                    .fontWeight(period.isLunch ? .semibold : .regular)
                    .foregroundColor(period.isLunch ? .blue : .primary)
            }
            
            Spacer()
            
            // Time Range
            Text(period.timeRange)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .monospacedDigit()
            
            // Active Indicator
            if period.isCurrentlyActive {
                Circle()
                    .fill(Color.green)
                    .frame(width: 8, height: 8)
                    .padding(.leading, 8)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .opacity(isPast(period) ? 0.5 : 1.0)
    }
    
    private func isPast(_ period: DisplayPeriod) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let now = formatter.string(from: Date())
        return period.endTime < now
    }
}

// MARK: - Preview

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(ScheduleService.shared)
    }
}
