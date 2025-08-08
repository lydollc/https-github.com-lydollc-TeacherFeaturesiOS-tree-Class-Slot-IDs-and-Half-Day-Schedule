// DistrictStructure.swift - Core case-driven flow logic
// File location: Models/DistrictStructure.swift

import Foundation

enum AutoAction {
    case selectSchool
    case assignCampus
    case assignAllCampuses
    case createVirtualCampus
}



enum DistrictStructure: CaseIterable {
    case singleSchoolSingleCampus    // West Chicago
    case singleSchoolMultiCampus     // Single school with multiple campuses
    case multiSchoolSingleCampus     // Glenbard - multiple schools, each single campus
    case multiSchoolMultiCampus      // Lyons Township - multiple schools with campuses
    
    
    
    // MARK: - Case-Driven Display Logic
    
    func getDisplayText(for dataService: SchoolDataServiceProtocol) -> (schools: String, campuses: String) {
        switch self {
        case .singleSchoolSingleCampus:
            // West Chicago: Show single school name, hide campus complexity
            if let school = dataService.selectedSchools.first {
                return (schools: school.abbreviation ?? school.name, campuses: "Main Campus")
            }
            return (schools: "Select District", campuses: "")
            
        case .singleSchoolMultiCampus:
            // Single school, show selected campuses
            if let school = dataService.selectedSchools.first {
                let campuses = dataService.selectedCampuses
                let campusText = campuses.count == 1 ? campuses[0].name : "\(campuses.count) Locations"
                return (schools: school.abbreviation ?? school.name, campuses: campusText)
            }
            return (schools: "Select District", campuses: "")
            
        case .multiSchoolSingleCampus:
            // Glenbard: Show school count, auto campuses
            let schools = dataService.selectedSchools
            let schoolText = schools.isEmpty ? "Select Schools" : 
                            schools.count == 1 ? schools[0].abbreviation ?? schools[0].name :
                            "\(schools.count) Schools"
            return (schools: schoolText, campuses: "Auto-assigned")
            
        case .multiSchoolMultiCampus:
            // Lyons Township: Show counts for both
            let schools = dataService.selectedSchools
            let campuses = dataService.selectedCampuses
            
            let schoolText = schools.isEmpty ? "Select Schools" :
                           schools.count == 1 ? schools[0].abbreviation ?? schools[0].name :
                           "\(schools.count) Schools"
            
            let campusText = campuses.isEmpty ? "Select Campuses" :
                           campuses.count == 1 ? campuses[0].name :
                           "\(campuses.count) Locations"
            
            return (schools: schoolText, campuses: campusText)
        }
    }
}

// MARK: - Supporting Types

enum ValidationResult {
    case valid
    case invalid(String)
    
    var isValid: Bool {
        switch self {
        case .valid: return true
        case .invalid: return false
        }
    }
    
    var errorMessage: String? {
        switch self {
        case .valid: return nil
        case .invalid(let message): return message
        }
    }
}

// MARK: - Protocol for Dependency Injection

protocol SchoolDataServiceProtocol {
    var selectedSchools: [School] { get }
    var selectedCampuses: [Campus] { get }
    
    func autoSelectSingleSchool()
    func autoCreateVirtualCampus()
    func autoAssignVirtualCampus()
    func autoAssignAllVirtualCampuses()
}
