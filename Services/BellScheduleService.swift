// BellScheduleService.swift
// NEW FILE: Handles all bell schedule and variant logic
// Extracted from SchoolDataService.swift

import Foundation
import Combine

class BellScheduleService: ObservableObject {
    static let shared = BellScheduleService()
    
    @Published var currentBellSchedule: BellSchedule?
    
    private let schoolDataService = SchoolDataService.shared
    private let userProfileService = UserProfileService.shared
    
    private init() {}
    
    // MARK: - Schedule Management
    
    func updateCurrentSchedule() {
        guard let districtData = schoolDataService.currentDistrictData,
              let primarySchool = schoolDataService.primarySchool else {
            currentBellSchedule = nil
            return
        }
        
        if let bellSchedules = districtData.bellSchedules {
            currentBellSchedule = findScheduleForSchool(primarySchool, in: bellSchedules)
        } else {
            currentBellSchedule = nil
        }
    }

    private func findScheduleForSchool(_ school: School, in bellSchedules: [String: [String: BellSchedule]]) -> BellSchedule? {
        // First, determine the school level
        let schoolLevel = schoolDataService.getSchoolLevel(for: school) ?? "high"
        
        // Get schedules for this level
        guard let levelSchedules = bellSchedules[schoolLevel] else {
            print("❌ No schedules found for level: \(schoolLevel)")
            return nil
        }
        
        // Filter schedules that apply to this school
        var applicableSchedules: [(key: String, schedule: BellSchedule)] = []
        
        for (key, schedule) in levelSchedules {
            // Check if this schedule applies to the school
            if let appliesTo = schedule.appliesTo {
                // If appliesTo exists, check if school is in the list
                if appliesTo.contains(school.id) {
                    applicableSchedules.append((key, schedule))
                }
            } else {
                // If appliesTo is nil, the schedule applies to all schools at this level
                applicableSchedules.append((key, schedule))
            }
        }
        
        // If no applicable schedules found, return nil
        guard !applicableSchedules.isEmpty else {
            print("❌ No applicable schedules found for school '\(school.id)'")
            return nil
        }
        
        // First, try to find a schedule marked as primary
        if let primary = applicableSchedules.first(where: { $0.schedule.isPrimary == true }) {
            return primary.schedule
        }
        
        // If no primary, sort by order field (lower order = higher priority)
        let sortedSchedules = applicableSchedules.sorted { first, second in
            let firstOrder = first.schedule.order ?? Int.max
            let secondOrder = second.schedule.order ?? Int.max
            return firstOrder < secondOrder
        }
        
        // Return the schedule with the lowest order
        if let first = sortedSchedules.first {
            print("✅ Found schedule by order: '\(first.key)' (order: \(first.schedule.order ?? 999))")
            return first.schedule
        }
        
        print("❌ No matching schedule found for school '\(school.id)'")
        return nil
    }
    
    // MARK: - Schedule Variant Handling
    
    func hasScheduleVariants() -> Bool {
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let currentSchool = schoolDataService.currentSchool else {
            return false
        }
        
        // Get school level
        let schoolLevel = schoolDataService.getSchoolLevel(for: currentSchool) ?? "high"
        
        // Get schedules for this level
        guard let levelSchedules = bellSchedules[schoolLevel] else {
            return false
        }
        
        for (_, schedule) in levelSchedules {
            if let appliesTo = schedule.appliesTo,
               appliesTo.contains(currentSchool.id),
               let variants = schedule.variants,
               !variants.isEmpty {
                return true
            }
        }
        
        return false
    }
    
    func getScheduleForDate(_ date: Date) -> BellSchedule? {
        // For now, just return current schedule
        // Calendar-based overrides can be added later if needed
        return currentBellSchedule
    }
    
    private func formatDateForCalendar(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    
    // MARK: - Period Management
    
    func getPrimaryScheduleForPeriodAssignmentView() -> BellSchedule? {
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let currentSchool = schoolDataService.currentSchool else {
            return nil
        }
        
        // Get school level
        let schoolLevel = schoolDataService.getSchoolLevel(for: currentSchool) ?? "high"
        
        // Get schedules for this level
        guard let levelSchedules = bellSchedules[schoolLevel] else {
            return nil
        }
        
        var primarySchedule: BellSchedule?
        let priorityKeys = ["regular", "daily", "regular_hs", "monday_friday", "monday"]
        
        for key in priorityKeys {
            if let schedule = levelSchedules[key],
               let appliesTo = schedule.appliesTo,
               appliesTo.contains(currentSchool.id) {
                primarySchedule = schedule
                break
            }
        }
        
        if primarySchedule == nil {
            for (_, schedule) in levelSchedules {
                if let appliesTo = schedule.appliesTo,
                   appliesTo.contains(currentSchool.id) {
                    if primarySchedule == nil || (schedule.order ?? 999) < (primarySchedule?.order ?? 999) {
                        primarySchedule = schedule
                    }
                }
            }
        }
        
        return primarySchedule
    }
    
    func getAllPeriodsForSchool(_ school: School) -> [BellPeriod] {
        guard let primarySchedule = getPrimaryScheduleForPeriodAssignmentView() else {
            return []
        }
        
        return primarySchedule.periods
    }
    
    func getTeachingPeriodsForSchool(_ school: School) -> [BellPeriod] {
        let allPeriods = getAllPeriodsForSchool(school)
        let optionalPeriodIds = Set(school.optionalPeriods ?? [])
        
        return allPeriods.filter { period in
            !period.period.lowercased().contains("lunch") &&
            !optionalPeriodIds.contains(period.period)
        }
    }
    
    // MARK: - Variant Selection
    
    func saveVariantSelection(_ variantKey: String) {
        UserDefaults.standard.set(variantKey, forKey: "selectedScheduleVariant")
        updateCurrentSchedule()
    }
    
    func getSelectedVariant() -> String? {
        return UserDefaults.standard.string(forKey: "selectedScheduleVariant")
    }
    
    func clearVariantSelection() {
        UserDefaults.standard.removeObject(forKey: "selectedScheduleVariant")
    }
}
