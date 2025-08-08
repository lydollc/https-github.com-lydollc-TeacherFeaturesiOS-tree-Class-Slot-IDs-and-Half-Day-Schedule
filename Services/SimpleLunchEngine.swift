// SimpleLunchEngine.swift
// Simple wave-based lunch engine for most districts

import Foundation

class SimpleLunchEngine: LunchEngine {
    
    func generateSchedule(baseSchedule: [BellPeriod], userChoice: String, districtId: String) -> [BellPeriod] {
        guard let config = LunchConfigurationLoader.loadConfig(for: districtId),
              let waves = config.getWaves("waves"),
              let userWave = waves["lunch\(userChoice)"] else {
            // No lunch configuration found, return original schedule
            return baseSchedule
        }
        
        let affectedPeriods = config.getStringArray("affectedPeriods") ?? []
        
        // Generate personalized schedule based on user's lunch choice
        var personalizedSchedule: [BellPeriod] = []
        var processedPeriods = Set<String>()
        
        for period in baseSchedule {
            if affectedPeriods.contains(period.id) && !processedPeriods.contains(period.id) {
                // This is a lunch period - generate the wave sequence
                let waveSequence = generateWaveSequence(
                    wave: userWave,
                    basePeriod: period,
                    allPeriods: baseSchedule
                )
                personalizedSchedule.append(contentsOf: waveSequence)
                
                // Mark all affected periods as processed
                affectedPeriods.forEach { processedPeriods.insert($0) }
            } else if !processedPeriods.contains(period.id) {
                // Regular period, add as-is
                personalizedSchedule.append(period)
            }
        }
        
        return personalizedSchedule
    }
    
    func getLunchOptions(districtId: String, schoolLevel: String?) -> [LunchOption] {
        guard let config = LunchConfigurationLoader.loadConfig(for: districtId, schoolLevel: schoolLevel),
              let lunchOptions = config.getStringDictionary("lunchOptions") else {
            return []
        }
        
        return lunchOptions.map { key, value in
            LunchOption(
                id: key,
                displayName: value,
                description: "Lunch during period \(key)"
            )
        }.sorted { $0.id < $1.id }
    }
    
    func validateChoice(_ choice: String, districtId: String, schoolLevel: String?) -> Bool {
        let availableOptions = getLunchOptions(districtId: districtId, schoolLevel: schoolLevel)
        return availableOptions.contains { $0.id == choice }
    }
    
    // MARK: - Private Helpers
    
    private func generateWaveSequence(wave: [[Any]], basePeriod: BellPeriod, allPeriods: [BellPeriod]) -> [BellPeriod] {
        var sequence: [BellPeriod] = []
        let totalDuration = calculateTotalDuration(basePeriod)
        let segmentDuration = totalDuration / wave.count
        
        for (index, waveItem) in wave.enumerated() {
            guard waveItem.count >= 2,
                  let type = waveItem[0] as? String,
                  let periods = waveItem[1] as? [String] else {
                continue
            }
            
            let displayName = waveItem.count > 2 ? waveItem[2] as? String : nil
            let groupId = waveItem.count > 3 ? waveItem[3] as? String : nil
            
            let startOffset = segmentDuration * index
            let endOffset = segmentDuration * (index + 1)
            
            let period = BellPeriod(
                id: groupId ?? "\(basePeriod.id)-\(index)",
                period: displayName ?? type.capitalized,
                name: displayName ?? generateDisplayName(for: type, periods: periods),
                startTime: addMinutesToTime(basePeriod.startTime, minutes: startOffset),
                endTime: addMinutesToTime(basePeriod.startTime, minutes: endOffset),
                isOptional: false,
                isLunch: type == "lunch"
            )
            
            sequence.append(period)
        }
        
        return sequence
    }
    
    private func generateDisplayName(for type: String, periods: [String]) -> String {
        switch type {
        case "lunch":
            return "Lunch"
        case "class":
            if periods.count == 1 {
                return "Period \(periods[0])"
            } else {
                return "Period \(periods.joined(separator: "/"))"
            }
        default:
            return type.capitalized
        }
    }
    
    private func calculateTotalDuration(_ period: BellPeriod) -> Int {
        let startComponents = period.startTime.split(separator: ":").compactMap { Int($0) }
        let endComponents = period.endTime.split(separator: ":").compactMap { Int($0) }
        
        guard startComponents.count == 2, endComponents.count == 2 else { return 50 }
        
        let startMinutes = startComponents[0] * 60 + startComponents[1]
        let endMinutes = endComponents[0] * 60 + endComponents[1]
        
        return endMinutes - startMinutes
    }
    
    private func addMinutesToTime(_ time: String, minutes: Int) -> String {
        let components = time.split(separator: ":").compactMap { Int($0) }
        guard components.count == 2 else { return time }
        
        let totalMinutes = components[0] * 60 + components[1] + minutes
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        
        return String(format: "%02d:%02d", hours, mins)
    }
}

// MARK: - BellPeriod Extension for Engine

extension BellPeriod {
    init(id: String, period: String, name: String, startTime: String, endTime: String, isOptional: Bool, isLunch: Bool) {
        self.id = id
        self.period = period
        self.name = name
        self.startTime = startTime
        self.endTime = endTime
        self.isOptional = isOptional
        self.isLunch = isLunch
    }
}