// SchoolValidationService.swift
// NEW FILE: Handles all validation and cleanup logic
// Extracted from SchoolDataService.swift and UserProfileService.swift

import Foundation

class SchoolValidationService {
    static let shared = SchoolValidationService()
    
    private let schoolDataService = SchoolDataService.shared
    private let userProfileService = UserProfileService.shared
    
    private init() {}
    
    // MARK: - School Validation
    
    func validateSchoolIds(_ schoolIds: [String], against districtData: DistrictData) -> [String] {
        let validIds = Set(districtData.allSchools.map { $0.id })
        return schoolIds.filter { validIds.contains($0) }
    }
    
    func validateCampusIds(_ campusIds: [String], for schoolId: String, in districtData: DistrictData) -> [String] {
        guard let school = districtData.allSchools.first(where: { $0.id == schoolId }) else {
            return []
        }
        
        let validCampusIds = Set(school.effectiveCampuses.map { $0.id })
        return campusIds.filter { validCampusIds.contains($0) }
    }
    
    // MARK: - Multi-Location Validation
    
    func validateMultiLocationSettings() -> Bool {
        let profile = userProfileService.currentProfile
        
        guard let districtData = schoolDataService.currentDistrictData else {
            return false
        }
        
        // Validate school IDs
        let validSchoolIds = validateSchoolIds(profile.selectedSchoolIds, against: districtData)
        if validSchoolIds.isEmpty {
            return false
        }
        
        // Validate campus IDs
        if !profile.campusIds.isEmpty {
            for schoolId in validSchoolIds {
                let validCampusIds = validateCampusIds(profile.campusIds, for: schoolId, in: districtData)
                if validCampusIds.isEmpty {
                    return false
                }
            }
        }
        
        return true
    }
    
    // MARK: - Period Assignment Validation
    
    func validatePeriodAssignments(_ assignments: [UserPeriod]) -> [String] {
        var errors: [String] = []
        
        let assignedPeriods = assignments.filter { $0.isAssigned }
        
        if assignedPeriods.isEmpty {
            errors.append("You must assign at least one period")
        }
        
        // Check for missing locations on assigned periods
        for period in assignedPeriods {
            if period.locationId == nil || period.locationId?.isEmpty == true {
                errors.append("Period \(period.periodId) is assigned but has no location")
            }
        }
        
        return errors
    }
    
    // MARK: - Profile Cleanup
    
    func cleanupInvalidData() {
        guard let districtData = schoolDataService.currentDistrictData else {
            return
        }
        
        let profile = userProfileService.currentProfile
        var needsUpdate = false
        
        // Clean school IDs
        let validSchoolIds = validateSchoolIds(profile.selectedSchoolIds, against: districtData)
        if validSchoolIds != profile.selectedSchoolIds {
            userProfileService.updateSchools(validSchoolIds)
            needsUpdate = true
        }
        
        // Clean campus IDs
        if !profile.campusIds.isEmpty {
            var allValidCampusIds: [String] = []
            
            for schoolId in validSchoolIds {
                let validCampusIds = validateCampusIds(profile.campusIds, for: schoolId, in: districtData)
                allValidCampusIds.append(contentsOf: validCampusIds)
            }
            
            if Set(allValidCampusIds) != Set(profile.campusIds) {
                userProfileService.updateCampuses(allValidCampusIds)
                needsUpdate = true
            }
        }
        
        if needsUpdate {
            print("🧹 Cleaned up invalid profile data")
        }
    }
    
    // MARK: - District Switch Validation
    
    func validateDistrictSwitch(from oldDistrictId: String?, to newDistrictId: String) -> Bool {
        // If switching districts, clear all district-specific data
        if let oldId = oldDistrictId, oldId != newDistrictId {
            print("🔄 District switch detected: \(oldId) → \(newDistrictId)")
            userProfileService.clearDistrictSpecificData()
            BellScheduleService.shared.clearVariantSelection()
            return true
        }
        return false
    }
    
    // MARK: - Setup Validation
    
    func isSetupComplete() -> Bool {
        let profile = userProfileService.currentProfile
        
        // Must have district
        guard !profile.districtId.isEmpty else {
            return false
        }
        
        // Must have at least one school
        guard !profile.selectedSchoolIds.isEmpty else {
            return false
        }
        
        // Must have completed initial setup flag
        guard profile.hasCompletedInitialSetup else {
            return false
        }
        
        return true
    }
    
    func getSetupValidationErrors() -> [String] {
        var errors: [String] = []
        let profile = userProfileService.currentProfile
        
        if profile.districtId.isEmpty {
            errors.append("No district selected")
        }
        
        if profile.selectedSchoolIds.isEmpty {
            errors.append("No school selected")
        }
        
        if !profile.hasCompletedInitialSetup {
            errors.append("Initial setup not completed")
        }
        
        return errors
    }
}
