// TeachingClassModel.swift
// Represents an academic class section (may span multiple periods)

import Foundation

struct TeachingClass: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String                    // "Algebra", "Class 1", etc.
    var constituentPeriods: [String]    // ["4", "6"] or ["7", "8"] or ["1"]
    var linkedId: String?               // Links split classes: "4-6", "7-8"
    var locationId: String
    var roomNumber: String?
    
    // Future expansion points
    // var students: [Student]?
    // var assignments: [Assignment]?
    // var materials: [ClassMaterial]?
    
    // MARK: - Initializer
    
    init(
            id: UUID = UUID(),
            name: String,
            constituentPeriods: [String],
            linkedId: String? = nil,
            locationId: String,
            roomNumber: String? = nil
        ) {
            self.id = id
            self.name = name
            self.constituentPeriods = constituentPeriods
            self.linkedId = linkedId
            self.locationId = locationId
            self.roomNumber = roomNumber
        }
    
    // MARK: - Computed Properties
    
    /// Whether this class spans non-adjacent periods (has lunch in the middle)
    var isNonAdjacent: Bool {
        guard constituentPeriods.count == 2,
              let first = Int(constituentPeriods[0]),
              let second = Int(constituentPeriods[1]) else {
            return false
        }
        return abs(second - first) > 1
    }
    
    /// Display name showing which periods this class occurs
    var periodDisplayName: String {
        if constituentPeriods.count == 1 {
            return "Period \(constituentPeriods[0])"
        } else {
            return "Periods \(constituentPeriods.joined(separator: "/"))"
        }
    }
    
    /// Check if a specific period ID is part of this class
    func includesPeriod(_ periodId: String) -> Bool {
        return constituentPeriods.contains(periodId)
    }
}
