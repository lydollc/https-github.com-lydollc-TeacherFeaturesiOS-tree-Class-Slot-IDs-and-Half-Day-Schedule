// ScheduleService.swift - UPDATED FOR SINGLE SOURCE OF TRUTH
// Pure display/formatting helper that gets all data from SchoolDataService

import Foundation
import SwiftUI
import Combine

class ScheduleService: ObservableObject {
    static let shared = ScheduleService()
    
    // Display-only properties
    @Published var displayPeriods: [DisplayPeriod] = []
    @Published var currentTime = Date()
    
    // References to the real data sources
    private let schoolDataService = SchoolDataService.shared
    private let lunchManager = LunchSelectionManager.shared
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    
    // Computed properties - get data from SchoolDataService using new single source of truth
    var currentScheduleName: String {
        schoolDataService.currentBellSchedule?.name ?? "Schedule"
    }
    
    var currentSchool: School? {
        schoolDataService.primarySchool  // UPDATED: Use primarySchool instead of currentSchool
    }
    
    var currentDistrict: DistrictData? {
        schoolDataService.currentDistrictData
    }
    
    private init() {
        // Start timer for current time updates
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            self.currentTime = Date()
        }
        
        // Listen for changes from SchoolDataService using new single source of truth
        schoolDataService.$currentBellSchedule
            .sink { [weak self] _ in
                self?.updateDisplay()
            }
            .store(in: &cancellables)
        
        schoolDataService.$selectedSchools  // UPDATED: Listen to selectedSchools instead of currentSchool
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
//        NotificationCenter.default.addObserver(
//            self,
//            selector: #selector(lunchSelectionChanged),
//            name: .lunchSelectionChanged,
//            object: nil
//        )
        
        // Initial display update
        updateDisplay()
    }
    
    deinit {
        timer?.invalidate()
        cancellables.removeAll()
    }
    
    // MARK: - Display Update (Core Logic)
    
    private func updateDisplay() {
        // ROBUST FIX: Don't process during reset transitions
        guard let district = schoolDataService.currentDistrictData,
              let school = schoolDataService.primarySchool,  // UPDATED: Use primarySchool
              let schedule = schoolDataService.currentBellSchedule else {
            displayPeriods = []
            return
        }
        
        // Get periods from the selected schedule
        let periods = schedule.getPeriods()
        
        // Process for display (handle lunch configuration if present)
        displayPeriods = processForDisplay(periods, district: district)
    }
    
    // MARK: - Period Processing
    
    private func processForDisplay(_ periods: [BellPeriod], district: DistrictData) -> [DisplayPeriod] {
        // Get lunch selection from manager
        let userLunchChoice: String? = nil  // TODO: Update for multi-group lunch

        
        return periods.map { period in
            DisplayPeriod(
                id: period.id,
                displayName: period.displayName,
                startTime: period.startTime,
                endTime: period.endTime,
                isLunch: period.isLunch,
                isOptional: period.isOptional
            )
        }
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
    
    // MARK: - Watch Data
    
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
        if let next = displayPeriods.first(where: { $0.startTime > nowString }) {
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
    
    // MARK: - Helper Methods
    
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
    
    // MARK: - Compatibility Methods (for existing code that calls ScheduleService)
    
    func setManualSchedule(_ key: String?) {
        // This would need to be implemented in SchoolDataService if needed
        // For now, just log that it was called
    }
    
    // Add this method for BellScheduleTimeManager compatibility
    func updateSchedule() {
        // The simplified service updates automatically via Combine publishers
        // so this method doesn't need to do anything, but we keep it for compatibility
        updateDisplay()
    }
}
