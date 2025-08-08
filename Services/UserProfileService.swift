// UserProfileService.swift
// Complete implementation with simple daily override expiration and data validation

import Foundation
import Combine

class UserProfileService: ObservableObject {
    static let shared = UserProfileService()
    
    @Published var currentProfile = UserProfile()
    
    private var updateDebouncer: Timer?
    private let userDefaultsKey = "userProfile_v4"
    
    // MARK: - Dependency Injection Support
    private var schoolDataService: SchoolDataService?
    
    private init() {
        loadProfile()
    }

    func configure(schoolDataService: SchoolDataService) {
        self.schoolDataService = schoolDataService
    }
    
    // MARK: - District Updates
    
    func updateDistrictId(_ districtId: String) {
        let oldLunch = currentProfile.selectedLunch
        let oldCampuses = currentProfile.campusIds
        
        guard districtId != currentProfile.districtId else {
            return
        }
        
        currentProfile.updateDistrict(districtId)
        saveProfile()
        
        let newLunch = currentProfile.selectedLunch
        let newCampuses = currentProfile.campusIds
    }
    
    func updateDistrict(_ districtId: String) {
        updateDistrictId(districtId)
    }
    
    // MARK: - School and Campus Updates
    
    func updateSchools(_ schoolIds: [String]) {
        currentProfile.updateSchools(schoolIds)
        saveProfile()
    }
    
    func updateCampuses(_ campusIds: [String]) {
        currentProfile.updateCampuses(campusIds)
        saveProfile()
    }
    
    func updateSelectedLunch(_ lunch: String) {
        currentProfile.updateSelectedLunch(lunch)
        saveProfile()
    }
    
    func updateQuickSelectionPreferences(teachesOptional: Bool?, partTime: Bool) {
        
        currentProfile.updateQuickSelectionPreferences(teachesOptional: teachesOptional, partTime: partTime)
        saveProfile()
    }
    
    func updateTeachesOptionalPeriod(_ teaches: Bool?) {
        print("👤 USER ACTION: Set teaches optional period: \(teaches?.description ?? "nil")")
        currentProfile.teachesOptionalPeriod = teaches
        debouncedSave()
    }
    
    func updateWorksPartTime(_ worksPartTime: Bool) {
        print("👤 USER ACTION: Set works part time: \(worksPartTime)")
        currentProfile.worksPartTime = worksPartTime
        debouncedSave()
    }
    
    // MARK: - Manual Schedule Override (with daily expiration)
    
    func updateManualScheduleOverride(_ override: String?) {
        print("👤 USER ACTION: Set manual schedule override: \(override ?? "nil")")
        currentProfile.updateManualScheduleOverride(override)
        
        // ADD THIS: Store the date when override was set
        if override != nil {
            UserDefaults.standard.set(Date(), forKey: "manualOverrideDate")
            print("📅 Override will expire at midnight")
        } else {
            UserDefaults.standard.removeObject(forKey: "manualOverrideDate")
        }
        
        saveProfile()
        
        if let override = override {
            print("👤 Updated manual schedule override: \(override)")
        } else {
            print("👤 Cleared manual schedule override")
        }
    }
    
    /// Get valid (non-expired) manual schedule override
    func getValidManualScheduleOverride() -> String? {
        // Check if override exists and hasn't expired
        guard let override = currentProfile.manualScheduleOverride,
              let overrideDate = UserDefaults.standard.object(forKey: "manualOverrideDate") as? Date else {
            return nil
        }
        
        // Check if override was set today
        if Calendar.current.isDate(overrideDate, inSameDayAs: Date()) {
            return override
        } else {
            // Override expired, clear it
            print("📅 Manual override expired (set on different day)")
            updateManualScheduleOverride(nil)
            return nil
        }
    }
    
    // MARK: - Period Assignments
    
    func updatePeriodAssignments(_ assignments: [UserPeriod]) {
        currentProfile.updatePeriodAssignments(assignments)
        debouncedSave()
    }
    
    func updateInitialSetupCompleted(_ completed: Bool) {
        currentProfile.updateInitialSetupCompleted(completed)
        saveProfile()
    }
    
    // MARK: - Convenience Properties
    
    var selectedCampuses: [String] {
        return currentProfile.campusIds
    }
    
    var selectedSchools: [String] {
        return currentProfile.selectedSchoolIds
    }
    
    var selectedLunch: String {
        return currentProfile.selectedLunch
    }
    
    var hasAnySelection: Bool {
        return !currentProfile.districtId.isEmpty && !currentProfile.campusIds.isEmpty
    }
    
    var isInitialSetupComplete: Bool {
        return currentProfile.hasCompletedInitialSetup
    }
    
    // MARK: - Profile Management
    
    func updateCurrentProfile(_ updateBlock: (inout UserProfile) -> Void) {
        updateBlock(&currentProfile)
        debouncedSave()
    }
    
    func clearDistrictSpecificData() {
        currentProfile.clearDistrictSpecificData()
        saveProfile()
    }
    
    // MARK: - Profile Validation & Cleanup
    
    func validateAndCleanupProfile() {
        let profile = currentProfile
        var needsCleanup = false
        
        print("📍 Validating profile data...")
        
        // Only validate if we have a district loaded
        guard !profile.districtId.isEmpty,
              let districtData = SchoolDataService.shared.currentDistrictData else {
            print("ℹ️  No district loaded, skipping validation")
            return
        }
        
        // 1. Validate school IDs
        let validSchoolIds = validateSchoolIds(profile.selectedSchoolIds, against: districtData)
        if validSchoolIds != profile.selectedSchoolIds {
            print("⚠️ Found invalid school IDs: \(profile.selectedSchoolIds)")
            print("✅ Cleaning to valid IDs: \(validSchoolIds)")
            updateSchools(validSchoolIds)
            needsCleanup = true
        }
        
        // 2. Validate campus IDs
        let validCampusIds = validateCampusIds(profile.campusIds, against: districtData)
        if validCampusIds != profile.campusIds {
            print("⚠️ Found invalid campus IDs: \(profile.campusIds)")
            print("✅ Cleaning to valid IDs: \(validCampusIds)")
            updateCampuses(validCampusIds)
            needsCleanup = true
        }
        
        // 3. Validate period assignments
        let validPeriodAssignments = validatePeriodAssignments(profile.periodAssignments, against: districtData)
        if validPeriodAssignments != profile.periodAssignments {
            print("⚠️ Found invalid period assignments")
            print("✅ Cleaning period assignments")
            updatePeriodAssignments(validPeriodAssignments)
            needsCleanup = true
        }
        
        if needsCleanup {
            print("🧹 Profile cleanup completed")
        } else {
            print("✅ Profile validation passed - no cleanup needed")
        }
    }
    
    private func validateSchoolIds(_ schoolIds: [String], against district: DistrictData) -> [String] {
        let allValidSchoolIds = Set(district.allSchools.map { $0.id })
        return schoolIds.filter { allValidSchoolIds.contains($0) }
    }
    
    private func validateCampusIds(_ campusIds: [String], against district: DistrictData) -> [String] {
        let allValidCampusIds = Set(district.allSchools.flatMap { school in
            school.campuses?.map { $0.id } ?? [school.id] // Include school ID as valid campus ID for single-campus schools
        })
        return campusIds.filter { allValidCampusIds.contains($0) }
    }
    
    private func validatePeriodAssignments(_ assignments: [UserPeriod], against district: DistrictData) -> [UserPeriod] {
        let allValidLocationIds = Set(district.allSchools.flatMap { school in
            school.campuses?.map { $0.id } ?? [school.id]
        })
        
        return assignments.map { assignment in
            // If assignment has an invalid location ID, clear it
            if let locationId = assignment.locationId,
               !locationId.isEmpty,
               locationId != "unassigned",
               !allValidLocationIds.contains(locationId) {
                
                print("⚠️ Clearing invalid location '\(locationId)' from period \(assignment.periodId)")
                return UserPeriod(periodId: assignment.periodId, isAssigned: false, locationId: nil)
            }
            return assignment
        }
    }
    
    // MARK: - Persistence
    
    func saveProfile() {
        do {
            let data = try JSONEncoder().encode(currentProfile)
            UserDefaults.standard.set(data, forKey: userDefaultsKey)
            
        } catch {
            print("âŒ Failed to save profile: \(error)")
        }
    }
    
    private func debouncedSave() {
        updateDebouncer?.invalidate()
        updateDebouncer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
            self?.saveProfile()
        }
    }

    private func loadProfile() {
        guard let data = UserDefaults.standard.data(forKey: userDefaultsKey),
              let profile = try? JSONDecoder().decode(UserProfile.self, from: data) else {
            print("👤 Creating new user profile")
            return
        }
        
        currentProfile = profile
        print("👤 Loaded existing user profile")
    }
}
