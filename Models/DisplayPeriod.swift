// DisplayPeriod.swift
// Shared display model for UI presentation

import Foundation

// MARK: - Display Period (for UI)

struct DisplayPeriod: Identifiable, Equatable {
    let id: String
    let displayName: String
    let startTime: String
    let endTime: String
    let isLunch: Bool
    let isOptional: Bool
    let linkedId: String?
    
    // Initialize with optional linkedId
    init(id: String, displayName: String, startTime: String, endTime: String,
        isLunch: Bool, isOptional: Bool, linkedId: String? = nil) {
        self.id = id
        self.displayName = displayName
        self.startTime = startTime
        self.endTime = endTime
        self.isLunch = isLunch
        self.isOptional = isOptional
        self.linkedId = linkedId
    }
    
    var timeRange: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        
        guard let start = formatter.date(from: startTime),
              let end = formatter.date(from: endTime) else {
            return "\(startTime) - \(endTime)"
        }
        
        formatter.dateFormat = "h:mm a"
        let startStr = formatter.string(from: start)
        let endStr = formatter.string(from: end)
        
        // Clean up redundant AM/PM
        if startStr.hasSuffix("AM") && endStr.hasSuffix("AM") {
            return "\(startStr.dropLast(3)) - \(endStr)"
        } else if startStr.hasSuffix("PM") && endStr.hasSuffix("PM") {
            return "\(startStr.dropLast(3)) - \(endStr)"
        }
        
        return "\(startStr) - \(endStr)"
    }
    
    var isCurrentlyActive: Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let now = formatter.string(from: Date())
        return now >= startTime && now < endTime
    }
}

// Note: BellPeriod extension for toDisplay is in SchoolDataModels.swift
