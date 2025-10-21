// ScheduleService.swift
// Complete file with lunch engine integration

import Foundation
import Combine

class ScheduleService: ObservableObject {
    static let shared = ScheduleService()
    
    @Published var displayPeriods: [DisplayPeriod] = []
    @Published var currentTime: Date = Date()
    
    private let schoolDataService = SchoolDataService.shared
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    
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
        
        // Initial display update
        updateDisplay()
    }
    
    deinit {
        timer?.invalidate()
        cancellables.removeAll()
    }
    
    // MARK: - Display Update (Core Logic)
    
    private func updateDisplay() {
        guard let district = schoolDataService.currentDistrictData,
              let _ = schoolDataService.primarySchool,
              let schedule = BellScheduleService.shared.currentBellSchedule else {
            displayPeriods = []
            return
        }
        
        // Get base periods from the schedule
        let basePeriods = schedule.getPeriods()
        
        // Process with lunch engine if available
        let processed = processWithLunchEngine(basePeriods, district: district, schedule: schedule)
        
        // Only update if the value actually changed
        if displayPeriods != processed {
            displayPeriods = processed
        }
    }
    
    // MARK: - Lunch Engine Integration
    
    private func processWithLunchEngine(_ periods: [BellPeriod], district: DistrictData, schedule: BellSchedule) -> [DisplayPeriod] {
        
        // Check if district has lunch configuration
        guard let lunchConfig = loadLunchConfigDictionary(for: district.districtId) else {
            // No lunch engine - return periods as-is
            return periods.map { $0.toDisplayPeriod() }
        }
        
        // Determine which engine to use based on lunch configuration
        guard let engineType = lunchConfig["engine"] as? String else {
            return periods.map { $0.toDisplayPeriod() }
        }
        
        // Get user's lunch choice from the profile (your existing system)
        let userLunchChoice = getUserLunchChoiceForSchedule(schedule)
        
        // Route to appropriate engine based on type
        let processed: [DisplayPeriod]
        
        switch engineType.lowercased() {
        case "wavesplit":
            processed = WaveSplitLunchEngine.processLunch(
                periods: periods,
                userLunchChoice: userLunchChoice,
                lunchConfig: lunchConfig,
                scheduleType: getScheduleKey(schedule)
            )
            
        case "simple":
            // TODO: Implement SimpleLunchEngine processing
            processed = periods.map { $0.toDisplayPeriod() }
            
        case "bookend":
            // TODO: Implement BookendLunchEngine processing
            processed = periods.map { $0.toDisplayPeriod() }
            
        case "staggered":
            // TODO: Implement StaggeredLunchEngine processing
            processed = periods.map { $0.toDisplayPeriod() }
            
        default:
            print("Unknown lunch engine type: \(engineType)")
            processed = periods.map { $0.toDisplayPeriod() }
        }
        
        return processed
    }
    
    // MARK: - Helper Methods
    
    private func loadLunchConfigDictionary(for districtId: String) -> [String: Any]? {
        guard let url = Bundle.main.url(forResource: districtId, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let lunchConfig = json["lunchConfiguration"] as? [String: Any] else {
            return nil
        }
        
        return lunchConfig
    }
    
    private func getUserLunchChoiceForSchedule(_ schedule: BellSchedule) -> String {
        // Get the lunch group ID for this schedule
        let groupId = schedule.effectiveLunchGroupId
        
        // Get user's selection from UserProfile (your existing system)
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
    
    /// Set user's lunch choice
    func setLunchChoice(_ periodId: String) {
        UserDefaults.standard.set(periodId, forKey: "selectedLunchPeriod")
        updateDisplay() // Refresh the schedule
    }
    
    /// Check if lunch selection is required
    var isLunchSelectionRequired: Bool {
        guard let districtId = currentDistrict?.districtId else { return false }
        return LunchEngineFactory.getEngine(for: districtId, schoolLevel: nil) != nil
    }
    
    /// Check if user has selected a lunch
    var hasSelectedLunch: Bool {
        return UserDefaults.standard.string(forKey: "selectedLunchPeriod") != nil
    }
    
    // MARK: - Compatibility Methods
    
    /// Compatibility method for existing code
    func updateSchedule() {
        updateDisplay()
    }
}
