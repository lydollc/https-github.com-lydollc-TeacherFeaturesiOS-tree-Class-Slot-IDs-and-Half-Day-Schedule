//Dummy change
// SimplePeriodExtension.swift
// Extension to add displayPeriod method to SimplePeriod

import Foundation

extension SimplePeriod {
    // Convert SimplePeriod to DisplayPeriod for UI presentation
    func displayPeriod(userLunchChoice: String?) -> DisplayPeriod {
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
