// SettingsDisplayHelper.swift
// NEW FILE: Handles all display logic for SettingsView
// Extracted from SettingsView.swift

import Foundation

class SettingsDisplayHelper {
    static let shared = SettingsDisplayHelper()
    
    private let schoolDataService = SchoolDataService.shared
    private let userProfileService = UserProfileService.shared
    
    private init() {}
    
    // MARK: - District Display
    
    func getDistrictDisplay() -> String {
        guard let district = schoolDataService.currentDistrictData else {
            return "Not selected"
        }
        return district.shortDistrictName ?? district.districtName
    }
    
    // MARK: - School/Campus Display
    
    func getSchoolCampusLabel() -> String {
        let structure = detectSchoolCampusStructure()
        let profile = userProfileService.currentProfile
        
        switch structure {
        case .singleLevelSingleSchoolSingleCampus:
            return "School"
            
        case .singleLevelSingleSchoolMultiCampus:
            let campusCount = profile.campusIds.count
            return campusCount == 1 ? "Campus" : "Campuses"
            
        case .singleLevelMultiSchoolSingleCampus, .multiLevelMultiSchoolSingleCampus:
            let schoolCount = profile.selectedSchoolIds.count
            return schoolCount == 1 ? "School" : "Schools"
            
        case .complex:
            let selectionCount = max(profile.selectedSchoolIds.count, profile.campusIds.count)
            return selectionCount == 1 ? "School" : "Schools"
        }
    }
    
    func getSchoolCampusDisplay() -> String {
        let structure = detectSchoolCampusStructure()
        let profile = userProfileService.currentProfile
        
        guard let district = schoolDataService.currentDistrictData else {
            return "Not selected"
        }
        
        switch structure {
        case .singleLevelSingleSchoolSingleCampus:
            if let school = district.allSchools.first {
                return school.effectiveDisplayName
            }
            return "Not selected"
            
        case .singleLevelSingleSchoolMultiCampus:
            return formatMultiCampusDisplay(profile: profile, district: district)
            
        case .singleLevelMultiSchoolSingleCampus, .multiLevelMultiSchoolSingleCampus:
            return formatMultiSchoolDisplay(profile: profile, district: district)
            
        case .complex:
            return formatComplexDisplay(profile: profile, district: district)
        }
    }
    
    private func formatMultiCampusDisplay(profile: UserProfile, district: DistrictData) -> String {
        guard let school = district.allSchools.first else {
            return "Not selected"
        }
        
        let selectedCampuses = school.effectiveCampuses.filter { campus in
            profile.campusIds.contains(campus.id)
        }
        
        if selectedCampuses.isEmpty {
            return "Not selected"
        }
        
        return selectedCampuses.map { campus in
            "\(school.abbreviation) \(campus.effectiveDisplayName)"
        }.joined(separator: "\n")
    }
    
    private func formatMultiSchoolDisplay(profile: UserProfile, district: DistrictData) -> String {
        let selectedSchools = district.allSchools.filter { school in
            profile.selectedSchoolIds.contains(school.id)
        }
        
        if selectedSchools.isEmpty {
            return "Not selected"
        }
        
        return selectedSchools.map { $0.effectiveDisplayName }.joined(separator: "\n")
    }
    
    private func formatComplexDisplay(profile: UserProfile, district: DistrictData) -> String {
        let selectedSchools = district.allSchools.filter { school in
            profile.selectedSchoolIds.contains(school.id)
        }
        
        if selectedSchools.isEmpty {
            return "Not selected"
        }
        
        var lines: [String] = []
        
        for school in selectedSchools {
            if school.hasMultipleCampuses {
                let schoolCampuses = school.effectiveCampuses.filter { campus in
                    profile.campusIds.contains(campus.id)
                }
                
                for campus in schoolCampuses {
                    lines.append("\(school.abbreviation) \(campus.effectiveDisplayName)")
                }
            } else {
                lines.append(school.effectiveDisplayName)
            }
        }
        
        return lines.joined(separator: "\n")
    }
    
    // MARK: - Period Display
    
    func getIncludedPeriodsDisplay() -> String {
        let profile = userProfileService.currentProfile
        let assignedPeriods = profile.periodAssignments.filter { $0.isAssigned }
        
        if assignedPeriods.isEmpty {
            return "Not Set"
        }
        
        let count = assignedPeriods.count
        return "\(count) period\(count == 1 ? "" : "s")"
    }
    
    // MARK: - Structure Detection
    
    private func detectSchoolCampusStructure() -> SchoolCampusStructure {
        guard let district = schoolDataService.currentDistrictData else {
            return .complex
        }
        return SchoolCampusStructure.detect(schools: district.allSchools)
    }
    // MARK: - Location Assignment Display

    func getLocationAssignmentDisplay() -> String {
        let profile = userProfileService.currentProfile
        let assignments = profile.periodAssignments.filter { $0.isAssigned }
        
        if assignments.isEmpty {
            return "Not Set"
        }
        
        let uniqueLocations = Set(assignments.compactMap { $0.locationId })
        if uniqueLocations.count == 1 {
            return "Single Location"
        }
        
        return "\(uniqueLocations.count) Locations"
    }

    // MARK: - Lunch Display

    func getLunchDisplay() -> String {
        let profile = userProfileService.currentProfile
        let lunches = profile.selectedLunches
        
        if lunches.isEmpty {
            return "Not Set"
        }
        
        // For single lunch (most common case)
        if let firstLunch = lunches.values.first {
            return "Period \(firstLunch)"
        }
        
        return "Set"
    }
}
