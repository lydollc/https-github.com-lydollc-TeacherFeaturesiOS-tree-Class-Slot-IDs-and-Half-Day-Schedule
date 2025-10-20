//Dummy change
// SchoolSortingUtility.swift
// Centralized sorting logic for schools across the app

import Foundation

class SchoolSortingUtility {
    
    // MARK: - Public Methods
    
    /// Sort schools by level (high, middle, elementary) then by directional/alphabetical order
    static func sortSchools(_ schools: [School]) -> [School] {
        return schools.sorted { school1, school2 in
            // First, sort by school level
            let level1Weight = schoolLevelWeight(for: school1)
            let level2Weight = schoolLevelWeight(for: school2)
            
            if level1Weight != level2Weight {
                return level1Weight < level2Weight
            }
            
            // Same level, now sort by directional/alphabetical
            let dir1Weight = directionalWeight(for: school1.name)
            let dir2Weight = directionalWeight(for: school2.name)
            
            // If both have directional names
            if dir1Weight < 100 && dir2Weight < 100 {
                return dir1Weight < dir2Weight
            }
            
            // If only one has directional name, it comes first
            if dir1Weight < 100 {
                return true
            }
            if dir2Weight < 100 {
                return false
            }
            
            // Neither has directional name, sort alphabetically
            return school1.name.localizedCaseInsensitiveCompare(school2.name) == .orderedAscending
        }
    }
    
    /// Group schools by level for display
    static func groupSchoolsByLevel(_ schools: [School]) -> [(level: String, schools: [School])] {
        let sorted = sortSchools(schools)
        var groups: [(level: String, schools: [School])] = []
        
        // Check for each level
        let highSchools = sorted.filter { getSchoolLevel($0) == "high" }
        if !highSchools.isEmpty {
            groups.append((level: "high", schools: highSchools))
        }
        
        let middleSchools = sorted.filter { getSchoolLevel($0) == "middle" }
        if !middleSchools.isEmpty {
            groups.append((level: "middle", schools: middleSchools))
        }
        
        let elementarySchools = sorted.filter { getSchoolLevel($0) == "elementary" }
        if !elementarySchools.isEmpty {
            groups.append((level: "elementary", schools: elementarySchools))
        }
        
        return groups
    }
    
    /// Get display name for school level
    static func levelDisplayName(_ level: String) -> String {
        switch level.lowercased() {
        case "high":
            return "High Schools"
        case "middle":
            return "Middle Schools"
        case "elementary":
            return "Elementary Schools"
        default:
            return "Schools"
        }
    }
    
    // MARK: - Private Methods
    
    /// Determine school level from type or name
    private static func getSchoolLevel(_ school: School) -> String {
        // First check explicit type field
        if let type = school.type?.lowercased() {
            if type.contains("high") {
                return "high"
            } else if type.contains("middle") {
                return "middle"
            } else if type.contains("elementary") {
                return "elementary"
            }
        }
        
        // Fall back to checking the name
        let nameLower = school.name.lowercased()
        if nameLower.contains("high school") || nameLower.contains("hs") {
            return "high"
        } else if nameLower.contains("middle school") || nameLower.contains("ms") {
            return "middle"
        } else if nameLower.contains("elementary") {
            return "elementary"
        }
        
        // Default to high if unclear
        return "high"
    }
    
    /// Get sort weight for school level (lower = higher priority)
    private static func schoolLevelWeight(for school: School) -> Int {
        let level = getSchoolLevel(school)
        switch level {
        case "high":
            return 1
        case "middle":
            return 2
        case "elementary":
            return 3
        default:
            return 4
        }
    }
    
    /// Get sort weight for directional names (lower = higher priority)
    private static func directionalWeight(for schoolName: String) -> Int {
        let nameLower = schoolName.lowercased()
        
        // Check for directional words
        // Using contains to catch "Glenbard North", "North High School", etc.
        if nameLower.contains("central") {
            return 1
        } else if nameLower.contains("north") {
            return 2
        } else if nameLower.contains("south") {
            return 3
        } else if nameLower.contains("east") {
            return 4
        } else if nameLower.contains("west") {
            return 5
        }
        
        // Handle compound directions as secondary sorting
        else if nameLower.contains("northeast") {
            return 10
        } else if nameLower.contains("northwest") {
            return 11
        } else if nameLower.contains("southeast") {
            return 12
        } else if nameLower.contains("southwest") {
            return 13
        }
        
        // Non-directional names get high weight to sort after directional
        return 100
    }
    
    /// Check if a school name contains a directional word
    static func hasDirectionalName(_ school: School) -> Bool {
        return directionalWeight(for: school.name) < 100
    }
}
