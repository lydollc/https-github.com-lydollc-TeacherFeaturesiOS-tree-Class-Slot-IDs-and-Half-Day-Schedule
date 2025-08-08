// JSONValidator.swift
// Updated to match hierarchical data model structure

import Foundation

class JSONValidator {
    
    // MARK: - Public Validation Methods
    
    static func validateDistrictData(_ data: DistrictData) -> ValidationResult {
        var errors: [String] = []
        var warnings: [String] = []
        
        // Basic structure validation
        validateBasicStructure(data, errors: &errors, warnings: &warnings)
        
        // School validation (hierarchical structure)
        validateHierarchicalSchools(data.schools, errors: &errors, warnings: &warnings)
        
        // Bell schedules validation (hierarchical structure)  
        if let bellSchedules = data.bellSchedules {
            validateHierarchicalBellSchedules(bellSchedules, schools: data.allSchools, errors: &errors, warnings: &warnings)
        } else {
            warnings.append("No bell schedules defined")
        }
        
        // Return using the existing ValidationResult from DistrictStructure.swift
        if errors.isEmpty {
            return .valid
        } else {
            let combinedMessage = errors.joined(separator: "; ")
            return .invalid(combinedMessage)
        }
    }
    
    // MARK: - Basic Structure Validation
    
    private static func validateBasicStructure(_ data: DistrictData, errors: inout [String], warnings: inout [String]) {
        // Required fields
        if data.districtName.isEmpty {
            errors.append("District name cannot be empty")
        }
        
        if data.districtId.isEmpty {
            errors.append("District ID cannot be empty")
        }
        
        if data.allSchools.isEmpty {
            errors.append("District must have at least one school")
        }
        
        // Optional but recommended fields
        if let shortName = data.shortDistrictName, shortName.isEmpty {
            warnings.append("Short district name is empty")
        }
        
        // Validate timeZone (not timezone)
        if !data.timezone.isEmpty && TimeZone(identifier: data.timezone) == nil {
            errors.append("Invalid timezone identifier: '\(data.timezone)'")
        }
    }
    
    // MARK: - Hierarchical School Validation
    
    private static func validateHierarchicalSchools(_ schools: SchoolsByLevel, errors: inout [String], warnings: inout [String]) {
        var allSchoolIds = Set<String>()
        
        // Validate high schools
        if let highSchools = schools.high {
            validateSchoolArray(highSchools, level: "high", allSchoolIds: &allSchoolIds, errors: &errors, warnings: &warnings)
        }
        
        // Validate middle schools
        if let middleSchools = schools.middle {
            validateSchoolArray(middleSchools, level: "middle", allSchoolIds: &allSchoolIds, errors: &errors, warnings: &warnings)
        }
        
        // Validate elementary schools
        if let elementarySchools = schools.elementary {
            validateSchoolArray(elementarySchools, level: "elementary", allSchoolIds: &allSchoolIds, errors: &errors, warnings: &warnings)
        }
        
        // Check that we have at least one school level with schools
        if schools.count == 0 {
            errors.append("District must have schools in at least one level (high, middle, or elementary)")
        }
    }
    
    private static func validateSchoolArray(_ schoolArray: [School], level: String, allSchoolIds: inout Set<String>, errors: inout [String], warnings: inout [String]) {
        for school in schoolArray {
            let schoolPrefix = "\(level.capitalized) school '\(school.name)'"
            
            // Check for duplicate IDs across all levels
            if allSchoolIds.contains(school.id) {
                errors.append("\(schoolPrefix): Duplicate school ID '\(school.id)' found across school levels")
            }
            allSchoolIds.insert(school.id)
            
            // Validate required fields
            if school.name.isEmpty {
                errors.append("\(schoolPrefix): School name cannot be empty")
            }
            
            if school.id.isEmpty {
                errors.append("\(schoolPrefix): School ID cannot be empty")
            }
            
            // Validate abbreviation
            if school.abbreviation.isEmpty {
                warnings.append("\(schoolPrefix): Empty abbreviation provided")
            }
            
            // Validate optional periods
            if let optionalPeriods = school.optionalPeriods {
                for period in optionalPeriods {
                    if period.isEmpty {
                        warnings.append("\(schoolPrefix): Empty period in optionalPeriods array")
                    }
                }
            }
            
            // Validate campuses if present
            if let campuses = school.campuses {
                validateCampuses(campuses, schoolName: school.name, level: level, errors: &errors, warnings: &warnings)
            }
        }
    }
    
    private static func validateCampuses(_ campuses: [Campus], schoolName: String, level: String, errors: inout [String], warnings: inout [String]) {
        var campusIds = Set<String>()
        
        for campus in campuses {
            let campusPrefix = "\(level.capitalized) school '\(schoolName)', Campus '\(campus.name)'"
            
            // Check for duplicate campus IDs
            if campusIds.contains(campus.id) {
                errors.append("\(campusPrefix): Duplicate campus ID '\(campus.id)'")
            }
            campusIds.insert(campus.id)
            
            // Validate required fields
            if campus.name.isEmpty {
                errors.append("\(campusPrefix): Campus name cannot be empty")
            }
            
            if campus.id.isEmpty {
                errors.append("\(campusPrefix): Campus ID cannot be empty")
            }
        }
    }
    
    // MARK: - Hierarchical Bell Schedules Validation
    
    private static func validateHierarchicalBellSchedules(_ bellSchedules: [String: [String: BellSchedule]], schools: [School], errors: inout [String], warnings: inout [String]) {
        
        // Validate that we have at least one school level
        if bellSchedules.isEmpty {
            warnings.append("No bell schedules defined")
            return
        }
        
        // Validate each level
        for (level, schedules) in bellSchedules {
            if schedules.isEmpty {
                warnings.append("No schedules defined for \(level) level")
                continue
            }
            
            // Validate each schedule in this level
            for (scheduleKey, schedule) in schedules {
                validateBellSchedule(schedule, scheduleKey: scheduleKey, level: level, schools: schools, errors: &errors, warnings: &warnings)
            }
        }
    }
    
    private static func validateBellSchedule(_ schedule: BellSchedule, scheduleKey: String, level: String, schools: [School], errors: inout [String], warnings: inout [String]) {
        let schedulePrefix = "\(level.capitalized) schedule '\(scheduleKey)'"
        
        // Validate schedule name
        if schedule.name.isEmpty {
            warnings.append("\(schedulePrefix): Schedule name is empty")
        }
        
        // Validate periods
        if schedule.periods.isEmpty {
            errors.append("\(schedulePrefix): Schedule has no periods")
        } else {
            validateBellPeriods(schedule.periods, schedulePrefix: schedulePrefix, errors: &errors, warnings: &warnings)
        }
        
        // Validate appliesTo field
        if let appliesTo = schedule.appliesTo {
            for schoolId in appliesTo {
                if !schools.contains(where: { $0.id == schoolId }) {
                    warnings.append("\(schedulePrefix): References unknown school ID '\(schoolId)'")
                }
            }
        }
    }
    
    private static func validateBellPeriods(_ periods: [BellPeriod], schedulePrefix: String, errors: inout [String], warnings: inout [String]) {
        var periodIds = Set<String>()
        
        for period in periods {
            // Check for duplicate period IDs
            if periodIds.contains(period.id) {
                errors.append("\(schedulePrefix): Duplicate period ID '\(period.id)'")
            }
            periodIds.insert(period.id)
            
            // Validate period fields
            if period.period.isEmpty {
                errors.append("\(schedulePrefix): Period '\(period.id)' has empty period identifier")
            }
            
            // Validate time formats
            if !isValidTimeFormat(period.startTime) {
                errors.append("\(schedulePrefix): Period '\(period.id)' has invalid start time format '\(period.startTime)'")
            }
            
            if !isValidTimeFormat(period.endTime) {
                errors.append("\(schedulePrefix): Period '\(period.id)' has invalid end time format '\(period.endTime)'")
            }
            
            // Validate time order
            if isValidTimeFormat(period.startTime) && isValidTimeFormat(period.endTime) {
                if !isStartTimeBeforeEndTime(period.startTime, period.endTime) {
                    errors.append("\(schedulePrefix): Period '\(period.id)' start time is not before end time")
                }
            }
        }
    }
    
    // MARK: - Time Validation Helpers
    
    private static func isValidTimeFormat(_ time: String) -> Bool {
        let timeRegex = "^([01]?[0-9]|2[0-3]):[0-5][0-9]$"
        let timeTest = NSPredicate(format: "SELF MATCHES %@", timeRegex)
        return timeTest.evaluate(with: time)
    }
    
    private static func isStartTimeBeforeEndTime(_ startTime: String, _ endTime: String) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        
        guard let start = formatter.date(from: startTime),
              let end = formatter.date(from: endTime) else {
            return false
        }
        
        return start < end
    }
}

// MARK: - String Extension for Regex

extension String {
    func matches(_ regex: String) -> Bool {
        return self.range(of: regex, options: .regularExpression, range: nil, locale: nil) != nil
    }
}
