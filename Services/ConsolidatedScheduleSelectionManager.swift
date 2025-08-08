// ConsolidatedScheduleManager.swift
// Replaces both ScheduleOverrideManager and the complex override system

import Foundation
import SwiftUI
import Combine

class ConsolidatedScheduleManager: ObservableObject {
    static let shared = ConsolidatedScheduleManager()
    
    @Published var selectedScheduleKey: String = "automatic"
    @Published var isUsingManualSelection: Bool = false
    
    private let schoolDataService = SchoolDataService.shared
    private let userDefaults = UserDefaults.standard
    private let selectionDateKey = "scheduleSelectionDate"
    private let selectedScheduleUserDefaultsKey = "selectedScheduleKey"
    
    private init() {
        loadSavedSelection()
        checkForDailyReset()
    }
    
    // MARK: - Public Interface
    
    var currentScheduleType: String {
        if selectedScheduleKey == "automatic" {
            return getAutomaticScheduleType()
        }
        return selectedScheduleKey
    }
    
    var currentScheduleDisplayName: String {
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules else {
            return "No Schedule"
        }
        
        let scheduleType = currentScheduleType
        
        if selectedScheduleKey == "automatic" {
            // Show automatic schedule name with indicator
            if let schedule = bellSchedules[scheduleType] {
                return schedule.name
            }
            return "Automatic"
        } else {
            // Show manually selected schedule
            if let schedule = bellSchedules[scheduleType] {
                return schedule.name
            }
            return "Manual Selection"
        }
    }
    
    // MARK: - Schedule Selection
    
    func selectSchedule(_ scheduleKey: String) {
        selectedScheduleKey = scheduleKey
        isUsingManualSelection = (scheduleKey != "automatic")
        
        // Save selection with today's date
        userDefaults.set(scheduleKey, forKey: selectedScheduleUserDefaultsKey)
        userDefaults.set(Date(), forKey: selectionDateKey)
        
        // Update the school data service
        updateCurrentSchedule()
    }
    
    func resetToAutomatic() {
        selectSchedule("automatic")
    }
    
    // MARK: - Available Schedules
    
    func getAvailableScheduleOptions() -> [(key: String, name: String, isAutomatic: Bool)] {
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let currentSchool = schoolDataService.currentSchool else {
            return []
        }
        
        var options: [(key: String, name: String, isAutomatic: Bool)] = []
        
        // Add automatic option at the top
        let automaticScheduleType = getAutomaticScheduleType()
        let automaticScheduleName = bellSchedules[automaticScheduleType]?.name ?? "Today's Schedule"
        options.append((key: "automatic", name: "Automatic (\(automaticScheduleName))", isAutomatic: true))
        
        // Add manual options, sorted by order
        let applicableSchedules = bellSchedules.values
            .filter { $0.appliesTo?.contains(currentSchool.id) ?? false }
            .sorted { ($0.order ?? 999) < ($1.order ?? 999) }
        
        for schedule in applicableSchedules {
            // Find the key for this schedule
            if let scheduleKey = bellSchedules.first(where: { $1.name == schedule.name })?.key {
                options.append((key: scheduleKey, name: schedule.name, isAutomatic: false))
            }
        }
        
        return options
    }
    
    // MARK: - Automatic Schedule Detection
    
    private func getAutomaticScheduleType() -> String {
        // This is where you'd implement your automatic schedule detection logic
        // For now, defaulting to "regular" but you can enhance this with:
        // - Calendar-based detection
        // - Day of week logic
        // - Special event detection
        
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let currentSchool = schoolDataService.currentSchool else {
            return "regular"
        }
        
        // Simple day-based logic (you can enhance this)
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: Date())
        
        // Monday = 2 in Calendar.current
        if weekday == 2 { // Monday
            // Check if "lateStart" schedule exists and applies to this school
            if let lateStartSchedule = bellSchedules["lateStart"],
               lateStartSchedule.appliesTo?.contains(currentSchool.id) ?? false {
                return "lateStart"
            }
        }
        
        // Default to primary schedule (lowest order number)
        let applicableSchedules = bellSchedules
            .filter { $1.appliesTo?.contains(currentSchool.id) ?? false }
            .sorted { $1.value.order ?? 999 < $1.value.order ?? 999 }
        
        return applicableSchedules.first?.key ?? "regular"
    }
    
    // MARK: - Daily Reset Logic
    
    private func checkForDailyReset() {
        guard let lastSelectionDate = userDefaults.object(forKey: selectionDateKey) as? Date else {
            // No previous selection, start with automatic
            resetToAutomatic()
            return
        }
        
        let calendar = Calendar.current
        let today = Date()
        
        // If selection was made on a different day, reset to automatic
        if !calendar.isDate(lastSelectionDate, inSameDayAs: today) {
            resetToAutomatic()
        }
    }
    
    private func loadSavedSelection() {
        let savedScheduleKey = userDefaults.string(forKey: selectedScheduleUserDefaultsKey) ?? "automatic"
        selectedScheduleKey = savedScheduleKey
        isUsingManualSelection = (savedScheduleKey != "automatic")
    }
    
    private func updateCurrentSchedule() {
        let scheduleType = currentScheduleType
        
        // Update the bell schedule in SchoolDataService
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let schedule = bellSchedules[scheduleType] else {
            return
        }
        
        schoolDataService.selectBellSchedule(schedule)
    }
}