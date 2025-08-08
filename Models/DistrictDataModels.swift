// DistrictDataModels.swift
// Simple district models that don't conflict with existing ones

import Foundation
import Combine

struct SimpleDistrictData: Codable {
    let version: String
    let lastUpdated: String
    let districtId: String
    let districtName: String
    let shortDistrictName: String
    let state: String
    let timezone: String
    let schools: SimpleSchoolsByLevel
    let bellSchedules: [String: SimpleBellSchedule]
}

struct SimpleSchoolsByLevel: Codable {
    let high: [SimpleSchool]?
    let middle: [SimpleSchool]?
    let elementary: [SimpleSchool]?
    
    // Helper to get all schools
    var allSchools: [SimpleSchool] {
        var schools: [SimpleSchool] = []
        if let high = high { schools.append(contentsOf: high) }
        if let middle = middle { schools.append(contentsOf: middle) }
        if let elementary = elementary { schools.append(contentsOf: elementary) }
        return schools
    }
}

struct SimpleSchool: Codable {
    let id: String
    let name: String
    let displayName: String?
    let abbreviation: String?
    let address: String?
    let phone: String?
    let mascot: String?
    
    var effectiveDisplayName: String {
        return displayName ?? name
    }
}

// Fix for DistrictDataModels.swift - Replace the SimpleBellSchedule struct

// Fix for DistrictDataModels.swift - Remove the getPeriods() method that references SimpleBellPeriod

struct SimpleBellSchedule: Codable {
    let name: String
    let schoolLevel: String
    let isPrimary: Bool?
    let order: Int?
    let appliesTo: [String]
    let periods: [[String]]  // FIXED: Changed from [[Any]] to [[String]]
    
    enum CodingKeys: String, CodingKey {
        case name, schoolLevel, isPrimary, order, appliesTo, periods
    }
    
    // Custom decoding for the array format
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        schoolLevel = try container.decode(String.self, forKey: .schoolLevel)
        isPrimary = try container.decodeIfPresent(Bool.self, forKey: .isPrimary)
        order = try container.decodeIfPresent(Int.self, forKey: .order)
        appliesTo = try container.decode([String].self, forKey: .appliesTo)
        
        // Decode periods as [[String]] instead of [[Any]]
        periods = try container.decode([[String]].self, forKey: .periods)
    }
    
    // Custom encoding
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(schoolLevel, forKey: .schoolLevel)
        try container.encodeIfPresent(isPrimary, forKey: .isPrimary)
        try container.encodeIfPresent(order, forKey: .order)
        try container.encode(appliesTo, forKey: .appliesTo)
        try container.encode(periods, forKey: .periods)
    }
}
