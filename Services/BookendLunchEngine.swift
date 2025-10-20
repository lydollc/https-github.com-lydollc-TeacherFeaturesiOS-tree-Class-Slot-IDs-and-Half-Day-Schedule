// BookendLunchEngine.swift
// Lunch at start or end of period only (St. Charles MS, Spring Hill MS)

import Foundation

class BookendLunchEngine: LunchEngine {
    func generateSchedule(baseSchedule: [BellPeriod], userChoice: String, districtId: String) -> [BellPeriod] {
        // TODO: Implement bookend lunch logic
        print("BookendLunchEngine: Not implemented yet, returning original schedule")
        return baseSchedule
    }
    
    func getLunchOptions(districtId: String, schoolLevel: String?) -> [LunchOption] {
        return [
            LunchOption(id: "start", displayName: "Early Lunch", description: "Lunch at start of period", startTime: "11:00", endTime: "11:25"),
            LunchOption(id: "end", displayName: "Late Lunch", description: "Lunch at end of period", startTime: "11:25", endTime: "11:50")
        ]
    }
    
    func validateChoice(_ choice: String, districtId: String, schoolLevel: String?) -> Bool {
        return ["start", "end"].contains(choice)
    }
}
