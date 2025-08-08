// SchoolDataService+PrimarySchedule.swift
// Extension to add primary schedule logic for Period Assignment View

import Foundation

extension SchoolDataService {
    
    // Gets the primary schedule for the current school level - used specifically for Period Assignment View
    // This ensures consistent period structure regardless of daily schedule variations
    func getPrimaryScheduleForPeriodAssignmentView() -> BellSchedule? {
        guard let district = currentDistrictData else {
            print("   âŒ No district data")
            return nil
        }
        
        guard let hierarchicalSchedules = district.bellSchedules else {
            print("   âŒ No bell schedules in district")
            return nil
        }
        
        // Get school level
        let schoolLevel = currentSchoolLevel ?? "high"
        
        // Get schedules for this level
        guard let levelSchedules = hierarchicalSchedules[schoolLevel] else {
            print("   âŒ No schedules found for level: \(schoolLevel)")
            return nil
        }
        
        // Filter schedules that apply to selected schools
        var applicableSchedules: [String: BellSchedule] = [:]
        
        for (key, schedule) in levelSchedules {
            // TODO: Reconcile explicit appliesTo arrays vs hierarchical inference across the app
            // For now, assume all schedules at a school's level apply to that school
            let isApplicable = true
            
            if isApplicable {
                applicableSchedules[key] = schedule
            } else {
                print("   âŒ Schedule '\(key)' does not apply")
            }
        }
        
        if applicableSchedules.isEmpty {
            print("   âŒ No applicable schedules found")
            return nil
        }
        
        // STEP 1: Look for primary schedule first
        for (key, schedule) in applicableSchedules {
            if schedule.isPrimary == true {
                return schedule
            }
        }
        
        // STEP 2: Fallback to schedule with lowest order value
        let scheduleWithLowestOrder = applicableSchedules.min { first, second in
            let firstOrder = first.value.order ?? Int.max
            let secondOrder = second.value.order ?? Int.max
            return firstOrder < secondOrder
        }
        
        if let (key, schedule) = scheduleWithLowestOrder {
            print("   📊 Using schedule with lowest order: \(key) (order: \(schedule.order ?? 999))")
            return schedule
        }
        
        // STEP 3: Final fallback to any applicable schedule
        if let (key, schedule) = applicableSchedules.first {
            print("   ðŸ”„ Using fallback schedule: \(key)")
            return schedule
        }
        
        print("   âŒ No schedules found despite having applicable schedules")
        return nil
    }
}
