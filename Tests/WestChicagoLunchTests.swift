// WestChicagoRealDataTests.swift
// Test the engine with actual West Chicago JSON data
// Add this to your Tests folder

import XCTest
@testable import TeacherFeaturesiPhone

class WestChicagoRealDataTests: XCTestCase {
    
    // MARK: - Test Loading Real JSON
    
    func testLoadWestChicagoJSON() {
        // Test that we can load the actual JSON file
        guard let url = Bundle.main.url(forResource: "il_westchicago_94", withExtension: "json") else {
            XCTFail("Could not find il_westchicago_94.json in bundle")
            return
        }
        
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            XCTFail("Could not parse JSON")
            return
        }
        
        // Verify basic structure
        XCTAssertEqual(json["districtId"] as? String, "il_westchicago_94")
        XCTAssertEqual(json["version"] as? String, "5.0.0")
        
        // Verify lunch configuration exists
        guard let lunchConfig = json["lunchConfiguration"] as? [String: Any] else {
            XCTFail("No lunch configuration found")
            return
        }
        
        XCTAssertEqual(lunchConfig["engine"] as? String, "waveSplit")
        
        print("✅ JSON loaded successfully")
    }
    
    // MARK: - Test Engine with Real Schedule
    
    func testRegularScheduleWithLunch4() {
        // Load the actual regular schedule from JSON
        guard let periods = loadRealSchedule(scheduleKey: "regular") else {
            XCTFail("Could not load regular schedule")
            return
        }
        
        guard let lunchConfig = loadLunchConfig() else {
            XCTFail("Could not load lunch configuration")
            return
        }
        
        // Test with Lunch 4
        let result = WaveSplitLunchEngine.processLunch(
            periods: periods,
            userLunchChoice: "4",
            lunchConfig: lunchConfig
        )
        
        // Verify structure
        print("\n📅 Regular Schedule with Lunch 4:")
        print("Total periods: \(result.count)")
        for (index, period) in result.enumerated() {
            let lunchFlag = period.isLunch ? "🍽️" : "  "
            print("\(lunchFlag) \(index + 1). \(period.displayName) (\(period.startTime)-\(period.endTime))")
        }
        
        // Find lunch
        let lunch = result.first(where: { $0.isLunch })
        XCTAssertNotNil(lunch, "Should have a lunch period")
        XCTAssertEqual(lunch?.startTime, "11:03", "Lunch should start at Period 4's time")
        XCTAssertEqual(lunch?.endTime, "11:26", "Lunch should end at Period 4's time")
        
        // Verify merged periods exist
        XCTAssertTrue(result.contains(where: { $0.displayName == "Period 5/6" }))
        XCTAssertTrue(result.contains(where: { $0.displayName == "Period 7/8" }))
        
        // Verify unaffected periods
        XCTAssertTrue(result.contains(where: { $0.id == "0" && $0.displayName == "Period 0" }))
        XCTAssertTrue(result.contains(where: { $0.id == "9" && $0.displayName == "Period 9" }))
        XCTAssertTrue(result.contains(where: { $0.id == "10" && $0.displayName == "Period 10" }))
    }
    
    func testLateStartScheduleWithLunch6() {
        // Load the late start schedule
        guard let periods = loadRealSchedule(scheduleKey: "lateStart") else {
            XCTFail("Could not load lateStart schedule")
            return
        }
        
        guard let lunchConfig = loadLunchConfig() else {
            XCTFail("Could not load lunch configuration")
            return
        }
        
        // Test with Lunch 6
        let result = WaveSplitLunchEngine.processLunch(
            periods: periods,
            userLunchChoice: "6",
            lunchConfig: lunchConfig
        )
        
        print("\n📅 Late Start Schedule with Lunch 6:")
        print("Total periods: \(result.count)")
        for (index, period) in result.enumerated() {
            let lunchFlag = period.isLunch ? "🍽️" : "  "
            print("\(lunchFlag) \(index + 1). \(period.displayName) (\(period.startTime)-\(period.endTime))")
        }
        
        // Find lunch
        let lunch = result.first(where: { $0.isLunch })
        XCTAssertNotNil(lunch, "Should have a lunch period")
        XCTAssertEqual(lunch?.startTime, "12:20", "Lunch should start at Period 6's time")
        XCTAssertEqual(lunch?.endTime, "12:40", "Lunch should end at Period 6's time")
        
        // Verify merged periods
        XCTAssertTrue(result.contains(where: { $0.displayName == "Period 4/5" }))
        XCTAssertTrue(result.contains(where: { $0.displayName == "Period 7/8" }))
    }
    
    func testAllLunchOptions() {
        // Test all 5 lunch options with the regular schedule
        guard let periods = loadRealSchedule(scheduleKey: "regular") else {
            XCTFail("Could not load regular schedule")
            return
        }
        
        guard let lunchConfig = loadLunchConfig() else {
            XCTFail("Could not load lunch configuration")
            return
        }
        
        let lunchOptions = ["4", "5", "6", "7", "8"]
        
        print("\n📊 Testing all lunch options:")
        for option in lunchOptions {
            let result = WaveSplitLunchEngine.processLunch(
                periods: periods,
                userLunchChoice: option,
                lunchConfig: lunchConfig
            )
            
            let lunch = result.first(where: { $0.isLunch })
            XCTAssertNotNil(lunch, "Lunch \(option) should create a lunch period")
            print("✅ Lunch \(option): \(lunch?.startTime ?? "??")-\(lunch?.endTime ?? "??") - \(result.count) periods total")
        }
    }
    
    func testDenTimeIsPreserved() {
        // West Chicago has a "Den Time" period that should remain unchanged
        guard let periods = loadRealSchedule(scheduleKey: "regular") else {
            XCTFail("Could not load regular schedule")
            return
        }
        
        guard let lunchConfig = loadLunchConfig() else {
            XCTFail("Could not load lunch configuration")
            return
        }
        
        let result = WaveSplitLunchEngine.processLunch(
            periods: periods,
            userLunchChoice: "6",
            lunchConfig: lunchConfig
        )
        
        // Find Den Time
        let denTime = result.first(where: { $0.id == "den" })
        XCTAssertNotNil(denTime, "Den Time should be preserved")
        XCTAssertEqual(denTime?.displayName, "Den Time")
        XCTAssertEqual(denTime?.startTime, "10:28")
        XCTAssertEqual(denTime?.endTime, "10:58")
    }
    
    // MARK: - Helper Methods
    
    private func loadRealSchedule(scheduleKey: String) -> [BellPeriod]? {
        guard let url = Bundle.main.url(forResource: "il_westchicago_94", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        
        guard let bellSchedules = json["bellSchedules"] as? [String: Any],
              let highSchedules = bellSchedules["high"] as? [String: Any],
              let schedule = highSchedules[scheduleKey] as? [String: Any],
              let periodsArray = schedule["periods"] as? [[Any]] else {
            return nil
        }
        
        // Parse periods
        var periods: [BellPeriod] = []
        for periodData in periodsArray {
            guard periodData.count >= 4,
                  let id = periodData[0] as? String,
                  let name = periodData[1] as? String,
                  let startTime = periodData[2] as? String,
                  let endTime = periodData[3] as? String else {
                continue
            }
            
            let metadata = periodData.count > 4 ? periodData[4] as? [String: Bool] : nil
            let isLunch = metadata?["lunch"] ?? false
            let isOptional = false // We'll handle this separately if needed
            
            periods.append(BellPeriod(
                id: id,
                period: id,
                name: name,
                startTime: startTime,
                endTime: endTime,
                isOptional: isOptional,
                isLunch: isLunch
            ))
        }
        
        return periods
    }
    
    private func loadLunchConfig() -> [String: Any]? {
        guard let url = Bundle.main.url(forResource: "il_westchicago_94", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let lunchConfig = json["lunchConfiguration"] as? [String: Any] else {
            return nil
        }
        
        return lunchConfig
    }
}
