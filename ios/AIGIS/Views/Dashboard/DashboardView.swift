//
//  DashboardView.swift
//  AIGIS
//
//  Main dashboard showing status and quick actions
//

import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var policyStore: PolicyStore
    @EnvironmentObject var screenTimeService: ScreenTimeService
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Protection Status Card
                    ProtectionStatusCard(
                        isActive: policyStore.currentPolicy != nil,
                        policyName: policyStore.currentPolicy?.name ?? "No Policy"
                    )
                    
                    // Quick Stats
                    QuickStatsGrid()
                    
                    // Active Restrictions
                    if let policy = policyStore.currentPolicy {
                        ActiveRestrictionsCard(policy: policy)
                    }
                    
                    // Quick Actions
                    QuickActionsSection()
                }
                .padding()
            }
            .navigationTitle("AIGIS Dashboard")
            .refreshable {
                await policyStore.fetchPolicyFromServer()
            }
        }
    }
}

// MARK: - Protection Status Card

struct ProtectionStatusCard: View {
    let isActive: Bool
    let policyName: String
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: isActive ? "shield.checkered" : "shield.slash")
                    .font(.system(size: 50))
                    .foregroundStyle(isActive ? .green : .gray)
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text(isActive ? "Protected" : "Not Protected")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text(policyName)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            
            if !isActive {
                Button("Apply Protection") {
                    // Show policy selection
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
    }
}

// MARK: - Quick Stats Grid

struct QuickStatsGrid: View {
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            StatCard(
                icon: "app.fill",
                value: "12",
                label: "Apps Blocked",
                color: .red
            )
            
            StatCard(
                icon: "globe",
                value: "47",
                label: "Sites Blocked",
                color: .orange
            )
            
            StatCard(
                icon: "clock",
                value: "2h",
                label: "Screen Time",
                color: .blue
            )
            
            StatCard(
                icon: "checkmark.shield",
                value: "0",
                label: "Violations",
                color: .green
            )
        }
    }
}

struct StatCard: View {
    let icon: String
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            
            Text(value)
                .font(.title)
                .fontWeight(.bold)
            
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }
}

// MARK: - Active Restrictions Card

struct ActiveRestrictionsCard: View {
    let policy: AIGISPolicy
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Active Restrictions")
                .font(.headline)
            
            VStack(alignment: .leading, spacing: 8) {
                if policy.blockAIApps {
                    RestrictionRow(
                        icon: "brain",
                        text: "AI Apps Blocked",
                        isActive: true
                    )
                }
                
                if policy.requireSafeAIPortal {
                    RestrictionRow(
                        icon: "lock.shield",
                        text: "Safe AI Portal Required",
                        isActive: true
                    )
                }
                
                if !policy.blockedApps.isEmpty {
                    RestrictionRow(
                        icon: "app.badge.fill",
                        text: "\(policy.blockedApps.count) Apps Restricted",
                        isActive: true
                    )
                }
                
                if !policy.blockedDomains.isEmpty {
                    RestrictionRow(
                        icon: "network",
                        text: "\(policy.blockedDomains.count) Websites Blocked",
                        isActive: true
                    )
                }
                
                if policy.schedule != nil {
                    RestrictionRow(
                        icon: "calendar.badge.clock",
                        text: "Schedule Enforced",
                        isActive: policy.schedule!.enabled
                    )
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
    }
}

struct RestrictionRow: View {
    let icon: String
    let text: String
    let isActive: Bool
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(isActive ? .indigo : .gray)
                .frame(width: 24)
            
            Text(text)
                .foregroundStyle(isActive ? .primary : .secondary)
            
            Spacer()
            
            Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isActive ? .green : .gray)
        }
    }
}

// MARK: - Quick Actions Section

struct QuickActionsSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Actions")
                .font(.headline)
            
            HStack(spacing: 12) {
                QuickActionButton(
                    icon: "pause.circle.fill",
                    label: "Pause",
                    color: .orange
                )
                
                QuickActionButton(
                    icon: "lock.circle.fill",
                    label: "Lock",
                    color: .red
                )
                
                QuickActionButton(
                    icon: "arrow.clockwise.circle.fill",
                    label: "Sync",
                    color: .blue
                )
            }
        }
    }
}

struct QuickActionButton: View {
    let icon: String
    let label: String
    let color: Color
    
    var body: some View {
        Button {
            // Handle action
        } label: {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                
                Text(label)
                    .font(.caption)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(color.opacity(0.1))
            .foregroundStyle(color)
            .cornerRadius(12)
        }
    }
}

// MARK: - Preview

#Preview {
    DashboardView()
        .environmentObject(PolicyStore.shared)
        .environmentObject(ScreenTimeService.shared)
}
