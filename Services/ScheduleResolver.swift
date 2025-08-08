// ScheduleResolver.swift
// Updated for v3.0 calendar format and hierarchical bell schedules

import Foundation
import Combine

class ScheduleResolver: ObservableObject {
    static let shared = ScheduleResolver()
    
    // Cache with daily expiration
    private var cachedScheduleKey: String?
    private var cacheDate: Date?
    private var cachedForDate: Date?
    
    private init() {}
    
    // MARK: - Public Interface
    
    /// Get the schedule key for a specific date
    /// - Parameters:
    ///   - date: The date to resolve (defaults to today)
    ///   - districtData: District data containing bell schedules
    ///   - calendarData: Calendar data with rules and exceptions
    ///   - schoolLevel: School level for level-specific rules (e.g., "high", "middle")
    /// - Returns: Schedule key (e.g., "regular", "lateStart") or nil if no school
    func resolveScheduleKey(
        for date: Date = Date(),
        districtData: DistrictData,
        calendarData: CalendarData?,
        schoolLevel: String? = nil
    ) -> String? {
        
        // Check cache first
        if let cached = getCachedResult(for: date) {
            return cached
        }
        
        // Calculate the schedule key
        let scheduleKey = calculateScheduleKey(
            for: date,
            districtData: districtData,
            calendarData: calendarData,
            schoolLevel: schoolLevel
        )
        
        // Cache the result
        cacheResult(scheduleKey, for: date)
        
        return scheduleKey
    }
    
    /// Get the actual BellSchedule object for a date
    func resolveBellSchedule(
        for date: Date = Date(),
        districtData: DistrictData,
        calendarData: CalendarData?,
        schoolLevel: String? = nil
    ) -> BellSchedule? {
        
        guard let scheduleKey = resolveScheduleKey(
            for: date,
            districtData: districtData,
            calendarData: calendarData,
            schoolLevel: schoolLevel
        ) else {
            return nil // No school today
        }
        
        // Determine school level dynamically or use provided level
        guard let level = schoolLevel ?? getFirstAvailableSchoolLevel(from: districtData) else {
            return nil // No school levels available
        }
        
        return districtData.bellSchedules?[level]?[scheduleKey]
    }
    
    /// Clear the cache (useful for testing or manual refresh)
    func clearCache() {
        cachedScheduleKey = nil
        cacheDate = nil
        cachedForDate = nil
    }
    
    // MARK: - Cache Management
    
    private func getCachedResult(for date: Date) -> String? {
        // Check if cache is still valid (same day)
        guard let cacheDate = cacheDate,
              let cachedForDate = cachedForDate else {
            return nil
        }
        
        let calendar = Calendar.current
        let isSameDay = calendar.isDate(cachedForDate, inSameDayAs: date)
        let cacheAge = Date().timeIntervalSince(cacheDate)
        
        // Cache expires after 24 hours or if it's a different day
        if isSameDay && cacheAge < 24 * 60 * 60 {
            return cachedScheduleKey
        }
        
        // Cache expired
        clearCache()
        return nil
    }
    
    private func cacheResult(_ scheduleKey: String?, for date: Date) {
        cachedScheduleKey = scheduleKey
        cacheDate = Date()
        cachedForDate = date
    }
    
    // MARK: - Private Implementation
    
    private func calculateScheduleKey(
        for date: Date,
        districtData: DistrictData,
        calendarData: CalendarData?,
        schoolLevel: String?
    ) -> String? {
        
        // If no calendar data, use default schedule
        guard let calendar = calendarData else {
            return getDefaultScheduleKey(from: districtData, schoolLevel: schoolLevel)
        }
        
        // Use calendar to resolve schedule - FIXED: Use getScheduleKey instead of resolveScheduleForDate
        let scheduleKey = calendar.getScheduleKey(for: date, schoolLevel: schoolLevel)
        
        return scheduleKey
    }
    
    /// Get the default schedule when no calendar data is available
    private func getDefaultScheduleKey(from districtData: DistrictData, schoolLevel: String?) -> String? {
        guard let bellSchedules = districtData.bellSchedules else {
            return nil
        }
        
        // Determine school level dynamically or use provided level
        guard let level = schoolLevel ?? getFirstAvailableSchoolLevel(from: districtData) else {
            return nil // No school levels available
        }
        
        guard let levelSchedules = bellSchedules[level] else {
            return nil
        }
        
        // Strategy 1: Find schedule marked as primary
        if let primarySchedule = levelSchedules.first(where: { $0.value.isPrimary == true }) {
            return primarySchedule.key
        }
        
        // Strategy 2: Find schedule with lowest order number
        let orderedSchedules = levelSchedules.filter { $0.value.order != nil }
        if let lowestOrder = orderedSchedules.min(by: { 
            ($0.value.order ?? 999) < ($1.value.order ?? 999) 
        }) {
            return lowestOrder.key
        }
        
        // Strategy 3: Look for common schedule names
        let commonNames = ["regular", "normal", "standard", "daily"]
        for name in commonNames {
            if levelSchedules.keys.contains(name) {
                return name
            }
        }
        
        // Strategy 4: Return first available schedule
        return levelSchedules.keys.first
    }
    
    /// Helper method to get the first available school level from district data
    private func getFirstAvailableSchoolLevel(from districtData: DistrictData) -> String? {
        guard let bellSchedules = districtData.bellSchedules else { return nil }
        return bellSchedules.keys.first
    }
    
    // MARK: - Helper Methods
    
    private func formatDateForCalendar(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    
    /// Check if a date is a school day based on calendar data
    func isSchoolDay(
        _ date: Date,
        districtData: DistrictData,
        calendarData: CalendarData?,
        schoolLevel: String? = nil
    ) -> Bool {
        let scheduleKey = resolveScheduleKey(
            for: date,
            districtData: districtData,
            calendarData: calendarData,
            schoolLevel: schoolLevel
        )
        return scheduleKey != nil
    }
}

// MARK: - Extensions for Testing and Debugging

extension ScheduleResolver {
    /// Test method to see the resolution logic for any date
    func debugScheduleResolution(
        for date: Date,
        districtData: DistrictData,
        calendarData: CalendarData?,
        schoolLevel: String? = nil
    ) -> (scheduleKey: String?, reasoning: [String]) {
        
        clearCache() // Don't use cache for debugging
        
        var reasoning: [String] = []
        let dateString = formatDateForCalendar(date)
        reasoning.append("Resolving schedule for \(dateString)")
        
        let level = schoolLevel ?? "high"
        reasoning.append("School level: \(level)")
        
        guard let calendar = calendarData else {
            reasoning.append("No calendar data - using default schedule")
            let fallback = getDefaultScheduleKey(from: districtData, schoolLevel: schoolLevel)
            reasoning.append("Default schedule: \(fallback ?? "none")")
            return (fallback, reasoning)
        }
        
        // FIXED: Use getScheduleKey instead of resolveScheduleForDate
        let scheduleMapValue = calendar.getScheduleKey(
            for: date,
            schoolLevel: schoolLevel
        )
        
        if let value = scheduleMapValue {
            reasoning.append("Calendar returned: \(value)")
            
            let scheduleKey = value.contains(".") ? 
                String(value.split(separator: ".")[1]) : value
            reasoning.append("Final schedule key: \(scheduleKey)")
            
            return (scheduleKey, reasoning)
        } else {
            reasoning.append("Calendar returned nil - no school today")
            return (nil, reasoning)
        }
    }
}