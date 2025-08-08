# TeacherFeaturesApp Architecture Document
## Version 1.1 - Project State Capture

---

## 1. System Overview

The TeacherFeaturesApp is a multi-platform (iOS, watchOS) application designed to help teachers manage their schedules across different schools and campuses. It supports single-school teachers, multi-campus teachers within one school, and multi-school teachers within a district.

### Primary Goal:
**The iPhone app is primarily for configuration, while the Apple Watch is the main interface for daily use.** The watch needs only two critical pieces of information:
1. **Countdown Timer**: Time remaining until the next significant event
2. **Event Label**: Clear description of what happens when the timer reaches zero

### Core Concepts:
- **District**: Contains multiple schools and bell schedules
- **School**: Can have single or multiple campuses
- **Location**: Either a school (for multi-school teachers) or campus (for multi-campus teachers)
- **Bell Schedule**: Daily period structure with times
- **Period Assignment**: Maps periods to specific locations for multi-location teachers

---

## 2. Platform Architecture

### iPhone App (Configuration Hub):
- Initial setup and school selection
- Multi-location teacher configuration
- Schedule variant selection
- Period-to-location mapping
- Settings management

### Apple Watch App (Primary Interface):
- Display countdown timer
- Show next event label
- Minimal, glanceable interface
- No complex configuration

### Data Synchronization:
```
iPhone (Configuration)
    ↓
WatchConnectivity Framework
    ↓
Apple Watch (Display)
    - Timer: "23 min"
    - Label: "Period 4 @ Glenbard West"
```

**Important Testing Note**: Due to known issues with iPhone and Apple Watch simulator synchronization, watch testing will be deferred until physical devices are available or simulator synchronization is reliable. All watch-related features should be designed with clear interfaces that can be tested independently on the iPhone first.

### Critical Watch Data Packet:
```swift
{
    "timeRemaining": 1380,  // seconds
    "eventLabel": "Period 4 @ Glenbard West",
    "eventTime": "10:27 AM",
    "isActive": true,  // whether user should be at a location
    "location": "west"  // optional location identifier
}
```

---

## 3. Data Flow Architecture

```
JSON Files (Bundle)
    ↓
DistrictData (Decoded)
    ↓
SchoolDataService (Singleton)
    ↓
UserDefaults (Persistence)
    ↓
ContentView (Display)
```

### Key Data Transformations:
1. **Load**: JSON → DistrictData model
2. **Select**: User picks district/school → Store IDs in UserDefaults
3. **Configure**: Multi-location setup → MultiLocationSettings in UserDefaults
4. **Display**: Compute display strings from current state

---

## 4. State Management

### UserDefaults Keys:
```swift
"selectedDistrictId"        // Current district ID
"selectedSchoolId"          // Current school ID  
"multiLocationSettings"     // JSON-encoded MultiLocationSettings
"selectedScheduleVariant"   // Active bell schedule variant
"hasCompletedInitialSetup"  // Initial setup complete flag
```

### When Settings Are Cleared:

#### District Switch:
- Clear ALL settings
- Reset to clean state
- Force re-setup

#### School Switch (within district):
- Clear if structure changes (campus→non-campus)
- Preserve if compatible

#### Never Clear During:
- View rendering
- Display computation
- Normal app navigation

---

## 4. Multi-Location Teacher System

### Location Types:
```swift
enum LocationType {
    case campus  // Multiple campuses within one school
    case school  // Multiple schools within district
}
```

### MultiLocationSettings Structure:
```swift
{
    "locationType": "campus|school",
    "locationIds": ["id1", "id2"],
    "periodAssignments": {
        "1": "id1|flexible",
        "2": "id2|flexible",
        ...
    }
}
```

### Teaching Modes:
1. **singleSchool**: One school, no campus variation
2. **singleCampus**: One specific campus selected
3. **multiCampus**: Multiple campuses, varying by period
4. **multiSchool**: Multiple schools, varying by period

---

## 5. Component Responsibilities

### SchoolDataService (Singleton)
**Responsibilities:**
- Load district/school data from JSON
- Manage current selections
- Validate location settings
- Apply schedule variants

**Should NOT:**
- Trigger UI updates during computed properties
- Clear settings except during explicit transitions
- Call validation during display calculations

### ContentView
**Responsibilities:**
- Display current school/location
- Show current/next periods
- Handle initial setup flow

**Should NOT:**
- Modify state during render
- Directly manipulate UserDefaults

### DistrictSelectionView
**Responsibilities:**
- List available districts
- Clear settings when switching districts
- Trigger district data load

### LocationAssignmentView
**Responsibilities:**
- Configure period-to-location mappings
- Save MultiLocationSettings
- Support both campus and school modes

---

## 6. Critical Business Rules

### District Switching:
1. MUST clear all location settings
2. MUST clear all variant selections
3. MUST reset initialization flags
4. MUST validate after loading new district

### Location Validation:
1. Only validate on district/school changes
2. Never validate during display computation
3. Remove invalid location IDs
4. Clear entirely if no valid locations remain

### Display Computation:
1. Always provide fallback values
2. Never return empty strings for critical UI
3. Handle all edge cases (no school, no locations, etc.)

---

## 7. Known Issues & Solutions

### Issue: Infinite Loop on St. Charles District
**Cause**: Display properties calling validation, triggering updates, causing re-render
**Solution**: Remove validation from computed properties

### Issue: White Screen on District Switch
**Cause**: Invalid location IDs persisting across districts
**Solution**: Clear all settings before loading new district

### Issue: Empty Display Strings
**Cause**: Multi-school mode with no active locations
**Solution**: Provide fallback to first school or district name

---

## 8. Testing Strategy

### Phase 1: Single School
- Use West Chicago (il_westchicago_94)
- Test basic load, display, schedule

### Phase 2: Multi-School
- Add Glenbard (il_glenbard_87)
- Test school selection, switching

### Phase 3: Complex Multi-Location
- Add St. Charles (il_stcharles_303)
- Test location validation, period assignment

### Watch Integration Testing (Deferred):
- **Current Status**: Postponed due to simulator synchronization issues
- **Requirement**: Physical devices or reliable simulator sync
- **Interim Strategy**: Test watch data packet generation on iPhone
- **Validation**: Ensure timer/label computation is correct before watch integration

---

## 9. File Structure

```
/Services
  - SchoolDataService.swift (data management)
  - BellScheduleTimeManager.swift (time/period tracking)
  
/Models
  - DistrictData.swift (JSON models)
  - MultiLocationSettings.swift (teacher location config)
  
/Views
  - ContentView.swift (main screen)
  - DistrictSelectionView.swift (district picker)
  - LocationAssignmentView.swift (period mapping)
  - SettingsView.swift (app settings)
```

---

## 10. Critical Invariants

These MUST always be true:

1. **Watch Always Has Valid Data**: The watch must always receive a valid countdown and label
2. **Display Never Empty**: schoolDisplayV2 and locationDisplayV2 must always return valid strings
3. **No Side Effects in Computed Properties**: Display properties must be pure
4. **Settings Cleared on District Switch**: Old district settings must not affect new district
5. **Validation Only at Transitions**: Never during render cycles
6. **Single Source of Truth**: UserDefaults for persistence, SchoolDataService for runtime
7. **Watch Data Priority**: Any iPhone computation must ultimately serve the goal of providing accurate timer/label to the watch

---

## 11. Future Considerations

### To Add:
- Calendar integration for automatic schedule detection
- Push notifications for period changes
- Sync across devices via iCloud
- Support for substitute teachers

### To Refactor:
- Split SchoolDataService into smaller services
- Create proper view models with Combine
- Add comprehensive error handling
- Implement proper dependency injection

---

## 12. Debugging Checklist

When issues occur, check:

- [ ] Are settings being cleared at appropriate times?
- [ ] Is validation being called during render?
- [ ] Are location IDs valid for current district?
- [ ] Are computed properties pure (no side effects)?
- [ ] Are fallback values provided for all displays?
- [ ] Is the teaching mode correctly detected?
- [ ] Are period assignments properly saved?
- [ ] Is the district data properly loaded?

---

## Version History

- v1.1 (Current): Added watch-first architecture philosophy, data sync requirements, and testing deferral note
- v1.0: Initial architecture capture after district switching issues