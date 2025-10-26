import SwiftUI
import Combine

/// Enum representing each step in the setup flow
enum SetupStep: Equatable {
    case district
    case school
    case campus
    case lunch
    case period
    case location
}

/// Context for the setup flow session
enum SetupContext {
    case firstLaunch
    case settingsChange(startingAt: SetupStep)
}

/// Coordinator for managing the setup flow
@MainActor
class SetupFlowCoordinator: ObservableObject {
    // MARK: - Dependencies
    private let userProfileService: UserProfileService
    private let schoolDataService: SchoolDataService
    
    // MARK: - Published State
    @Published var activeSheet: SetupSheet?
    @Published var alertState: AlertState?
    
    // MARK: - Private State
    private var setupContext: SetupContext = .firstLaunch
    private var currentStepIndex: Int = 0
    private var snapshotBeforeChanges: UserProfile?
    
    // Setup sequence - calculated when district is selected
    @Published private(set) var setupSequence: [SetupStep] = [.district, .school, .campus, .period, .location, .lunch]
    
    // MARK: - Alert State
    struct AlertState: Identifiable {
        let id = UUID()
        let title: String
        let message: String
    }
    
    // MARK: - Sheet Types
    enum SetupSheet: Identifiable {
        case district
        case school
        case campus
        case lunch
        case period
        case location
        
        var id: String {
            switch self {
            case .district: return "district"
            case .school: return "school"
            case .campus: return "campus"
            case .lunch: return "lunch"
            case .period: return "period"
            case .location: return "location"
            }
        }
    }
    
    // MARK: - Initialization
    init(userProfileService: UserProfileService, schoolDataService: SchoolDataService) {
        self.userProfileService = userProfileService
        self.schoolDataService = schoolDataService
    }
    
    // MARK: - Dynamic Step Sequence
    
    /// Update the setup sequence based on district's lunch engine configuration
    /// Called when district is selected
    private func updateSetupSequence(for districtData: DistrictData) {
        let baseSequence: [SetupStep] = [.district, .school, .campus]
        
        // Check if district uses waveSplit lunch engine
        let hasWaveSplitLunch = WaveSplitLunchEngine.hasLunchConfiguration(for: districtData.districtId)
        
        if hasWaveSplitLunch {
            // WaveSplit: lunch before periods (lunch determines which periods exist)
            print("🚂 WaveSplit lunch detected for primary schedule - lunch will be selected BEFORE periods")
            setupSequence = baseSequence + [.lunch, .period, .location]
        } else {
            // Standard: periods before lunch (user picks which period has lunch)
            setupSequence = baseSequence + [.period, .location, .lunch]
        }
    }
    
    // MARK: - Flow Control
    
    /// Start fresh setup from first launch
    func startFreshSetup() {
        setupContext = .firstLaunch
        snapshotBeforeChanges = nil
        currentStepIndex = 0
        setupSequence = [.district, .school, .campus, .period, .location, .lunch]
        activeSheet = sheetForStep(.district)
    }
    
    /// Start setup from a specific step (called from Settings)
    func startSetup(at step: SetupStep) {
        // Validate: has lunch engine changed?
        if lunchEngineChanged() {
            showAlert(
                title: "District Configuration Changed",
                message: "The schedule structure has changed. Please restart setup from District selection."
            )
            startFreshSetup()
            return
        }
        
        // Set context
        setupContext = .settingsChange(startingAt: step)
        
        // Save snapshot for potential restoration
        snapshotBeforeChanges = userProfileService.currentProfile
        
        // Update sequence based on current district
        if let districtData = schoolDataService.currentDistrictData {
            updateSetupSequence(for: districtData)
        }
        
        // Position in sequence
        guard let index = setupSequence.firstIndex(of: step) else {
            startFreshSetup()
            return
        }
        currentStepIndex = index
        
        // Clear downstream selections
        clearDownstreamSelections(from: step)
        
        // Show the sheet
        activeSheet = sheetForStep(step)
    }
    
    /// Cancel setup and restore previous state (only available from Settings)
    func cancelSetup() {
        guard case .settingsChange = setupContext else { return }
        
        // Restore snapshot
        if let snapshot = snapshotBeforeChanges {
            userProfileService.currentProfile = snapshot
            userProfileService.saveProfile()
        }
        
        // Show restoration message
        showAlert(
            title: "Setup Cancelled",
            message: "Previous settings have been restored."
        )
        
        // Dismiss
        activeSheet = nil
    }
    
    /// Proceed to next step, auto-skipping steps with only one choice
    func goToNextStep() {
        // CRITICAL: If we just completed district selection, update the sequence BEFORE incrementing
        // This ensures the correct step order (lunch before/after periods) is used
        if currentStepIndex < setupSequence.count && setupSequence[currentStepIndex] == .district {
            if let districtData = schoolDataService.currentDistrictData {
                updateSetupSequence(for: districtData)
                print("📋 Updated setup sequence after district selection: \(setupSequence.map { "\($0)" }.joined(separator: " → "))")
            }
        }
        
        currentStepIndex += 1
        
        // Auto-skip steps with only one choice
        while currentStepIndex < setupSequence.count && shouldAutoSkip(setupSequence[currentStepIndex]) {
            autoCompleteStep(setupSequence[currentStepIndex])
            currentStepIndex += 1
        }
        
        // Show next sheet or complete
        if currentStepIndex < setupSequence.count {
            activeSheet = sheetForStep(setupSequence[currentStepIndex])
        } else {
            completeSetup()
        }
    }
    
    /// Go back to previous step
    func goToPreviousStep() {
        // If from settings and we're at or before the starting step, treat as cancel
        if case .settingsChange(let startingStep) = setupContext,
           let startIndex = setupSequence.firstIndex(of: startingStep),
           currentStepIndex <= startIndex {
            cancelSetup()
            return
        }
        
        // Normal back behavior
        if currentStepIndex > 0 {
            currentStepIndex -= 1
            activeSheet = sheetForStep(setupSequence[currentStepIndex])
        }
    }
    
    /// Complete the setup flow
    private func completeSetup() {
        userProfileService.currentProfile.updateInitialSetupCompleted(true)
        userProfileService.saveProfile()
        
        // Step-by-step logging happens in each view, so no need for full dashboard here
        print("")
        print("✅ Setup Complete")
        print("")
        
        activeSheet = nil
    }
    
    // MARK: - Auto-Skip Logic
    
    /// Check if a step should be auto-skipped
    private func shouldAutoSkip(_ step: SetupStep) -> Bool {
        switch step {
        case .district:
            return false // Never skip district selection
            
        case .school:
            // Skip if district has only one school
            guard let district = schoolDataService.currentDistrictData else { return false }
            return district.totalSchoolCount == 1
            
        case .campus:
            // Skip if all selected schools have only one campus
            let selectedSchools = schoolDataService.selectedSchools
            guard !selectedSchools.isEmpty else { return false }
            
            for school in selectedSchools {
                let campusCount = school.campuses?.count ?? 0
                if campusCount > 1 {
                    return false
                }
            }
            return true
            
        case .lunch:
            // Skip lunch if no lunch configuration available
            guard let districtData = schoolDataService.currentDistrictData else {
                print("⚠️ No district data - skipping lunch step")
                return true
            }
            
            let hasLunchOptions = WaveSplitLunchEngine.hasLunchConfiguration(for: districtData.districtId)
            let shouldSkip = !hasLunchOptions
            print("🍽️ Lunch step check: hasLunchOptions=\(hasLunchOptions), shouldSkip=\(shouldSkip) for \(districtData.districtId)")
            return shouldSkip
            
        case .period:
            return false // Never skip period selection
            
        case .location:
            // Skip if teacher only has one location to work at
            // selectedCampuses represents total physical locations (regardless of school count)
            let selectedCampuses = schoolDataService.selectedCampuses
            return selectedCampuses.count <= 1
        }
    }
    
    /// Auto-complete a step with the only available choice
    private func autoCompleteStep(_ step: SetupStep) {
        switch step {
        case .school:
            guard let district = schoolDataService.currentDistrictData,
                  district.totalSchoolCount == 1,
                  let onlySchool = district.allSchools.first else { return }
            
            // Use selectSchools to update BOTH service state AND profile
            schoolDataService.selectSchools([onlySchool])
            print("🤖 Auto-selected single school: \(onlySchool.name)")
            
        case .campus:
            let selectedSchools = schoolDataService.selectedSchools
            var campusesToSelect: [Campus] = []
            
            for school in selectedSchools {
                if let campuses = school.campuses, campuses.count == 1 {
                    campusesToSelect.append(campuses[0])
                }
            }
            
            if !campusesToSelect.isEmpty {
                schoolDataService.autoAssignCampuses(campusesToSelect)
                print("🤖 Auto-selected \(campusesToSelect.count) campus(es): \(campusesToSelect.map { $0.id })")
            }
            
        case .location:
            // Auto-assign single location to all periods
            let selectedSchools = schoolDataService.selectedSchools
            let selectedCampuses = schoolDataService.selectedCampuses
            
            // Determine the single location ID
            let singleLocationId: String?
            if selectedCampuses.count == 1 {
                // One campus selected
                singleLocationId = selectedCampuses.first?.id
            } else if selectedSchools.count == 1 {
                // One school with no multiple campuses
                singleLocationId = selectedSchools.first?.id
            } else {
                singleLocationId = nil
            }
            
            
            // Assign this location to all assigned periods
            if let locationId = singleLocationId {
                for i in 0..<userProfileService.currentProfile.periodAssignments.count {
                    if userProfileService.currentProfile.periodAssignments[i].isAssigned {
                        userProfileService.currentProfile.periodAssignments[i].locationId = locationId
                    }
                }
                print("✅ Auto-assigned location '\(locationId)' to all periods")
                
                // Log dashboard after auto-assignment
                SetupDashboardLogger.shared.logSetupStep("Period Selection") {
                    SetupDashboardLogger.shared.logPeriodSummary()
                }
            }
            
        default:
            break
        }
    }
    
    // MARK: - Validation
    
    /// Check if lunch engine has changed from saved configuration
    private func lunchEngineChanged() -> Bool {
        // TODO: Implement when lunch configuration is restored
        // For now, assume no change
        return false
    }
    
    /// Clear all selections downstream from the given step
    private func clearDownstreamSelections(from step: SetupStep) {
        guard let index = setupSequence.firstIndex(of: step) else { return }
        
        let downstreamSteps = Array(setupSequence[(index + 1)...])
        
        for downstreamStep in downstreamSteps {
            switch downstreamStep {
            case .school:
                userProfileService.currentProfile.clearDownstreamFromSchools()
                
            case .campus:
                userProfileService.currentProfile.clearDownstreamFromCampuses()
                
            case .lunch:
                userProfileService.currentProfile.selectedLunches = [:]
                
            case .period:
                userProfileService.currentProfile.periodAssignments = []
                
            case .location:
                // Clear location assignments from period assignments
                for i in 0..<userProfileService.currentProfile.periodAssignments.count {
                    userProfileService.currentProfile.periodAssignments[i].locationId = nil
                }
                
            case .district:
                break // Never clear district when starting from downstream
            }
        }
        
        userProfileService.saveProfile()
    }
    
    // MARK: - Helper Methods
    
    /// Convert SetupStep to SetupSheet
    private func sheetForStep(_ step: SetupStep) -> SetupSheet {
        switch step {
        case .district: return .district
        case .school: return .school
        case .campus: return .campus
        case .lunch: return .lunch
        case .period: return .period
        case .location: return .location
        }
    }
    
    /// Show an alert
    private func showAlert(title: String, message: String) {
        alertState = AlertState(title: title, message: message)
    }
    
    // MARK: - Public Properties
    
    /// Whether cancel button should be shown
    var canCancel: Bool {
        if case .settingsChange = setupContext {
            return true
        }
        return false
    }
    
    /// Whether back button should be enabled
    var canGoBack: Bool {
        if case .firstLaunch = setupContext {
            return currentStepIndex > 0
        }
        return true // In settings, can always go back (might trigger cancel)
    }
    
    /// Current step for display purposes
    var currentStep: SetupStep? {
        guard currentStepIndex < setupSequence.count else { return nil }
        return setupSequence[currentStepIndex]
    }
}
