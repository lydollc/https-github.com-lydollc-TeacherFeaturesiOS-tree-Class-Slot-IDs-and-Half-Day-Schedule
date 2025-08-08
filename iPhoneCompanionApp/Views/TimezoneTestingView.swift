// TimezoneSelectionView.swift
// Simple view to select timezone for testing

import SwiftUI
import Combine

struct TimezoneSelectionView: View {
    @StateObject private var timezoneManager = TimezoneManager.shared
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Current Status
                VStack(spacing: 8) {
                    Text("Current Timezone")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text(timezoneManager.displayName(for: timezoneManager.activeTimezone))
                        .font(.title2)
                        .bold()
                    
                    if timezoneManager.isTimezoneOverrideEnabled {
                        Label("Override Active", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(10)
                
                // Quick Selection
                VStack(alignment: .leading, spacing: 12) {
                    Text("Quick Select")
                        .font(.headline)
                    
                    ForEach(timezoneManager.commonTimezones, id: \.identifier) { timezone in
                        Button(action: {
                            timezoneManager.setTimezoneOverride(timezone)
                        }) {
                            HStack {
                                Text(timezoneManager.displayName(for: timezone))
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                if timezoneManager.activeTimezone == timezone && 
                                   timezoneManager.isTimezoneOverrideEnabled {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.blue)
                                }
                            }
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                        }
                    }
                }
                .padding()
                
                // System Timezone Button
                Button(action: {
                    timezoneManager.disableTimezoneOverride()
                }) {
                    HStack {
                        Image(systemName: "location.fill")
                        Text("Use System Timezone")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(timezoneManager.isTimezoneOverrideEnabled ? Color.blue : Color.gray)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .padding(.horizontal)
                .disabled(!timezoneManager.isTimezoneOverrideEnabled)
                
                Spacer()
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
}
