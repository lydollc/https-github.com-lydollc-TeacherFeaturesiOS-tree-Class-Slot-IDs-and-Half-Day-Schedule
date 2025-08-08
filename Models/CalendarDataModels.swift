// CalendarDataModels.swift
// v3.0 - Enhanced with debug reasoning for schedule resolution - Explicit rules only

import Foundation

// MARK: - Date Extensions for Debug Output

extension Date {
    var dayName: String {
        let weekday = Calendar.current.component(.weekday, from: self)
        let safeWeekday = max(1, min(7, weekday)) // Clamp to valid range
        return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][safeWeekday - 1]
    }
    
    var shortDateString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: self)
    }
}

// MARK: - Main Calendar Data (v3.0 Format)

struct CalendarData: Codable {
    let version: String
    let districtId: String
    let schoolYear: String
    let firstDay: String
    let lastDay: String
    
    // v3.0 format: Global + Level-specific rules
    let globalRules: GlobalCalendarRules
    let globalExceptions: [[CalendarValue]]
    let levelRules: [String: LevelCalendarRules]
    
    // MARK: - Level-Specific Event Generation
    
    /// Generate events for a specific school level
    func getEvents(for schoolLevel: String? = nil) -> [CalendarEvent] {
        var events: [CalendarEvent] = []
        
        // Add global exceptions (apply to all levels)
        for exception in globalExceptions {
            if let event = parseException(exception, scheduleMap: globalRules.scheduleMap) {
                events.append(contentsOf: event)
            }
        }
        
        // Add level-specific exceptions if level is specified
        if let schoolLevel = schoolLevel, let levelRule = levelRules[schoolLevel] {
            for exception in levelRule.exceptions ?? [] {
                if let event = parseException(exception, scheduleMap: levelRule.scheduleMap) {
                    events.append(contentsOf: event)
                }
            }
        } else if schoolLevel == nil {
            // No specific level: add all level exceptions
            for (_, levelRule) in levelRules {
                for exception in levelRule.exceptions ?? [] {
                    if let event = parseException(exception, scheduleMap: levelRule.scheduleMap) {
                        events.append(contentsOf: event)
                    }
                }
            }
        }
        
        return events.sorted { $0.date < $1.date }
    }
    
    /// Get schedule key for a specific date and school level with debug reasoning
    func getScheduleKey(for date: Date, schoolLevel: String? = nil) -> String? {
        let dateString = formatDate(date)
        let weekday = Calendar.current.component(.weekday, from: date)
        
        // If level specified, check level-specific rules first
        if let schoolLevel = schoolLevel, let levelRule = levelRules[schoolLevel] {
            // Check level-specific exceptions first
            for exception in levelRule.exceptions ?? [] {
                if isDateInException(dateString, exception: exception) {
                    if let ruleNumber = exception[1].intValue {
                        let result = levelRule.scheduleMap[String(ruleNumber)] ?? nil
                        let description = exception[2].stringValue ?? "exception"
                        print("📍 \(date.dayName) \(date.shortDateString) â†’ \(schoolLevel) level exception (\(description)) â†’ \(result ?? "no school")")
                        return result
                    }
                }
            }
            
            // Check level-specific recurring rules
            if let recurringRules = levelRule.recurring,
               let ruleNumber = recurringRules[String(weekday)] {
                let result = levelRule.scheduleMap[String(ruleNumber)] ?? nil
                print("📍 \(date.dayName) \(date.shortDateString) â†’ \(schoolLevel) level \(date.dayName) rule â†’ \(result ?? "no school")")
                return result
            }
        }
        
        // Check global exceptions
        for exception in globalExceptions {
            if isDateInException(dateString, exception: exception) {
                if let ruleNumber = exception[1].intValue {
                    let result = globalRules.scheduleMap[String(ruleNumber)] ?? nil
                    let description = exception[2].stringValue ?? "exception"
                    print("📍 \(date.dayName) \(date.shortDateString) â†’ global exception (\(description)) â†’ \(result ?? "no school")")
                    return result
                }
            }
        }
        
        // Check global recurring rules
        if let recurringRules = globalRules.recurring,
           let ruleNumber = recurringRules[String(weekday)] {
            let result = globalRules.scheduleMap[String(ruleNumber)] ?? nil
            print("📍 \(date.dayName) \(date.shortDateString) â†’ global \(date.dayName) rule â†’ \(result ?? "no school")")
            return result
        }
        
        // No rules found
        print("📍 \(date.dayName) \(date.shortDateString) â†’ no rules found â†’ no school")
        return nil
    }

    /// Get schedule key for a specific date and school level with hierarchical path parsing
    func getScheduleKeyWithHierarchy(for date: Date, schoolLevel: String? = nil, bellSchedules: [String: BellSchedule]? = nil) -> String? {
        let dateString = formatDate(date)
        let weekday = Calendar.current.component(.weekday, from: date)
        
        // Track how the schedule was resolved for logging
        var resolutionReason: String = ""
        var wasException = false
        
        // First resolve the calendar rule using existing logic, but track the path
        let scheduleMapValue = resolveScheduleMapValueWithReason(for: date, schoolLevel: schoolLevel, reason: &resolutionReason, wasException: &wasException)
        
        // Parse hierarchical path if it exists
        if let scheduleMapValue = scheduleMapValue {
            var finalScheduleKey: String
            
            if scheduleMapValue.contains(".") {
                // Hierarchical path like "high.regular"
                let components = scheduleMapValue.split(separator: ".")
                if components.count == 2 {
                    finalScheduleKey = String(components[1]) // "regular"
                } else {
                    finalScheduleKey = scheduleMapValue
                }
            } else {
                // Legacy single key
                finalScheduleKey = scheduleMapValue
            }
            
            // Generate human-readable log with just the reason (no schedule name)
            print("📅 \(date.dayName) \(date.shortDateString): \(resolutionReason)")
            
            return finalScheduleKey
        }
        
        print("📅 \(date.dayName) \(date.shortDateString): No school rules found")
        return nil
    }

    /// Resolve schedule map value and capture the reasoning
    private func resolveScheduleMapValueWithReason(for date: Date, schoolLevel: String?, reason: inout String, wasException: inout Bool) -> String? {
        let dateString = formatDate(date)
        let weekday = Calendar.current.component(.weekday, from: date)
        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        let dayName = dayNames[weekday - 1]
        
        // Check level-specific rules first if level is specified
        if let schoolLevel = schoolLevel, let levelRule = levelRules[schoolLevel] {
            // Check level-specific exceptions first
            for exception in levelRule.exceptions ?? [] {
                if isDateInException(dateString, exception: exception) {
                    if let ruleNumber = exception[1].intValue {
                        let description = exception[2].stringValue ?? "Special schedule"
                        reason = description
                        wasException = true
                        return levelRule.scheduleMap[String(ruleNumber)] ?? nil
                    }
                }
            }
            
            // Check level-specific recurring rules
            if let recurringRules = levelRule.recurring,
               let ruleNumber = recurringRules[String(weekday)] {
                let scheduleMapValue = levelRule.scheduleMap[String(ruleNumber)] ?? nil
                if let value = scheduleMapValue {
                    let scheduleKey = value.contains(".") ? String(value.split(separator: ".")[1]) : value
                    reason = "All \(dayName)s use the \(scheduleKey) schedule"
                    wasException = false
                }
                return scheduleMapValue
            }
        }
        
        // Check global exceptions
        for exception in globalExceptions {
            if isDateInException(dateString, exception: exception) {
                if let ruleNumber = exception[1].intValue {
                    let description = exception[2].stringValue ?? "Special schedule"
                    reason = description
                    wasException = true
                    return globalRules.scheduleMap[String(ruleNumber)] ?? nil
                }
            }
        }
        
        // Check global recurring rules
        if let recurringRules = globalRules.recurring,
           let ruleNumber = recurringRules[String(weekday)] {
            let scheduleMapValue = globalRules.scheduleMap[String(ruleNumber)] ?? nil
            if let value = scheduleMapValue {
                let scheduleKey = value.contains(".") ? String(value.split(separator: ".")[1]) : value
                reason = "All \(dayName)s use the \(scheduleKey) schedule"
                wasException = false
            }
            return scheduleMapValue
        }
        
        // No rules found
        reason = "No school rules found"
        return nil
    }

    /// Get human-readable schedule name from bell schedules data
    private func getScheduleName(for scheduleKey: String, schoolLevel: String?, bellSchedules: [String: BellSchedule]?) -> String {
        guard let bellSchedules = bellSchedules else {
            return scheduleKey // Fallback to key if no bell schedules available
        }
        
        let level = schoolLevel ?? "high"
        let levelSchedules = bellSchedules ?? [:]
        
        if let schedule = levelSchedules[scheduleKey] {
            return schedule.name
        }
        
        // Fallback to the schedule key if not found
        return scheduleKey
    }

    /// Resolve the raw value from scheduleMap using existing rule hierarchy
    private func resolveScheduleMapValue(for date: Date, schoolLevel: String?) -> String? {
        let dateString = formatDate(date)
        let weekday = Calendar.current.component(.weekday, from: date)
        
        // If level specified, check level-specific rules first
        if let schoolLevel = schoolLevel, let levelRule = levelRules[schoolLevel] {
            // Check level-specific exceptions first
            for exception in levelRule.exceptions ?? [] {
                if isDateInException(dateString, exception: exception) {
                    if let ruleNumber = exception[1].intValue {
                        return levelRule.scheduleMap[String(ruleNumber)] ?? nil
                    }
                }
            }
            
            // Check level-specific recurring rules
            if let recurringRules = levelRule.recurring,
               let ruleNumber = recurringRules[String(weekday)] {
                return levelRule.scheduleMap[String(ruleNumber)] ?? nil
            }
        }
        
        // Check global exceptions
        for exception in globalExceptions {
            if isDateInException(dateString, exception: exception) {
                if let ruleNumber = exception[1].intValue {
                    return globalRules.scheduleMap[String(ruleNumber)] ?? nil
                }
            }
        }
        
        // Check global recurring rules
        if let recurringRules = globalRules.recurring,
           let ruleNumber = recurringRules[String(weekday)] {
            return globalRules.scheduleMap[String(ruleNumber)] ?? nil
        }
        
        return nil
    }
    
    // MARK: - Helper Methods
    
    private func parseException(_ exception: [CalendarValue], scheduleMap: [String: String?]) -> [CalendarEvent]? {
        guard exception.count >= 3,
              let dateRange = exception[0].stringValue,
              let ruleNumber = exception[1].intValue,
              let description = exception[2].stringValue else {
            return nil
        }
        
        let dates = expandDateRange(dateRange)
        var events: [CalendarEvent] = []
        
        for date in dates {
            let scheduleKey = scheduleMap[String(ruleNumber)] ?? nil
            let event = CalendarEvent(
                date: date,
                type: determineEventType(from: description, ruleNumber: ruleNumber),
                description: description,
                scheduleOverride: scheduleKey
            )
            events.append(event)
        }
        
        return events
    }
    
    private func isDateInException(_ date: String, exception: [CalendarValue]) -> Bool {
        guard let dateRange = exception[0].stringValue else { return false }
        
        if dateRange.contains(":") {
            let components = dateRange.split(separator: ":")
            guard components.count == 2 else { return false }
            let startDate = String(components[0])
            let endDate = String(components[1])
            return date >= startDate && date <= endDate
        } else {
            return date == dateRange
        }
    }
    
    private func expandDateRange(_ dateRange: String) -> [String] {
        if dateRange.contains(":") {
            let components = dateRange.split(separator: ":")
            guard components.count == 2,
                  let startDate = parseDate(String(components[0])),
                  let endDate = parseDate(String(components[1])) else {
                return [dateRange]
            }
            
            var dates: [String] = []
            var currentDate = startDate
            
            while currentDate <= endDate {
                dates.append(formatDate(currentDate))
                currentDate = Calendar.current.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate
            }
            
            return dates
        } else {
            return [dateRange]
        }
    }
    
    private func parseDate(_ dateString: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: dateString)
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    
    private func determineEventType(from description: String, ruleNumber: Int) -> String {
        let desc = description.lowercased()
        
        if ruleNumber == 0 {
            return "holiday"
        } else if desc.contains("first day") {
            return "firstDay"
        } else if desc.contains("last day") {
            return "lastDay"
        } else if desc.contains("early dismissal") {
            return "earlyRelease"
        } else if desc.contains("break") {
            return "break"
        } else {
            return "scheduled"
        }
    }
}

// MARK: - Supporting Structures - Explicit rules only

struct GlobalCalendarRules: Codable {
    let recurring: [String: Int]?
    let scheduleMap: [String: String?]
}

struct LevelCalendarRules: Codable {
    let recurring: [String: Int]?
    let scheduleMap: [String: String?]
    let exceptions: [[CalendarValue]]?
}

struct CalendarValue: Codable {
    let stringValue: String?
    let intValue: Int?
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        
        if let stringVal = try? container.decode(String.self) {
            stringValue = stringVal
            intValue = nil
        } else if let intVal = try? container.decode(Int.self) {
            stringValue = nil
            intValue = intVal
        } else {
            stringValue = nil
            intValue = nil
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        
        if let stringVal = stringValue {
            try container.encode(stringVal)
        } else if let intVal = intValue {
            try container.encode(intVal)
        } else {
            try container.encodeNil()
        }
    }
}

struct CalendarEvent: Codable {
    let date: String
    let type: String
    let description: String
    let scheduleOverride: String?
    
    init(date: String, type: String, description: String, scheduleOverride: String? = nil) {
        self.date = date
        self.type = type
        self.description = description
        self.scheduleOverride = scheduleOverride
    }
}
