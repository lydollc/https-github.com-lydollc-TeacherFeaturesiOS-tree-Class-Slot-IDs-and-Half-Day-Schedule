// RoleManager.swift
// Simplified for Phase 0 MVP - Teacher only

import Foundation
import SwiftUI
import Combine

// MARK: - Subscription Tier
enum SubscriptionTier: String, Codable {
    case free = "free"
    case premium = "premium"
    
    var automaticScheduleSelection: Bool {
        switch self {
        case .free: return false
        case .premium: return true
        }
    }
}

// MARK: - Role Manager
class RoleManager: ObservableObject {
    static let shared = RoleManager()
    
    @AppStorage("subscriptionTier") private var storedTier: String = SubscriptionTier.free.rawValue
    
    // Phase 0: Teacher role only - no need for role tracking
    @Published var subscriptionTier: SubscriptionTier = .free
    
    private init() {
        loadSettings()
    }
    
    private func loadSettings() {
        // Load subscription tier only
        if let tier = SubscriptionTier(rawValue: storedTier) {
            subscriptionTier = tier
        } else {
            subscriptionTier = .free
        }
    }
    
    func setSubscriptionTier(_ tier: SubscriptionTier) {
        subscriptionTier = tier
        storedTier = tier.rawValue
    }
    
    // Always true for Phase 0
    var hasSelectedRole: Bool {
        true
    }
    
    // Check if automatic schedule selection is enabled
    var canAutoSelectSchedule: Bool {
        subscriptionTier.automaticScheduleSelection
    }
}
