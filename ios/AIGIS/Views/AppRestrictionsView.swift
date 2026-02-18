//
//  AppRestrictionsView.swift
//  AIGIS
//
//  App blocking and restriction management
//

import SwiftUI
import FamilyControls

struct AppRestrictionsView: View {
    @EnvironmentObject var screenTimeService: ScreenTimeService
    @EnvironmentObject var policyStore: PolicyStore
    @State private var showingAppPicker = false
    @State private var selectedApps = FamilyActivitySelection()
    
    var body: some View {
        NavigationView {
            List {
                // AI Apps Section
                Section(header: Text("AI Applications")) {
                    Toggle("Block AI Chatbots", isOn: .init(
                        get: { policyStore.currentPolicy?.blockAIApps ?? false },
                        set: { newValue in
                            Task {
                                if newValue {
                                    await policyStore.blockKnownAIApps()
                                } else {
                                    await policyStore.unblockAIApps()
                                }
                            }
                        }
                    ))
                    
                    Text("Blocks ChatGPT, Claude, Gemini, and other AI chat applications")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    if let policy = policyStore.currentPolicy, policy.blockAIApps {
                        ForEach(AIAappDefinitions.knownAIApps.sorted(by: { $0.value < $1.value }), id: \.key) { bundleID, name in
                            HStack {
                                Text(name)
                                Spacer()
                                Image(systemName: "shield.fill")
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                }
                
                // Quick Actions
                Section(header: Text("Quick Actions")) {
                    Button(action: { showingAppPicker = true }) {
                        Label("Select Apps to Block", systemImage: "app.badge.fill")
                    }
                    
                    Button(action: blockAllSocialMedia) {
                        Label("Block Social Media", systemImage: "person.2.fill")
                    }
                    
                    Button(action: blockAllGames) {
                        Label("Block Games", systemImage: "gamecontroller.fill")
                    }
                }
                
                // Currently Blocked
                Section(header: Text("Currently Blocked")) {
                    if screenTimeService.blockedAppsCount > 0 {
                        Text("\(screenTimeService.blockedAppsCount) apps blocked")
                            .foregroundStyle(.secondary)
                    } else {
                        Text("No apps currently blocked")
                            .foregroundStyle(.secondary)
                    }
                    
                    if screenTimeService.isShieldActive {
                        HStack {
                            Text("Shield Active")
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }
                
                // Time Limits
                Section(header: Text("Time Limits")) {
                    NavigationLink("Set Daily Limits") {
                        TimeLimitsView()
                    }
                    
                    NavigationLink("Schedule Downtime") {
                        ScheduleView()
                    }
                }
            }
            .navigationTitle("App Restrictions")
            .sheet(isPresented: $showingAppPicker) {
                FamilyActivityPicker(selection: $selectedApps)
                    .onDisappear {
                        screenTimeService.saveSelection(selectedApps)
                        screenTimeService.shieldSelectedApps()
                    }
            }
        }
    }
    
    private func blockAllSocialMedia() {
        screenTimeService.shieldSocialMedia()
    }
    
    private func blockAllGames() {
        screenTimeService.shieldGames()
    }
}

// MARK: - Time Limits View

struct TimeLimitsView: View {
    @State private var socialMediaLimit = 60
    @State private var gamesLimit = 60
    @State private var entertainmentLimit = 120
    
    var body: some View {
        Form {
            Section(header: Text("Daily Time Limits")) {
                Stepper("Social Media: \(socialMediaLimit) min", value: $socialMediaLimit, in: 0...240, step: 15)
                Stepper("Games: \(gamesLimit) min", value: $gamesLimit, in: 0...240, step: 15)
                Stepper("Entertainment: \(entertainmentLimit) min", value: $entertainmentLimit, in: 0...300, step: 30)
            }
            
            Section(footer: Text("Time limits reset daily at midnight")) {
                Button("Apply Limits") {
                    applyTimeLimits()
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
            }
        }
        .navigationTitle("Time Limits")
    }
    
    private func applyTimeLimits() {
        // Apply time limits through ScreenTimeService
        print("Applied limits - Social: \(socialMediaLimit), Games: \(gamesLimit), Entertainment: \(entertainmentLimit)")
    }
}

// MARK: - Schedule View

struct ScheduleView: View {
    @State private var startTime = Date()
    @State private var endTime = Date()
    @State private var selectedDays: [Bool] = [true, true, true, true, true, true, true]
    let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    
    var body: some View {
        Form {
            Section(header: Text("Downtime Schedule")) {
                DatePicker("Start Time", selection: $startTime, displayedComponents: .hourAndMinute)
                DatePicker("End Time", selection: $endTime, displayedComponents: .hourAndMinute)
            }
            
            Section(header: Text("Repeat")) {
                ForEach(0..<7) { index in
                    Toggle(days[index], isOn: $selectedDays[index])
                }
            }
            
            Section {
                Button("Save Schedule") {
                    saveSchedule()
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
            }
        }
        .navigationTitle("Schedule")
    }
    
    private func saveSchedule() {
        let calendar = Calendar.current
        let startComponents = calendar.dateComponents([.hour, .minute], from: startTime)
        let endComponents = calendar.dateComponents([.hour, .minute], from: endTime)
        
        var daysOfWeek: [Int] = []
        for (index, isSelected) in selectedDays.enumerated() {
            if isSelected {
                daysOfWeek.append(index + 1) // 1 = Sunday
            }
        }
        
        ScreenTimeService.shared.scheduleDowntime(
            from: startComponents,
            to: endComponents,
            onDays: daysOfWeek.compactMap { DayOfWeek(rawValue: $0) }
        )
    }
}

#Preview {
    AppRestrictionsView()
        .environmentObject(ScreenTimeService.shared)
        .environmentObject(PolicyStore.shared)
}