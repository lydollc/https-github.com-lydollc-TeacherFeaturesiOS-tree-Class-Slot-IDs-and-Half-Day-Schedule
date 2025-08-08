// ConsolidatedScheduleManager.swift
// Replaces both ScheduleOverrideManager and the complex override system
// Updated for hierarchical bellSchedules structure and fixed BellSchedule usage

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
        
        // Listen for day changes to auto-reset manual selections
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(dayChanged),
            name: .NSCalendarDayChanged,
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    // MARK: - Public Interface
    
    var currentScheduleType: String {
        if selectedScheduleKey == "automatic" {
            return getAutomaticScheduleType()
        }
        return selectedScheduleKey
    }
    
    var currentScheduleDisplayName: String {
        guard let district = schoolDataService.currentDistrictData,
              let bellSchedules = district.bellSchedules,
              let currentSchool = schoolDataService.currentSchool,
              let schoolLevel = getSchoolLevel(for: currentSchool),
              let levelSchedules = bellSchedules[schoolLevel] else {
            return "No Schedule"
        }
        
        let scheduleType = currentScheduleType
        
        if selectedScheduleKey == "automatic" {
            // Show automatic schedule name with indicator
            if let schedule = levelSchedules[scheduleType] {
                return schedule.name
            }
            return "Automatic"
        } else {
            // Show manually selected schedule
            if let schedule = levelSchedules[scheduleType] {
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
              let currentSchool = schoolDataService.currentSchool,
              let schoolLevel = getSchoolLevel(for: currentSchool),
              let levelSchedules = bellSchedules[schoolLevel] else {
            return []
        }
        
        var options: [(key: String, name: String, isAutomatic: Bool)] = []
        
        // Add automatic option at the top
        let automaticScheduleType = getAutomaticScheduleType()
        let automaticScheduleName = levelSchedules[automaticScheduleType]?.name ?? "Regular"
        options.append((key: "automatic", name: "Automatic (\(automaticScheduleName))", isAutomatic: true))
        
        // Add all available schedules for this school level
        let sortedSchedules = levelSchedules.sorted { first, second in
            let firstOrder = first.value.order ?? 999
            let secondOrder = second.value.order ?? 999
            return firstOrder < secondOrder
        }
        
        for (key, schedule) in sortedSchedules {
            options.append((key: key, name: schedule.name, isAutomatic: false))
        }
        
        return options
    }
    
    // MARK: - Current Schedule Access
    
    func getCurrentSchedule() -> BellSchedule? {
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let currentSchool = schoolDataService.currentSchool,
              let schoolLevel = getSchoolLevel(for: currentSchool),
              let levelSchedules = bellSchedules[schoolLevel] else {
            return nil
        }
        
        let scheduleType = currentScheduleType
        return levelSchedules[scheduleType]
    }
    
    func getCurrentPeriods() -> [BellPeriod] {
        guard let schedule = getCurrentSchedule() else { return [] }
        return schedule.getPeriods()
    }
    
    // MARK: - Schedule Information
    
    func getScheduleDescription(for scheduleKey: String) -> String? {
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let currentSchool = schoolDataService.currentSchool,
              let schoolLevel = getSchoolLevel(for: currentSchool),
              let levelSchedules = bellSchedules[schoolLevel],
              let schedule = levelSchedules[scheduleKey] else {
            return nil
        }
        
        let periods = schedule.getPeriods()
        guard !periods.isEmpty else { return nil }
        
        let periodCount = periods.count
        
        if let firstPeriod = periods.first, 
           let lastPeriod = periods.last {
            return "\(periodCount) periods • \(formatScheduleTime(firstPeriod.startTime)) - \(formatScheduleTime(lastPeriod.endTime))"
        }
        
        return "\(periodCount) periods"
    }
    
    // MARK: - Private Methods
    
    private func loadSavedSelection() {
        if let savedScheduleKey = userDefaults.string(forKey: selectedScheduleUserDefaultsKey) {
            selectedScheduleKey = savedScheduleKey
            isUsingManualSelection = (savedScheduleKey != "automatic")
        }
    }
    
    private func checkForDailyReset() {
        // Check if the manual selection was made today
        if let selectionDate = userDefaults.object(forKey: selectionDateKey) as? Date {
            let calendar = Calendar.current
            if !calendar.isDateInToday(selectionDate) {
                // Selection was made on a different day - reset to automatic
                resetToAutomatic()
            }
        }
    }
    
    @objc private func dayChanged() {
        // Reset to automatic when the day changes
        if isUsingManualSelection {
            resetToAutomatic()
        }
    }
    
    private func updateCurrentSchedule() {
        // Notify school data service about the schedule change
//        schoolDataService.updateCurrentScheduleType(currentScheduleType)
        
        // Post notification for other components
        NotificationCenter.default.post(name: .scheduleSelectionChanged, object: nil)
    }
    
    private func getAutomaticScheduleType() -> String {
        // Enhanced automatic schedule detection
        let calendar = Calendar.current
        let now = Date()
        let weekday = calendar.component(.weekday, from: now)
        
        // Check calendar service for special schedule days
//        if let calendarService = OptimizedCalendarService.shared {
//            if let todayEvent = calendarService.getTodayEvent() {
//                // Use calendar-specified schedule type
//                return todayEvent.scheduleType
//            }
//        }
        
        // Default schedule logic based on day of week
        switch weekday {
        case 2: // Monday
            return "lateStart" // Many schools have late start Mondays
        case 6: // Friday
            return "earlyRelease" // Some schools have early release Fridays
        default:
            return "regular"
        }
    }
    
    private func getSchoolLevel(for school: School) -> String? {
        // Check explicit type first
        if let type = school.type?.lowercased() {
            if type.contains("high") { return "high" }
            if type.contains("middle") { return "middle" }
            if type.contains("elementary") { return "elementary" }
        }
        
        // Check name patterns
        let name = school.name.lowercased()
        if name.contains("high school") || name.contains("hs") {
            return "high"
        } else if name.contains("middle school") || name.contains("ms") {
            return "middle"
        } else if name.contains("elementary") {
            return "elementary"
        }
        
        // Default to high if unclear
        return nil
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

// MARK: - Notification Extensions

extension Notification.Name {
    static let scheduleSelectionChanged = Notification.Name("scheduleSelectionChanged")
}

// MARK: - Calendar Service Integration

extension ConsolidatedScheduleManager {
    func getTodayScheduleType() -> String {
        // Try to get from calendar service first
//        if let calendarService = OptimizedCalendarService.shared,
//           let todayEvent = calendarService.getTodayEvent() {
//            return todayEvent.scheduleType
//        }
        
        // Fall back to automatic detection
        return getAutomaticScheduleType()
    }
    
    func isSpecialScheduleDay() -> Bool {
//        if let calendarService = OptimizedCalendarService.shared,
//           let todayEvent = calendarService.getTodayEvent() {
//            return todayEvent.scheduleType != "regular"
//        }
        return false
    }
}
