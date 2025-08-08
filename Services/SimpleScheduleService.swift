// SimpleScheduleService.swift
// Streamlined service that works with the new JSON structure

import Foundation
import SwiftUI

class SimpleScheduleService: ObservableObject {
    static let shared = SimpleScheduleService()
    
    @Published var displayPeriods: [DisplayPeriod] = []
    @Published var currentScheduleName: String = "Schedule"
    @Published var currentSchool: School?
    
    // User preferences
    @AppStorage("userLunchPeriod") var userLunchPeriod: String = ""
    @AppStorage("selectedDistrictId") var selectedDistrictId: String = ""
    @AppStorage("selectedSchoolId") var selectedSchoolId: String = ""
    @AppStorage("manualScheduleOverride") var manualScheduleOverride: String? = nil
    
    // Loaded data
    private var districtData: DistrictData?
    private var calendarData: CalendarData?
    private var currentSchedule: BellSchedule?
    
    private init() {
        loadDistrict()
    }
    
    // MARK: - Data Loading
    
    func loadDistrict() {
        // Find and load first available district if none selected
        if selectedDistrictId.isEmpty {
            if let url = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil)?.first(where: { 
                !$0.lastPathComponent.contains("calendar") && 
                !$0.lastPathComponent.contains("index") 
            }) {
                selectedDistrictId = url.deletingPathExtension().lastPathComponent
            }
        }
        
        // Load district JSON
        guard let url = Bundle.main.url(forResource: selectedDistrictId, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let district = try? JSONDecoder().decode(SimpleDistrictData.self, from: data) else {
            print("Failed to load district: \(selectedDistrictId)")
            return
        }
        
        self.districtData = district
        
        // Auto-select school if only one
        let allSchools = district.schools.allSchools
        if allSchools.count == 1 {
            self.currentSchool = allSchools[0]
            self.selectedSchoolId = allSchools[0].id
        }
        
        // Load calendar
        loadCalendar()
        
        // Update display
        updateSchedule()
    }
    
    private func loadCalendar() {
        // Find matching calendar file
        let calendarName = "calendar_\(selectedDistrictId)_2025_2026"
        
        guard let url = Bundle.main.url(forResource: calendarName, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let calendar = try? JSONDecoder().decode(CalendarData.self, from: data) else {
            print("No calendar found for \(selectedDistrictId)")
            return
        }
        
        self.calendarData = calendar
    }
    
    // MARK: - Schedule Determination
    
    func updateSchedule() {
        guard let district = districtData,
              let school = currentSchool else { return }
        
        // Determine which schedule to use
        let scheduleKey = determineScheduleKey()
        
        // Find the schedule
        guard let schedule = district.bellSchedules[scheduleKey],
              schedule.appliesTo.contains(school.id) else {
            print("Schedule \(scheduleKey) doesn't apply to school \(school.id)")
            return
        }
        
        self.currentSchedule = schedule
        self.currentScheduleName = schedule.name
        
        // Convert periods to display format
        let periods = schedule.getPeriods()
        
        // Apply lunch selection and combine adjacent periods
        displayPeriods = processPeriodsForDisplay(periods)
    }
    
    private func determineScheduleKey() -> String {
        // Manual override first
        if let override = manualScheduleOverride {
            return override
        }
        
        // Check calendar for today
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: Date())
        
        if let event = calendarData?.events.first(where: { $0.date == today }) {
            // Explicit override in event
            if let override = event.scheduleOverride {
                return override
            }
            
            // Map event type to schedule
            switch event.type {
            case "lateStart", "late_start":
                return "lateStart"
            case "assembly":
                return "assembly"
            case "halfDay", "half_day":
                return "halfDay"
            default:
                break
            }
        }
        
        // Default to primary schedule
        if let primarySchedule = districtData?.bellSchedules.first(where: { $0.value.isPrimary == true }) {
            return primarySchedule.key
        }
        
        return "regular"
    }
    
    private func processPeriodsForDisplay(_ periods: [SimplePeriod]) -> [DisplayPeriod] {
        var result: [DisplayPeriod] = []
        var skipNext = false
        
        for (index, period) in periods.enumerated() {
            if skipNext {
                skipNext = false
                continue
            }
            
            // Check if this is a lunch-eligible period
            if period.isLunchEligible {
                // Check if user selected this period for lunch
                if period.id == userLunchPeriod {
                    result.append(period.displayPeriod(userLunchChoice: userLunchPeriod))
                } else {
                    // Check if we should combine with next period
                    if index < periods.count - 1 {
                        let nextPeriod = periods[index + 1]
                        if nextPeriod.isLunchEligible && nextPeriod.id != userLunchPeriod {
                            // Combine adjacent non-lunch periods
                            result.append(DisplayPeriod(
                                id: "\(period.id)-\(nextPeriod.id)",
                                displayName: "Periods \(period.id)-\(nextPeriod.id)",
                                startTime: period.startTime,
                                endTime: nextPeriod.endTime,
                                isLunch: false,
                                isOptional: false
                            ))
                            skipNext = true
                        } else {
                            result.append(period.displayPeriod(userLunchChoice: nil))
                        }
                    } else {
                        result.append(period.displayPeriod(userLunchChoice: nil))
                    }
                }
            } else {
                // Non-lunch period, display as-is
                result.append(period.displayPeriod(userLunchChoice: nil))
            }
        }
        
        return result
    }
    
    // MARK: - User Actions
    
    func selectLunchPeriod(_ period: String) {
        userLunchPeriod = period
        updateSchedule()
    }
    
    func setManualSchedule(_ scheduleKey: String?) {
        manualScheduleOverride = scheduleKey
        updateSchedule()
    }
    
    // MARK: - Available Options
    
    func getAvailableLunchPeriods() -> [String] {
        guard let schedule = currentSchedule else { return [] }
        
        return schedule.getPeriods()
            .filter { $0.isLunchEligible }
            .map { $0.id }
    }
    
    func getAvailableSchedules() -> [(key: String, name: String)] {
        guard let district = districtData,
              let school = currentSchool else { return [] }
        
        return district.bellSchedules
            .filter { $0.value.appliesTo.contains(school.id) }
            .sorted { ($0.value.order ?? 999) < ($1.value.order ?? 999) }
            .map { (key: $0.key, name: $0.value.name) }
    }
}