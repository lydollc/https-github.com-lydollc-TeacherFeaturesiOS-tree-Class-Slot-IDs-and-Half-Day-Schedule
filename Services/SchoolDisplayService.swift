// SchoolDisplayService.swift
// NEW FILE: Handles all display string formatting
// Extracted from SchoolDataService.swift

import Foundation

class SchoolDisplayService {
    static let shared = SchoolDisplayService()
    
    private let schoolDataService = SchoolDataService.shared
    private let userProfileService = UserProfileService.shared
    
    private init() {}
    
    // MARK: - School Display
    
    func getSchoolDisplayString() -> String {
        let profile = userProfileService.currentProfile
        
        guard !profile.selectedSchoolIds.isEmpty,
              let districtData = schoolDataService.currentDistrictData else {
            return "No School"
        }
        
        let selectedSchools = districtData.allSchools.filter { school in
            profile.selectedSchoolIds.contains(school.id)
        }
        
        if selectedSchools.isEmpty {
            return "No School"
        }
        
        if selectedSchools.count == 1 {
            return selectedSchools[0].effectiveDisplayName
        }
        
        return selectedSchools.map { $0.abbreviation }.joined(separator: ", ")
    }
    
    // MARK: - Location Display
    
    func getLocationDisplayString() -> String {
        let profile = userProfileService.currentProfile
        
        guard let districtData = schoolDataService.currentDistrictData else {
            return "Not Set"
        }
        
        if profile.campusIds.isEmpty && profile.selectedSchoolIds.isEmpty {
            return "Not Set"
        }
        
        if !profile.campusIds.isEmpty {
            return formatCampusDisplay(profile: profile, district: districtData)
        }
        
        if profile.selectedSchoolIds.count == 1 {
            if let school = districtData.allSchools.first(where: { $0.id == profile.selectedSchoolIds[0] }) {
                return school.effectiveDisplayName
            }
        }
        
        return formatMultiSchoolDisplay(profile: profile, district: districtData)
    }
    
    private func formatCampusDisplay(profile: UserProfile, district: DistrictData) -> String {
        guard let school = district.allSchools.first(where: { school in
            profile.selectedSchoolIds.contains(school.id)
        }) else {
            return "Not Set"
        }
        
        let selectedCampuses = school.effectiveCampuses.filter { campus in
            profile.campusIds.contains(campus.id)
        }
        
        if selectedCampuses.isEmpty {
            return "Not Set"
        }
        
        if selectedCampuses.count == 1 {
            return "\(school.abbreviation) \(selectedCampuses[0].effectiveDisplayName)"
        }
        
        return selectedCampuses.map { campus in
            "\(school.abbreviation) \(campus.effectiveDisplayName)"
        }.joined(separator: ", ")
    }
    
    private func formatMultiSchoolDisplay(profile: UserProfile, district: DistrictData) -> String {
        let selectedSchools = district.allSchools.filter { school in
            profile.selectedSchoolIds.contains(school.id)
        }
        
        if selectedSchools.isEmpty {
            return "Not Set"
        }
        
        return selectedSchools.map { $0.abbreviation }.joined(separator: ", ")
    }
    
    // MARK: - Multi-Line Display (for Settings)
    
    func getMultiLineLocationDisplay() -> String {
        let profile = userProfileService.currentProfile
        
        guard let districtData = schoolDataService.currentDistrictData else {
            return "Not selected"
        }
        
        let selectedSchools = districtData.allSchools.filter { school in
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
    
    // MARK: - District Display
    
    func getDistrictDisplayString() -> String {
        guard let district = schoolDataService.currentDistrictData else {
            return "No District"
        }
        return district.shortDistrictName ?? district.districtName
    }
    
    func getDistrictFullName() -> String {
        guard let district = schoolDataService.currentDistrictData else {
            return "Unknown District"
        }
        return district.districtName
    }
    
    // MARK: - Fallback Display
    
    func getDisplayWithFallback(preferred: String?, fallback: String) -> String {
        if let preferred = preferred, !preferred.isEmpty {
            return preferred
        }
        return fallback
    }
}
