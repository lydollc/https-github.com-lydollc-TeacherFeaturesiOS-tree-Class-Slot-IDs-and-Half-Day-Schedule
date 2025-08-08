// CompressionLunchEngine.swift  
// Multiple periods compress into blocks (West Chicago)

import Foundation

class CompressionLunchEngine: LunchEngine {
    func generateSchedule(baseSchedule: [BellPeriod], userChoice: String, districtId: String) -> [BellPeriod] {
        // TODO: Implement compression lunch logic
        print("CompressionLunchEngine: Not implemented yet, returning original schedule")
        return baseSchedule
    }
    
    func getLunchOptions(districtId: String, schoolLevel: String?) -> [LunchOption] {
        guard let config = LunchConfigurationLoader.loadConfig(for: districtId, schoolLevel: schoolLevel),
              let affectedPeriods = config.getStringArray("affectedPeriods") else {
            return []
        }
        
        return affectedPeriods.map { periodId in
            LunchOption(
                id: periodId,
                displayName: "Period \(periodId) Lunch",
                description: "Lunch during compressed period \(periodId)"
            )
        }
    }
    
    func validateChoice(_ choice: String, districtId: String, schoolLevel: String?) -> Bool {
        let options = getLunchOptions(districtId: districtId, schoolLevel: schoolLevel)
        return options.contains { $0.id == choice }
    }
}
