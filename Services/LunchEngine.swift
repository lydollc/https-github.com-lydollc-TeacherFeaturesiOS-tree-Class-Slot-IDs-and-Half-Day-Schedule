// LunchEngine.swift
// Core lunch engine system

import Foundation

// MARK: - Lunch Engine Protocol

protocol LunchEngine {
    func generateSchedule(
        baseSchedule: [BellPeriod],
        userChoice: String,
        districtId: String
    ) -> [BellPeriod]
    
    func getLunchOptions(districtId: String, schoolLevel: String?) -> [LunchOption]
    func validateChoice(_ choice: String, districtId: String, schoolLevel: String?) -> Bool
}

// MARK: - Supporting Models

struct LunchOption: Identifiable {
    let id: String
    let displayName: String
    let description: String
}

// MARK: - Engine Factory

class LunchEngineFactory {
    static func getEngine(for districtId: String, schoolLevel: String? = nil) -> LunchEngine? {
        guard let config = LunchConfigurationLoader.loadConfig(for: districtId, schoolLevel: schoolLevel) else {
            return nil
        }
        
        switch config.engine.lowercased() {
        case "simple", "wavesplit":
            return SimpleLunchEngine()
        case "bookend":
            return BookendLunchEngine()
        case "compression":
            return CompressionLunchEngine()
        case "staggered":
            return StaggeredLunchEngine()
        default:
            print("Warning: Unknown lunch engine '\(config.engine)' for \(districtId)")
            return nil
        }
    }
}

// MARK: - Configuration Loader

struct LunchEngineConfig {
    let engine: String
    let districtId: String
    let schoolLevel: String?
    let configuration: [String: Any]
}

class LunchConfigurationLoader {
    static func loadConfig(for districtId: String, schoolLevel: String? = nil) -> LunchEngineConfig? {
        guard let url = Bundle.main.url(forResource: districtId, withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        
        do {
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            guard let lunchConfigJSON = json?["lunchConfiguration"] as? [String: Any] else {
                return nil
            }
            
            return parseLunchConfig(lunchConfigJSON, districtId: districtId, schoolLevel: schoolLevel)
        } catch {
            print("Failed to load lunch configuration for \(districtId): \(error)")
            return nil
        }
    }
    
    private static func parseLunchConfig(_ json: [String: Any], districtId: String, schoolLevel: String?) -> LunchEngineConfig? {
        // Handle level-specific configuration (like St. Charles)
        if let level = schoolLevel, let levelConfig = json[level] as? [String: Any] {
            guard let engine = levelConfig["engine"] as? String else { return nil }
            return LunchEngineConfig(
                engine: engine,
                districtId: districtId,
                schoolLevel: level,
                configuration: levelConfig
            )
        }
        
        // Handle direct configuration (like Glenbard, West Chicago)
        if let engine = json["engine"] as? String {
            return LunchEngineConfig(
                engine: engine,
                districtId: districtId,
                schoolLevel: schoolLevel,
                configuration: json
            )
        }
        
        return nil
    }
}

// MARK: - Configuration Helper

extension LunchEngineConfig {
    func getString(_ key: String) -> String? {
        return configuration[key] as? String
    }
    
    func getInt(_ key: String) -> Int? {
        return configuration[key] as? Int
    }
    
    func getStringArray(_ key: String) -> [String]? {
        return configuration[key] as? [String]
    }
    
    func getStringDictionary(_ key: String) -> [String: String]? {
        return configuration[key] as? [String: String]
    }
    
    func getWaves(_ key: String) -> [String: [[Any]]]? {
        return configuration[key] as? [String: [[Any]]]
    }
}

func testLunchEngines() {
    let testCases = [
        ("il_westchicago_94", nil),
        ("il_glenbard_87", nil),
        ("il_stcharles_303", "high"),
        ("il_stcharles_303", "middle"),
        ("il_lyons_204", nil),
        ("ks_springhill_230", "high"),
        ("ks_springhill_230", "middle")
    ]
    
    for (districtId, schoolLevel) in testCases {
        print("\n--- Testing \(districtId) \(schoolLevel ?? "default") ---")
        
        if let engine = LunchEngineFactory.getEngine(for: districtId, schoolLevel: schoolLevel) {
            print("✅ Engine created: \(type(of: engine))")
            
            let options = engine.getLunchOptions(districtId: districtId, schoolLevel: schoolLevel)
            print("   Lunch options: \(options.count)")
            for option in options {
//                print("     - \(option.id): \(option.displayName)")
            }
        } else {
            print("❌ No engine available")
        }
    }
}
