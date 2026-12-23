import SwiftUI
import SwiftData
import ArcheryCore

public struct WorkoutArchiveView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrainingSession.date, order: .reverse) private var allSessions: [TrainingSession]
    
    @State private var sessionToShare: TrainingSession? = nil
    @State private var selectedDivisionFilter: BowDivision? = nil
    
    public init() {}
    
    private var archivedSessions: [TrainingSession] {
        let filtered = allSessions.filter { $0.isSessionArchived }
        if let filter = selectedDivisionFilter {
            return filtered.filter { $0.division == filter }
        }
        return filtered
    }
    
    public var body: some View {
        Group {
            if archivedSessions.isEmpty {
                emptyArchiveView
            } else {
                List {
                    ForEach(archivedSessions) { session in
                        NavigationLink(destination: SessionScoringView(session: session)) {
                            sessionRow(session: session)
                        }
                        .contextMenu {
                            Button {
                                unarchiveSession(session)
                            } label: {
                                Label(L10n.unarchive, systemImage: "arrow.uturn.backward.circle")
                            }
                            
                            Button {
                                sessionToShare = session
                            } label: {
                                Label(L10n.shareWorkout, systemImage: "square.and.arrow.up")
                            }
                            
                            Button(role: .destructive) {
                                deleteSession(session)
                            } label: {
                                Label(L10n.delete, systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                unarchiveSession(session)
                            } label: {
                                Label(L10n.restoreFromArchive, systemImage: "arrow.uturn.backward.circle.fill")
                            }
                            .tint(.green)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                deleteSession(session)
                            } label: {
                                Label(L10n.delete, systemImage: "trash")
                            }
                            
                            Button {
                                sessionToShare = session
                            } label: {
                                Label(L10n.share, systemImage: "square.and.arrow.up")
                            }
                            .tint(.blue)
                        }
                    }
                    .onDelete(perform: deleteArchivedSessions)
                }
            }
        }
        .navigationTitle(L10n.workoutArchive)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(L10n.isEnglish ? "All Divisions" : "Все дивизионы") {
                        selectedDivisionFilter = nil
                    }
                    Divider()
                    ForEach(BowDivision.allCases, id: \.self) { div in
                        Button(div.displayName) {
                            selectedDivisionFilter = div
                        }
                    }
                } label: {
                    Label(L10n.isEnglish ? "Filter" : "Фильтр", systemImage: selectedDivisionFilter != nil ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                }
            }
        }
        .sheet(item: $sessionToShare) { session in
            WorkoutShareSheet(session: session)
        }
    }
    
    private var emptyArchiveView: some View {
        VStack(spacing: 14) {
            Image(systemName: "archivebox")
                .font(.system(size: 56))
                .foregroundColor(.secondary)
            
            Text(L10n.noArchivedWorkouts)
                .font(.headline)
            
            Text(L10n.isEnglish ? "Completed workouts moved to archive will be listed here." : "Завершенные тренировки, отправленные в архив, будут храниться здесь.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .padding()
    }
    
    private func sessionRow(session: TrainingSession) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(session.title)
                    .font(.headline.bold())
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                Spacer()
                
                HStack(spacing: 3) {
                    Image(systemName: "archivebox.fill")
                        .font(.system(size: 8))
                    Text(L10n.archived)
                        .font(.system(size: 9, weight: .bold))
                }
                .foregroundColor(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color(uiColor: .tertiarySystemFill))
                .clipShape(Capsule())
            }
            
            HStack(spacing: 4) {
                Image(systemName: "calendar")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                Text(session.date.formatted(date: .long, time: .shortened))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(session.division.displayName)
                            .font(.caption.bold())
                            .foregroundColor(.primary)
                        Text("• \(Int(session.distanceMeters))m • \(session.arrowsPerEnd) arr.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    if let loc = session.location?.name ?? session.locationNameSnapshot {
                        HStack(spacing: 3) {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 9))
                                .foregroundColor(.red)
                            Text(loc)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                
                Spacer()
                
                HStack(spacing: 8) {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(session.totalScore) \(L10n.points)")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundColor(.secondary)
                        Text("\(session.totalArrowsCount) \(L10n.arrows.lowercased())")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("10/X: \(session.tensCount)/\(session.xCount)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.orange)
                        Text("\(L10n.isEnglish ? "Avg" : "Ср"): \(String(format: "%.1f", session.averageArrowScore))")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(uiColor: .tertiarySystemFill))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.vertical, 4)
    }
    
    private func unarchiveSession(_ session: TrainingSession) {
        session.isSessionArchived = false
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func deleteSession(_ session: TrainingSession) {
        modelContext.delete(session)
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func deleteArchivedSessions(offsets: IndexSet) {
        for index in offsets {
            let session = archivedSessions[index]
            modelContext.delete(session)
        }
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
}
