// TeacherFeaturesApp.swift

import SwiftUI
import Combine

@main
struct TeacherFeaturesApp: App {
    @StateObject private var scheduleService = ScheduleService.shared
    
    init() {
        // Setup dependency injection BEFORE anything else (synchronously)
        AppCoordinator.shared.setupDependencies()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(scheduleService)
        }
    }
}