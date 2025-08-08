//
//  BellScheduleModels.swift
//  Shared between Watch and Phone apps
//
//  Place this file in a shared group between both targets
//

import Foundation

// MARK: - Data Models

struct BellScheduleSettings: Codable {
    var state: String
    var district: String
    var school: String
    var wednesdayLunch: String
    var thursdayLunch: String
    
    // Convert to dictionary for WatchConnectivity
    var dictionary: [String: Any] {
        return [
            "state": state,
            "district": district,
            "school": school,
            "wednesdayLunch": wednesdayLunch,
            "thursdayLunch": thursdayLunch
        ]
    }
    
    // Create from dictionary received via WatchConnectivity
    init?(from dictionary: [String: Any]) {
        guard let state = dictionary["state"] as? String,
              let district = dictionary["district"] as? String,
              let school = dictionary["school"] as? String,
              let wednesdayLunch = dictionary["wednesdayLunch"] as? String,
              let thursdayLunch = dictionary["thursdayLunch"] as? String else {
            return nil
        }
        
        self.state = state
        self.district = district
        self.school = school
        self.wednesdayLunch = wednesdayLunch
        self.thursdayLunch = thursdayLunch
    }
    
    init(state: String = "", district: String = "", school: String = "",
         wednesdayLunch: String = "7A", thursdayLunch: String = "8A") {
        self.state = state
        self.district = district
        self.school = school
        self.wednesdayLunch = wednesdayLunch
        self.thursdayLunch = thursdayLunch
    }
}

struct TestingSettings: Codable {
    var enabled: Bool
    var day: Int?  // 1=Sunday, 2=Monday, etc.
    var hour: Int? // 24-hour format
    
    // Convert to dictionary for WatchConnectivity
    var dictionary: [String: Any] {
        var dict: [String: Any] = ["enabled": enabled]
        if let day = day {
            dict["day"] = day
        }
        if let hour = hour {
            dict["hour"] = hour
        }
        return dict
    }
    
    // Create from dictionary received via WatchConnectivity
    init?(from dictionary: [String: Any]) {
        guard let enabled = dictionary["enabled"] as? Bool else {
            return nil
        }
        
        self.enabled = enabled
        self.day = dictionary["day"] as? Int
        self.hour = dictionary["hour"] as? Int
    }
    
    init(enabled: Bool = false, day: Int? = nil, hour: Int? = nil) {
        self.enabled = enabled
        self.day = day
        self.hour = hour
    }
}

// MARK: - UserDefaults Keys

struct UserDefaultsKeys {
    static let bellScheduleSettings = "bellScheduleSettings"
    static let testingSettings = "testingSettings"
    static let hasCompletedSetup = "hasCompletedSetup"
}
