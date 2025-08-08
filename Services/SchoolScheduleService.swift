// SchoolScheduleService.swift
// Completely generic - no district-specific hardcoding

import Foundation
import SwiftUI

class SchoolScheduleService: ObservableObject {
    static let shared = SchoolScheduleService()
    
    @Published var displayPeriods: [DisplayPeriod] = []
    @Published var currentScheduleType: String = "regular"
    @Published var currentScheduleName: String = "Schedule"
    
    // Current loaded data
    @Published var currentDistrict: DistrictInfo?
    @Published var currentSchool: SchoolInfo?
    
    // User preferences - generic keys
    @AppStorage("userLunchChoice") var userLunchChoice: String = ""
    @AppStorage("scheduleOverride") var scheduleOverride: String? = nil
    @AppStorage("selectedDistrictId") var selectedDistrictId: String = ""
    @AppStorage("selectedSchoolId") var selectedSchoolId: String = ""
    
    // Data
    private var districtData: GenericDistrictData?
    private var calendarEvents: [CalendarEvent] = []
    
    private init() {
        loadSelectedDistrict()
    }
    
    // MARK: - Data Loading (Generic)
    
    func loadSelectedDistrict() {
        // If no district selected, find first available
        if selectedDistrictId.isEmpty {
            selectedDistrictId = findFirstAvailableDistrict()
        }
        
        loadDistrictData(districtId: selectedDistrictId)
    }
    
    private func findFirstAvailableDistrict() -> String {
        // Look for any JSON file matching pattern
        if let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) {
            for url in urls {
                let filename = url.lastPathComponent
                // Skip calendar and index files
                if !filename.contains("calendar") && !filename.contains("index") {
                    return filename.replacingOccurrences(of: ".json", with: "")
                }
            }
        }
        return ""
    }
    
    private func loadDistrictData(districtId: String) {
        // Load district data
        if let url = Bundle.main.url(forResource: districtId, withExtension: "json"),
           let data = try? Data(contentsOf: url) {
            
            do {
                self.districtData = try JSONDecoder().decode(GenericDistrictData.self, from: data)
                
                // Set district info
                self.currentDistrict = DistrictInfo(
                    id: districtData?.districtId ?? "",
                    name: districtData?.districtName ?? "",
                    shortName: districtData?.shortDistrictName ?? ""
                )
                
                // Auto-select school if only one
                if let schools = districtData?.schools,
                   schools.count == 1,
                   let firstSchool = schools.first {
                    self.currentSchool = SchoolInfo(
                        id: firstSchool.id,
                        name: firstSchool.displayName ?? firstSchool.name,
                        city: extractCity(from: firstSchool.address)
                    )
                    selectedSchoolId = firstSchool.id
                }
                
                // Load associated calendar
                loadCalendar(for: districtId)
                
                // Update schedule
                updateSchedule()
                
            } catch {
                print("Error loading district data: \(error)")
            }
        }
    }
    
    private func loadCalendar(for districtId: String) {
        // Find matching calendar file
        if let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) {
            for url in urls {
                let filename = url.lastPathComponent
                if filename.contains("calendar") && filename.contains(districtId.replacingOccurrences(of: "il_", with: "").replacingOccurrences(of: "ks_", with: "")) {
                    if let data = try? Data(contentsOf: url),
                       let calendar = try? JSONDecoder().decode(CalendarData.self, from: data) {
                        self.calendarEvents = calendar.events
                        return
                    }
                }
            }
        }
    }
    
    private func extractCity(from address: String?) -> String {
        // Extract city from address string
        guard let address = address else { return "" }
        let components = address.split(separator: ",")
        if components.count >= 2 {
            return String(components[1]).trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: " IL.*", with: "", options: .regularExpression)
                .replacingOccurrences(of: " KS.*", with: "", options: .regularExpression)
        }
        return ""
    }
    
    // MARK: - Schedule Determination (Generic)
    
    func updateSchedule() {
        guard let periods = districtData?.periods else { return }
        
        // 1. Determine schedule type
        currentScheduleType = determineScheduleType()
        
        // 2. Get user's lunch choice (with default if needed)
        let lunchChoice = getUserLunchChoice()
        
        // 3. Expand periods based on schedule and lunch
        displayPeriods = periods.flatMap { period in
            period.expand(schedule: currentScheduleType, lunchPeriod: lunchChoice)
        }
        
        // 4. Update display name from data
        currentScheduleName = districtData?.scheduleTypes?[currentScheduleType]?.name ?? "Schedule"
    }
    
    private func determineScheduleType() -> String {
        // Manual override first
        if let override = scheduleOverride {
            return override
        }
        
        // Check calendar events
        let today = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let todayString = formatter.string(from: today)
        
        for event in calendarEvents {
            if event.date == todayString {
                // First check explicit override
                if let override = event.scheduleOverride {
                    return override
                }
                
                // Then check type mapping
                if let typeMapping = districtData?.eventTypeMapping?[event.type] {
                    return typeMapping
                }
                
                // Default mapping (works for most districts)
                switch event.type {
                case "lateStart", "late_start":
                    return "lateStart"
                case "assembly":
                    return "assembly"
                case "halfDay", "half_day", "earlyRelease", "early_release":
                    return "halfDay"
                default:
                    break
                }
            }
        }
        
        // Day of week schedules (if configured)
        let weekday = Calendar.current.component(.weekday, from: today)
        if let daySchedule = districtData?.dayOfWeekSchedules?[String(weekday)] {
            return daySchedule
        }
        
        // Find primary/default schedule
        if let primarySchedule = districtData?.scheduleTypes?.first(where: { $1.isPrimary ?? false })?.key {
            return primarySchedule
        }
        
        // Fallback to first available
        return districtData?.scheduleTypes?.sorted(by: { ($0.value.order ?? 999) < ($1.value.order ?? 999) }).first?.key ?? "regular"
    }
    
    private func getUserLunchChoice() -> String {
        // Return saved choice if valid
        if !userLunchChoice.isEmpty {
            return userLunchChoice
        }
        
        // Get default from district data
        if let defaultLunch = districtData?.defaultLunchChoice {
            userLunchChoice = defaultLunch
            return defaultLunch
        }
        
        // Get first available option
        if let firstOption = getAvailableLunchOptions().first {
            userLunchChoice = firstOption
            return firstOption
        }
        
        return ""
    }
    
    // MARK: - Available Options (Data-Driven)
    
    func getAvailableLunchOptions() -> [String] {
        // Find lunch block period
        guard let lunchBlock = districtData?.periods?.first(where: { $0.lunchBehavior != nil }),
              let options = lunchBlock.lunchOptions?.keys else {
            return []
        }
        
        return options.sorted()
    }
    
    func getAvailableScheduleTypes() -> [(key: String, name: String)] {
        guard let types = districtData?.scheduleTypes else { return [] }
        
        return types.map { (key: $0.key, name: $0.value.name) }
            .sorted { first, second in
                let order1 = types[first.key]?.order ?? 999
                let order2 = types[second.key]?.order ?? 999
                return order1 < order2
            }
    }
    
    // MARK: - User Actions
    
    func setLunchChoice(_ choice: String) {
        userLunchChoice = choice
        updateSchedule()
    }
    
    func setScheduleOverride(_ schedule: String?) {
        scheduleOverride = schedule
        updateSchedule()
    }
    
    func selectDistrict(_ districtId: String) {
        selectedDistrictId = districtId
        selectedSchoolId = ""  // Clear school selection
        userLunchChoice = ""   // Clear lunch choice
        scheduleOverride = nil  // Clear override
        loadDistrictData(districtId: districtId)
    }
    
    // MARK: - Current Period Info (Generic)
    
    var currentPeriod: DisplayPeriod? {
        displayPeriods.first { $0.isCurrentlyActive }
    }
    
    var nextPeriod: DisplayPeriod? {
        let now = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let currentTime = formatter.string(from: now)
        
        return displayPeriods.first { $0.startTime > currentTime }
    }
    
    var timeUntilNext: String {
        guard let next = nextPeriod else { 
            return districtData?.noSchoolMessage ?? "School Complete"
        }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        
        guard let nextStart = formatter.date(from: next.startTime) else { return "--:--" }
        
        let now = Date()
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute], from: now, to: nextStart)
        
        if let hours = components.hour, let minutes = components.minute {
            if hours > 0 {
                return "\(hours)h \(minutes)m"
            } else {
                return "\(minutes) min"
            }
        }
        
        return "--:--"
    }
}

// MARK: - Generic Data Models

struct GenericDistrictData: Codable {
    let districtId: String
    let districtName: String
    let shortDistrictName: String?
    let periods: [Period]?
    let scheduleTypes: [String: ScheduleTypeInfo]?
    let schools: [GenericSchool]?
    let dayOfWeekSchedules: [String: String]?  // "2": "lateStart" for Monday
    let eventTypeMapping: [String: String]?     // "assembly": "assemblySchedule"
    let defaultLunchChoice: String?
    let noSchoolMessage: String?
}

struct GenericSchool: Codable {
    let id: String
    let name: String
    let displayName: String?
    let address: String?
}

struct ScheduleTypeInfo: Codable {
    let name: String
    let order: Int?
    let isPrimary: Bool?
}

struct DistrictInfo {
    let id: String
    let name: String
    let shortName: String
}

struct SchoolInfo {
    let id: String
    let name: String
    let city: String
}