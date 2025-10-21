//
//  SelectionProgressLogger.swift
//  TeacherFeaturesiPhone
//
//  Created by Brendan McCormack on 10/19/25.
//


// SelectionProgressLogger.swift
// Simplified approach: Only show dashboard when setup is actually complete

import Foundation

class SelectionProgressLogger {
    static let shared = SelectionProgressLogger()
    
    private init() {}
    
    // MARK: - District Selection
    
    func logDistrictSelection(_ districtId: String, isAutomatic: Bool = false) {
        if isAutomatic {
            print("ðŸ¤– AUTO-DETECTED: District \(districtId)")
        } else {
            print("ðŸ‘¤ USER ACTION: Selected district \(districtId)")
        }
        print(String(repeating: "=", count: 60))
    }
    
    // MARK: - School Selection
    
    // In SelectionProgressLogger.swift
    // Replace the logSchoolSelection method with this:

    func logSchoolSelection(_ schools: [School], isAutomatic: Bool) {
        logSelectionContext(
            isAutomatic: isAutomatic,
            automaticReason: "single school district",
            manualAction: "Selected schools: [\"\(schools.map { $0.name }.joined(separator: "\", \""))\"]"
        )
    }
    
    // MARK: - Campus Assignment
    
    func logCampusAssignment(isAutomatic: Bool) {
        logSelectionContext(
            isAutomatic: isAutomatic,
            automaticReason: "single campus school",
            manualAction: "Selected campus"
        )
    }
    
    // MARK: - Helper Methods
    
    private func logSelectionContext(isAutomatic: Bool, automaticReason: String, manualAction: String) {
        if isAutomatic {
            print("ðŸ¤– AUTO-ASSIGNED: \(automaticReason.capitalized)")
        } else {
            print("ðŸ‘¤ USER ACTION: \(manualAction)")
        }
    }
    
    private func hasOptionalPeriods() -> Bool {
        guard let schedule = BellScheduleService.shared.currentBellSchedule,
              let optionalPeriods = schedule.optionalPeriods,
              !optionalPeriods.isEmpty else {
            return false
        }
        return true
    }
    
    private func getOptionalPeriodName() -> String {
        guard let schedule = BellScheduleService.shared.currentBellSchedule,
              let optionalPeriods = schedule.optionalPeriods,
              let firstOptionalId = optionalPeriods.first else {
            return "optional period"
        }
        
        let periods = schedule.getPeriods()
        if let optionalPeriod = periods.first(where: { $0.id == firstOptionalId }) {
            return optionalPeriod.displayName
        }
        
        return "optional period"
    }
}
