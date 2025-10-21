// UserPeriodModel.swift
// New data model for user-customized period settings

import Foundation

// MARK: - User Period Data Model

struct UserPeriod: Codable, Identifiable, Equatable {
    let id: String              // Same as periodId for Identifiable
    let periodId: String        // "1", "2", "0", etc.
    var isAssigned: Bool        // false = unpaid/outside workday
    var locationId: String?     // school/campus assignment ("west_campus", "unassigned", etc.)
    var className: String?     // "AP Chemistry" (future feature)
    var roomNumber: String?     // "Room 205" (future feature)
    var notes: String?          // "Prep period" (future feature)
    var classSectionId: UUID?
    
    // MARK: - Initializers
    
    init(periodId: String, isAssigned: Bool = true, locationId: String? = nil) {
        self.id = periodId
        self.periodId = periodId
        self.isAssigned = isAssigned
        self.locationId = locationId
        self.className = nil
        self.roomNumber = nil
        self.notes = nil
    }
    
    // MARK: - Computed Properties
    
    /// Backward compatibility with old PeriodAssignment system
    var assignment: String {
        if !isAssigned { return "false" }
        return locationId ?? "unassigned"
    }
    
    /// Display name for the period (uses custom class name if available)
    func displayName(fallback: String) -> String {
        return className ?? fallback
    }
    
    /// Location for display purposes
    var locationDisplayName: String? {
        guard isAssigned else { return nil }
        
        switch locationId {
        case "false", nil:
            return nil
        case "unassigned":
            return "Unassigned"
        default:
            return locationId  // Will be mapped to actual names later
        }
    }
    
    // MARK: - Factory Methods
    
    /// Create a UserPeriod for an optional period (defaults to unassigned)
    static func optionalPeriod(periodId: String) -> UserPeriod {
        return UserPeriod(periodId: periodId, isAssigned: false, locationId: nil)
    }
    
    /// Create a UserPeriod for a regular period with default location
    static func regularPeriod(periodId: String, defaultLocationId: String) -> UserPeriod {
        return UserPeriod(periodId: periodId, isAssigned: true, locationId: defaultLocationId)
    }
}

// MARK: - UserPeriod Extensions

extension UserPeriod {
    /// Update assignment status and location
    mutating func updateAssignment(isAssigned: Bool, locationId: String? = nil) {
        self.isAssigned = isAssigned
        if isAssigned {
            self.locationId = locationId
        } else {
            self.locationId = nil
        }
    }
    
    /// Update location while keeping assigned status
    mutating func updateLocation(_ locationId: String) {
        if isAssigned {
            self.locationId = locationId
        }
    }
    
    /// Update class information (future feature)
    mutating func updateClassInfo(className: String?, roomNumber: String?) {
        self.className = className
        self.roomNumber = roomNumber
    }
    
    /// Add notes to the period
    mutating func updateNotes(_ notes: String?) {
        self.notes = notes
    }
}
