//Dummy change
// TimeUtilities.swift
// Time formatting and conversion utilities

import Foundation
import Combine

class TimeUtilities {
    
    // Convert 24-hour time string to 12-hour format
    static func formatTime24ToTime12(_ time24: String) -> String {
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
    
    // Convert time string to minutes since midnight
    static func timeStringToMinutes(_ time: String) -> Int? {
        let components = time.split(separator: ":")
        guard components.count == 2,
              let hours = Int(components[0]),
              let minutes = Int(components[1]) else {
            return nil
        }
        return hours * 60 + minutes
    }
    
    // Convert time string to seconds since midnight
    static func timeStringToSeconds(_ time: String) -> Int? {
        guard let minutes = timeStringToMinutes(time) else { return nil }
        return minutes * 60
    }
    
    // Format time for display with optional timezone
    static func formatTimeForDisplay(_ scheduleTime: String) -> String {
        return formatTime24ToTime12(scheduleTime)
    }
    
    // Format time with timezone indicator if conversion is active
    static func formatTimeWithZoneIndicator(_ scheduleTime: String) -> String {
        let formattedTime = formatTimeForDisplay(scheduleTime)
        
        if !TimeZoneSettings.shared.isShowingLocalTime {
            let abbreviation = TimeZoneSettings.shared.timeZoneAbbreviation
            return "\(formattedTime) \(abbreviation)"
        }
        
        return formattedTime
    }
    
    // Convert schedule time for display in user's selected timezone
    static func convertScheduleTimeForDisplay(_ scheduleTime: String,
                                            from schoolTimeZone: TimeZone,
                                            to displayTimeZone: TimeZone,
                                            on date: Date = Date()) -> String {
        // If timezones match, return original formatted time
        if schoolTimeZone.identifier == displayTimeZone.identifier {
            return formatTime24ToTime12(scheduleTime)
        }
        
        // Parse the schedule time
        let components = scheduleTime.split(separator: ":")
        guard components.count == 2,
              let hour = Int(components[0]),
              let minute = Int(components[1]) else {
            return formatTime24ToTime12(scheduleTime)
        }
        
        // Create date in school timezone
        var schoolCalendar = Calendar.current
        schoolCalendar.timeZone = schoolTimeZone
        
        // Get today's date in school timezone and set the time
        let todayComponents = schoolCalendar.dateComponents([.year, .month, .day], from: date)
        var fullComponents = DateComponents()
        fullComponents.year = todayComponents.year
        fullComponents.month = todayComponents.month
        fullComponents.day = todayComponents.day
        fullComponents.hour = hour
        fullComponents.minute = minute
        fullComponents.second = 0
        fullComponents.timeZone = schoolTimeZone
        
        guard let schoolDate = schoolCalendar.date(from: fullComponents) else {
            return formatTime24ToTime12(scheduleTime)
        }
        
        // Convert to display timezone
        let formatter = DateFormatter()
        formatter.timeZone = displayTimeZone
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: schoolDate)
    }
}
