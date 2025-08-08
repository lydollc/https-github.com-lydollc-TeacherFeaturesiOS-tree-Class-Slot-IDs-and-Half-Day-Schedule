// DistrictStructureHelper.swift
import Foundation

enum SchoolCampusStructure {
    case singleLevelSingleSchoolSingleCampus  // Case 1: West Chicago
    case singleLevelSingleSchoolMultiCampus   // Case 2: Lyons Township  
    case singleLevelMultiSchoolSingleCampus   // Case 3: Glenbard
    case multiLevelMultiSchoolSingleCampus    // Case 4: St. Charles, Spring Hill
    case complex                               // Case 5: Everything else
    
    // MARK: - Detection
    
    static func detect(schools: [School]) -> SchoolCampusStructure {
        guard !schools.isEmpty else { return .complex }
        
        let schoolCount = schools.count
        let levelCount = Set(schools.compactMap { $0.type }).count
        let hasMultiCampusSchool = schools.contains { ($0.campuses?.count ?? 1) > 1 }
        
        // Single school
        if schoolCount == 1 {
            let school = schools[0]
            let campusCount = school.effectiveCampuses.count
            
            if campusCount == 1 {
                return .singleLevelSingleSchoolSingleCampus  // Case 1
            } else {
                return .singleLevelSingleSchoolMultiCampus   // Case 2
            }
        }
        
        // Multiple schools
        if levelCount == 1 {
            // All schools at same level
            if !hasMultiCampusSchool {
                return .singleLevelMultiSchoolSingleCampus   // Case 3
            } else {
                return .complex  // Case 5
            }
        } else {
            // Multiple levels
            if !hasMultiCampusSchool {
                return .multiLevelMultiSchoolSingleCampus    // Case 4
            } else {
                return .complex  // Case 5
            }
        }
    }
    
    // MARK: - Behavior
    
    var allowsSchoolChange: Bool {
        switch self {
        case .singleLevelSingleSchoolSingleCampus:
            return false  // Disabled - can't change
        default:
            return true
        }
    }
    
    var skipToView: SetupView {
        switch self {
        case .singleLevelSingleSchoolSingleCampus:
            return .none  // Should not be callable
        case .singleLevelSingleSchoolMultiCampus:
            return .campus
        case .singleLevelMultiSchoolSingleCampus:
            return .school
        case .multiLevelMultiSchoolSingleCampus:
            return .school  // Will show schools at current level
        case .complex:
            return .school  // Inspect selections to determine
        }
    }
    
    enum SetupView {
        case none
        case school
        case campus
        case level
    }
}
