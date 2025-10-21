// TeacherFeaturesApp.swift
// CLEAN: No setup needed - AppCoordinator.shared initialization handles it

import SwiftUI
import Combine

@main
struct TeacherFeaturesApp: App {
    @StateObject private var scheduleService = ScheduleService.shared
    
    // Trigger AppCoordinator initialization by accessing it
    init() {
        // This line ensures AppCoordinator.shared is initialized before any views
        // The initialization will run performInitialSetup() automatically
        _ = AppCoordinator.shared
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(scheduleService)
        }
    }
}
