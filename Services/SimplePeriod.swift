// SimplePeriod.swift
// Simple model to work with array-based period data
// Note: This is for general period handling, not specific to SimpleBellSchedule

import Foundation

// This struct is for general period handling in the app
struct SimplePeriod: Identifiable {
    let id: String
    let displayName: String
    let startTime: String
    let endTime: String
    let isOptional: Bool
    let isLunchEligible: Bool
    
    // Parse from array format: ["id", "name", "start", "end", {options}]
    init(from array: [Any]) {
        self.id = array[0] as? String ?? ""
        self.displayName = array[1] as? String ?? ""
        self.startTime = array[2] as? String ?? ""
        self.endTime = array[3] as? String ?? ""
        
        // Parse options if present
        if array.count > 4, let options = array[4] as? [String: Any] {
            self.isOptional = options["optional"] as? Bool ?? false
            self.isLunchEligible = options["lunch"] as? Bool ?? false
        } else {
            self.isOptional = false
            self.isLunchEligible = false
        }
    }
    
    // For display with lunch selection - renamed to avoid conflicts
    func toSimpleDisplay(userLunchChoice: String?) -> DisplayPeriod {
        var displayName = self.displayName
        var isLunch = false
        
        // If this is the user's lunch period, show it as lunch
        if let lunchChoice = userLunchChoice,
           isLunchEligible && id == lunchChoice {
            displayName = "Lunch"
            isLunch = true
        }
        
        return DisplayPeriod(
            id: id,
            displayName: displayName,
            startTime: startTime,
            endTime: endTime,
            isLunch: isLunch,
            isOptional: isOptional
        )
    }
}
