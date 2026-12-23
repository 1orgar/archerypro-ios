import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import ArcheryCore

public struct TrainingDiaryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrainingSession.date, order: .reverse) private var sessions: [TrainingSession]
    
    @State private var showingNewSessionSheet = false
    @State private var showingMatchPlaySheet = false
    @State private var showingLineTimerSheet = false
    @State private var showingHealthSheet = false
    @State private var selectedDivisionFilter: BowDivision? = nil
    @State private var activeSessionToNavigate: TrainingSession? = nil
    @State private var sessionToRename: TrainingSession? = nil
    @State private var renameDraft: String = ""
    @State private var sessionToShare: TrainingSession? = nil

    // Offline Backup Export / Import state
    @State private var backupDocument: ArcheryBackupFileDocument? = nil
    @State private var isExportingBackup = false
    @State private var isImportingBackup = false
    @State private var backupAlertMessage: String? = nil
    
    public init() {}
    
    private var filteredSessions: [TrainingSession] {
        if let filter = selectedDivisionFilter {
            return sessions.filter { $0.division == filter }
        }
        return sessions
    }
    
    private var activeSessions: [TrainingSession] {
        filteredSessions.filter { !$0.isSessionCompleted && !$0.isSessionArchived }
    }
    
    private var completedSessions: [TrainingSession] {
        filteredSessions.filter { $0.isSessionCompleted && !$0.isSessionArchived }
    }
    
    private var archivedSessions: [TrainingSession] {
        filteredSessions.filter { $0.isSessionArchived }
    }
    
    public var body: some View {
        NavigationStack {
            Group {
                if sessions.isEmpty {
                    emptyStateView
                } else {
                    List {
                        // Quick Stats + 1-Tap Repeat & Match Play Bar
                        Section {
                            VStack(spacing: 8) {
                                diarySummaryCards
                                quickActionsRow
                            }
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        
                        // 1. Active Sessions Section
                        if !activeSessions.isEmpty {
                            Section {
                                ForEach(activeSessions) { session in
                                    NavigationLink(destination: SessionScoringView(session: session)) {
                                        sessionRow(session: session)
                                    }
                                    .contextMenu {
                                        Button {
                                            renameDraft = session.title
                                            sessionToRename = session
                                        } label: {
                                            Label(L10n.rename, systemImage: "pencil")
                                        }
                                        Button(role: .destructive) {
                                            modelContext.delete(session)
                                            try? modelContext.save()
                                            PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                                        } label: {
                                            Label(L10n.delete, systemImage: "trash")
                                        }
                                    }
                                    .swipeActions(edge: .leading) {
                                        Button {
                                            renameDraft = session.title
                                            sessionToRename = session
                                        } label: {
                                            Label(L10n.isEnglish ? "Name" : "Имя", systemImage: "pencil")
                                        }
                                        .tint(.blue)
                                    }
                                }
                                .onDelete(perform: deleteActiveSessions)
                            } header: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(Color.green)
                                        .frame(width: 8, height: 8)
                                    Text("\(L10n.activeWorkouts) (\(activeSessions.count))")
                                        .font(.subheadline.bold())
                                        .foregroundColor(.primary)
                                }
                            }
                        }
                        
                        // 2. Completed Sessions History
                        if !completedSessions.isEmpty {
                            Section(L10n.workoutHistory) {
                                ForEach(completedSessions) { session in
                                    NavigationLink(destination: SessionScoringView(session: session)) {
                                        sessionRow(session: session)
                                    }
                                    .contextMenu {
                                        Button {
                                            archiveSession(session)
                                        } label: {
                                            Label(L10n.moveToArchive, systemImage: "archivebox")
                                        }
                                        Button {
                                            sessionToShare = session
                                        } label: {
                                            Label(L10n.shareWorkout, systemImage: "square.and.arrow.up")
                                        }
                                        Button {
                                            renameDraft = session.title
                                            sessionToRename = session
                                        } label: {
                                            Label(L10n.rename, systemImage: "pencil")
                                        }
                                        Button(role: .destructive) {
                                            modelContext.delete(session)
                                            try? modelContext.save()
                                            PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                                        } label: {
                                            Label(L10n.delete, systemImage: "trash")
                                        }
                                    }
                                    .swipeActions(edge: .leading) {
                                        Button {
                                            archiveSession(session)
                                        } label: {
                                            Label(L10n.archive, systemImage: "archivebox.fill")
                                        }
                                        .tint(.orange)
                                    }
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            modelContext.delete(session)
                                            try? modelContext.save()
                                            PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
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
                                .onDelete(perform: deleteCompletedSessions)
                            }
                        }
                        
                        // 3. Workout Archive Section
                        Section {
                            NavigationLink(destination: WorkoutArchiveView()) {
                                HStack(spacing: 8) {
                                    Image(systemName: "archivebox.fill")
                                        .foregroundColor(.orange)
                                    Text(L10n.workoutArchive)
                                        .font(.subheadline.bold())
                                    Spacer()
                                    Text("\(archivedSessions.count)")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
            .navigationTitle(L10n.diary)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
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
                        Divider()
                        Button {
                            showingMatchPlaySheet = true
                        } label: {
                            Label(L10n.matchPlaySimulator, systemImage: "flag.2.crossed.fill")
                        }
                        Button {
                            showingLineTimerSheet = true
                        } label: {
                            Label(L10n.lineTimer, systemImage: "timer")
                        }
                        Divider()
                        Button {
                            triggerBackupExport()
                        } label: {
                            Label(L10n.exportBackup, systemImage: "arrow.up.doc.fill")
                        }
                        Button {
                            isImportingBackup = true
                        } label: {
                            Label(L10n.importBackup, systemImage: "arrow.down.doc.fill")
                        }
                        Divider()
                        Button {
                            showingHealthSheet = true
                        } label: {
                            Label("Apple Health", systemImage: "heart.fill")
                        }
                    } label: {
                        Label(L10n.isEnglish ? "Menu" : "Меню", systemImage: selectedDivisionFilter != nil ? "line.3.horizontal.decrease.circle.fill" : "ellipsis.circle")
                    }
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        showingNewSessionSheet = true
                    }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showingNewSessionSheet) {
                NewSessionSheet(onSessionCreated: { newSession in
                    activeSessionToNavigate = newSession
                })
            }
            .sheet(isPresented: $showingMatchPlaySheet) {
                MatchPlaySimulatorView()
            }
            .sheet(isPresented: $showingLineTimerSheet) {
                WALineTimerSheet()
            }
            .sheet(isPresented: $showingHealthSheet) {
                AppleHealthInfoSheet()
            }
            .sheet(item: $sessionToShare) { session in
                WorkoutShareSheet(session: session)
            }
            .navigationDestination(item: $activeSessionToNavigate) { session in
                SessionScoringView(session: session)
            }
            .fileExporter(
                isPresented: $isExportingBackup,
                document: backupDocument,
                contentType: .json,
                defaultFilename: "ArcheryPro_Backup_\(Date().formatted(.iso8601.year().month().day()))"
            ) { result in
                if case .success = result {
                    backupAlertMessage = L10n.tr("Резервная копия успешно сохранена.", "Full offline backup exported successfully.")
                }
            }
            .fileImporter(
                isPresented: $isImportingBackup,
                allowedContentTypes: [.json]
            ) { result in
                handleBackupImport(result)
            }
            .alert(L10n.tr("Резервная копия", "Offline Backup"), isPresented: Binding(
                get: { backupAlertMessage != nil },
                set: { if !$0 { backupAlertMessage = nil } }
            )) {
                Button("OK", role: .cancel) { backupAlertMessage = nil }
            } message: {
                Text(backupAlertMessage ?? "")
            }
            .alert(L10n.isEnglish ? "Rename Workout" : "Переименовать тренировку", isPresented: Binding(
                get: { sessionToRename != nil },
                set: { if !$0 { sessionToRename = nil } }
            )) {
                TextField(L10n.isEnglish ? "Title" : "Название", text: $renameDraft)
                Button(L10n.isEnglish ? "Save" : "Сохранить") {
                    let trimmed = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty, let target = sessionToRename {
                        target.title = trimmed
                    }
                    sessionToRename = nil
                }
                Button(L10n.cancel, role: .cancel) {
                    sessionToRename = nil
                }
            }
            .onAppear {
                PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
            }
            .onChange(of: sessions.count) { _, _ in
                PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
            }
            .onReceive(NotificationCenter.default.publisher(for: .siriQuickStartRequested)) { _ in
                repeatLastOrQuickStart()
            }
        }
    }

    // MARK: - 1-Tap Quick Actions Row
    private var quickActionsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if let lastCompleted = completedSessions.first {
                    Button {
                        repeatSession(from: lastCompleted)
                    } label: {
                        Label("\(L10n.repeatLastWorkout) (\(Int(lastCompleted.distanceMeters))м)", systemImage: "bolt.fill")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.green)
                            .clipShape(Capsule())
                    }
                }

                Button {
                    showingMatchPlaySheet = true
                } label: {
                    Label(L10n.matchPlaySimulator, systemImage: "flag.2.crossed.fill")
                        .font(.caption.bold())
                        .foregroundColor(.orange)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.orange.opacity(0.14))
                        .clipShape(Capsule())
                }

                Button {
                    showingLineTimerSheet = true
                } label: {
                    Label(L10n.lineTimer, systemImage: "timer")
                        .font(.caption.bold())
                        .foregroundColor(.cyan)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.cyan.opacity(0.14))
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 4)
        }
    }
    
    // MARK: - Subviews
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "target")
                .font(.system(size: 64))
                .foregroundColor(.accentColor.opacity(0.8))
            
            Text(L10n.noWorkouts)
                .font(.title3.bold())
            
            Text(L10n.isEnglish ? "Start your first training end to record scores, track grouping and arrow flight." : "Начните первую тренировочную серию, чтобы вести учет очков, анализировать СТП и кучность.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            
            Button(action: {
                showingNewSessionSheet = true
            }) {
                Label(L10n.startWorkout, systemImage: "plus")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.accentColor)
                    .clipShape(Capsule())
            }

            HStack(spacing: 12) {
                Button {
                    showingMatchPlaySheet = true
                } label: {
                    Label(L10n.matchPlaySimulator, systemImage: "flag.2.crossed.fill")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)

                Button {
                    isImportingBackup = true
                } label: {
                    Label(L10n.importBackup, systemImage: "arrow.down.doc")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
            }
            .padding(.top, 4)
        }
        .padding()
    }
    
    private var diarySummaryCards: some View {
        let totalArrows = completedSessions.reduce(0) { $0 + $1.totalArrowsCount } + activeSessions.reduce(0) { $0 + $1.totalArrowsCount }
        let total10s = completedSessions.reduce(0) { $0 + $1.tensCount } + activeSessions.reduce(0) { $0 + $1.tensCount }
        let totalXs = completedSessions.reduce(0) { $0 + max($1.xCount, $1.innerTenCount) } + activeSessions.reduce(0) { $0 + max($1.xCount, $1.innerTenCount) }
        
        return HStack(spacing: 10) {
            summaryCard(title: L10n.shots, value: "\(totalArrows)", icon: "arrow.up.right.circle.fill", color: .blue)
            summaryCard(title: L10n.tens, value: "\(total10s)", icon: "star.circle.fill", color: .yellow)
            summaryCard(title: L10n.xs, value: "\(totalXs)", icon: "scope", color: .orange)
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }
    
    private func summaryCard(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                Spacer()
            }
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(10)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func sessionRow(session: TrainingSession) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                Text(session.title)
                    .font(.headline.bold())
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                Spacer()

                if session.isSessionCompleted, let cls = session.classificationEvaluation, cls.achievedRank != .unranked {
                    Text(cls.achievedRank.shortBadge)
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.yellow)
                        .clipShape(Capsule())
                }
                
                if !session.isSessionCompleted {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text(L10n.active)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.green)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.green.opacity(0.12))
                    .clipShape(Capsule())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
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
                        Text(session.division.shortDisplayName)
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
                            .foregroundColor(session.isSessionCompleted ? .accentColor : .green)
                        Text("\(session.totalArrowsCount) \(L10n.arrows.lowercased())")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("10/X: \(session.tensCount)/\(max(session.xCount, session.innerTenCount))")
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

    // MARK: - Actions
    private func repeatSession(from template: TrainingSession) {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = "dd.MM HH:mm"
        let baseTitle = template.roundType != .customPractice ? template.roundType.displayName : L10n.workout
        let newSession = TrainingSession(
            title: "\(baseTitle) \(formatter.string(from: Date()))",
            division: template.division,
            targetFace: template.roundType != .customPractice ? template.roundType.defaultTargetFace : template.targetFace,
            roundType: template.roundType,
            scoringRuleset: template.scoringRuleset,
            trackInnerXInIndoor: template.trackInnerXInIndoor ?? true,
            distanceMeters: template.roundType != .customPractice ? template.roundType.initialDistanceMeters : template.distanceMeters,
            isIndoor: template.isIndoor,
            arrowsPerEnd: template.arrowsPerEnd,
            bow: template.bow,
            arrowSet: template.arrowSet,
            location: template.location
        )
        let firstEnd = SessionEnd(endNumber: 1, session: newSession)
        newSession.ends = [firstEnd]
        modelContext.insert(newSession)
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
        activeSessionToNavigate = newSession
    }

    private func repeatLastOrQuickStart() {
        if let active = activeSessions.first {
            activeSessionToNavigate = active
        } else if let last = completedSessions.first {
            repeatSession(from: last)
        } else {
            showingNewSessionSheet = true
        }
    }

    private func triggerBackupExport() {
        do {
            let data = try BackupExportService.exportBackupData(from: modelContext)
            backupDocument = ArcheryBackupFileDocument(data: data)
            isExportingBackup = true
        } catch {
            backupAlertMessage = error.localizedDescription
        }
    }

    private func handleBackupImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let secured = url.startAccessingSecurityScopedResource()
            defer { if secured { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let count = try BackupExportService.importBackupData(data, into: modelContext)
                PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                backupAlertMessage = L10n.tr("Восстановлено новых тренировок: \(count).", "Restored \(count) new workout sessions.")
            } catch {
                backupAlertMessage = L10n.tr("Ошибка чтения резервной копии: \(error.localizedDescription)", "Failed to restore backup: \(error.localizedDescription)")
            }
        case .failure(let error):
            backupAlertMessage = error.localizedDescription
        }
    }
    
    private func archiveSession(_ session: TrainingSession) {
        session.isSessionArchived = true
        session.archivedAt = Date()
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func deleteActiveSessions(offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(activeSessions[index])
        }
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func deleteCompletedSessions(offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(completedSessions[index])
        }
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
}
