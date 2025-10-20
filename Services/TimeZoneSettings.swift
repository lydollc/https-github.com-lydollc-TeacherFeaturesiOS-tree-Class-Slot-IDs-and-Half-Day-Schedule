// TimeZoneSettings.swift
// Timezone management for the app

import Foundation
import SwiftUI
import Combine

class TimeZoneSettings: ObservableObject {
    static let shared = TimeZoneSettings()
    
    @Published var displayTimeZone: TimeZone {
        didSet {
            UserDefaults.standard.set(displayTimeZone.identifier, forKey: "selectedDisplayTimeZone")
        }
    }
    
    // School timezone is determined by the school's location
    @Published private(set) var schoolTimeZone: TimeZone = TimeZone(identifier: "America/Chicago")!
    
    var isShowingLocalTime: Bool {
        return displayTimeZone.identifier == schoolTimeZone.identifier
    }
    
    var timeZoneAbbreviation: String {
        return displayTimeZone.abbreviation() ?? "Local"
    }
    
    //This is a dummy change
    
    private init() {
        // Load saved display timezone or use system default
        if let savedTimeZone = UserDefaults.standard.string(forKey: "selectedDisplayTimeZone"),
           let timeZone = TimeZone(identifier: savedTimeZone) {
            self.displayTimeZone = timeZone
        } else {
            self.displayTimeZone = TimeZone.current
        }
    }
    
    // Update school timezone based on district/school selection
    func updateSchoolTimeZone(for districtId: String) {
        // Map districts to their timezones
        let districtTimeZones: [String: String] = [
            "il_westchicago_94": "America/Chicago",
            "il_glenbard_87": "America/Chicago",
            "il_lyons_204": "America/Chicago",
            "il_stcharles_303": "America/Chicago",
            "ks_springhill_230": "America/Chicago"  // Kansas is also Central Time
        ]
        
        if let timezoneId = districtTimeZones[districtId],
           let timezone = TimeZone(identifier: timezoneId) {
            schoolTimeZone = timezone
        }
    }
    
    // Available US timezones for user selection
    static let usTimeZones: [(name: String, identifier: String)] = [
        ("Eastern Time", "America/New_York"),
        ("Central Time", "America/Chicago"),
        ("Mountain Time", "America/Denver"),
        ("Pacific Time", "America/Los_Angeles"),
        ("Alaska Time", "America/Anchorage"),
        ("Hawaii Time", "Pacific/Honolulu")
    ]
}

// MARK: - Date Extension for Timezone Operations

extension Date {
    /// Get date components in a specific timezone
    func components(in timeZone: TimeZone) -> DateComponents {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        return calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .weekday], from: self)
    }
    
    /// Get time in seconds since midnight for a specific timezone
    func secondsSinceMidnight(in timeZone: TimeZone) -> Int {
        let components = self.components(in: timeZone)
        return (components.hour ?? 0) * 3600 + 
               (components.minute ?? 0) * 60 + 
               (components.second ?? 0)
    }
}

// Note: Call TimeUtilities methods as static methods
// Example: TimeUtilities.formatTime24ToTime12("14:30")
