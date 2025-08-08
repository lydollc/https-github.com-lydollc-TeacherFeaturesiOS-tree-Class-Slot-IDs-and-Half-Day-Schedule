// TimezoneManager.swift
// Manages timezone overrides for testing and cross-timezone usage

import Foundation
import Combine

class TimezoneManager: ObservableObject {
    static let shared = TimezoneManager()
    
    @Published var isTimezoneOverrideEnabled = false
    @Published var overrideTimezone: TimeZone = TimeZone.current
    
    // Common US timezones for quick selection
    let commonTimezones = [
        TimeZone(identifier: "America/New_York")!,     // EDT/EST
        TimeZone(identifier: "America/Chicago")!,      // CDT/CST
        TimeZone(identifier: "America/Denver")!,       // MDT/MST
        TimeZone(identifier: "America/Los_Angeles")!,  // PDT/PST
    ]
    
    private init() {
        // Check if we have a saved timezone preference
        if let savedTimezoneId = UserDefaults.standard.string(forKey: "overrideTimezoneId"),
           let timezone = TimeZone(identifier: savedTimezoneId) {
            self.overrideTimezone = timezone
            self.isTimezoneOverrideEnabled = UserDefaults.standard.bool(forKey: "isTimezoneOverrideEnabled")
        }
    }
    
    /// Get the current active timezone (override or system)
    var activeTimezone: TimeZone {
        isTimezoneOverrideEnabled ? overrideTimezone : TimeZone.current
    }
    
    /// Enable timezone override with a specific timezone
    func setTimezoneOverride(_ timezone: TimeZone) {
        overrideTimezone = timezone
        isTimezoneOverrideEnabled = true
        saveSettings()
    }
    
    /// Disable timezone override and use system timezone
    func disableTimezoneOverride() {
        isTimezoneOverrideEnabled = false
        saveSettings()
    }
    
    /// Get current time in the active timezone
    func getCurrentTime() -> Date {
        // Date() is already in UTC internally
        // The timezone only affects display/calculation
        return Date()
    }
    
    /// Get current time components in the active timezone
    func getCurrentTimeComponents() -> DateComponents {
        let calendar = Calendar.current
        var adjustedCalendar = calendar
        adjustedCalendar.timeZone = activeTimezone
        return adjustedCalendar.dateComponents([.hour, .minute, .second], from: Date())
    }
    
    /// Convert a time string (HH:mm) to minutes since midnight in active timezone
    func timeStringToMinutesInActiveTimezone(_ timeString: String) -> Int? {
        let components = timeString.split(separator: ":")
        guard components.count == 2,
              let hours = Int(components[0]),
              let minutes = Int(components[1]) else {
            return nil
        }
        return hours * 60 + minutes
    }
    
    /// Get current minutes since midnight in active timezone
    func getCurrentMinutesSinceMidnight() -> Int {
        let components = getCurrentTimeComponents()
        let hours = components.hour ?? 0
        let minutes = components.minute ?? 0
        return hours * 60 + minutes
    }
    
    /// Save timezone settings to UserDefaults
    private func saveSettings() {
        UserDefaults.standard.set(overrideTimezone.identifier, forKey: "overrideTimezoneId")
        UserDefaults.standard.set(isTimezoneOverrideEnabled, forKey: "isTimezoneOverrideEnabled")
    }
    
    /// Get display name for a timezone
    func displayName(for timezone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timezone
        formatter.dateFormat = "zzz"
        
        let abbreviation = formatter.string(from: Date())
        
        switch timezone.identifier {
        case "America/New_York": return "Eastern (\(abbreviation))"
        case "America/Chicago": return "Central (\(abbreviation))"
        case "America/Denver": return "Mountain (\(abbreviation))"
        case "America/Los_Angeles": return "Pacific (\(abbreviation))"
        default: return timezone.identifier
        }
    }
}
