// TimezoneSelectorView.swift
// Clean version without extra ContentView code

import SwiftUI
import Combine

struct TimezoneSelectorView: View {
    @StateObject private var timeZoneSettings = TimeZoneSettings.shared
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            List {
                Section {
                    HStack {
                        Text("School Timezone")
                        Spacer()
                        Text(getTimeZoneName(for: timeZoneSettings.schoolTimeZone))
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Text("School Location")
                } footer: {
                    Text("Bell schedule times are set for this timezone")
                        .font(.caption)
                }
                
                Section {
                    ForEach(TimeZoneSettings.usTimeZones, id: \.identifier) { timezone in
                        Button(action: {
                            timeZoneSettings.displayTimeZone = TimeZone(identifier: timezone.identifier)!
                            dismiss()
                        }) {
                            HStack {
                                Text(timezone.name)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                if timeZoneSettings.displayTimeZone.identifier == timezone.identifier {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                    
                    Button(action: {
                        timeZoneSettings.displayTimeZone = TimeZone.current
                        dismiss()
                    }) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text("System Default")
                                    .foregroundColor(.primary)
                                Text(getTimeZoneName(for: TimeZone.current))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            if timeZoneSettings.displayTimeZone == TimeZone.current {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                } header: {
                    Text("Display Times In")
                } footer: {
                    if !timeZoneSettings.isShowingLocalTime {
                        Text("Schedule times will be converted from \(timeZoneSettings.schoolTimeZone.abbreviation() ?? "school") time to \(timeZoneSettings.displayTimeZone.abbreviation() ?? "your selected") time")
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Timezone Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    // Helper method to get timezone name from TimeZone
    private func getTimeZoneName(for timeZone: TimeZone) -> String {
        // Map common timezone identifiers to readable names
        let timeZoneNames: [String: String] = [
            "America/New_York": "Eastern Time",
            "America/Chicago": "Central Time", 
            "America/Denver": "Mountain Time",
            "America/Los_Angeles": "Pacific Time",
            "America/Anchorage": "Alaska Time",
            "Pacific/Honolulu": "Hawaii Time"
        ]
        
        return timeZoneNames[timeZone.identifier] ?? timeZone.abbreviation() ?? "Local"
    }
}
