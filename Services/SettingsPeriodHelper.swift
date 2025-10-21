// SettingsPeriodHelper.swift
// NEW FILE: Handles all period-related logic for SettingsView
// Extracted from SettingsView.swift

import Foundation

class SettingsPeriodHelper {
    static let shared = SettingsPeriodHelper()
    
    private let schoolDataService = SchoolDataService.shared
    
    private init() {}
    
    // MARK: - Default Periods
    
    func getDefaultPeriods() -> Set<String> {
        guard let school = schoolDataService.currentSchool else {
            return Set()
        }
        
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let schoolLevel = schoolDataService.getSchoolLevel(for: school),
              let levelSchedules = bellSchedules[schoolLevel] else {
            return Set()
        }
        
        var primarySchedule: BellSchedule?
        let priorityKeys = ["regular", "daily", "regular_hs", "monday_friday", "monday"]
        
        for key in priorityKeys {
            if let schedule = levelSchedules[key],
               let appliesTo = schedule.appliesTo,
               appliesTo.contains(school.id) {
                primarySchedule = schedule
                break
            }
        }
        
        if primarySchedule == nil {
            for (_, schedule) in levelSchedules {
                if let appliesTo = schedule.appliesTo,
                   appliesTo.contains(school.id) {
                    if primarySchedule == nil || (schedule.order ?? 999) < (primarySchedule?.order ?? 999) {
                        primarySchedule = schedule
                    }
                }
            }
        }
        
        guard let mainSchedule = primarySchedule else { return Set() }
        
        let optionalPeriods = Set(school.optionalPeriods ?? [])
        var defaultPeriods = Set<String>()
        
        for period in mainSchedule.periods {
            let periodName = period.period
            
            // Skip lunch periods
            if periodName.lowercased().contains("lunch") {
                continue
            }
            
            // Skip optional periods
            if optionalPeriods.contains(periodName) {
                continue
            }
            
            // Skip split classes (like "4/6 Class-1")
            if periodName.contains("Class-") {
                continue
            }
            
            // Skip combined periods (like "4/5")
            if periodName.contains("/") && periodName.count <= 5 {
                continue
            }
            
            // Include regular numeric periods and special periods
            defaultPeriods.insert(periodName)
        }
        
        return defaultPeriods
    }
    
    // MARK: - All Available Periods
    
    func getAllAvailablePeriods() -> Set<String> {
        guard let districtData = schoolDataService.currentDistrictData,
              let bellSchedules = districtData.bellSchedules,
              let currentSchool = schoolDataService.currentSchool,
              let schoolLevel = schoolDataService.getSchoolLevel(for: currentSchool),
              let levelSchedules = bellSchedules[schoolLevel] else {
            return Set()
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
        
        guard let mainSchedule = primarySchedule else { return Set() }
        
        let optionalPeriods = Set(currentSchool.optionalPeriods ?? [])
        var availablePeriods = Set<String>()
        
        for period in mainSchedule.periods {
            let periodName = period.period
            
            // Skip lunch periods
            if periodName.lowercased().contains("lunch") {
                continue
            }
            
            // Skip optional periods
            if optionalPeriods.contains(periodName) {
                continue
            }
            
            // Skip split classes (like "4/6 Class-1")
            if periodName.contains("Class-") {
                continue
            }
            
            // Skip combined periods (like "4/5")
            if periodName.contains("/") && periodName.count <= 5 {
                continue
            }
            
            availablePeriods.insert(periodName)
        }
        
        return availablePeriods
    }
    
    // MARK: - Period Extraction
    
    func extractBasePeriod(from period: String) -> String {
        // Handle split classes like "4/6 Class-1" -> "4/6"
        if period.contains("Class-") {
            return period.replacingOccurrences(of: " Class-1", with: "")
                        .replacingOccurrences(of: " Class-2", with: "")
        }
        return period
    }
    
    // MARK: - Period Validation
    
    func isValidPeriod(_ periodId: String) -> Bool {
        let allAvailable = getAllAvailablePeriods()
        return allAvailable.contains(periodId)
    }
    
    func getInvalidPeriods(from periodIds: [String]) -> [String] {
        let allAvailable = getAllAvailablePeriods()
        return periodIds.filter { !allAvailable.contains($0) }
    }
    
    // MARK: - Period Formatting
    
    func formatPeriodDisplay(_ periodId: String) -> String {
        // If it's a numeric period, format as "Period X"
        if let _ = Int(periodId) {
            return "Period \(periodId)"
        }
        
        // Handle special cases
        if periodId.lowercased() == "den" || periodId.lowercased().contains("den time") {
            return "Den Time"
        }
        
        // Return as-is for other periods
        return periodId
    }
    
    func formatPeriodList(_ periodIds: [String]) -> String {
        if periodIds.isEmpty {
            return "None"
        }
        
        // Sort numeric periods first, then alphabetically
        let sorted = periodIds.sorted { period1, period2 in
            if let num1 = Int(period1), let num2 = Int(period2) {
                return num1 < num2
            }
            if Int(period1) != nil {
                return true
            }
            if Int(period2) != nil {
                return false
            }
            return period1 < period2
        }
        
        return sorted.map { formatPeriodDisplay($0) }.joined(separator: ", ")
    }
    
    // MARK: - Numeric Period Analysis
    
    func getNumericPeriods(from periodIds: [String]) -> [Int] {
        return periodIds.compactMap { Int($0) }.sorted()
    }
    
    func isConsecutiveSequence(_ numbers: [Int]) -> Bool {
        guard numbers.count > 1 else { return true }
        
        for i in 0..<numbers.count-1 {
            if numbers[i+1] != numbers[i] + 1 {
                return false
            }
        }
        return true
    }
    
    func formatConsecutiveRange(_ numbers: [Int]) -> String? {
        guard !numbers.isEmpty else { return nil }
        guard isConsecutiveSequence(numbers) else { return nil }
        
        if numbers.count == 1 {
            return "Period \(numbers[0])"
        } else if let first = numbers.first, let last = numbers.last {
            return "Periods \(first)-\(last)"
        }
        
        return nil
    }
}
