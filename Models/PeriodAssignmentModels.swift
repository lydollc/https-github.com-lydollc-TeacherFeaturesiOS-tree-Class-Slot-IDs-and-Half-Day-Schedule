// PeriodAssignmentModels.swift
// Data models for period assignment functionality

import Foundation
import Combine

// MARK: - Period Assignment Data Model

struct PeriodAssignment: Codable, Equatable {
    let periodId: String
    var assignment: String // "false" = unchecked, school/campus name = assigned location, "unassigned" = checked but no specific location
    
    init(periodId: String, assignment: String = "unassigned") {
        self.periodId = periodId
        self.assignment = assignment
    }
    
    var isAssigned: Bool {
        return assignment != "false"
    }
    
    var location: String? {
        return isAssigned ? assignment : nil
    }
}

// MARK: - Assignment Context

struct AssignmentContext {
    let availableLocations: [AssignmentLocation]
    let periods: [BellPeriod]
    let isMultiLocation: Bool
    
    // Simplified assignment mode based on location count
    var assignmentMode: AssignmentMode {
        return isMultiLocation ? .locationAssignment : .periodSelection
    }
    
    enum AssignmentMode {
        case periodSelection     // Single location: just check/uncheck periods
        case locationAssignment  // Multiple locations: assign periods to campuses
    }
}

struct AssignmentLocation {
    let id: String
    let displayName: String
    let abbreviation: String?
    
    static let unassigned = AssignmentLocation(
        id: "unassigned",
        displayName: "Unassigned",
        abbreviation: nil
    )
}

// MARK: - Simplified Assignment Context Builder

extension AssignmentContext {
    static func build(
        selectedSchools: [School],
        currentSchedule: BellSchedule?
    ) -> AssignmentContext? {
        guard let schedule = currentSchedule else { return nil }
        
        let periods = BellScheduleService.shared.getDisplayPeriodsForPeriodSelection()
        let schoolDataService = SchoolDataService.shared
        
        // Use the central multi-location flag
        let isMultiLocation = schoolDataService.isMultiLocation
        
        let availableLocations: [AssignmentLocation]
        if isMultiLocation {
            // Multiple locations: show all selected campuses plus unassigned option
            availableLocations = schoolDataService.selectedCampuses.map { campus in
                AssignmentLocation(
                    id: campus.id,
                    displayName: campus.effectiveDisplayName,
                    abbreviation: campus.effectiveAbbreviation
                )
            } + [AssignmentLocation.unassigned]
        } else {
            // Single location: no location picker needed
            availableLocations = []
        }
        
        return AssignmentContext(
            availableLocations: availableLocations,
            periods: periods,
            isMultiLocation: isMultiLocation
        )
    }
}
