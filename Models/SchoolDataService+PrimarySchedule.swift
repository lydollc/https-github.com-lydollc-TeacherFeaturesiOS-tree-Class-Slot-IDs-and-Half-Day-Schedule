// SchoolDataService+PrimarySchedule.swift
// Extension to add primary schedule logic for Period Assignment View

import Foundation

extension SchoolDataService {
    
    /// Gets the primary schedule for the current school level - used specifically for Period Assignment View
    /// This ensures consistent period structure regardless of daily schedule variations
    func getPrimaryScheduleForPeriodAssignment() -> BellSchedule? {
        guard let district = currentDistrictData,
              let hierarchicalSchedules = district.bellSchedules else {
            return nil
        }
        
        // Get school level
        let schoolLevel = selectedSchools.first.map { getSchoolLevel(for: $0) } ?? "high"
        
        // Get schedules for this level
        let levelSchedules = hierarchicalSchedules.getSchedules(for: schoolLevel)
        
        // Filter schedules that apply to selected schools
        var applicableSchedules: [String: BellSchedule] = [:]
        
        for (key, schedule) in levelSchedules {
            let isApplicable = selectedSchools.isEmpty || selectedSchools.contains { school in
                schedule.appliesTo?.contains(school.id) ?? false
            }
            
            if isApplicable {
                applicableSchedules[key] = schedule
            }
        }
        
        // STEP 1: Look for primary schedule first (this is the key change!)
        for (_, schedule) in applicableSchedules {
            if schedule.isPrimary == true {
                return schedule
            }
        }
        
        // STEP 2: Fallback to priority-based selection if no primary found
        let priorityKeys = ["regular", "daily", "regular_hs", "monday_friday", "monday"]
        
        for key in priorityKeys {
            if let schedule = applicableSchedules[key] {
                return schedule
            }
        }
        
        // STEP 3: Final fallback to any applicable schedule
        return applicableSchedules.values.first
    }
    
    /// Helper method to get school level (duplicated here for clarity, but you might already have this)
    private func getSchoolLevel(for school: School) -> String {
        // Check explicit type first
        if let type = school.type?.lowercased() {
            if type.contains("high") { return "high" }
            if type.contains("middle") { return "middle" }
            if type.contains("elementary") { return "elementary" }
        }
        
        // Check name patterns
        let name = school.name.lowercased()
        if name.contains("high school") || name.contains("hs") {
            return "high"
        } else if name.contains("middle school") || name.contains("ms") {
            return "middle"
        } else if name.contains("elementary") {
            return "elementary"
        }
        
        // Default to high if unclear
        return "high"
    }
}