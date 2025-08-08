// PeriodAssignmentManager.swift
// Manager for user period settings using UserProfile with three-state support
// Updated: Fixed UserProfile ambiguity and improved hierarchical support

import Foundation
import Combine

// Fix UserProfile ambiguity by using typealias
typealias AppUserProfile = TeacherFeaturesiPhone.UserProfile

class PeriodAssignmentManager: ObservableObject {
    @Published var userPeriods: [UserPeriod] = []
    
    // Replace UserDefaults with UserProfileService
    private let userProfileService = UserProfileService.shared
    private var cancellables = Set<AnyCancellable>()
    
    // Multi-school auto-population state
    private var optionalPeriodIds: Set<String> = []
    private var hasAutoPopulatedFlag = false
    
    init() {
        // Load period assignments from UserProfile
        loadUserPeriodsFromProfile()
        
        // Subscribe to profile changes
        userProfileService.$currentProfile
            .sink { [weak self] profile in
                self?.handleProfileChange(profile)
            }
            .store(in: &cancellables)
    }
    
    // MARK: - UserProfile Integration
    
    private func handleProfileChange(_ profile: AppUserProfile) {
        // Reload periods if they changed in the profile
        if profile.periodAssignments != userPeriods {
            userPeriods = profile.periodAssignments
        }
    }
    
    private func loadUserPeriodsFromProfile() {
        userPeriods = userProfileService.currentProfile.periodAssignments
        
        if !userPeriods.isEmpty {
            print("Loaded \(userPeriods.count) period assignments from profile")
        }
    }
    
    // MARK: - Public Interface
    
    func loadUserPeriods(for bellPeriods: [BellPeriod], optionalPeriodIds: [String] = [], defaultLocationId: String = "unassigned") {
        // Store optional period IDs for auto-population logic
        self.optionalPeriodIds = Set(optionalPeriodIds)
        
        // Reset auto-population flag when loading new periods
        hasAutoPopulatedFlag = false
        
        // Initialize or update user periods
        initializeUserPeriods(bellPeriods: bellPeriods, defaultLocationId: defaultLocationId)
    }
    
    // MARK: - Three-State Initialization
    
    private func initializeUserPeriods(bellPeriods: [BellPeriod], defaultLocationId: String) {
        // Check if we have saved user periods in the profile
        let profilePeriods = userProfileService.currentProfile.periodAssignments
        
        if !profilePeriods.isEmpty {
            // Only use saved periods if they match the current bell schedule structure
            let currentPeriodIds = Set(bellPeriods.map { $0.id })
            let savedPeriodIds = Set(profilePeriods.map { $0.periodId })
            
            if currentPeriodIds == savedPeriodIds {
                userPeriods = profilePeriods
                return
            }
        }
        
        // Create user periods for ALL periods in the bell schedule
        userPeriods = bellPeriods.map { bellPeriod in
            let isOptional = optionalPeriodIds.contains(bellPeriod.id)
            
            if isOptional {
                // Optional periods start as unassigned (not part of workday)
                return UserPeriod(periodId: bellPeriod.id, isAssigned: false, locationId: nil)
            } else {
                // Regular periods start as assigned to default location
                return UserPeriod(periodId: bellPeriod.id, isAssigned: true, locationId: defaultLocationId)
            }
        }
        
        print("Initialized \(userPeriods.count) periods: \(userPeriods.count - optionalPeriodIds.count) regular, \(optionalPeriodIds.count) optional")
        
        // Save initial state to profile
        saveToStorage()
    }
    
    // MARK: - Three-State User Period Management
    
    func updateUserPeriod(periodId: String, isAssigned: Bool, locationId: String? = nil) {
        guard let index = userPeriods.firstIndex(where: { $0.periodId == periodId }) else {
            print("⚠️ Period \(periodId) not found - cannot update")
            return
        }
        
        // Handle the three states correctly
        if isAssigned {
            // Period is part of workday - assign to location
            let finalLocationId = locationId ?? getDefaultLocationId()
            userPeriods[index].updateAssignment(isAssigned: true, locationId: finalLocationId)
            print("✅ Period \(periodId) assigned to \(finalLocationId)")
        } else {
            // Period is NOT part of workday - mark as unpaid
            userPeriods[index].updateAssignment(isAssigned: false, locationId: nil)
            print("🚫 Period \(periodId) marked as unpaid")
        }
    }
    
    func updateUserPeriodLocation(periodId: String, locationId: String) {
        guard let index = userPeriods.firstIndex(where: { $0.periodId == periodId }) else {
            print("⚠️ Period \(periodId) not found - cannot update location")
            return
        }
        
        // Only update location if period is assigned
        if userPeriods[index].isAssigned {
            userPeriods[index].updateLocation(locationId)
            print("📍 Period \(periodId) location updated to \(locationId)")
        } else {
            print("⚠️ Cannot set location for unassigned period \(periodId)")
        }
    }
    
    func getUserPeriod(for periodId: String) -> UserPeriod? {
        return userPeriods.first { $0.periodId == periodId }
    }
    
    // MARK: - Enhanced Query Methods
    
    /// Get all periods in their proper order, regardless of assignment status
    func getAllPeriodsInOrder() -> [UserPeriod] {
        return userPeriods
    }
    
    /// Get only periods that are part of the workday (assigned to any location)
    func getAssignedPeriods() -> [UserPeriod] {
        return userPeriods.filter { $0.isAssigned }
    }
    
    /// Get periods that are explicitly marked as unpaid
    func getUnpaidPeriods() -> [UserPeriod] {
        return userPeriods.filter { !$0.isAssigned }
    }
    
    /// Get periods assigned to a specific location
    func getPeriodsForLocation(_ locationId: String) -> [UserPeriod] {
        return userPeriods.filter { $0.isAssigned && $0.locationId == locationId }
    }
    
    /// Get periods that are assigned but location is unspecified
    func getUnassignedLocationPeriods() -> [UserPeriod] {
        return userPeriods.filter { $0.isAssigned && ($0.locationId == "unassigned" || $0.locationId == nil) }
    }
    
    // MARK: - Auto-Population Support
    
    func autoPopulateForMultiSchoolQuickSelection(teachesOptionalPeriods: Bool) {
        print("\n🔄 AUTO-POPULATING for multi-school quick selection")
        print("   teachesOptionalPeriods: \(teachesOptionalPeriods)")
        print("   Optional period IDs: \(optionalPeriodIds)")
        
        let defaultLocationId = getDefaultLocationId()
        
        for (index, period) in userPeriods.enumerated() {
            let isOptional = optionalPeriodIds.contains(period.periodId)
            
            if isOptional {
                // Optional periods: assign based on user preference
                if teachesOptionalPeriods {
                    userPeriods[index].updateAssignment(isAssigned: true, locationId: defaultLocationId)
                    print("   ✅ Optional period \(period.periodId): assigned")
                } else {
                    userPeriods[index].updateAssignment(isAssigned: false, locationId: nil)
                    print("   💰 Optional period \(period.periodId): unpaid")
                }
            } else {
                // Regular periods: always assign
                userPeriods[index].updateAssignment(isAssigned: true, locationId: defaultLocationId)
                print("   ✅ Regular period \(period.periodId): assigned")
            }
        }
        
        hasAutoPopulatedFlag = true
        print("🔄 AUTO-POPULATION COMPLETE\n")
        
        // Save to profile
        saveToStorage()
    }
    
    // MARK: - Helper Methods

    private func getDefaultLocationId() -> String {
        // NEW: Use the same logic as PeriodAssignmentView's getInitialAssignmentLocation
        let userProfile = userProfileService.currentProfile
        
        // Priority 1: Use primary teaching location if available
        if let primaryLocation = userProfile.primaryTeachingLocation {
            return primaryLocation
        }
        
        // Priority 2: Use first available campus/school from SchoolDataService
        let schoolDataService = SchoolDataService.shared
        let campuses = schoolDataService.selectedCampuses
        let schools = schoolDataService.selectedSchools
        
        if !campuses.isEmpty {
            return campuses[0].id  // Use FIRST campus, not "unassigned"
        }
        
        if !schools.isEmpty {
            return schools[0].id   // Use FIRST school, not "unassigned"
        }
        
        // Priority 3: Only use "unassigned" as absolute last resort
        return "unassigned"
    }
    
    private func getBellPeriods() -> [BellPeriod] {
        let schoolDataService = SchoolDataService.shared
        return schoolDataService.currentBellSchedule?.getPeriods() ?? []
    }
    
    private func getOptionalPeriodIds() -> [String] {
        let schoolDataService = SchoolDataService.shared
        guard let primarySchedule = schoolDataService.getPrimaryScheduleForPeriodAssignmentView() else {
            return []
        }
        return primarySchedule.optionalPeriods ?? []
    }
    
    // MARK: - Validation and Cleanup
    
    /// Ensure all bell schedule periods are represented in user periods
    func validatePeriodCompleteness() {
        let bellPeriods = getBellPeriods()
        let userPeriodIds = Set(userPeriods.map { $0.periodId })
        let bellPeriodIds = Set(bellPeriods.map { $0.id })
        
        // Add missing periods
        let missingPeriodIds = bellPeriodIds.subtracting(userPeriodIds)
        for missingId in missingPeriodIds {
            let isOptional = getOptionalPeriodIds().contains(missingId)
            let newPeriod = isOptional ?
                UserPeriod(periodId: missingId, isAssigned: false, locationId: nil) :
                UserPeriod(periodId: missingId, isAssigned: true, locationId: getDefaultLocationId())
            userPeriods.append(newPeriod)
            print("➕ Added missing period: \(missingId)")
        }
        
        // Remove obsolete periods
        userPeriods.removeAll { period in
            let shouldRemove = !bellPeriodIds.contains(period.periodId)
            if shouldRemove {
                print("➖ Removed obsolete period: \(period.periodId)")
            }
            return shouldRemove
        }
        
        // Sort to match bell schedule order
        let bellPeriodOrder = bellPeriods.enumerated().reduce(into: [String: Int]()) { dict, element in
            dict[element.element.id] = element.offset
        }
        
        userPeriods.sort { period1, period2 in
            let order1 = bellPeriodOrder[period1.periodId] ?? Int.max
            let order2 = bellPeriodOrder[period2.periodId] ?? Int.max
            return order1 < order2
        }
    }
    
    // MARK: - Chronological Ordering Support
    
    private func getNonOptionalPeriodsInChronologicalOrder() -> [UserPeriod] {
        return userPeriods
            .enumerated()
            .filter { !optionalPeriodIds.contains($0.element.periodId) }
            .sorted { $0.offset < $1.offset }  // Sort by original array index
            .map { $0.element }
    }
    
    private func getFirstNonOptionalPeriodInChronologicalOrder() -> UserPeriod? {
        return getNonOptionalPeriodsInChronologicalOrder().first
    }
    
    // MARK: - Validation
    
    enum ValidationError: Error {
        case noPeriodsAssigned
        case missingLocationForAssignedPeriod(String)
        
        var description: String {
            switch self {
            case .noPeriodsAssigned:
                return "You must select at least one period to teach."
            case .missingLocationForAssignedPeriod(let periodId):
                return "Period \(periodId) is assigned but has no location."
            }
        }
    }
    
    func validateUserPeriods() -> [ValidationError] {
        var errors: [ValidationError] = []
        
        // Check that at least one period is assigned
        if getAssignedPeriods().isEmpty {
            errors.append(.noPeriodsAssigned)
        }
        
        // Check that assigned periods have valid locations
        for period in getAssignedPeriods() {
            if period.locationId == nil || period.locationId?.isEmpty == true {
                errors.append(.missingLocationForAssignedPeriod(period.periodId))
            }
        }
        
        return errors
    }
    
    // MARK: - Storage with Validation
    
    func saveToStorage() {
        // Validate completeness before saving
        validatePeriodCompleteness()
        
        // Save to user profile
        userProfileService.updatePeriodAssignments(userPeriods)
        
        let assignedCount = getAssignedPeriods().count
        let unpaidCount = getUnpaidPeriods().count
        print("💾 Saved \(userPeriods.count) periods: \(assignedCount) assigned, \(unpaidCount) unpaid")
    }
    
    func clearAllUserPeriods() {
        userPeriods.removeAll()
        // Clear from UserProfile instead of UserDefaults
        userProfileService.updatePeriodAssignments([])
    }
    
    // MARK: - Multi-School Helper Methods
    
    var hasAutoPopulated: Bool {
        return hasAutoPopulatedFlag
    }
    
    func isFirstNonOptionalPeriod(_ periodId: String) -> Bool {
        return getFirstNonOptionalPeriodInChronologicalOrder()?.periodId == periodId
    }
    
    private func getFirstNonOptionalPeriod() -> UserPeriod? {
        return getFirstNonOptionalPeriodInChronologicalOrder()
    }
    
    // MARK: - Bulk Operations
    
    func assignAllPeriodsToLocation(_ locationId: String) {
        for index in userPeriods.indices {
            if userPeriods[index].isAssigned {
                userPeriods[index].updateLocation(locationId)
            }
        }
        saveToStorage()
        print("📍 Assigned all periods to location: \(locationId)")
    }
    
    func togglePeriodAssignment(_ periodId: String) {
        guard let index = userPeriods.firstIndex(where: { $0.periodId == periodId }) else { return }
        
        let currentPeriod = userPeriods[index]
        updateUserPeriod(
            periodId: periodId,
            isAssigned: !currentPeriod.isAssigned,
            locationId: currentPeriod.isAssigned ? nil : getDefaultLocationId()
        )
        saveToStorage()
    }
    
    // MARK: - Debug and Diagnostic Methods
    
    func logCurrentState(context: String) {
        print("\n📊 PERIOD ASSIGNMENT STATE [\(context)]")
        print("   Total periods: \(userPeriods.count)")
        print("   Assigned: \(getAssignedPeriods().count)")
        print("   Unpaid: \(getUnpaidPeriods().count)")
        print("   Optional period IDs: \(optionalPeriodIds)")
        print("   Has auto-populated: \(hasAutoPopulatedFlag)")
        
        for period in userPeriods {
            let isOptional = optionalPeriodIds.contains(period.periodId)
            let status = period.isAssigned ? "✅ Assigned" : "💰 Unpaid"
            let location = period.locationId ?? "nil"
            let optionalFlag = isOptional ? " (optional)" : ""
            print("      Period \(period.periodId): \(status) → \(location)\(optionalFlag)")
        }
        print("📊 END STATE\n")
    }
}
