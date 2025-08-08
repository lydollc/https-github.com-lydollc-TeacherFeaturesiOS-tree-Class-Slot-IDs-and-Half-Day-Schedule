# Implementation Plan: Lunch Engine System

## Phase 1: Update JSON Files (All 5 Districts)

### 1. Glenbard District 87
**Engine:** `simple` with day-specific periods

```json
"lunchConfiguration": {
    "engine": "simple",
    "waveCount": 3,
    "lunchDuration": 21,
    "passingTime": 5,
    "daySpecific": {
        "wednesday": {"period": "7", "releaseTime": null},
        "thursday": {"period": "8", "releaseTime": null}
    }
}
```

**Changes needed:**
- Remove all `variants` objects from wednesday/thursday schedules
- Add `"hasLunch": true` to period 7 (Wed) and period 8 (Thu)
- Remove ~400 lines of redundant variant definitions

### 2. Lyons Township 204
**Engine:** `simple` with study hall

```json
"lunchConfiguration": {
    "engine": "simple",
    "waveCount": 2,
    "lunchDuration": 25,
    "includesStudyHall": true,
    "pattern": "lunch-study | study-lunch"
}
```

**Changes needed:**
- Remove all schedule variants
- Add `"hasLunch": true` to periods 4 or 5 depending on schedule
- Simplify from ~300 lines to ~40 lines

### 3. St. Charles 303
**Engine:** Mixed (`simple` for HS, `bookend` for MS)

```json
"lunchConfiguration": {
    "high": {
        "engine": "simple",
        "waveCount": 2,
        "lunchDuration": 21,
        "passingTime": 5
    },
    "middle": {
        "engine": "bookend",
        "lunchDuration": 25,
        "positions": ["start", "end"],
        "gradeAssignments": {
            "earlyRelease": {"A": ["7", "8"], "B": ["6"]}
        }
    }
}
```

**Changes needed:**
- Already partially simplified (MS done)
- Update HS schedules to remove variants
- Add `"hasLunch": true` flags

### 4. West Chicago 94
**Engine:** `compression`

```json
"lunchConfiguration": {
    "engine": "compression",
    "affectedPeriods": ["4", "5", "6", "7", "8"],
    "compressionBlocks": 5,
    "lunchOptions": ["4", "5", "6", "7", "8"],
    "blockPattern": {
        "lunch4": ["eat", "5/6", "7/8"],
        "lunch5": ["4/6a", "eat", "4/6b", "7/8"],
        "lunch6": ["4/5", "eat", "7/8"],
        "lunch7": ["4/5", "6/8a", "eat", "6/8b"],
        "lunch8": ["4/5", "6/7", "eat"]
    }
}
```

**Status:** Already updated in previous response
- JSON reduced from 800 to 100 lines

### 5. Spring Hill 230
**Engine:** Mixed (`staggered` for HS, `bookend` for MS)

```json
"lunchConfiguration": {
    "high": {
        "engine": "staggered",
        "waveCount": 3,
        "baseLunchDuration": 21,
        "earlyReleaseOffsets": {
            "monday_friday": -5,
            "tuesday_thursday": -5,
            "wednesday": -5,
            "testing": 0
        }
    },
    "middle": {
        "engine": "bookend",
        "lunchDuration": 25,
        "positions": ["start", "end"]
    }
}
```

**Status:** Already updated in previous response
- JSON reduced from 500 to 80 lines

---

## Phase 2: Create App Engine Infrastructure

### Core Files to Create:

#### 1. `LunchEngine.swift` (Protocol & Factory)
```swift
protocol LunchEngine {
    func generateSchedule(baseSchedule: [BellPeriod], 
                          userChoice: String, 
                          config: LunchConfiguration) -> [BellPeriod]
    func getLunchOptions(config: LunchConfiguration) -> [LunchOption]
    func validateChoice(_ choice: String, config: LunchConfiguration) -> Bool
}

class LunchEngineFactory {
    static func getEngine(for engineType: String) -> LunchEngine
}
```

#### 2. `SimpleLunchEngine.swift`
- Handles: Glenbard, Lyons, St. Charles HS
- Logic: Split period into N waves

#### 3. `BookendLunchEngine.swift`
- Handles: St. Charles MS, Spring Hill MS
- Logic: Lunch at start or end only

#### 4. `CompressionLunchEngine.swift`
- Handles: West Chicago
- Logic: Map 5 periods to 3 blocks

#### 5. `StaggeredLunchEngine.swift`
- Handles: Spring Hill HS
- Logic: Early release and staggered arrivals

---

## Phase 3: Update Existing Services

### 1. Update `SchoolDataModels.swift`
Add new lunch configuration structure:

```swift
struct LunchConfiguration: Codable {
    let engine: String
    let waveCount: Int?
    let lunchDuration: Int?
    let passingTime: Int?
    let daySpecific: [String: DayLunchConfig]?
    let compressionBlocks: Int?
    let blockPattern: [String: [String]]?
    let earlyReleaseOffsets: [String: Int]?
    // ... other optional parameters
}

struct DistrictData: Codable {
    // ... existing fields ...
    let lunchConfiguration: LunchConfiguration?
}
```

### 2. Update `BellScheduleTimeManager.swift`
Integrate lunch engine system:

```swift
func updateCurrentPeriod() {
    guard let schedule = schoolDataService.currentBellSchedule,
          let lunchConfig = schoolDataService.currentDistrictData?.lunchConfiguration else {
        // ... existing logic
        return
    }
    
    let engine = LunchEngineFactory.getEngine(for: lunchConfig.engine)
    let userLunch = UserDefaults.standard.string(forKey: "selectedLunch") ?? "A"
    
    let personalizedSchedule = engine.generateSchedule(
        baseSchedule: schedule.periods,
        userChoice: userLunch,
        config: lunchConfig
    )
    
    // ... rest of timing logic using personalizedSchedule
}
```

### 3. Update `SchoolDataService.swift`
Remove variant application logic, replace with engine calls:

```swift
func applyVariant(_ variant: ScheduleVariant, to basePeriods: [BellPeriod]) -> [BellPeriod] {
    // DEPRECATED - Remove this method
}

func getUserSchedule() -> [BellPeriod] {
    guard let config = currentDistrictData?.lunchConfiguration,
          let schedule = currentBellSchedule else {
        return []
    }
    
    let engine = LunchEngineFactory.getEngine(for: config.engine)
    let userChoice = UserDefaults.standard.string(forKey: "selectedLunch") ?? "A"
    
    return engine.generateSchedule(
        baseSchedule: schedule.periods,
        userChoice: userChoice,
        config: config
    )
}
```

---

## Phase 4: Update UI Components

### 1. Simplify `ScheduleVariantSelectionView.swift`
Replace complex variant selection with simple lunch choice:

```swift
struct LunchSelectionView: View {
    @StateObject private var schoolDataService = SchoolDataService.shared
    
    var body: some View {
        if let config = schoolDataService.currentDistrictData?.lunchConfiguration {
            let engine = LunchEngineFactory.getEngine(for: config.engine)
            let options = engine.getLunchOptions(config)
            
            ForEach(options) { option in
                Button(action: { selectLunch(option.id) }) {
                    VStack(alignment: .leading) {
                        Text(option.displayName)
                        Text(option.description)
                            .font(.caption)
                    }
                }
            }
        }
    }
}
```

---

## Phase 5: Testing & Migration

### Testing Order:
1. **Lyons Township** - Simplest (2 lunches, simple engine)
2. **St. Charles MS** - Bookend engine test
3. **Glenbard** - Day-specific periods test
4. **Spring Hill HS** - Staggered engine test
5. **West Chicago** - Compression engine test

### Migration Checklist:
- [ ] Back up all current JSON files
- [ ] Create all engine classes
- [ ] Update data models
- [ ] Migrate each district JSON
- [ ] Test each district independently
- [ ] Test district switching
- [ ] Verify watch data generation
- [ ] Test edge cases (no lunch selected, invalid choices)

### Rollback Plan:
Keep old variant system in parallel during testing:
```swift
if config.engine != nil {
    // Use new engine system
} else {
    // Fall back to old variant system
}
```

---

## Phase 6: Validation

### Success Criteria:
1. **JSON size reduced by 80%+** for each district
2. **All lunch options display correctly**
3. **Schedule generation matches original behavior**
4. **Watch receives correct countdown/label**
5. **District switching works seamlessly**

### Performance Metrics:
- JSON parsing time should decrease by 50%+
- Schedule generation should be <10ms
- Memory usage should decrease by 30%+

---

## Implementation Timeline

**Day 1-2:** Create engine infrastructure
- Build protocol and factory
- Implement SimpleLunchEngine
- Test with Lyons Township

**Day 3-4:** Complete all engines
- BookendLunchEngine
- CompressionLunchEngine  
- StaggeredLunchEngine

**Day 5:** Update all JSON files
- Apply changes to all 5 districts
- Validate JSON structure

**Day 6-7:** Integration & Testing
- Update services
- Test each district
- Fix edge cases

**Day 8:** Final validation
- Performance testing
- User acceptance testing
- Documentation update

Total effort: ~40 hours of development