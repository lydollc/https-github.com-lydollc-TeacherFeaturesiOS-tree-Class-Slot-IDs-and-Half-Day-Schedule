// WaveSplitLunchEngine.swift
// Conforms to LunchEngine protocol
// Reads configuration from district JSON dynamically

import Foundation

class WaveSplitLunchEngine: LunchEngine {
    
    // MARK: - LunchEngine Protocol Implementation
    
    func generateSchedule(
        baseSchedule: [BellPeriod],
        userChoice: String,
        districtId: String
    ) -> [BellPeriod] {
        
        guard let config = loadLunchConfiguration(for: districtId),
              let affectedPeriods = config["affectedPeriods"] as? [String],
              let waves = config["waves"] as? [String: [[Any]]] else {
            // No lunch config - return base schedule unchanged
            return baseSchedule
        }
        
        // Get the wave pattern for this lunch choice
        let lunchKey = "lunch\(userChoice)"
        guard let wavePattern = waves[lunchKey] else {
            print("âš ï¸ No wave pattern found for \(lunchKey)")
            return baseSchedule
        }
        
        var result: [BellPeriod] = []
        var processedIds = Set<String>()
        
        for period in baseSchedule {
            if processedIds.contains(period.id) {
                continue
            }
            
            // Check if this is part of the lunch block
            if affectedPeriods.contains(period.id) {
                // Process the entire lunch block at once
                let lunchBlockPeriods = processLunchBlock(
                    baseSchedule: baseSchedule,
                    wavePattern: wavePattern,
                    affectedPeriods: affectedPeriods
                )
                result.append(contentsOf: lunchBlockPeriods)
                
                // Mark all affected periods as processed
                affectedPeriods.forEach { processedIds.insert($0) }
            } else {
                // Regular period - keep as is
                result.append(period)
                processedIds.insert(period.id)
            }
        }
        
        return result
    }
    
    func getLunchOptions(districtId: String, schoolLevel: String?) -> [LunchOption] {
        guard let config = loadLunchConfiguration(for: districtId),
              let lunchOptions = config["lunchOptions"] as? [String: String] else {
            return []
        }
        
        // Convert the lunchOptions dictionary to LunchOption array
        return lunchOptions
            .sorted { $0.key < $1.key } // Sort by period number
            .map { periodId, displayName in
                LunchOption(
                    id: periodId,
                    displayName: displayName,
                    description: "",
                    startTime: "",
                    endTime: ""
                )
            }
    }
    
    func validateChoice(_ choice: String, districtId: String, schoolLevel: String?) -> Bool {
        guard let config = loadLunchConfiguration(for: districtId),
              let lunchOptions = config["lunchOptions"] as? [String: String] else {
            return false
        }
        
        return lunchOptions.keys.contains(choice)
    }
    
    // MARK: - Private Helpers
    
    /// Load lunch configuration from district JSON
    private func loadLunchConfiguration(for districtId: String) -> [String: Any]? {
        guard let url = Bundle.main.url(forResource: districtId, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let lunchConfig = json["lunchConfiguration"] as? [String: Any] else {
            return nil
        }
        
        // Handle "default" wrapper (for districts with single lunch configuration)
        if let defaultConfig = lunchConfig["default"] as? [String: Any],
           defaultConfig["engine"] as? String == "waveSplit" {
            return defaultConfig
        }
        
        // Direct configuration (for districts with level-specific lunch configurations)
        if lunchConfig["engine"] as? String == "waveSplit" {
            return lunchConfig
        }
        
        return nil
    }
    
    /// Process the lunch block based on wave configuration from JSON
    private func processLunchBlock(
        baseSchedule: [BellPeriod],
        wavePattern: [[Any]],
        affectedPeriods: [String]
    ) -> [BellPeriod] {
        
        var result: [BellPeriod] = []
        
        // Process each segment in the wave pattern
        for segment in wavePattern {
            guard let segmentArray = segment as? [Any],
                  segmentArray.count >= 2,
                  let segmentType = segmentArray[0] as? String,
                  let periodIds = segmentArray[1] as? [String] else {
                continue
            }
            
            if segmentType == "lunch" {
                // Create lunch period
                if let lunchPeriod = baseSchedule.first(where: { periodIds.contains($0.id) }) {
                    result.append(createLunchPeriod(basePeriod: lunchPeriod))
                }
            } else if segmentType == "class" {
                // Create class period (possibly combined)
                let displayName = segmentArray.count > 2 ? segmentArray[2] as? String : nil
                let linkedId = segmentArray.count > 3 ? segmentArray[3] as? String : nil
                
                if periodIds.count == 1 {
                    // Single period - create with linkedId
                    if let period = baseSchedule.first(where: { $0.id == periodIds[0] }) {
                        result.append(createSinglePeriod(basePeriod: period, linkedId: linkedId))
                    }
                } else {
                    // Combined period
                    let periods = periodIds.compactMap { id in
                        baseSchedule.first { $0.id == id }
                    }
                    let name = displayName ?? "Period \(periodIds.joined(separator: "/"))"
                    let combinedId = periodIds.joined(separator: "-")
                    result.append(createCombinedPeriod(periods: periods, name: name, id: combinedId, linkedId: linkedId))
                }
            }
        }
        
        return result
    }
    
    /// Create a lunch period BellPeriod
    private func createLunchPeriod(basePeriod: BellPeriod) -> BellPeriod {
        return BellPeriod(
            id: basePeriod.id,
            period: basePeriod.period,
            name: "Lunch",
            startTime: basePeriod.startTime,
            endTime: basePeriod.endTime,
            isOptional: false,
            isLunch: true
        )
    }
    
    /// Create a single class period BellPeriod with linkedId
    private func createSinglePeriod(basePeriod: BellPeriod, linkedId: String?) -> BellPeriod {
        return BellPeriod(
            id: basePeriod.id,
            period: basePeriod.period,
            name: basePeriod.name,
            startTime: basePeriod.startTime,
            endTime: basePeriod.endTime,
            isOptional: basePeriod.isOptional,
            isLunch: false,
            linkedId: linkedId
        )
    }
    
    /// Create a combined period BellPeriod
    private func createCombinedPeriod(
        periods: [BellPeriod],
        name: String,
        id: String,
        linkedId: String? = nil
    ) -> BellPeriod {
        guard let firstPeriod = periods.first,
              let lastPeriod = periods.last else {
            return BellPeriod(
                id: id,
                period: id,
                name: name,
                startTime: "",
                endTime: "",
                isOptional: false,
                isLunch: false,
                linkedId: linkedId
            )
        }
        
        return BellPeriod(
            id: id,
            period: id,
            name: name,
            startTime: firstPeriod.startTime,
            endTime: lastPeriod.endTime,
            isOptional: false,
            isLunch: false,
            linkedId: linkedId
        )
    }
}

// MARK: - Static Convenience Methods

extension WaveSplitLunchEngine {
    
    /// Convenience method to check if a district has waveSplit lunch configuration
    static func hasLunchConfiguration(for districtId: String) -> Bool {
        let engine = WaveSplitLunchEngine()
        return !engine.getLunchOptions(districtId: districtId, schoolLevel: nil).isEmpty
    }
    
    /// Convenience method to get lunch options without instantiating
    static func getLunchOptions(for districtId: String) -> [LunchOption] {
        let engine = WaveSplitLunchEngine()
        return engine.getLunchOptions(districtId: districtId, schoolLevel: nil)
    }
}
