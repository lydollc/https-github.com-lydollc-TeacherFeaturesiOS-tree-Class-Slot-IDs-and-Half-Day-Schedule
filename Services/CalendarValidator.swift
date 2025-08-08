// CalendarValidator.swift
// Updated for v3.0 calendar format without backward compatibility - FIXED

import Foundation

class CalendarValidator {
    
    enum ValidationError: LocalizedError {
        case missingRequiredField(String)
        case invalidData(String)
        case validationFailed(String)
        
        var errorDescription: String? {
            switch self {
            case .missingRequiredField(let field):
                return "Missing required field: \(field)"
            case .invalidData(let description):
                return "Invalid data: \(description)"
            case .validationFailed(let description):
                return "Validation failed: \(description)"
            }
        }
    }
    
    // MARK: - Main Validation (v3.0 Format)
    
    static func validateCalendarData(_ calendar: CalendarData) throws {
        // Check required fields
        if calendar.districtId.isEmpty {
            throw ValidationError.missingRequiredField("districtId")
        }
        
        if calendar.schoolYear.isEmpty {
            throw ValidationError.missingRequiredField("schoolYear")
        }
        
        if calendar.version.isEmpty {
            throw ValidationError.missingRequiredField("version")
        }
        
        // Validate version format (should be semantic versioning)
        try validateSemanticVersion(calendar.version)
        
        // Check v3.0 format requirements
        if calendar.globalExceptions.isEmpty {
            throw ValidationError.invalidData("No global exceptions defined")
        }
        
        // Validate global exceptions format
        for exception in calendar.globalExceptions {
            try validateException(exception, context: "global")
        }
        
        // Validate global rules
        try validateGlobalRules(calendar.globalRules)
        
        // Validate level-specific rules
        for (levelName, levelRule) in calendar.levelRules {
            try validateLevelRules(levelRule, levelName: levelName)
        }
        
        // Validate that schedule mappings are consistent
        try validateScheduleMappings(calendar)
    }
    
    // MARK: - Detailed Validation Methods
    
    private static func validateException(_ exception: [CalendarValue], context: String) throws {
        guard exception.count >= 3 else {
            throw ValidationError.invalidData("\(context) exception must have at least 3 elements")
        }
        
        guard exception[0].stringValue != nil else {
            throw ValidationError.invalidData("First \(context) exception element must be date string")
        }
        
        guard exception[1].intValue != nil else {
            throw ValidationError.invalidData("Second \(context) exception element must be rule number")
        }
        
        guard exception[2].stringValue != nil else {
            throw ValidationError.invalidData("Third \(context) exception element must be description")
        }
        
        // Validate date format
        if let dateString = exception[0].stringValue {
            try validateDateFormat(dateString, context: context)
        }
    }
    
    private static func validateGlobalRules(_ rules: GlobalCalendarRules) throws {
        // Validate schedule map
        if rules.scheduleMap.isEmpty {
            throw ValidationError.missingRequiredField("globalRules.scheduleMap")
        }
        
        // Note: 'defaults' field was removed from validation as it doesn't exist in the current model
        // The GlobalCalendarRules only has 'recurring' and 'scheduleMap' properties
    }
    
    private static func validateLevelRules(_ rules: LevelCalendarRules, levelName: String) throws {
        // Schedule map is required for level rules
        if rules.scheduleMap.isEmpty {
            throw ValidationError.missingRequiredField("levelRules.\(levelName).scheduleMap")
        }
        
        // Validate level-specific exceptions if present
        if let exceptions = rules.exceptions {
            for exception in exceptions {
                try validateException(exception, context: "level \(levelName)")
            }
        }
    }
    
    private static func validateScheduleMappings(_ calendar: CalendarData) throws {
        // Collect all rule numbers used in exceptions
        var usedRuleNumbers = Set<Int>()
        
        // From global exceptions
        for exception in calendar.globalExceptions {
            if let ruleNumber = exception[1].intValue {
                usedRuleNumbers.insert(ruleNumber)
            }
        }
        
        // From level exceptions
        for (_, levelRule) in calendar.levelRules {
            for exception in levelRule.exceptions ?? [] {
                if let ruleNumber = exception[1].intValue {
                    usedRuleNumbers.insert(ruleNumber)
                }
            }
        }
        
        // From global recurring rules
        if let recurringRules = calendar.globalRules.recurring {
            for ruleNumber in recurringRules.values {
                usedRuleNumbers.insert(ruleNumber)
            }
        }
        
        // From level recurring rules
        for (_, levelRule) in calendar.levelRules {
            if let recurringRules = levelRule.recurring {
                for ruleNumber in recurringRules.values {
                    usedRuleNumbers.insert(ruleNumber)
                }
            }
        }
        
        // Check that all used rule numbers have mappings
        let globalMappings = Set(calendar.globalRules.scheduleMap.keys.compactMap { Int($0) })
        let levelMappings = calendar.levelRules.values
            .flatMap { $0.scheduleMap.keys.compactMap { Int($0) } }
        let allMappings = globalMappings.union(Set(levelMappings))
        
        let unmappedRules = usedRuleNumbers.subtracting(allMappings)
        if !unmappedRules.isEmpty {
            throw ValidationError.validationFailed(
                "Rule numbers used in exceptions/recurring but not mapped: \(unmappedRules.sorted())"
            )
        }
    }
    
    // MARK: - Helper Validation Methods
    
    private static func validateSemanticVersion(_ version: String) throws {
        let pattern = #"^\d+\.\d+\.\d+$"#
        let regex = try NSRegularExpression(pattern: pattern)
        let range = NSRange(location: 0, length: version.utf16.count)
        
        if regex.firstMatch(in: version, options: [], range: range) == nil {
            throw ValidationError.invalidData("Version '\(version)' is not in semantic versioning format (X.Y.Z)")
        }
    }
    
    private static func validateDateFormat(_ dateString: String, context: String) throws {
        // Handle both single dates and date ranges
        if dateString.contains(":") {
            // Date range like "2025-11-26:2025-11-28"
            let components = dateString.split(separator: ":")
            guard components.count == 2 else {
                throw ValidationError.invalidData("Invalid date range format in \(context): \(dateString)")
            }
            
            for component in components {
                try validateSingleDate(String(component), context: context)
            }
        } else {
            // Single date
            try validateSingleDate(dateString, context: context)
        }
    }
    
    private static func validateSingleDate(_ date: String, context: String) throws {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        
        if formatter.date(from: date) == nil {
            throw ValidationError.invalidData("Date '\(date)' in \(context) is not in YYYY-MM-DD format")
        }
    }
    
    // MARK: - File Validation
    
    static func validateCalendarFile(at url: URL) throws -> CalendarData {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw ValidationError.missingRequiredField("Calendar file not found")
        }
        
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let calendar = try decoder.decode(CalendarData.self, from: data)
            try validateCalendarData(calendar)
            return calendar
        } catch let error as DecodingError {
            throw ValidationError.invalidData("Decoding error: \(error.localizedDescription)")
        } catch {
            throw error
        }
    }
    
    // MARK: - Validation Report
    
    static func generateValidationReport(for calendar: CalendarData) -> String {
        var report = "Calendar Validation Report\n"
        report += "========================\n\n"
        report += "District: \(calendar.districtId)\n"
        report += "School Year: \(calendar.schoolYear)\n"
        report += "Version: \(calendar.version)\n\n"
        
        report += "Global Exceptions: \(calendar.globalExceptions.count)\n"
        report += "Global Schedule Map: \(calendar.globalRules.scheduleMap.count) entries\n"
        
        if let globalRecurring = calendar.globalRules.recurring {
            report += "Global Recurring Rules: \(globalRecurring.count) entries\n"
        }
        
        if !calendar.levelRules.isEmpty {
            report += "\nLevel-Specific Rules:\n"
            for (level, rules) in calendar.levelRules {
                let exceptionCount = rules.exceptions?.count ?? 0
                let recurringCount = rules.recurring?.count ?? 0
                report += "  - \(level): \(exceptionCount) exceptions, \(recurringCount) recurring rules, \(rules.scheduleMap.count) mappings\n"
            }
        }
        
        report += "\nGenerated Events: \(calendar.getEvents().count)\n"
        
        return report
    }
}