# District Calendar JSON Data Standards
## TeacherFeatures App Calendar Format Specification

### Overview
This document defines the standard JSON structure for district calendar files used in the TeacherFeatures app. Calendar files are updated annually and must follow these standards to ensure proper functionality.

---

## File Naming Convention

### Calendar Data Files
**Format:** `calendar_{state}_{districtname}_{number}_{startyear}_{endyear}.json`
- `state`: Two-letter state abbreviation in lowercase (e.g., "ks", "il", "ca")
- `districtname`: District name in lowercase, no spaces (e.g., "springhill", "glenbard")
- `number`: District number (e.g., "230", "87", "303")
- `startyear`: Four-digit starting year (e.g., "2025")
- `endyear`: Four-digit ending year (e.g., "2026")

**Examples:**
- `calendar_ks_springhill_230_2025_2026.json`
- `calendar_il_glenbard_87_2025_2026.json`
- `calendar_il_stcharles_303_2025_2026.json`

---

## Calendar File Structure

### Required Fields

```json
{
  "districtId": "string",        // Must match the district's data file ID
  "schoolYear": "string",        // Format: "YYYY-YYYY" (e.g., "2025-2026")
  "events": [],                   // Array of calendar events
  "totalDays": number            // Total instructional days in the school year
}
```

### Optional Fields

```json
{
  "specialSchedules": [],        // Recurring schedule changes
  "quarters": [],                // Quarter information (high/middle schools)
  "trimesters": [],              // Trimester information (elementary schools)
  "semesters": []                // Semester information
}
```

---

## Event Object Structure

### Required Event Fields

```json
{
  "date": "string",              // ISO format: "YYYY-MM-DD" (e.g., "2025-09-01")
  "type": "string",              // Event type (see standard types below)
  "description": "string"        // Human-readable description
}
```

### Standard Event Types

Use these standardized type values for consistency:

#### School Start/End
- `firstDay` - First day of school
- `lastDay` - Last day of school
- `schoolResume` - School resumes after a break

#### Holidays & Breaks
- `holiday` - Single day holiday
- `break` - Multi-day break period
- `winterBreak` - Winter/holiday break
- `springBreak` - Spring break
- `fallBreak` - Fall break (if applicable)

#### School Operations
- `institute` - Institute/Teacher workday (no students)
- `improvement` - School improvement day (no students)
- `conference` - Parent-teacher conferences
- `earlyRelease` - Early release day
- `lateStart` - Late start day
- `nonAttendance` - Non-attendance day (offices open)

#### Academic Periods
- `quarterEnd` - End of quarter
- `trimesterEnd` - End of trimester
- `semesterEnd` - End of semester
- `gradingPeriodEnd` - Generic grading period end

#### Special Events
- `graduation` - Graduation ceremony
- `testing` - Standardized testing days
- `assembly` - Special assembly schedule

---

## Special Schedules (Optional)

For recurring schedule modifications:

```json
"specialSchedules": [
  {
    "type": "string",            // Schedule type (e.g., "earlyRelease")
    "recurrence": "string",      // "weekly", "monthly", etc.
    "dayOfWeek": "string",       // "Monday", "Tuesday", etc.
    "description": "string",     // Description of the schedule
    "appliesTo": ["string"]      // School types affected ["high", "middle", "elementary"]
  }
]
```

---

## Academic Period Objects (Optional)

### Quarters
```json
"quarters": [
  {
    "quarter": 1,                // Quarter number (1-4)
    "days": 45,                  // Number of instructional days
    "endDate": "2025-10-17"      // ISO format date
  }
]
```

### Trimesters
```json
"trimesters": [
  {
    "trimester": 1,              // Trimester number (1-3)
    "days": 58,                  // Number of instructional days
    "endDate": "2025-11-07"      // ISO format date
  }
]
```

### Semesters
```json
"semesters": [
  {
    "semester": 1,               // Semester number (1-2)
    "days": 83,                  // Number of instructional days
    "endDate": "2025-12-19"      // ISO format date
  }
]
```

---

## Complete Example

```json
{
  "districtId": "sample_100",
  "schoolYear": "2025-2026",
  "events": [
    {
      "date": "2025-08-18",
      "type": "firstDay",
      "description": "First Day of School"
    },
    {
      "date": "2025-09-01",
      "type": "holiday",
      "description": "Labor Day"
    },
    {
      "date": "2025-10-09",
      "type": "conference",
      "description": "Parent-Teacher Conferences (No Students)"
    },
    {
      "date": "2025-11-27",
      "type": "holiday",
      "description": "Thanksgiving Day"
    },
    {
      "date": "2025-11-28",
      "type": "holiday",
      "description": "Day After Thanksgiving"
    },
    {
      "date": "2025-12-23",
      "type": "winterBreak",
      "description": "Winter Break Begins"
    },
    {
      "date": "2026-01-06",
      "type": "schoolResume",
      "description": "School Resumes"
    },
    {
      "date": "2026-03-30",
      "type": "springBreak",
      "description": "Spring Break Begins"
    },
    {
      "date": "2026-04-06",
      "type": "schoolResume",
      "description": "School Resumes"
    },
    {
      "date": "2026-05-25",
      "type": "holiday",
      "description": "Memorial Day"
    },
    {
      "date": "2026-06-02",
      "type": "lastDay",
      "description": "Last Day of School"
    }
  ],
  "specialSchedules": [
    {
      "type": "earlyRelease",
      "recurrence": "weekly",
      "dayOfWeek": "Wednesday",
      "description": "Early Release Every Wednesday",
      "appliesTo": ["high", "middle"]
    }
  ],
  "quarters": [
    {
      "quarter": 1,
      "days": 43,
      "endDate": "2025-10-17"
    },
    {
      "quarter": 2,
      "days": 40,
      "endDate": "2025-12-19"
    },
    {
      "quarter": 3,
      "days": 45,
      "endDate": "2026-03-13"
    },
    {
      "quarter": 4,
      "days": 46,
      "endDate": "2026-06-02"
    }
  ],
  "semesters": [
    {
      "semester": 1,
      "days": 83,
      "endDate": "2025-12-19"
    },
    {
      "semester": 2,
      "days": 91,
      "endDate": "2026-06-02"
    }
  ],
  "totalDays": 174
}
```

---

## Validation Checklist

Before adding a new calendar file, verify:

- [ ] Filename follows convention: `calendar_{state}_{districtname}_{number}_{year}_{year}.json`
- [ ] `districtId` matches the corresponding district data file
- [ ] `schoolYear` is in "YYYY-YYYY" format
- [ ] All dates use ISO format "YYYY-MM-DD"
- [ ] All required event fields are present (date, type, description)
- [ ] Event types use standard values from this document
- [ ] Events are in chronological order (recommended)
- [ ] Total days calculation is accurate
- [ ] Academic period days sum correctly to total days
- [ ] No duplicate dates for critical events (firstDay, lastDay)
- [ ] Break periods have both start and resume dates
- [ ] File is valid JSON

---

## Best Practices

### 1. Event Ordering
List events chronologically for easier reading and maintenance.

### 2. Break Periods
For multi-day breaks, mark both the start and resume dates:
```json
{
  "date": "2025-12-23",
  "type": "winterBreak",
  "description": "Winter Break Begins"
},
{
  "date": "2026-01-06",
  "type": "schoolResume",
  "description": "School Resumes"
}
```

### 3. Consistent Descriptions
Use consistent, clear descriptions:
- "Labor Day" not "Labor Day Holiday"
- "Parent-Teacher Conferences" not "P-T Conf"
- "School Resumes" not "Classes Resume" or "Back to School"

### 4. Emergency Days
If the district includes emergency/snow days in the calendar:
```json
{
  "date": "2026-06-03",
  "type": "lastDay",
  "description": "Last Day (if 5 emergency days used)"
}
```

### 5. Half Days vs Early Release
Be specific about partial days:
- Use `earlyRelease` for regular early dismissals
- Use `halfDay` for special half-day schedules
- Include the schedule type in the description

---

## Common Errors to Avoid

1. **Wrong date format**: Use "2025-09-01", not "9/1/2025" or "Sept 1, 2025"
2. **Missing school resume dates**: Always mark when school resumes after breaks
3. **Inconsistent event types**: Use standard types, not custom variations
4. **Wrong year in schoolYear**: "2025-2026" not "2025-26" or "25-26"
5. **Mismatched district IDs**: Ensure calendar districtId matches the data file
6. **Incorrect day counts**: Verify total days and period subdivisions
7. **Wrong filename format**: Must include state prefix and all components

---

## Annual Update Process

When updating for a new school year:

1. **Copy previous year's file** as a starting template
2. **Update the filename** to reflect the new school year
3. **Update the schoolYear** field
4. **Update all dates** to the new year
5. **Verify day counts** match district calendar
6. **Check for schedule changes** (new holidays, different break dates)
7. **Validate the JSON** before deployment
8. **Test in the app** to ensure proper loading

---

## Notes for Developers

1. **File Naming**: The state prefix prevents conflicts between districts with the same number
2. **Date Parsing**: The app expects ISO format dates (YYYY-MM-DD)
3. **Type Matching**: Event types are used for filtering and special handling
4. **Academic Periods**: Not all districts use all period types (quarters/trimesters/semesters)
5. **Special Schedules**: Used to automatically apply recurring schedule changes
6. **Validation**: Run calendar files through JSON validator before deployment