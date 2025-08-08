# TeacherFeatures Data Format Changelog

## Version 2.2.0 (2025-01-21)

### Added
- **Version Tracking System**
  - Added `version` and `lastUpdated` fields to all district JSON files
  - Added `version` and `lastUpdated` fields to all calendar JSON files  
  - Created `districts_version_manifest.json` for centralized version tracking
  - Added `dataVersion` and `calendarVersion` fields to `districts_index.json`
  - Created `VersionValidator.swift` for automated version checking and validation

- **New Application Code**
  - `VersionValidator.swift` - Automated version validation and reporting
  - Generic `ScheduleVariantSelectionView.swift` - Fully data-driven variant selection

### Changed
- **BREAKING: Data Structure Updates**
  - Migrated Lyons Township (il_lyons_204.json) from deprecated `specialPeriodNames` to `specialPeriods` structure
  - All bell schedules now require `order` field for proper sorting
  - All bell schedules now require `appliesTo` array to specify which schools use each schedule
  
- **St. Charles Middle School Improvements**
  - Enhanced lunch variant naming for better clarity
  - Changed from generic "A/B" to descriptive "Tutorial-Lunch" and "Lunch-Tutorial" options
  - Improved variant descriptions to clearly indicate the order of activities

### Fixed
- **Data Consistency**
  - All districts now use consistent `specialPeriods` structure
  - All districts now have proper version tracking
  - Fixed missing `order` fields in bell schedules
  - Fixed missing `appliesTo` arrays in bell schedules

### Districts Updated
| District | Data Version | Calendar Version | Key Changes |
|----------|--------------|------------------|-------------|
| glenbard_87 | 2.2.0 | 1.0.0 | Added version tracking |
| lyons_204 | 2.2.0 | 1.0.0 | Migrated to specialPeriods structure |
| stcharles_303 | 2.2.0 | 1.0.0 | Enhanced middle school lunch variants |
| westchicago_94 | 2.2.0 | 1.0.0 | Added version tracking |
| springhill_230 | 2.2.0 | 1.0.0 | Added version tracking |

### Technical Notes
- Semantic versioning format: MAJOR.MINOR.PATCH
  - MAJOR: Breaking changes requiring app updates
  - MINOR: New features that are backward compatible  
  - PATCH: Bug fixes or data corrections
- All JSON files must pass validation before deployment
- Run `VersionValidator.runAllValidations()` to verify consistency

---

## Version 2.1.0 (Previous)

### Added
- Initial `specialPeriods` structure for schools
- Support for `optionalPeriods` array
- Multi-schedule variant selection mode for districts like Glenbard

### Changed
- Enhanced bell schedule structure with variants
- Improved lunch period handling

---

## Version 2.0.0 (Initial Release)

### Added
- Base district data structure
- Bell schedule system with periods
- School information management
- Calendar integration
- Support for schedule variants