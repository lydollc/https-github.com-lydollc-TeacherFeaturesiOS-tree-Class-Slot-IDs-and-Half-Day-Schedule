// AppCoordinator.swift
// ROBUST FIX: Run setup during singleton initialization, before SwiftUI views exist

import Foundation

class AppCoordinator {
    static let shared: AppCoordinator = {
        let coordinator = AppCoordinator()
        coordinator.performInitialSetup()
        return coordinator
    }()
    
    private init() {}
    
    private func performInitialSetup() {
        // Initialize SchoolDataService first
        let schoolDataService = SchoolDataService.shared
        
        // Inject dependencies into services that need them
        UserProfileService.shared.configure(schoolDataService: schoolDataService)
        
        // Load district if user has one selected
        let profile = UserProfileService.shared.currentProfile
        if !profile.districtId.isEmpty {
            // Load the district first
            let loadResult = schoolDataService.loadDistrict(byId: profile.districtId)
            
            if loadResult != nil {
                // For app launch, we don't log user action since this is automatic restoration
                // Just ensure the profile is in sync (this won't log since district is already set)
                UserProfileService.shared.updateDistrictId(profile.districtId)
                
                // STEP 1: Restore saved school selections from profile
                restoreSchoolSelectionsFromProfile()
                
                // STEP 2: Initialize working state with restored selections
                initializeWorkingState()
                
                // STEP 3: Dashboard logging (shows state AFTER restoration)
                if profile.hasCompletedInitialSetup {
                    SetupDashboardLogger.shared.logFullDashboard(context: "APP_LAUNCH")
                }
            } else {
                print("âŒ Failed to load district data for \(profile.districtId)")
                // Clear invalid district
                UserProfileService.shared.updateDistrict("")
            }
        } else {
            print("ℹ️ No district in profile, app will show district selection")
            
            // Only log if setup was previously complete (edge case handling)
            if profile.hasCompletedInitialSetup {
                SetupDashboardLogger.shared.logFullDashboard(context: "APP_LAUNCH")
            }
        }
    }
    
    private func restoreSchoolSelectionsFromProfile() {
        let schoolDataService = SchoolDataService.shared
        let userProfileService = UserProfileService.shared
        let schoolIds = userProfileService.selectedSchools
        
        if !schoolIds.isEmpty, let district = schoolDataService.currentDistrictData {
            let allSchools = district.schools.allSchools
            let matchedSchools = allSchools.filter { schoolIds.contains($0.id) }
            
            if !matchedSchools.isEmpty {
                // Defer the assignment to avoid publishing during app initialization
                Task { @MainActor in
                    schoolDataService.selectedSchools = matchedSchools
                    print("✅ Restored \(matchedSchools.count) schools from profile")
                }
                let campusIds = userProfileService.selectedCampuses
                if !campusIds.isEmpty {
                }
            } else {
                print("âš ï¸ No schools matched saved IDs \(schoolIds)")
                print("   Available schools:")
                for school in allSchools {
                    print("   • \(school.name) (id: '\(school.id)')")
                }
            }
        } else if schoolIds.isEmpty {
            print("ℹ️ No school selections to restore")
        } else {
            print("âŒ Cannot restore - no district data available")
        }
    }
    
    private func initializeWorkingState() {
        let schoolDataService = SchoolDataService.shared
        
        // Auto-select school/campus if needed (for single-location districts)
        schoolDataService.autoSelectSchool()
        schoolDataService.autoAssignCampuses([])
        
        // Initialize current bell schedule
        BellScheduleService.shared.updateCurrentSchedule()
    }
    
    // MARK: - Setup Flow Support
    
    func needsInitialSetup() -> Bool {
        let userProfileService = UserProfileService.shared
        let profile = userProfileService.currentProfile
        
        // No district selected at all
        if profile.districtId.isEmpty {
            return true
        }
        
        // Could add more setup checks here if needed
        return false
    }
}
