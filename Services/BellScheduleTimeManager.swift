// BellScheduleTimeManager.swift - With Debug Logging
// Manages current period tracking and time calculations

import Foundation
import Combine

class BellScheduleTimeManager: ObservableObject {
    static let shared = BellScheduleTimeManager()
    
    @Published var currentPeriod: BellPeriod?
    @Published var nextPeriod: BellPeriod?
    @Published var timeRemaining: String = "--:--"
    
    private var timer: Timer?
    private var lastUpdateTime: Date?
    
    private init() {
        startTimer()
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            self.updateCurrentPeriod()
        }
    }
    
    func updateCurrentPeriod() {
        // Add throttling to prevent excessive updates
        if let lastUpdate = lastUpdateTime,
           Date().timeIntervalSince(lastUpdate) < 0.5 {
            return // Skip if we just updated less than 0.5 seconds ago
        }
        lastUpdateTime = Date()
        
        print("DEBUG BellScheduleTimeManager: updateCurrentPeriod() called")
        
        // Check if we're using SchoolDataService or ScheduleService
        // This might be the issue - it could be calling the wrong service
        
        guard let schedule = SchoolDataService.shared.currentBellSchedule else {
            print("DEBUG BellScheduleTimeManager: No schedule from SchoolDataService")
            
            // Try ScheduleService instead
            if ScheduleService.shared.displayPeriods.isEmpty {
                print("DEBUG BellScheduleTimeManager: No display periods from ScheduleService either")
                ScheduleService.shared.updateSchedule() // This might be causing the loop!
            }
            
            currentPeriod = nil
            nextPeriod = nil
            return
        }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let now = formatter.string(from: Date())
        
        let periods = schedule.getPeriods()
        
        // Find current period
        currentPeriod = periods.first { period in
            now >= period.startTime && now < period.endTime
        }
        
        // Find next period
        nextPeriod = periods.first { period in
            period.startTime > now
        }
        
        // Update time remaining
        if let current = currentPeriod {
            timeRemaining = calculateTimeRemaining(until: current.endTime)
        } else if let next = nextPeriod {
            timeRemaining = calculateTimeRemaining(until: next.startTime)
        } else {
            timeRemaining = "--:--"
        }
    }
    
    private func calculateTimeRemaining(until time: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        
        guard let targetDate = formatter.date(from: time) else {
            return "--:--"
        }
        
        let calendar = Calendar.current
        let now = Date()
        
        // Adjust target to today
        var components = calendar.dateComponents([.hour, .minute], from: targetDate)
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
        
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    deinit {
        timer?.invalidate()
    }
}