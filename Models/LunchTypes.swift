// LunchTypes.swift
// NEW FILE: Create this in your Models folder
// Shared types for the multi-group lunch selection system

import Foundation

// MARK: - Lunch Group

struct LunchGroup: Identifiable, Hashable {
    let id: String  // lunchGroupId (e.g., "standard", "odd_block", "even_block")
    var scheduleNames: [String]  // Display names (e.g., ["Raider Hour", "PLC Day"])
    var scheduleKeys: [String]   // Schedule keys for lookup
    let lunchOptions: [LunchOption]
    
    var displayName: String {
        // For UI: "Raider Hour / PLC Day" or just "Odd Block Day"
        return scheduleNames.joined(separator: " / ")
    }
}

// MARK: - Lunch Option
// Note: This matches the existing LunchOption in LunchEngine.swift
// but is simplified for the multi-group selection UI

struct LunchOption: Identifiable, Hashable {
    let id: String  // period id like "6" or "7B"
    let displayName: String  // "Period 6" or "7B - Lunch Middle"
    let description: String  // Additional description
    let startTime: String
    let endTime: String
    
    // Convenience initializer for creating from BellPeriod
    init(id: String, displayName: String, description: String = "", startTime: String, endTime: String) {
        self.id = id
        self.displayName = displayName
        self.description = description
        self.startTime = startTime
        self.endTime = endTime
    }
}