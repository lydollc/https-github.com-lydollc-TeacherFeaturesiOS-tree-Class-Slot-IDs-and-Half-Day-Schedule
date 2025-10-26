// SchoolDataService.swift
// REFACTORED: Core data loading and school selection only
/*
 Other responsibilities moved to specialized services:
  A) SchoolDataService.swift (Core - ~300 lines)
      Keep only the essential data loading and school selection:

          Load district JSON
          Load calendar JSON
          Manage current district/school state
          Basic school selection

  B) BellScheduleService.swift (New - ~200 lines)
      Extract all schedule-related logic:

          Bell schedule loading
          Schedule variant handling
          Period management
          Current schedule computation
          Time-based schedule selection

  C) SchoolDisplayService.swift (New - ~150 lines)
      Extract all display formatting:

          School display strings
          Location display strings
          Multi-location formatting
          Fallback display logic

  D) SchoolValidationService.swift (New - ~150 lines)
      Extract validation logic:

          School ID validation
          Campus ID validation
          Multi-location validation
          Settings cleanup */

import Foundation
import Combine

// MARK: - Supporting Types for District Index

struct DistrictsIndex: Codable {
    let version: String
    let states: [String: [[String]]]
}

struct DistrictIndex: Identifiable {
    let id: String
    let name: String
    let state: String?
}

class SchoolDataService: ObservableObject {
    static let shared = SchoolDataService()
    
    private let userProfileService = UserProfileService.shared
    
    @Published var currentDistrictData: DistrictData?
    @Published var currentCalendarData: CalendarData?
    @Published var selectedSchools: [School] = []
    
    // Computed property that delegates to BellScheduleService
    var currentBellSchedule: BellSchedule? {
        return BellScheduleService.shared.currentBellSchedule
    }
    
    private init() {}
    
    // MARK: - Core Data Loading

    func loadDistrict(byId id: String) -> DistrictData? {
        guard let url = Bundle.main.url(forResource: id, withExtension: "json") else {
            print("❌ File not found: \(id).json")
            print("📂 Available JSON files in bundle:")
            if let bundlePath = Bundle.main.resourcePath {
                let files = try? FileManager.default.contentsOfDirectory(atPath: bundlePath)
                let jsonFiles = files?.filter { $0.hasSuffix(".json") } ?? []
                if jsonFiles.isEmpty {
                    print("   • No JSON files found")
                } else {
                    jsonFiles.forEach { print("   • \($0)") }
                }
            }
            return nil
        }
        
        guard let data = try? Data(contentsOf: url) else {
            print("❌ Failed to read data from file")
            return nil
        }
        
        do {
            let district = try JSONDecoder().decode(DistrictData.self, from: data)
            currentDistrictData = district
            loadCalendarData(for: id)
            return district
        } catch {
            print("❌ JSON decoding failed: \(error)")
            if let decodingError = error as? DecodingError {
                print("Decoding error details: \(decodingError)")
            }
            return nil
        }
    }
    
    func loadCalendarData(for districtId: String) {
        let calendar = Calendar.current
        let currentYear = calendar.component(.year, from: Date())
        let currentMonth = calendar.component(.month, from: Date())
        
        let schoolYear = currentMonth >= 7 ? "\(currentYear)_\(currentYear + 1)" : "\(currentYear - 1)_\(currentYear)"
        let calendarFileName = "calendar_\(districtId)_\(schoolYear)"
        
        guard let url = Bundle.main.url(forResource: calendarFileName, withExtension: "json") else {
            print("⚠️ Calendar file not found: \(calendarFileName).json")
            currentCalendarData = nil
            return
        }
        
        guard let data = try? Data(contentsOf: url) else {
            print("❌ Failed to read calendar data")
            currentCalendarData = nil
            return
        }
        
        do {
            let calendarData = try JSONDecoder().decode(CalendarData.self, from: data)
            currentCalendarData = calendarData
        } catch {
            print("❌ Calendar decoding failed: \(error)")
            currentCalendarData = nil
        }
    }
    
    // MARK: - District Management
    
    func getAllDistricts() -> [DistrictIndex] {
        guard let url = Bundle.main.url(forResource: "districts_index", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let index = try? JSONDecoder().decode(DistrictsIndex.self, from: data) else {
            return []
        }
        
        var districts: [DistrictIndex] = []
        for (state, stateDistricts) in index.states {
            for districtArray in stateDistricts {
                if districtArray.count >= 2 {
                    let district = DistrictIndex(
                        id: districtArray[0],
                        name: districtArray[1],
                        state: state
                    )
                    districts.append(district)
                }
            }
        }
        
        return districts
    }
    
    func getDistrictsByState() -> [String: [DistrictIndex]] {
        let allDistricts = getAllDistricts()
        var grouped: [String: [DistrictIndex]] = [:]
        
        for district in allDistricts {
            let state = district.state ?? "Unknown"
            if grouped[state] == nil {
                grouped[state] = []
            }
            grouped[state]?.append(district)
        }
        
        return grouped
    }
    
    // MARK: - School Selection
    
    var currentSchool: School? {
        return selectedSchools.first
    }
    
    var primarySchool: School? {
        return selectedSchools.first
    }
    
    func selectSchools(_ schools: [School]) {
        selectedSchools = schools
        userProfileService.updateSchools(schools.map { $0.id })
        BellScheduleService.shared.updateCurrentSchedule()
    }

    func updateSelectedSchools(_ schools: [School]) {
        let schoolIds = schools.map { $0.id }
        UserDefaults.standard.set(schoolIds, forKey: "selectedSchoolIds")
        
        if schools.count == 1 {
            UserDefaults.standard.set(schools.first?.id, forKey: "selectedSchoolId")
        }
        
        BellScheduleService.shared.updateCurrentSchedule()
    }
    
    func autoSelectSchool() {
        guard let district = currentDistrictData else { return }
        
        let allSchools = district.allSchools
        
        if allSchools.count == 1 && selectedSchools.isEmpty {
            let school = allSchools[0]
            selectedSchools = [school]
            userProfileService.updateSchools([school.id])
            BellScheduleService.shared.updateCurrentSchedule()
            print("🤖 Auto-selected single school: \(school.name)")
        }
    }
    
    // MARK: - School Level Detection
    
    func getSchoolLevel(for school: School) -> String? {
        guard let district = currentDistrictData else { return nil }
        
        if let highSchools = district.schools.high,
           highSchools.contains(where: { $0.id == school.id }) {
            return "high"
        }
        
        if let middleSchools = district.schools.middle,
           middleSchools.contains(where: { $0.id == school.id }) {
            return "middle"
        }
        
        if let elementarySchools = district.schools.elementary,
           elementarySchools.contains(where: { $0.id == school.id }) {
            return "elementary"
        }
        
        return nil
    }
    
    func getAvailableSchoolLevels() -> [String] {
        guard let district = currentDistrictData else { return [] }
        
        var levels: [String] = []
        
        if !(district.schools.high?.isEmpty ?? true) {
            levels.append("high")
        }
        if !(district.schools.middle?.isEmpty ?? true) {
            levels.append("middle")
        }
        if !(district.schools.elementary?.isEmpty ?? true) {
            levels.append("elementary")
        }
        
        return levels
    }
    
    var currentSchoolLevel: String? {
        guard let school = selectedSchools.first else { return nil }
        return getSchoolLevel(for: school)
    }
    
    func getSchools(forLevel level: String) -> [School] {
        guard let district = currentDistrictData else { return [] }
        
        switch level.lowercased() {
        case "high":
            return district.schools.high ?? []
        case "middle":
            return district.schools.middle ?? []
        case "elementary":
            return district.schools.elementary ?? []
        default:
            return []
        }
    }
    
    // MARK: - Campus Management
    
    var selectedCampuses: [Campus] {
        guard let school = currentSchool else { return [] }
        
        let campusIds = userProfileService.currentProfile.campusIds
        return school.effectiveCampuses.filter { campusIds.contains($0.id) }
    }
    
    func selectCampuses(_ campuses: [Campus]) {
        userProfileService.updateCampuses(campuses.map { $0.id })
    }
    
    func autoAssignCampuses(_ campuses: [Campus]? = nil) {
        let campusesToAssign = campuses ?? selectedSchools.flatMap { $0.effectiveCampuses }
        
        guard !campusesToAssign.isEmpty else { return }
        
        let campusIds = campusesToAssign.map { $0.id }
        userProfileService.updateCampuses(campusIds)
        BellScheduleService.shared.updateCurrentSchedule()
    }
    
    // MARK: - Multi-Location Logic
    
    var isMultiLocation: Bool {
        guard let district = currentDistrictData else { return false }
        let allSchools = district.allSchools
        
        if allSchools.count == 1 {
            // Single school - multi-location if multiple campuses selected
            return selectedCampuses.count > 1
        } else {
            // Multiple schools - always multi-location if multiple schools or campuses selected
            return selectedSchools.count > 1 || selectedCampuses.count > 1
        }
    }
    // MARK: - Data Reset

    func resetAllDistrictSpecificData() {
        currentDistrictData = nil
        currentCalendarData = nil
        selectedSchools = []
        BellScheduleService.shared.clearVariantSelection()
    }
}
