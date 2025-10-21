// WaveSplitLunchEngine.swift
// Generic wave-split lunch engine for West Chicago and similar districts
// Updated to conform to LunchEngine protocol

import Foundation

// MARK: - LunchEngine Protocol Conformance

class WaveSplitLunchEngine: LunchEngine {
    
    func generateSchedule(baseSchedule: [BellPeriod], userChoice: String, districtId: String) -> [BellPeriod] {
        guard let config = LunchConfigurationLoader.loadConfig(for: districtId, schoolLevel: nil) else {
            print("WaveSplitLunchEngine: No configuration found for \(districtId)")
            return baseSchedule
        }
        
        // Convert DisplayPeriod back to BellPeriod
        let displayPeriods = WaveSplitLunchEngine.processLunch(
            periods: baseSchedule,
            userLunchChoice: userChoice,
            lunchConfig: config.configuration
        )
        
        // Convert DisplayPeriods back to BellPeriods for consistency
        return convertDisplayPeriodsToBellPeriods(displayPeriods, originalPeriods: baseSchedule)
    }
    
    func getLunchOptions(districtId: String, schoolLevel: String?) -> [LunchOption] {
        guard let config = LunchConfigurationLoader.loadConfig(for: districtId, schoolLevel: schoolLevel),
              let lunchOptions = config.configuration["lunchOptions"] as? [String: String] else {
            return []
        }
        
        // Return lunch options sorted by ID
        return lunchOptions.map { key, value in
            LunchOption(
                id: key,
                displayName: value,
                description: "Lunch during period \(key)",
                startTime: "00:00",  // TODO: Get actual times from schedule
                endTime: "00:00"
            )
        }.sorted { $0.id < $1.id }
    }
    
    func validateChoice(_ choice: String, districtId: String, schoolLevel: String?) -> Bool {
        let options = getLunchOptions(districtId: districtId, schoolLevel: schoolLevel)
        return options.contains { $0.id == choice }
    }
    
    // MARK: - Helper Methods
    
    private func convertDisplayPeriodsToBellPeriods(_ displayPeriods: [DisplayPeriod], originalPeriods: [BellPeriod]) -> [BellPeriod] {
        return displayPeriods.map { displayPeriod in
            // Try to find original period for metadata
            if let original = originalPeriods.first(where: { $0.id == displayPeriod.id }) {
                return original
            }
            
            // Create new BellPeriod from DisplayPeriod
            return BellPeriod(
                id: displayPeriod.id,
                period: displayPeriod.id,
                name: displayPeriod.displayName,
                startTime: displayPeriod.startTime,
                endTime: displayPeriod.endTime,
                isOptional: displayPeriod.isOptional,
                isLunch: displayPeriod.isLunch
            )
        }
    }
}

// MARK: - Static Processing Methods (Original Implementation)

extension WaveSplitLunchEngine {
    
    /// Process periods using wave-split lunch configuration from JSON
    /// - Parameters:
    ///   - periods: All bell periods for the current schedule
    ///   - userLunchChoice: User's selected lunch period (e.g., "4", "5", etc.)
    ///   - lunchConfig: Lunch configuration from district JSON
    ///   - scheduleType: Optional schedule type for schedule-specific configurations
    /// - Returns: Display periods with lunch applied and periods merged as needed
    static func processLunch(
        periods: [BellPeriod],
        userLunchChoice: String,
        lunchConfig: [String: Any],
        scheduleType: String? = nil
    ) -> [DisplayPeriod] {
        
        // Validate configuration
        guard let engine = lunchConfig["engine"] as? String,
              engine == "waveSplit",
              let affectedPeriods = lunchConfig["affectedPeriods"] as? [String] else {
            return periods.map { $0.toDisplayPeriod() }
        }
        
        // Check for schedule-specific configuration first
        var waves: [String: [[Any]]]?
        
        if let scheduleType = scheduleType,
           let scheduleSpecific = lunchConfig["scheduleSpecific"] as? [String: Any],
           let specificConfig = scheduleSpecific[scheduleType] as? [String: Any],
           let specificWaves = specificConfig["waves"] as? [String: [[Any]]] {
            waves = specificWaves
        } else if let defaultWaves = lunchConfig["waves"] as? [String: [[Any]]] {
            // Fall back to default waves if no schedule-specific config
            waves = defaultWaves
        }
        
        guard let waves = waves else {
            return periods.map { $0.toDisplayPeriod() }
        }
        
        // Find the pattern for the user's lunch choice
        let lunchKey = "lunch\(userLunchChoice)"
        guard let wavePattern = waves[lunchKey] else {
            print("Warning: No wave pattern found for \(lunchKey)")
            return periods.map { $0.toDisplayPeriod() }
        }
        
        var result: [DisplayPeriod] = []
        var processedPeriodIds = Set<String>()
        
        // Process all periods in order
        for period in periods {
            if processedPeriodIds.contains(period.id) {
                continue
            }
            
            if affectedPeriods.contains(period.id) ||
               period.id.contains("-") {  // Handle combined periods like "4-5-6"
                if processedPeriodIds.isEmpty || !affectedPeriods.contains(where: { processedPeriodIds.contains($0) }) {
                    let lunchBlockPeriods = processLunchBlock(
                        wavePattern: wavePattern,
                        allPeriods: periods,
                        affectedPeriods: affectedPeriods
                    )
                    result.append(contentsOf: lunchBlockPeriods)
                    
                    // Mark all affected periods and combined periods as processed
                    affectedPeriods.forEach { processedPeriodIds.insert($0) }
                    periods.filter { $0.id.contains("-") }.forEach { processedPeriodIds.insert($0.id) }
                }
            } else {
                result.append(period.toDisplayPeriod())
            }
        }
        
        return result
    }
    
    /// Process the lunch block based on wave pattern
    private static func processLunchBlock(
        wavePattern: [[Any]],
        allPeriods: [BellPeriod],
        affectedPeriods: [String]
    ) -> [DisplayPeriod] {
        
        var blockResult: [DisplayPeriod] = []
        
        // Each segment is: [type, periods, displayName?, linkedId?]
        for segment in wavePattern {
            guard segment.count >= 2,
                  let type = segment[0] as? String,
                  let periodIds = segment[1] as? [String] else {
                continue
            }
            
            // Extract optional display name and linked ID
            let displayName = segment.count > 2 ? segment[2] as? String : nil
            let linkedId: String? = {
                guard segment.count > 3, let rawId = segment[3] as? String else { return nil }
                return rawId.replacingOccurrences(of: "/", with: "-")
            }()
            
            // Get the actual period objects
            let segmentPeriods = allPeriods.filter { periodIds.contains($0.id) }
            guard !segmentPeriods.isEmpty else { continue }
            
            if type == "lunch" {
                // Create lunch period
                if let lunchPeriod = segmentPeriods.first {
                    blockResult.append(DisplayPeriod(
                        id: "lunch-\(lunchPeriod.id)",
                        displayName: "Lunch",
                        startTime: lunchPeriod.startTime,
                        endTime: lunchPeriod.endTime,
                        isLunch: true,
                        isOptional: false,
                        linkedId: nil
                    ))
                }
            } else if type == "class" {
                if segmentPeriods.count == 1 {
                    // Single period (might be split)
                    let period = segmentPeriods[0]
                    blockResult.append(DisplayPeriod(
                        id: period.id,
                        displayName: displayName ?? period.displayName,
                        startTime: period.startTime,
                        endTime: period.endTime,
                        isLunch: false,
                        isOptional: false,
                        linkedId: linkedId
                    ))
                } else if segmentPeriods.count > 1 {
                    // Multiple contiguous periods - merge them
                    // Sort by start time to ensure correct order
                    let sortedPeriods = segmentPeriods.sorted { $0.startTime < $1.startTime }
                    
                    if let first = sortedPeriods.first, let last = sortedPeriods.last {
                        let mergedId = periodIds.joined(separator: "-")
                        let mergedName = displayName ?? "Period \(periodIds.joined(separator: "/"))"
                        
                        blockResult.append(DisplayPeriod(
                            id: mergedId,
                            displayName: mergedName,
                            startTime: first.startTime,
                            endTime: last.endTime,
                            isLunch: false,
                            isOptional: false,
                            linkedId: nil
                        ))
                    }
                }
            }
        }
        
        return blockResult
    }
}

// MARK: - BellPeriod Extension

extension BellPeriod {
    func toDisplayPeriod() -> DisplayPeriod {
        return DisplayPeriod(
            id: self.id,
            displayName: self.displayName,
            startTime: self.startTime,
            endTime: self.endTime,
            isLunch: self.isLunch,
            isOptional: self.isOptional,
            linkedId: nil
        )
    }
}
