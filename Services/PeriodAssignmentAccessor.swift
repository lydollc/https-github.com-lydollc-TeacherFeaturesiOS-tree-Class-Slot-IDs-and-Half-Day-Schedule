//
//  name.swift
//  TeacherFeaturesiPhone
//
//  Created by Brendan McCormack on 10/16/25.
//


// PeriodAssignmentAccessor.swift
// Convenience methods for other parts of the app to access period assignment data

import Foundation
import Combine

extension UserProfileService {
    
    // MARK: - Period Assignment Convenience Methods
    
    /// Check if the user is assigned to work during a specific period
    func isUserAssignedToPeriod(_ periodId: String) -> Bool {
        return currentProfile.periodAssignments.first { $0.periodId == periodId }?.isAssigned ?? false
    }
    
    /// Get the user's location assignment for a specific period
    func getUserLocationForPeriod(_ periodId: String) -> String? {
        let userPeriod = currentProfile.periodAssignments.first { $0.periodId == periodId }
        return userPeriod?.isAssigned == true ? userPeriod?.locationId : nil
    }
    
    /// Get all periods the user is assigned to work
    func getAssignedPeriods() -> [UserPeriod] {
        return currentProfile.periodAssignments.filter { $0.isAssigned }
    }
    
    /// Get display name for a period (custom class name or fallback to period ID)
    func getDisplayNameForPeriod(_ periodId: String, fallback: String) -> String {
        let userPeriod = currentProfile.periodAssignments.first { $0.periodId == periodId }
        return userPeriod?.className ?? fallback
    }
    
    /// Get location display name for a period
    func getLocationDisplayNameForPeriod(_ periodId: String) -> String? {
        guard let locationId = getUserLocationForPeriod(periodId) else { return nil }
        
        switch locationId {
        case "unassigned":
            return "Unassigned"
        default:
            // Map location ID to display name using SchoolDataService
            return getLocationDisplayName(for: locationId)
        }
    }
    
    // MARK: - Helper Methods
    
    private func getLocationDisplayName(for locationId: String) -> String {
        let schoolDataService = SchoolDataService.shared
        
        // Check if it's a school ID
        if let school = schoolDataService.selectedSchools.first(where: { $0.id == locationId }) {
            return school.abbreviation ?? school.name
        }
        
        // Check if it's a campus ID
        for school in schoolDataService.selectedSchools {
            if let campus = school.campuses?.first(where: { $0.id == locationId }) {
                return campus.shortName ?? campus.name
            }
        }
        
        // Fallback to the raw ID
        return locationId.capitalized
    }
}

// MARK: - ContentView Integration Helper

extension UserProfileService {
    
    /// Generate display periods filtered by user assignments
    /// This method helps ContentView show only periods the user is assigned to
    func getDisplayPeriodsForUser(from schedule: BellSchedule) -> [DisplayPeriod] {
        var displayPeriods: [DisplayPeriod] = []
        
        for period in schedule.getPeriods() {
            // Only include periods the user is assigned to
            if isUserAssignedToPeriod(period.id) {
                let displayPeriod = DisplayPeriod(
                    id: period.id,
                    displayName: getDisplayNameForPeriod(period.id, fallback: period.displayName),  // FIX: Use period.displayName
                    startTime: period.startTime,
                    endTime: period.endTime,
                    isLunch: period.displayName.lowercased().contains("lunch"),  // FIX: Use period.displayName
                    isOptional: false // User assigned periods are not optional by definition
                )
                displayPeriods.append(displayPeriod)
            }
        }
        
        return displayPeriods
    }
}