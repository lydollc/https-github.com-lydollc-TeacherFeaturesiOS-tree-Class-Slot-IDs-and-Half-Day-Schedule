# TeacherFeatures App - Role System & Future Expansion Roadmap
*Version 1.0 - August 2025*

## Executive Summary
This document outlines the role-based architecture and expansion strategy for TeacherFeatures, a bell schedule tracking app. The app will launch with teacher-focused features and bundled district data, then expand to support student/parent roles and community-driven schedule creation.

---

## Business Model

### Dual Subscription Structure
1. **Individual Subscriptions** - Direct to consumer (teachers, students, parents)
2. **District Subscriptions** - B2B model providing access to all stakeholders

### Rollout Priority
- Phase 0: Individual subscriptions with bundled data (MVP)
- Phase 1: Community-driven district data creation
- Phase 2: District administrator subscriptions

---

## Role Definitions

### Teacher Role
**Purpose**: Professional schedule management and classroom timing

**Free Tier Features**:
- Basic period tracking
- Manual schedule selection
- Countdown timer
- Next period preview

**Premium Features**:
- Automatic schedule detection from calendar
- Custom period names
- Period type labeling (teaching/prep/duty)
- Smart notifications
- Period blocks (future: activities within periods)

**Future Expansions**:
- Block templates for lesson planning
- Share configurations with colleagues
- Export to calendar apps

### Student Role
**Purpose**: Navigate daily schedule, never miss class

**Free Tier Features**:
- Basic period tracking
- Countdown timer
- Daily schedule view

**Premium Features**:
- Automatic schedule detection
- Custom class names
- Smart notifications
- Widget support
- Color coding

**UI Characteristics**:
- Simplified interface
- Visual focus
- "What's next" emphasis

### Parent Role
**Purpose**: Oversight and awareness of school schedule

**Features** (mostly free):
- School schedule overview
- Key times highlighted (start, dismissal)
- Special event notifications
- Minimal configuration required

**UI Characteristics**:
- Overview-focused
- No period customization
- Emphasis on pickup/dropoff times

### Administrator Role (Future)
**Purpose**: District-wide schedule management

**Core Capabilities**:
- Create/edit bell schedules
- Manage calendar events
- Push updates to all users
- Usage analytics
- Emergency broadcasts

**Technical Requirements**:
- Write access to district data
- Authentication system
- Audit trail
- Version control

---

## Feature Architecture

### Feature Flag System
```swift
enum AppFeature: String {
    // Core Features
    case basicPeriodTracking
    case manualScheduleSelection
    case schoolSelection
    
    // Enhanced Features
    case automaticScheduleSelection
    case customPeriodNames
    case smartNotifications
    case widgetSupport
    
    // Advanced Features
    case periodBlocks
    case shareConfigurations
    case cloudSync
}
```

### Subscription Detection Logic
```
Check District Subscription
    ├── If Yes → Full features for role
    └── If No → Check Individual Subscription
                  ├── If Premium → Premium features
                  └── If Free → Basic features only
```

---

## Data Management Strategy

### Data Source Priority
1. User manual override (highest priority)
2. District-managed data (if available)
3. Community-created data (verified)
4. Bundled data (default)

### Schedule Override System
- **Free Tier**: Manual schedule selection only
- **Premium**: Automatic detection from calendar + manual override
- **Override Duration**: End of day, custom date, or until cleared
- **Purpose**: Handle unexpected schedule changes

---

## Community-Driven Expansion

### District Pioneer System
First user to add a district becomes "Pioneer" with:
- Extended free trial
- Attribution in app
- Early access to features

### New District Setup Flow
1. **Basic Info**: State, district name, number
2. **Schools**: Add schools and types
3. **Schedules**: Regular + special schedules
4. **Bell Times**: OCR from photo/PDF or manual entry
5. **Variations**: Lunch periods, cohorts, etc.
6. **Verification**: Preview and test

### Quality Control
```
User Submitted → Community Verified (3+ confirmations) → Admin Verified
```

### Share Code System
- 6-character codes (XXX-XXX format)
- Allow colleagues to quickly join same school
- Optional expiration for security

---

## Technical Compatibility Requirements

### Current Implementation Must Support:
1. **Role-agnostic data structures** - No hardcoded student/teacher assumptions
2. **Feature flags** - Enable/disable features dynamically
3. **Multiple data sources** - Bundled, downloaded, user-created
4. **Override system** - Local overrides don't affect source data
5. **Generic language** - All specific terms from district JSON

### Database Schema Considerations
```swift
struct UserConfiguration {
    let role: UserRole
    let subscriptionType: SubscriptionType
    let dataSource: DataSource
    let districtId: String?
    let schoolId: String?
    let customizations: [String: Any]
}
```

---

## Rollout Timeline

### Phase 0: MVP (Current)
- Teacher role only
- 2-3 bundled districts
- Individual subscriptions
- Core feature set

### Phase 1: Role Expansion (3 months)
- Add student/parent roles
- Role-specific UI/UX
- Refined subscription tiers

### Phase 2: Community Growth (6 months)
- District pioneer system
- OCR schedule import
- Share codes
- Community verification

### Phase 3: District Integration (12 months)
- Administrator role
- District subscriptions
- Official verification
- Push updates

---

## Migration Considerations

### When Districts Claim Their Data:
1. Notify existing users
2. Preserve customizations
3. Offer migration to district subscription
4. Grandfather individual subscriptions

### Data Precedence During Migration:
```
Admin Updates → User Notified → Optional Accept → Local Overrides Preserved
```

---

## Key Design Principles

1. **Local-first**: Always work offline
2. **User agency**: Manual overrides always possible
3. **Progressive disclosure**: Simple by default, powerful when needed
4. **Role-appropriate**: UI/UX matches user needs
5. **Future-compatible**: Current choices don't limit expansion

---

## Risk Mitigation

### Potential Issues:
- Incorrect community-submitted schedules
- Districts changing data after users customize
- Subscription confusion (individual vs. district)
- Schedule conflicts during day

### Mitigation Strategies:
- Verification requirements for community data
- Preserve user customizations through updates
- Clear subscription status indicators
- Manual override always available

---

## Appendix: Current Implementation Status

### Completed:
- Basic role system (Teacher focus)
- Schedule override manager
- Manual schedule selection
- Countdown timers

### In Progress:
- Automatic schedule detection
- Calendar integration
- Subscription tiers

### Future:
- Student/parent roles
- District pioneer system
- Administrator portal
- Community features

---

*This document should be updated as features are implemented and strategies evolve.*