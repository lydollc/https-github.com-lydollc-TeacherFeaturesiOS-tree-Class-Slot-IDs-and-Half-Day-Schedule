// SchoolDataModels.swift
// Teacher Features App - Core Data Models (Clean, No Lunch Configuration)

import Foundation

// MARK: - District Structure Type

enum DistrictStructureType {
    case singleSchoolSingleCampus
    case singleSchoolMultiCampus
    case multiSchoolSingleCampus
    case multiSchoolMultiCampus
}

// MARK: - Available District

struct AvailableDistrict: Codable, Identifiable {
    let id: String
    let name: String
    let shortName: String
    let state: String?
    
    init(id: String, name: String, shortName: String, state: String? = nil) {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.state = state
    }
}

// MARK: - District Data (Clean - No Lunch Configuration)

struct DistrictData: Codable {
    let districtId: String
    let districtName: String
    let shortDistrictName: String?
    let state: String?
    let timezone: String
    let schools: SchoolsByLevel
    let bellSchedules: [String: [String: BellSchedule]]?
    let calendarFile: String?
    
    // Commented out until lunch engine system is ready
    // let lunchConfiguration: LunchConfiguration?
    // let lunchConfig: LegacyLunchConfig?
    
    var effectiveTimeZone: TimeZone {
        return TimeZone(identifier: timezone) ?? TimeZone.current
    }
    
    var allSchools: [School] {
        return schools.allSchools
    }
    
    var totalSchoolCount: Int {
        return schools.count
    }
}

// MARK: - Schools By Level

struct SchoolsByLevel: Codable {
    let high: [School]?
    let middle: [School]?
    let elementary: [School]?
    
    var allSchools: [School] {
        var schools: [School] = []
        schools.append(contentsOf: high ?? [])
        schools.append(contentsOf: middle ?? [])
        schools.append(contentsOf: elementary ?? [])
        return schools
    }
    
    var count: Int {
        return allSchools.count
    }
    
    var isEmpty: Bool {
        return allSchools.isEmpty
    }
}

// MARK: - School

struct School: Codable, Identifiable {
    let id: String
    let name: String
    let displayName: String?
    let internalName: String?
    let abbreviation: String
    let address: String?
    let phone: String?
    let mascot: String?
    let type: String?
    let optionalPeriods: [String]?
    let timeZone: String?
    let campuses: [Campus]?
    
    var effectiveDisplayName: String {
        return displayName ?? name
    }
    
    var effectiveCampuses: [Campus] {
        if let campuses = campuses, !campuses.isEmpty {
            return campuses
        } else {
            return [Campus(
                id: self.id,
                name: self.name,
                displayName: self.displayName,
                abbreviation: self.abbreviation,
                address: self.address,
                phone: self.phone
            )]
        }
    }
    
    var hasMultipleCampuses: Bool {
        return (campuses?.count ?? 0) > 1
    }
    
    var isSingleCampus: Bool {
        return !hasMultipleCampuses
    }
    
    func getCampus(by id: String) -> Campus? {
        return effectiveCampuses.first { $0.id == id }
    }
}

// MARK: - Campus

// MARK: - Campus

struct Campus: Codable, Identifiable {
    let id: String
    let name: String
    let displayName: String?
    let abbreviation: String?
    let address: String?
    let phone: String?
    
    var effectiveDisplayName: String {
        return displayName ?? name
    }
    
    var effectiveAbbreviation: String {
        return abbreviation ?? displayName ?? name
    }
}

// MARK: - Bell Schedule

struct BellSchedule: Codable {
    let name: String
    let isPrimary: Bool?
    let order: Int?
    let appliesTo: [String]?
    let optionalPeriods: [String]?
    let lunchGroupId: String?  // NEW: Optional lunch group identifier
    let periods: [BellPeriod]
    
    // NEW: Computed property for clean access throughout the app
    var effectiveLunchGroupId: String {
        return lunchGroupId ?? "standard"
    }
    
    func getPeriods() -> [BellPeriod] {
        // If no optionalPeriods specified, return periods as-is
        guard let optionalIds = optionalPeriods, !optionalIds.isEmpty else {
            return periods
        }
        
        // Mark periods as optional based on optionalPeriods array
        let optionalSet = Set(optionalIds)
        return periods.map { period in
            if optionalSet.contains(period.id) && !period.isOptional {
                // Create new period with isOptional set to true
                return BellPeriod(
                    id: period.id,
                    period: period.period,
                    name: period.name,
                    startTime: period.startTime,
                    endTime: period.endTime,
                    isOptional: true,  // Mark as optional
                    isLunch: period.isLunch
                )
            }
            return period
        }
    }
}

// MARK: - Bell Period

struct BellPeriod: Codable, Identifiable {
    let id: String
    let period: String
    let name: String
    let startTime: String
    let endTime: String
    let isOptional: Bool
    let isLunch: Bool
    let linkedId: String?
    
    var displayName: String {
        return name.isEmpty ? period : name
    }
    
    init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        
        let periodId = try container.decode(String.self)
        let periodName = try container.decode(String.self)
        let start = try container.decode(String.self)
        let end = try container.decode(String.self)
        
        self.id = periodId
        self.period = periodId
        self.name = periodName
        self.startTime = start
        self.endTime = end
        
        var metadata: [String: Bool] = [:]
        if !container.isAtEnd {
            if let metadataDict = try? container.decode([String: Bool].self) {
                metadata = metadataDict
            }
        }
        
        self.isLunch = metadata["lunch"] ?? false
        self.isOptional = metadata["optional"] ?? false
        self.linkedId = nil
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.unkeyedContainer()
        try container.encode(id)
        try container.encode(name)
        try container.encode(startTime)
        try container.encode(endTime)
        
        var metadata: [String: Bool] = [:]
        if isLunch { metadata["lunch"] = true }
        if isOptional { metadata["optional"] = true }
        
        if !metadata.isEmpty {
            try container.encode(metadata)
        }
    }
}

extension BellPeriod {
    /// Convenience initializer for creating BellPeriod programmatically
    /// Used by lunch engines to create modified periods
    init(id: String, period: String, name: String, startTime: String, endTime: String, isOptional: Bool, isLunch: Bool, linkedId: String? = nil) {
        self.id = id
        self.period = period
        self.name = name
        self.startTime = startTime
        self.endTime = endTime
        self.isOptional = isOptional
        self.isLunch = isLunch
        self.linkedId = linkedId
    }
    
    func toDisplayPeriod() -> DisplayPeriod {
            return DisplayPeriod(
                id: self.id,
                displayName: self.name.isEmpty ? self.period : self.name,
                startTime: self.startTime,
                endTime: self.endTime,
                isLunch: self.isLunch,
                isOptional: self.isOptional,
                linkedId: self.linkedId
            )
        }
}

// MARK: - Extensions

extension [School] {
    func getSchool(by id: String) -> School? {
        return first { $0.id == id }
    }
    
    func getSchools(by ids: [String]) -> [School] {
        return filter { ids.contains($0.id) }
    }
}

extension DistrictData {
    func hasSchools(ofLevel level: String) -> Bool {
        return schools.allSchools.contains { school in
            guard let type = school.type?.lowercased() else { return false }
            return type.contains(level.lowercased())
        }
    }
    
    func getSchools(ofLevel level: String) -> [School] {
        return schools.allSchools.filter { school in
            guard let type = school.type?.lowercased() else { return false }
            return type.contains(level.lowercased())
        }
    }
}
