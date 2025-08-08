// DataImporter.swift
// Updated to work with flat school structure and remove conflicting extensions

import Foundation

class DataImporter {
    
    enum ImportError: LocalizedError {
        case fileNotFound(String)
        case invalidData(String)
        case validationFailed(String)
        
        var errorDescription: String? {
            switch self {
            case .fileNotFound(let file):
                return "File not found: \(file)"
            case .invalidData(let description):
                return "Invalid data: \(description)"
            case .validationFailed(let description):
                return "Validation failed: \(description)"
            }
        }
    }
    
    // MARK: - Import District Data
    
    static func importDistrictData(from fileName: String) throws -> DistrictData {
        guard let url = Bundle.main.url(forResource: fileName, withExtension: "json") else {
            throw ImportError.fileNotFound("\(fileName).json")
        }
        
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let districtData = try decoder.decode(DistrictData.self, from: data)
            
            // Validate the data
            let validationResult = JSONValidator.validateDistrictData(districtData)
            if !validationResult.isValid {
                let errorMessage = validationResult.errorMessage ?? "Validation failed"
                throw ImportError.validationFailed(errorMessage)
            }
            
            return districtData
        } catch let error as DecodingError {
            throw ImportError.invalidData("Decoding error: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Import Calendar Data
    
    static func importCalendarData(from fileName: String) throws -> CalendarData {
        guard let url = Bundle.main.url(forResource: fileName, withExtension: "json") else {
            throw ImportError.fileNotFound("\(fileName).json")
        }
        
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let calendarData = try decoder.decode(CalendarData.self, from: data)
            
            // Validate the calendar
            try CalendarValidator.validateCalendarData(calendarData)
            
            return calendarData
        } catch let error as CalendarValidator.ValidationError {
            throw ImportError.validationFailed(error.localizedDescription)
        } catch let error as DecodingError {
            throw ImportError.invalidData("Decoding error: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Batch Import
    
    static func importAllAvailableDistricts() -> [(district: DistrictData, calendar: CalendarData?)] {
        var results: [(district: DistrictData, calendar: CalendarData?)] = []
        
        // List of known district files (you can make this dynamic by scanning bundle)
        let districtFiles = [
            "il_westchicago_94",
            "ks_springhill_230",
            "il_stcharles_303",
            "il_lyons_204",
            "il_glenbard_87"
        ]
        
        for fileName in districtFiles {
            do {
                let district = try importDistrictData(from: fileName)
                
                // Try to load matching calendar
                let calendarFileName = "calendar_\(fileName)_2025_2026"
                var calendar: CalendarData? = nil
                
                do {
                    calendar = try importCalendarData(from: calendarFileName)
                } catch {
                    // Calendar is optional - district can still be used without it
                    print("Warning: Could not load calendar for \(fileName): \(error)")
                }
                
                results.append((district: district, calendar: calendar))
                
            } catch {
                print("Error loading district \(fileName): \(error)")
            }
        }
        
        return results
    }
    
    // MARK: - School Counting Helper
    
    static func countSchools(in districtData: DistrictData) -> Int {
        let highCount = districtData.schools.high?.count ?? 0
        let middleCount = districtData.schools.middle?.count ?? 0
        let elementaryCount = districtData.schools.elementary?.count ?? 0
        return highCount + middleCount + elementaryCount
    }
    
    // MARK: - Bell Schedule Helpers
    
    /// Get all available schedules for a specific school level
    static func getSchedulesForLevel(_ level: String, from districtData: DistrictData) -> [String: BellSchedule] {
        guard let bellSchedules = districtData.bellSchedules else { return [:] }
        return bellSchedules[level] ?? [:]
    }
    
    /// Get all school levels that have bell schedules defined
    static func getAvailableSchoolLevels(from districtData: DistrictData) -> [String] {
        guard let bellSchedules = districtData.bellSchedules else { return [] }
        return Array(bellSchedules.keys)
    }
    
    /// Check if district has any bell schedules defined
    static func hasBellSchedules(_ districtData: DistrictData) -> Bool {
        guard let bellSchedules = districtData.bellSchedules else { return false }
        return !bellSchedules.isEmpty
    }
    
    /// Get primary schedule for a school level
    static func getPrimarySchedule(for level: String, from districtData: DistrictData) -> (key: String, schedule: BellSchedule)? {
        let schedules = getSchedulesForLevel(level, from: districtData)
        
        // Find schedule marked as primary
        if let primaryPair = schedules.first(where: { $0.value.isPrimary == true }) {
            return (key: primaryPair.key, schedule: primaryPair.value)
        }
        
        // Find schedule with lowest order number
        let orderedSchedules = schedules.filter { $0.value.order != nil }
        if let lowestOrder = orderedSchedules.min(by: { 
            ($0.value.order ?? 999) < ($1.value.order ?? 999) 
        }) {
            return (key: lowestOrder.key, schedule: lowestOrder.value)
        }
        
        // Return first available schedule
        if let first = schedules.first {
            return (key: first.key, schedule: first.value)
        }
        
        return nil
    }
    
    // MARK: - District Discovery
    
    static func discoverAvailableDistricts() -> [String] {
        var availableDistricts: [String] = []
        
        // Scan bundle for district JSON files
        if let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) {
            for url in urls {
                let filename = url.lastPathComponent
                // Skip calendar and other non-district files
                if !filename.contains("calendar") && !filename.contains("index") {
                    let districtId = filename.replacingOccurrences(of: ".json", with: "")
                    availableDistricts.append(districtId)
                }
            }
        }
        
        return availableDistricts.sorted()
    }
    
    // MARK: - Validation Helpers
    
    static func validateDistrictFile(_ fileName: String) -> (isValid: Bool, errors: [String], warnings: [String]) {
        var errors: [String] = []
        var warnings: [String] = []
        
        do {
            let districtData = try importDistrictData(from: fileName)
            
            // Basic structure validation
            if districtData.schools.isEmpty {
                errors.append("No schools defined")
            }
            
            if districtData.bellSchedules == nil || districtData.bellSchedules?.isEmpty == true {
                warnings.append("No bell schedules defined")
            }
            
            // Check for calendar file
            let calendarFileName = "calendar_\(fileName)_2025_2026"
            do {
                _ = try importCalendarData(from: calendarFileName)
                warnings.append("✅ Calendar loaded successfully")
            } catch {
                warnings.append("⚠️ No calendar file found")
            }
            
            return (isValid: true, errors: errors, warnings: warnings)
            
        } catch ImportError.fileNotFound(let file) {
            errors.append("File not found: \(file)")
        } catch ImportError.invalidData(let description) {
            errors.append("Invalid data: \(description)")
        } catch ImportError.validationFailed(let description) {
            errors.append("Validation failed: \(description)")
        } catch {
            errors.append("Unknown error: \(error.localizedDescription)")
        }
        
        return (isValid: false, errors: errors, warnings: warnings)
    }
}

// MARK: - Extensions for School Data Access (FIXED - Remove Conflicting Extensions)

extension DistrictData {
    /// Get bell schedules for a specific school using hierarchical structure
    func getBellSchedules(for school: School) -> [String: BellSchedule] {
        guard let bellSchedules = bellSchedules else { return [:] }
        
        // Determine school level from school type
        let schoolLevel: String
        if let type = school.type?.lowercased() {
            if type.contains("high") {
                schoolLevel = "high"
            } else if type.contains("middle") {
                schoolLevel = "middle"
            } else if type.contains("elementary") {
                schoolLevel = "elementary"
            } else {
                schoolLevel = "high" // default
            }
        } else {
            schoolLevel = "high" // default fallback
        }
        
        return bellSchedules[schoolLevel] ?? [:]
    }
}