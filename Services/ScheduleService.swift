// ScheduleService.swift
// Complete file with lunch engine integration
// UPDATED: Legacy UserDefaults code removed

import Foundation
import Combine

class ScheduleService: ObservableObject {
    static let shared = ScheduleService()
    
    @Published var displayPeriods: [DisplayPeriod] = []
    @Published var currentTime: Date = Date()
    
    private let schoolDataService = SchoolDataService.shared
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let scheduleManager = ConsolidatedScheduleManager.shared
    
    // Computed properties
    var currentScheduleName: String {
        BellScheduleService.shared.currentBellSchedule?.name ?? "Schedule"
    }
    
    var currentSchool: School? {
        schoolDataService.primarySchool
    }
    
    var currentDistrict: DistrictData? {
        schoolDataService.currentDistrictData
    }
    
    private init() {
        // Start timer for current time updates
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            self.currentTime = Date()
        }
        
        // Listen for changes from SchoolDataService
        BellScheduleService.shared.$currentBellSchedule
            .sink { [weak self] _ in
                self?.updateDisplay()
            }
            .store(in: &cancellables)
        
        schoolDataService.$selectedSchools
            .sink { [weak self] _ in
                self?.updateDisplay()
            }
            .store(in: &cancellables)
        
        schoolDataService.$currentDistrictData
            .sink { [weak self] _ in
                self?.updateDisplay()
            }
            .store(in: &cancellables)
        
        
        // Listen for lunch selection changes
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .sink { [weak self] _ in
                self?.updateDisplay()
            }
            .store(in: &cancellables)
        
        // Listen for UserProfile changes (lunch selection, period assignments, etc.)
        UserProfileService.shared.$currentProfile
            .sink { [weak self] _ in
                print("🔍 UserProfile changed, triggering updateDisplay()")
                self?.updateDisplay()
            }
            .store(in: &cancellables)
        
        // Initial display update
        updateDisplay()
    }
    
    deinit {
        timer?.invalidate()
        cancellables.removeAll()
    }
    
    // MARK: - Display Update (Core Logic)
    
    private func updateDisplay() {
        print("🔍 ScheduleService.updateDisplay() called")
        
        guard let district = schoolDataService.currentDistrictData else {
            print("🔍 ScheduleService.updateDisplay() - no district data, clearing periods")
            displayPeriods = []
            return
        }
        
        guard let currentSchool = schoolDataService.primarySchool else {
            print("🔍 ScheduleService.updateDisplay() - no primary school, clearing periods")
            displayPeriods = []
            return
        }
        
        print("🔍 ScheduleService.updateDisplay() - district: \(district.districtId), school: \(currentSchool.id)")
        
        // Get the schedule type from ConsolidatedScheduleManager (respects user selection)
        let scheduleType = scheduleManager.currentScheduleType
        print("🔍 ScheduleService.updateDisplay() - scheduleType: \(scheduleType)")
        
        // Get the school level
        guard let schoolLevel = schoolDataService.getSchoolLevel(for: currentSchool) else {
            print("🔍 ScheduleService.updateDisplay() - no school level, clearing periods")
            displayPeriods = []
            return
        }
        
        print("🔍 ScheduleService.updateDisplay() - schoolLevel: \(schoolLevel)")
        
        // Get the specific schedule from the district data
        guard let levelSchedules = district.bellSchedules?[schoolLevel] else {
            print("🔍 ScheduleService.updateDisplay() - no level schedules for \(schoolLevel), clearing periods")
            displayPeriods = []
            return
        }
        
        guard let schedule = levelSchedules[scheduleType] else {
            print("🔍 ScheduleService.updateDisplay() - no schedule for type \(scheduleType), clearing periods")
            displayPeriods = []
            return
        }
        
        print("🔍 ScheduleService.updateDisplay() - found schedule: \(schedule.name)")
        
        // Get base periods from the schedule
        let basePeriods = schedule.getPeriods()
        print("🔍 ScheduleService.updateDisplay() - got \(basePeriods.count) base periods")
        
        // Process with lunch engine if available
        let processed = processWithLunchEngine(basePeriods, district: district, schedule: schedule)
        print("🔍 ScheduleService.updateDisplay() - processed to \(processed.count) display periods")
        
        // Only update if the value actually changed
        if displayPeriods != processed {
            print("🔍 ScheduleService.updateDisplay() - updating displayPeriods")
            displayPeriods = processed
            // Post notification to force UI refresh
            NotificationCenter.default.post(name: .scheduleDidChange, object: nil)
        } else {
            print("🔍 ScheduleService.updateDisplay() - no change, skipping update")
        }
    }
    
    // MARK: - Lunch Engine Integration
    
    private func processWithLunchEngine(_ periods: [BellPeriod], district: DistrictData, schedule: BellSchedule) -> [DisplayPeriod] {
        print("🔍 processWithLunchEngine: called with \(periods.count) periods")
        
        // Check if district has lunch configuration
        guard let lunchConfig = loadLunchConfigDictionary(for: district.districtId) else {
            print("🔍 processWithLunchEngine: no lunch config, returning periods as-is")
            // No lunch engine - return periods as-is
            return periods.map { $0.toDisplayPeriod() }
        }
        
        print("🔍 processWithLunchEngine: found lunch config")
        
        // Determine which engine to use based on lunch configuration
        guard let engineType = lunchConfig["engine"] as? String else {
            print("🔍 processWithLunchEngine: no engine type, returning periods as-is")
            return periods.map { $0.toDisplayPeriod() }
        }
        
        print("🔍 processWithLunchEngine: engine type = \(engineType)")
        
        // Get user's lunch choice from the profile
        let userLunchChoice = getUserLunchChoiceForSchedule(schedule)
        
        // Route to appropriate engine based on type
        switch engineType.lowercased() {
        case "wavesplit":
            let groupId = schedule.effectiveLunchGroupId
            print("🔍 processWithLunchEngine [wavesplit]: lunchGroupId = \(groupId), userLunchChoice = '\(userLunchChoice)'")
            let engine = WaveSplitLunchEngine()
            let processedPeriods = engine.generateSchedule(
                baseSchedule: periods,
                userChoice: userLunchChoice,
                districtId: district.districtId
            )
            print("🔍 processWithLunchEngine [wavesplit]: processed \(processedPeriods.count) periods:")
            for period in processedPeriods {
                print("   - \(period.id): \(period.name), linkedId: \(period.linkedId ?? "nil")")
            }
            return processedPeriods.map { $0.toDisplayPeriod() }
            
        case "simple":
            print("🔍 processWithLunchEngine [simple]: not implemented")
            // TODO: Implement SimpleLunchEngine processing
            return periods.map { $0.toDisplayPeriod() }
            
        case "bookend":
            print("🔍 processWithLunchEngine [bookend]: not implemented")
            // TODO: Implement BookendLunchEngine processing
            return periods.map { $0.toDisplayPeriod() }
            
        case "staggered":
            print("🔍 processWithLunchEngine [staggered]: not implemented")
            // TODO: Implement StaggeredLunchEngine processing
            return periods.map { $0.toDisplayPeriod() }
            
        default:
            print("🔍 processWithLunchEngine: Unknown lunch engine type: \(engineType)")
            return periods.map { $0.toDisplayPeriod() }
        }
    }
    
    // MARK: - Helper Methods
    
    private func loadLunchConfigDictionary(for districtId: String) -> [String: Any]? {
        guard let url = Bundle.main.url(forResource: districtId, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let lunchConfig = json["lunchConfiguration"] as? [String: Any],
              let defaultConfig = lunchConfig["default"] as? [String: Any] else {
            return nil
        }
        
        return defaultConfig
    }
    
    private func getUserLunchChoiceForSchedule(_ schedule: BellSchedule) -> String {
        // Get the lunch group ID for this schedule
        let groupId = schedule.effectiveLunchGroupId
        
        // Get user's selection from UserProfile
        let userProfile = UserProfileService.shared.currentProfile
        
        if let selectedLunch = userProfile.selectedLunches[groupId] {
            return selectedLunch
        }
        
        // Default fallback - return first available lunch option
        // This ensures the app doesn't crash if user hasn't selected yet
        return "6"  // West Chicago default
    }
    
    private func getScheduleKey(_ schedule: BellSchedule) -> String? {
        // Try to find the schedule key by matching against district data
        guard let districtData = schoolDataService.currentDistrictData,
              let schoolLevel = schoolDataService.currentSchoolLevel,
              let levelSchedules = districtData.bellSchedules?[schoolLevel] else {
            return nil
        }
        
        // Find the key that matches this schedule
        for (key, sched) in levelSchedules {
            if sched.name == schedule.name {
                return key
            }
        }
        
        return nil
    }
    
    // MARK: - Current Period Info
    
    var currentPeriod: DisplayPeriod? {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let now = formatter.string(from: currentTime)
        
        return displayPeriods.first { period in
            period.startTime <= now && now < period.endTime
        }
    }
    
    var nextPeriod: DisplayPeriod? {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let now = formatter.string(from: currentTime)
        
        return displayPeriods.first { $0.startTime > now }
    }
    
    // MARK: - Watch/ContentView Display Data
    
    var watchTimeRemaining: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let nowString = formatter.string(from: currentTime)
        
        // Check if in a period
        if let current = displayPeriods.first(where: { $0.startTime <= nowString && nowString < $0.endTime }) {
            return calculateTimeRemaining(until: current.endTime)
        }
        
        // Check if before next period
        if let next = displayPeriods.first(where: { $0.startTime > nowString }) {
            return calculateTimeRemaining(until: next.startTime)
        }
        
        return "--:--"
    }
    
    var watchCurrentEvent: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let nowString = formatter.string(from: currentTime)
        
        // Check if in a period
        if let current = displayPeriods.first(where: { $0.startTime <= nowString && nowString < $0.endTime }) {
            return current.displayName
        }
        
        // Check if between periods
        if displayPeriods.first(where: { $0.startTime > nowString }) != nil {
            // Check if school hasn't started
            if let first = displayPeriods.first, nowString < first.startTime {
                return "Before School"
            }
            return "Passing Period"
        }
        
        return "After School"
    }
    
    var watchNextEvent: String? {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let nowString = formatter.string(from: currentTime)
        
        // Find next period
        if let next = displayPeriods.first(where: { $0.startTime > nowString }) {
            return next.displayName
        }
        
        return nil
    }
    
    // MARK: - Time Calculations
    
    private func calculateTimeRemaining(until targetTime: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        
        guard let target = formatter.date(from: targetTime) else {
            return "--:--"
        }
        
        let calendar = Calendar.current
        let now = currentTime
        
        // Adjust target to today
        var components = calendar.dateComponents([.hour, .minute], from: target)
        components.year = calendar.component(.year, from: now)
        components.month = calendar.component(.month, from: now)
        components.day = calendar.component(.day, from: now)
        
        guard let adjustedTarget = calendar.date(from: components) else {
            return "--:--"
        }
        
        let diff = adjustedTarget.timeIntervalSince(now)
        
        if diff <= 0 {
            return "0:00"
        }
        
        let minutes = Int(diff) / 60
        let seconds = Int(diff) % 60
        
        if minutes >= 60 {
            let hours = minutes / 60
            let mins = minutes % 60
            return "\(hours)h \(mins)m"
        }
        
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    // MARK: - Public API for Lunch Selection
    
    /// Get available lunch options for current district
    func getAvailableLunchOptions() -> [LunchOption] {
        guard let districtId = currentDistrict?.districtId,
              let engine = LunchEngineFactory.getEngine(for: districtId, schoolLevel: nil) else {
            return []
        }
        
        return engine.getLunchOptions(districtId: districtId, schoolLevel: nil)
    }
    
    /// Check if lunch selection is required
    var isLunchSelectionRequired: Bool {
        guard let districtId = currentDistrict?.districtId else { return false }
        return LunchEngineFactory.getEngine(for: districtId, schoolLevel: nil) != nil
    }
    
    // MARK: - Compatibility Methods
    
    /// Compatibility method for existing code
    func updateSchedule() {
        updateDisplay()
    }
}
