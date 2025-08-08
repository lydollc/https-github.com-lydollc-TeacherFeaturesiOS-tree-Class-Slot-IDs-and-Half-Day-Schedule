// ConsolidatedScheduleSelectorView.swift
// Single schedule selector with clear automatic option
// UPDATED: Fixed hierarchical bell schedule access

import SwiftUI

struct ConsolidatedScheduleSelectorView: View {
    @StateObject private var scheduleManager = ConsolidatedScheduleManager.shared
    @StateObject private var schoolDataService = SchoolDataService.shared
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header with current selection
                VStack(spacing: 8) {
                    Text("Select Today's Schedule")
                        .font(.headline)
                    
                    Text("Current: \(scheduleManager.currentScheduleDisplayName)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color(.systemGray6))
                
                // Schedule options
                ScrollView {
                    VStack(spacing: 12) {
                        let options = scheduleManager.getAvailableScheduleOptions()
                        
                        ForEach(options, id: \.key) { option in
                            ScheduleOptionCard(
                                option: option,
                                isSelected: scheduleManager.selectedScheduleKey == option.key,
                                onTap: {
                                    scheduleManager.selectSchedule(option.key)
                                }
                            )
                        }
                    }
                    .padding()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

struct ScheduleOptionCard: View {
    let option: (key: String, name: String, isAutomatic: Bool)
    let isSelected: Bool
    let onTap: () -> Void
    
    @StateObject private var schoolDataService = SchoolDataService.shared
    
    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(option.name)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primary)
                    
                    if option.isAutomatic {
                        // For automatic option, show what schedule it will select today
                        if let todaysScheduleName = getAutomaticScheduleName() {
                            Text("Today: \(todaysScheduleName)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    } else {
                        // For manual options, show the period count and time range
                        if let description = getScheduleDescription(for: option.key) {
                            Text(description)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.blue)
                        .font(.system(size: 20))
                }
            }
            .padding()
            .background(
                Group {
                    if option.isAutomatic {
                        isSelected ? Color.blue.opacity(0.15) : Color.green.opacity(0.05)
                    } else {
                        isSelected ? Color.blue.opacity(0.1) : Color(.systemGray6)
                    }
                }
            )
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(
                        option.isAutomatic ? Color.green.opacity(0.3) : Color.clear,
                        lineWidth: option.isAutomatic ? 1 : 0
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func getAutomaticScheduleName() -> String? {
        let automaticKey = getAutomaticScheduleKey()
        
        // Use the inferred school level from SchoolDataService
        guard let schoolLevel = schoolDataService.currentSchoolLevel,
              let districtData = schoolDataService.currentDistrictData,
              let hierarchicalSchedules = districtData.bellSchedules,
              let levelSchedules = hierarchicalSchedules[schoolLevel],
              let schedule = levelSchedules[automaticKey] else {
            return nil
        }
        
        return schedule.name
    }
    
    private func getScheduleDescription(for scheduleKey: String) -> String? {
        // Use the inferred school level from SchoolDataService
        guard let schoolLevel = schoolDataService.currentSchoolLevel,
              let districtData = schoolDataService.currentDistrictData,
              let hierarchicalSchedules = districtData.bellSchedules,
              let levelSchedules = hierarchicalSchedules[schoolLevel],
              let schedule = levelSchedules[scheduleKey] else {
            return nil
        }
        
        guard !schedule.periods.isEmpty else { return nil }
        
        let periodCount = schedule.periods.count
        
        // Get periods using the getPeriods() method
        let bellPeriods = schedule.getPeriods()
        
        if let firstPeriod = bellPeriods.first, 
           let lastPeriod = bellPeriods.last {
            return "\(periodCount) periods • \(formatScheduleTime(firstPeriod.startTime)) - \(formatScheduleTime(lastPeriod.endTime))"
        }
        
        return "\(periodCount) periods"
    }
    
    private func getAutomaticScheduleKey() -> String {
        // Simple logic - you can enhance this with calendar data
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: Date())
        
        if weekday == 2 { // Monday
            return "lateStart"
        }
        
        return "regular"
    }
    
    private func formatScheduleTime(_ time24: String) -> String {
        let components = time24.split(separator: ":")
        guard components.count == 2,
              let hour = Int(components[0]),
              let minute = Int(components[1]) else {
            return time24
        }
        
        let period = hour >= 12 ? "PM" : "AM"
        let hour12 = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        
        return String(format: "%d:%02d %@", hour12, minute, period)
    }
}

#Preview {
    ConsolidatedScheduleSelectorView()
}