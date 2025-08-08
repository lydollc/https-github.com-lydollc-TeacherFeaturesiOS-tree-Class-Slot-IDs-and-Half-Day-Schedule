// TestImportView.swift
// Updated for v3.0 calendar format without backward compatibility

import SwiftUI

struct TestImportView: View {
    @State private var importResults: [ImportResult] = []
    @State private var isLoading = false
    @State private var selectedDistrict: String = ""
    
    struct ImportResult: Identifiable {
        let id = UUID()
        let fileName: String
        let isValid: Bool
        let errors: [String]
        let warnings: [String]
        let districtName: String?
        let schoolCount: Int?
    }
    
    var body: some View {
        NavigationView {
            VStack {
                if isLoading {
                    ProgressView("Validating JSON files...")
                        .padding()
                } else if importResults.isEmpty {
                    VStack(spacing: 20) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 60))
                            .foregroundColor(.gray)
                        
                        Text("No imports tested yet")
                            .font(.headline)
                            .foregroundColor(.gray)
                        
                        Button("Test Import All Districts") {
                            testImportAll()
                        }
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                    }
                } else {
                    List(importResults) { result in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: result.isValid ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundColor(result.isValid ? .green : .red)
                                
                                Text(result.fileName)
                                    .font(.headline)
                            }
                            
                            if let districtName = result.districtName {
                                Text(districtName)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            if let schoolCount = result.schoolCount {
                                Text("\(schoolCount) schools")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            if !result.errors.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Errors:")
                                        .font(.caption)
                                        .bold()
                                        .foregroundColor(.red)
                                    ForEach(result.errors, id: \.self) { error in
                                        Text("• \(error)")
                                            .font(.caption)
                                            .foregroundColor(.red)
                                    }
                                }
                                .padding(.top, 4)
                            }
                            
                            if !result.warnings.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Warnings:")
                                        .font(.caption)
                                        .bold()
                                        .foregroundColor(.orange)
                                    ForEach(result.warnings, id: \.self) { warning in
                                        Text("• \(warning)")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                    }
                                }
                                .padding(.top, 4)
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            .navigationTitle("Import Test")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Test All") {
                        testImportAll()
                    }
                }
            }
        }
    }
    
    private func testImportAll() {
        isLoading = true
        importResults = []
        
        DispatchQueue.global(qos: .background).async {
            let districtFiles = [
                "il_stcharles_303",
                "il_westchicago_94",
                "il_glenbard_87",
                "il_lyons_204",
                "ks_springhill_230"
            ]
            
            var results: [ImportResult] = []
            
            for fileName in districtFiles {
                var errors: [String] = []
                var warnings: [String] = []
                var districtName: String?
                var schoolCount: Int?
                var isValid = false
                
                do {
                    let districtData = try DataImporter.importDistrictData(from: fileName)
                    districtName = districtData.districtName
                    schoolCount = districtData.schools.count
                    isValid = true
                    
                    // Additional validation checks
                    if districtData.bellSchedules == nil || districtData.bellSchedules?.isEmpty == true {
                        warnings.append("No bell schedules defined")
                    }
                    
                    // Try to load calendar using v3.0 format
                    let calendarFileName = "calendar_\(fileName)_2025_2026"
                    do {
                        let calendarData = try DataImporter.importCalendarData(from: calendarFileName)
                        
                        // Use v3.0 method to get events
                        let events = calendarData.getEvents()
                        if events.isEmpty {
                            warnings.append("Calendar has no events")
                        } else {
                            // Success message for calendar
                            warnings.append("✓ Calendar loaded: \(events.count) events, version \(calendarData.version)")
                        }
                    } catch {
                        warnings.append("No calendar file found or calendar invalid: \(error.localizedDescription)")
                    }
                    
                } catch DataImporter.ImportError.fileNotFound(let file) {
                    errors.append("File not found: \(file)")
                } catch DataImporter.ImportError.invalidData(let description) {
                    errors.append("Invalid data: \(description)")
                } catch DataImporter.ImportError.validationFailed(let description) {
                    errors.append("Validation failed: \(description)")
                } catch {
                    errors.append("Unknown error: \(error.localizedDescription)")
                }
                
                results.append(ImportResult(
                    fileName: fileName,
                    isValid: isValid,
                    errors: errors,
                    warnings: warnings,
                    districtName: districtName,
                    schoolCount: schoolCount
                ))
            }
            
            DispatchQueue.main.async {
                self.importResults = results
                self.isLoading = false
            }
        }
    }
}

#Preview {
    TestImportView()
}
