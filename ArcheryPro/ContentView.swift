import SwiftUI
import SwiftData
import ArcheryCore

public struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var selectedTab: Int = 0
    @State private var syncService = PhoneSyncService.shared
    
    public init() {}
    
    public var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                TrainingDiaryView()
                    .tabItem {
                        Label(L10n.diary, systemImage: "book.pages.fill")
                    }
                    .tag(0)
                
                AnalyticsDashboardView()
                    .tabItem {
                        Label(L10n.analytics, systemImage: "chart.xyaxis.line")
                    }
                    .tag(1)
                
                EquipmentListView()
                    .tabItem {
                        Label(L10n.inventory, systemImage: "wrench.and.screwdriver.fill")
                    }
                    .tag(2)
                
                LocationsDashboardView()
                    .tabItem {
                        Label(L10n.locations, systemImage: "mappin.and.ellipse")
                    }
                    .tag(3)
            }
            
            // Watch Sync Notification Banner
            if let msg = syncService.lastSyncMessage {
                HStack(spacing: 8) {
                    Image(systemName: "applewatch.radiowaves.left.and.right")
                        .font(.headline)
                        .foregroundColor(.green)
                    Text(msg)
                        .font(.caption.bold())
                        .foregroundColor(.primary)
                        .lineLimit(2)
                    Spacer()
                    Button(action: { syncService.lastSyncMessage = nil }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.green.opacity(0.4), lineWidth: 1))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                .padding(.horizontal, 16)
                .padding(.top, 50)
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.spring(), value: syncService.lastSyncMessage)
            }
        }
        .onAppear {
            syncService.syncInventoryAndLocations(from: modelContext)
        }
        .onChange(of: selectedTab) { _, _ in
            syncService.syncInventoryAndLocations(from: modelContext)
        }
    }
}
