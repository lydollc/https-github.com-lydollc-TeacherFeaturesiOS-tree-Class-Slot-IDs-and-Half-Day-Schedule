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
            "\(school.abbreviation) \(campus.name)"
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
                    lines.append("\(school.abbreviation) \(campus.name)")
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
    
    // MARK: - Variant Display
    
    func getVariantSettingLabel() -> String {
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let currentSchool = schoolDataService.currentSchool,
              let schoolLevel = schoolDataService.getSchoolLevel(for: currentSchool),
              let levelSchedules = bellSchedules[schoolLevel] else {
            return "Schedule Options"
        }
        
        for (_, schedule) in levelSchedules {
            if let appliesTo = schedule.appliesTo,
               appliesTo.contains(currentSchool.id),
               let variants = schedule.variants,
               !variants.isEmpty {
                let lunchCount = variants.keys.filter { $0.lowercased().contains("lunch") }.count
                if lunchCount > variants.count / 2 {
                    return "Lunch Period"
                }
                
                let hasTrack = variants.values.contains {
                    $0.name.lowercased().contains("track") ||
                    $0.name.lowercased().contains("cohort") ||
                    $0.name.lowercased().contains("group")
                }
                if hasTrack {
                    return "Track/Group"
                }
            }
        }
        
        return "Schedule Options"
    }
    
    func getCurrentVariantDisplay() -> String {
        if let variant = UserDefaults.standard.string(forKey: "selectedScheduleVariant") {
            if variant.count <= 8 {
                if variant.hasPrefix("lunch") {
                    let number = variant.replacingOccurrences(of: "lunch", with: "")
                    return "Period \(number)"
                }
                return variant.uppercased()
            }
            
            if let districtData = schoolDataService.currentDistrictData,
               let bellSchedules = districtData.bellSchedules,
               let currentSchool = schoolDataService.currentSchool,
               let schoolLevel = schoolDataService.getSchoolLevel(for: currentSchool),
               let levelSchedules = bellSchedules[schoolLevel] {
                
                for (_, schedule) in levelSchedules {
                    if let variants = schedule.variants,
                       let variantInfo = variants[variant] {
                        return variantInfo.name
                    }
                }
            }
            
            if variant.contains("lunch") {
                let number = variant.replacingOccurrences(of: "lunch", with: "")
                return "Period \(number)"
            }
            return variant.capitalized
        }
        
        let label = getVariantSettingLabel()
        if label == "Lunch" {
            return "Select Period"
        }
        
        return "Select"
    }
    
    // MARK: - Structure Detection
    
    private func detectSchoolCampusStructure() -> SchoolCampusStructure {
        guard let district = schoolDataService.currentDistrictData else {
            return .complex
        }
        return SchoolCampusStructure.detect(schools: district.allSchools)
    }
}
