// OptimizedCalendarService.swift
// Updated with improved calendar loading and validation logic

import Foundation

class OptimizedCalendarService {
    private var calendarData: CalendarData?
    private var districtId: String
    
    init(districtId: String) {
        self.districtId = districtId
        loadCalendar()
    }
    
    // MARK: - Calendar Loading
    
    private func loadCalendar() {
        guard let calendarFile = findCalendarFile(for: districtId) else {
            print("No calendar data found for district: \(districtId)")
            return
        }
        
        guard let url = Bundle.main.url(forResource: calendarFile, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let calendar = try? JSONDecoder().decode(CalendarData.self, from: data) else {
            print("Failed to load calendar file: \(calendarFile)")
            return
        }
        
        // Validate calendar applies to current date using JSON properties
        if !isCalendarValidForCurrentDate(calendar) {
            print("Calendar \(calendarFile) is not valid for current date - continuing anyway")
            // Note: Continue loading even if not valid, for development/testing
        }
        
        self.calendarData = calendar
    }
    
    // MARK: - Calendar File Discovery
    
    private func findCalendarFile(for districtId: String) -> String? {
        guard let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) else {
            return nil
        }
        
        // Find calendar files for this district (no state-specific logic)
        let calendarFiles = urls.compactMap { url -> String? in
            let fileName = url.deletingPathExtension().lastPathComponent
            
            // Must start with "calendar_" and contain the district ID
            guard fileName.hasPrefix("calendar_") && fileName.contains(districtId) else {
                return nil
            }
            
            return fileName
        }
        
        // Return the first matching calendar file
        return calendarFiles.first
    }
    
    // MARK: - Calendar Validation
    
    private func isCalendarValidForCurrentDate(_ calendar: CalendarData) -> Bool {
        // Properties are required, so no need to check for nil
        let firstDay = calendar.firstDay
        let lastDay = calendar.lastDay
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        guard let startDate = dateFormatter.date(from: firstDay),
              let endDate = dateFormatter.date(from: lastDay) else {
            print("Invalid date format in calendar firstDay/lastDay: \(firstDay) / \(lastDay)")
            return false
        }
        
        let currentDate = Date()
        let currentYear = Calendar.current.component(.year, from: currentDate)
        let startYear = Calendar.current.component(.year, from: startDate)
        
        // Rule 1: Prevent calendars that are too far in the future
        // Calendar should only be valid if: startYear <= currentYear < startYear + 2
        if currentYear < startYear || currentYear >= startYear + 2 {
            print("Calendar year range (\(startYear)) is not appropriate for current year (\(currentYear))")
            return false
        }
        
        // Rule 2: Calendar validation logic
        // - During school year: currentDate must be within [startDate, endDate]
        // - After school year ends: next year's calendar becomes valid immediately
        let isValid = if currentDate <= endDate {
            // We're before or on the last day - validate normally
            currentDate >= startDate && currentDate <= endDate
        } else {
            // We're after the last day - this calendar is valid if it's the NEXT school year
            // (i.e., current date > previous school year's end, and this is the next year)
            startYear > Calendar.current.component(.year, from: endDate)
        }
        
        if !isValid {
            print("Current date \(dateFormatter.string(from: currentDate)) is not valid for calendar \(firstDay) to \(lastDay)")
        }
        
        return isValid
    }
    
    // MARK: - Public Interface
    
    /// Get the schedule key for a given date based on calendar events
    func getScheduleKey(for date: Date) -> String? {
        guard let calendar = calendarData else { 
            return nil // No calendar data, let calling code use default
        }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateString = formatter.string(from: date)
        
        // Use the clean getEvents method (no ambiguity)
        let calendarEvents = calendar.getEvents()
        
        // Check for specific events on this date
        if let event = calendarEvents.first(where: { $0.date == dateString }) {
            // First check for explicit schedule override
            if let override = event.scheduleOverride {
                return override
            }
            
            // Map event types to schedule keys
            switch event.type {
            case "lateStart", "late_start":
                return "lateStart"
            case "assembly":
                return "assembly"
            case "halfDay", "half_day", "earlyRelease", "early_release":
                return "halfDay"
            case "testing":
                return "testing"
            case "improvement":
                return "improvement"
            case "institute", "conference", "nonAttendance":
                return nil // No school
            case "holiday", "break", "winterBreak", "springBreak":
                return nil // No school
            default:
                break
            }
        }
        
        // No specific override found - use default schedule determination
        return nil
    }
    
    /// Get events for a specific date
    func getEvents(for date: Date) -> [CalendarEvent] {
        guard let calendar = calendarData else { return [] }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateString = formatter.string(from: date)
        
        return calendar.getEvents().filter { $0.date == dateString }
    }
    
    /// Get all events in the calendar
    func getAllEvents() -> [CalendarEvent] {
        guard let calendar = calendarData else { return [] }
        return calendar.getEvents()
    }
    
    /// Check if calendar data is loaded
    var hasCalendarData: Bool {
        return calendarData != nil
    }
    
    /// Get the school year string
    var schoolYear: String? {
        return calendarData?.schoolYear
    }
    
    /// Get the first and last day of school
    var schoolYearRange: (firstDay: String, lastDay: String)? {
        guard let calendar = calendarData else { return nil }
        return (calendar.firstDay, calendar.lastDay)
    }
}
