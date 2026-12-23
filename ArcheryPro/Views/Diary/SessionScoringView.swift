import SwiftUI
import SwiftData
import PhotosUI
import ArcheryCore

public struct PreviewImageItem: Identifiable {
    public let id = UUID()
    public let image: UIImage
    public init(image: UIImage) { self.image = image }
}

public struct SessionScoringView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Bindable public var session: TrainingSession
    
    @State private var currentEndIndex: Int = 0
    @State private var selectedHitId: UUID? = nil
    @State private var activeArrowNumber: Int? = nil
    @State private var highContrastSunlightMode: Bool = false
    @State private var showingFinishConfirmation = false
    @State private var showingShareSheet = false
    @State private var showingTimerSheet = false
    @State private var showingCVCamera = false
    @State private var cvCapturedImage: UIImage? = nil
    
    public init(session: TrainingSession) {
        self.session = session
    }

    private var sortedEnds: [SessionEnd] {
        session.endsList.sorted { $0.endNumber < $1.endNumber }
    }
    
    private var currentEnd: SessionEnd {
        let ends = sortedEnds
        if ends.indices.contains(currentEndIndex) {
            return ends[currentEndIndex]
        }
        let newEnd = SessionEnd(endNumber: 1, session: session)
        if session.ends == nil { session.ends = [] }
        session.ends?.append(newEnd)
        return newEnd
    }

    private var activeEndNumber: Int {
        currentEnd.endNumber
    }

    private var activeTargetFace: TargetFace {
        session.effectiveTargetFace(forEndNumber: activeEndNumber)
    }

    private var activeDistanceMeters: Double {
        session.effectiveDistance(forEndNumber: activeEndNumber)
    }
    
    private var currentHits: [ArrowHit] {
        currentEnd.hitsList.sorted { $0.orderIndex < $1.orderIndex }.map { $0.toDomainHit() }
    }
    
    public var body: some View {
        Group {
            if session.isSessionCompleted || session.isSessionArchived {
                CompletedSessionSummaryView(session: session)
            } else {
                activeScoringLayout
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !session.isSessionCompleted && !session.isSessionArchived {
                    HStack(spacing: 8) {
                        Button {
                            showingTimerSheet = true
                        } label: {
                            Image(systemName: "timer")
                                .font(.subheadline.bold())
                        }
                        .accessibilityLabel(L10n.lineTimer)

                        Button {
                            highContrastSunlightMode.toggle()
                        } label: {
                            Image(systemName: highContrastSunlightMode ? "sun.max.fill" : "sun.max")
                                .foregroundColor(highContrastSunlightMode ? .yellow : .primary)
                        }

                        Button(action: { showingFinishConfirmation = true }) {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark.circle.fill")
                                Text(L10n.finishWorkout)
                            }
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.green)
                            .clipShape(Capsule())
                        }
                    }
                } else {
                    HStack(spacing: 8) {
                        if let pdfURL = BackupExportService.generateOfficialWAPDFScorecard(session: session) {
                            ShareLink(item: pdfURL) {
                                Image(systemName: "doc.richtext")
                                    .font(.subheadline)
                            }
                        }

                        Button(action: { showingShareSheet = true }) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.headline)
                        }
                        
                        Menu {
                            Button {
                                unlockSessionForEditing()
                            } label: {
                                Label(L10n.unlockForEditing, systemImage: "lock.open.fill")
                            }
                            if let csvURL = BackupExportService.generateSessionCSV(session: session) {
                                ShareLink(item: csvURL) {
                                    Label(L10n.exportCsv, systemImage: "tablecells")
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "lock.fill")
                                Text(session.isSessionArchived ? L10n.archived : L10n.completed)
                            }
                            .font(.caption.bold())
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(uiColor: .tertiarySystemFill))
                            .clipShape(Capsule())
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingShareSheet) {
            WorkoutShareSheet(session: session)
        }
        .sheet(isPresented: $showingTimerSheet) {
            WALineTimerSheet(arrowsPerEnd: session.arrowsPerEnd)
        }
        .sheet(isPresented: $showingCVCamera) {
            CameraPickerView { captured in
                session.addPhoto(captured.jpegData(compressionQuality: 0.85) ?? Data())
                cvCapturedImage = captured
            }
        }
        .sheet(item: Binding<PreviewImageItem?>(
            get: { cvCapturedImage.map { PreviewImageItem(image: $0) } },
            set: { cvCapturedImage = $0?.image }
        )) { item in
            TargetPhotoCVReviewSheet(photo: item.image, session: session) { importedHits in
                replaceCurrentEndHits(with: importedHits)
                cvCapturedImage = nil
            }
        }
        .confirmationDialog(
            L10n.tr("Завершить тренировку?", "Finish Workout?"),
            isPresented: $showingFinishConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.finishWorkout, role: .destructive) {
                finishSession()
            }
            Button(L10n.resume, role: .cancel) {}
        } message: {
            Text(L10n.tr("Завершить запись и рассчитать статистику, СТП и спортивный разряд? Вы всегда сможете разблокировать протокол для правки.", "Finish scoring and calculate stats, MPI and classification? You can unlock the scorecard later if needed."))
        }
        .onAppear {
            ensureInitialEndExists()
        }
        .onReceive(NotificationCenter.default.publisher(for: .sessionDeletedFromWatch)) { notif in
            if let targetId = notif.object as? UUID, targetId == session.id {
                dismiss()
            }
        }
    }

    // MARK: - Responsive Portrait & iPad Split-View Layout
    @ViewBuilder
    private var activeScoringLayout: some View {
        if horizontalSizeClass == .regular {
            // Two-column iPad Split-View: Left = Large Vector Target, Right = HUD, Sight Mark, Slot Editor & Keypad
            HStack(spacing: 16) {
                TargetCanvasView(
                    targetFace: activeTargetFace,
                    division: session.division,
                    isIndoor: session.isIndoor,
                    arrowDiameterMm: session.arrowSet?.diameterMm ?? 5.5,
                    ruleset: session.scoringRuleset,
                    hits: currentHits,
                    selectedHitId: selectedHitId,
                    activeArrowNumber: activeArrowNumber,
                    showAnalysis: true,
                    highContrast: highContrastSunlightMode,
                    onHitAdded: { addHitToCurrentEnd(hit: $0) },
                    onHitSelected: { selectedHitId = $0.id },
                    onHitMoved: { updateMovedHit($0) }
                )
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                VStack(spacing: 14) {
                    scoringHeaderBar
                    stageAndSightMarkBanner
                    Divider()
                    endNavigatorSection
                    selectedArrowInspectorBar
                    Spacer()
                    nextEndOrFinishRoundPrompt
                    ScoreButtonsBar(
                        availableScores: availableScores,
                        onScoreSelected: { handleKeypadScoreTapped($0) },
                        onUndo: { undoOrDeleteSelectedHit() }
                    )
                }
                .frame(width: 390)
                .padding(.vertical, 12)
            }
        } else {
            activeScoringPortraitView
        }
    }
    
    private var activeScoringPortraitView: some View {
        VStack(spacing: 8) {
            scoringHeaderBar
            stageAndSightMarkBanner
            Divider()
            endNavigatorSection
            selectedArrowInspectorBar
            
            if activeTargetFace.isMultiSpot && currentEnd.effectiveHits.contains(where: { $0.isPenalized }) {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(L10n.tr("Правило WA 14.2.2: 2+ стрелы в 1 спот. Высшая стрела аннулирована (Miss).", "WA Rule 14.2.2: 2+ arrows in 1 spot. Highest arrow scored as Miss."))
                        .font(.caption2.bold())
                        .foregroundColor(.orange)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.orange.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            
            TargetCanvasView(
                targetFace: activeTargetFace,
                division: session.division,
                isIndoor: session.isIndoor,
                arrowDiameterMm: session.arrowSet?.diameterMm ?? 5.5,
                ruleset: session.scoringRuleset,
                hits: currentHits,
                selectedHitId: selectedHitId,
                activeArrowNumber: activeArrowNumber,
                showAnalysis: true,
                highContrast: highContrastSunlightMode,
                onHitAdded: { hit in
                    addHitToCurrentEnd(hit: hit)
                },
                onHitSelected: { hit in
                    selectedHitId = (selectedHitId == hit.id) ? nil : hit.id
                },
                onHitMoved: { movedHit in
                    updateMovedHit(movedHit)
                }
            )
            .padding(.horizontal, 8)
            
            Spacer(minLength: 0)
            
            nextEndOrFinishRoundPrompt
            
            ScoreButtonsBar(
                availableScores: availableScores,
                onScoreSelected: { score in
                    handleKeypadScoreTapped(score)
                },
                onUndo: {
                    undoOrDeleteSelectedHit()
                }
            )
            .padding(.bottom, 6)
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: isCurrentEndComplete)
    }

    // MARK: - Active Subcomponents
    private var scoringHeaderBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(session.title)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(session.division.shortDisplayName) • \(Int(activeDistanceMeters))м • \(activeTargetFace.displayName)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 4) {
                    Text("\(session.totalScore)")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(.accentColor)
                    Text("/ \(session.totalArrowsCount * session.maxPossibleScorePerArrow)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Text("10s: \(session.tensCount)  X: \(session.xCount)  Avg: \(String(format: "%.2f", session.averageArrowScore))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal)
        .padding(.top, 4)
    }

    @ViewBuilder
    private var stageAndSightMarkBanner: some View {
        let stage = session.activeStage(forEndNumber: activeEndNumber)
        let sightMark = session.bow?.estimatedMark(for: activeDistanceMeters)
        let arrowQty = max(6, min(24, session.arrowSet?.quantity ?? 12))

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if let st = stage {
                    HStack(spacing: 4) {
                        Image(systemName: "flag.fill")
                            .font(.caption2)
                        Text("\(st.localizedTitle) • \(L10n.end) \(activeEndNumber)/\(session.roundType.totalEnds)")
                            .font(.caption2.bold())
                    }
                    .foregroundColor(.cyan)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.cyan.opacity(0.12))
                    .clipShape(Capsule())
                }

                if let mark = sightMark {
                    HStack(spacing: 4) {
                        Image(systemName: "scope")
                            .font(.caption2)
                        Text("\(L10n.tr("Прицел", "Sight")) \(Int(activeDistanceMeters))м: \(String(format: "%.2f", mark))")
                            .font(.caption2.bold())
                    }
                    .foregroundColor(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.14))
                    .clipShape(Capsule())
                }

                // Shaft #1..#12 Picker Pill (WA Art. 14.1)
                Menu {
                    Button(L10n.tr("Без номера стрелы", "No Shaft Number")) {
                        activeArrowNumber = nil
                        assignShaftNumberToSelected(nil)
                    }
                    Divider()
                    ForEach(1...arrowQty, id: \.self) { num in
                        Button("\(L10n.arrowShaftNumber) #\(num)") {
                            activeArrowNumber = num
                            assignShaftNumberToSelected(num)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "number.circle.fill")
                            .font(.caption2)
                        Text(activeArrowNumber.map { "#\($0)" } ?? L10n.tr("Стрела #", "Shaft #"))
                            .font(.caption2.bold())
                    }
                    .foregroundColor(activeArrowNumber != nil ? .green : .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(uiColor: .tertiarySystemFill))
                    .clipShape(Capsule())
                }

                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button {
                        showingCVCamera = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "camera.viewfinder")
                                .font(.caption2)
                            Text("CV")
                                .font(.caption2.bold())
                        }
                        .foregroundColor(.purple)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.purple.opacity(0.12))
                        .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal)
        }
    }

    private var endNavigatorSection: some View {
        HStack {
            Button(action: {
                if currentEndIndex > 0 {
                    currentEndIndex -= 1
                    selectedHitId = nil
                }
            }) {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .padding(8)
            }
            .disabled(currentEndIndex == 0)
            
            Spacer()
            
            VStack(spacing: 4) {
                Text(session.roundType.hasFixedEndLimit
                     ? "\(L10n.end) \(activeEndNumber) / \(session.roundType.totalEnds)"
                     : "\(L10n.end) \(activeEndNumber)")
                    .font(.subheadline.bold())
                
                HStack(spacing: 6) {
                    let effHits = currentEnd.effectiveHits
                    ForEach(0..<session.arrowsPerEnd, id: \.self) { index in
                        let item = effHits.indices.contains(index) ? effHits[index] : nil
                        arrowSlotBadge(index: index, item: item)
                    }
                }
            }
            
            Spacer()
            
            Button(action: {
                if currentEndIndex < sortedEnds.count - 1 {
                    currentEndIndex += 1
                    selectedHitId = nil
                }
            }) {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .padding(8)
            }
            .disabled(currentEndIndex >= sortedEnds.count - 1)
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    private var selectedArrowInspectorBar: some View {
        if let selId = selectedHitId,
           let persisted = currentEnd.hitsList.first(where: { $0.id == selId }) {
            HStack(spacing: 8) {
                Image(systemName: "hand.point.up.left.fill")
                    .font(.caption)
                    .foregroundColor(.orange)
                Text(L10n.tr("Правка стрелы #\(persisted.orderIndex + 1): перетащите на мишени или нажмите очко", "Editing arrow #\(persisted.orderIndex + 1): drag on target or tap score"))
                    .font(.caption2.bold())
                    .foregroundColor(.orange)
                    .lineLimit(1)

                Spacer()

                Menu {
                    Button(L10n.tr("Обычный выстрел", "Normal Hit")) {
                        persisted.specialFlag = nil
                        try? modelContext.save()
                    }
                    ForEach(ArrowSpecialFlag.allCases) { flag in
                        Button {
                            persisted.specialFlag = flag
                            try? modelContext.save()
                        } label: {
                            Label(flag.displayName, systemImage: flag.iconName)
                        }
                    }
                } label: {
                    Image(systemName: persisted.specialFlag?.iconName ?? "flag.circle")
                        .font(.subheadline)
                        .foregroundColor(.orange)
                }

                Button {
                    selectedHitId = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Color.orange.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal)
        }
    }

    @ViewBuilder
    private var nextEndOrFinishRoundPrompt: some View {
        if isCurrentEndComplete {
            let isFinalOfficialEnd = session.roundType.hasFixedEndLimit && activeEndNumber >= session.roundType.totalEnds
            if isFinalOfficialEnd {
                Button(action: { showingFinishConfirmation = true }) {
                    HStack(spacing: 8) {
                        Image(systemName: "trophy.fill")
                            .font(.title3)
                        Text(L10n.tr(
                            "Раунд завершен (\(session.totalScore) оч.) • Завершить и проверить разряд →",
                            "Round Complete (\(session.totalScore) pts) • Finish & View Rank →"
                        ))
                        .font(.subheadline.bold())
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Color.yellow)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal)
            } else {
                Button(action: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        advanceToNextEnd()
                    }
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.title3)
                        Text("\(L10n.end) \(activeEndNumber) (\(currentEnd.totalScore) \(L10n.points)) • \(L10n.tr("Начать серию", "Start End")) \(activeEndNumber + 1) →")
                            .font(.headline)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Color.green)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .shadow(color: Color.green.opacity(0.35), radius: 6, y: 2)
                }
                .padding(.horizontal)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
    
    // MARK: - Computed Properties
    private var isCurrentEndComplete: Bool {
        currentEnd.hitsList.count >= session.arrowsPerEnd
    }
    
    private var availableScores: [ScoreValue] {
        let face = activeTargetFace
        if face == .waField || session.scoringRuleset == .waField {
            return [.six, .five, .four, .three, .two, .one, .miss]
        }
        if session.scoringRuleset == .vegas300 {
            return [.x, .ten, .nine, .eight, .seven, .six, .miss]
        }
        if session.isIndoor {
            if face.isMultiSpot || face == .wa80_6ring {
                return [.ten, .nine, .eight, .seven, .six, .miss]
            } else {
                return [.ten, .nine, .eight, .seven, .six, .five, .four, .three, .two, .one, .miss]
            }
        } else {
            if face == .wa80_5ring {
                return [.x, .ten, .nine, .eight, .seven, .six, .miss]
            } else if face == .wa80_6ring {
                return [.x, .ten, .nine, .eight, .seven, .six, .five, .miss]
            } else {
                return [.x, .ten, .nine, .eight, .seven, .six, .five, .four, .three, .two, .one, .miss]
            }
        }
    }
    
    // MARK: - Interactive Arrow Slot Badge
    private func arrowSlotBadge(index: Int, item: (hit: PersistedArrowHit, score: ScoreValue, isPenalized: Bool)?) -> some View {
        let isSelected = (item != nil && item?.hit.id == selectedHitId)
        return Button {
            if let it = item {
                selectedHitId = (selectedHitId == it.hit.id) ? nil : it.hit.id
                if let num = it.hit.arrowNumber {
                    activeArrowNumber = num
                }
            }
        } label: {
            ZStack(alignment: .bottomTrailing) {
                let fillColor: Color = {
                    if let it = item {
                        return it.isPenalized ? Color.red.opacity(0.8) : TargetRingColors.color(for: it.score)
                    }
                    return Color(uiColor: .tertiarySystemFill)
                }()
                
                RoundedRectangle(cornerRadius: 8)
                    .fill(fillColor)
                    .frame(width: 40, height: 40)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(
                                isSelected ? Color.orange : (item?.isPenalized == true ? Color.red : Color.black.opacity(0.2)),
                                lineWidth: isSelected ? 2.8 : (item?.isPenalized == true ? 2 : 1)
                            )
                    )
                
                if let it = item {
                    if it.isPenalized {
                        VStack(spacing: 0) {
                            Text("M")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                            Text(it.hit.scoreValue.displayString)
                                .font(.system(size: 8, weight: .bold))
                                .strikethrough()
                                .foregroundColor(.white.opacity(0.8))
                        }
                        .frame(width: 40, height: 40)
                    } else {
                        Text(it.score.displayString)
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundColor(TargetRingColors.textColor(for: it.score))
                            .frame(width: 40, height: 40)
                    }

                    if let shaftNum = it.hit.arrowNumber {
                        Text("#\(shaftNum)")
                            .font(.system(size: 7.5, weight: .black))
                            .foregroundColor(.white)
                            .padding(.horizontal, 3)
                            .padding(.vertical, 1)
                            .background(Color.black.opacity(0.75))
                            .clipShape(Capsule())
                            .offset(x: 2, y: 2)
                    }
                } else {
                    Text("\(index + 1)")
                        .font(.subheadline.bold())
                        .foregroundColor(.secondary)
                        .frame(width: 40, height: 40)
                }
            }
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Actions
    private func ensureInitialEndExists() {
        if session.endsList.isEmpty {
            let initialEnd = SessionEnd(endNumber: 1, session: session)
            if session.ends == nil { session.ends = [] }
            session.ends?.append(initialEnd)
            currentEndIndex = 0
        } else {
            currentEndIndex = max(0, sortedEnds.count - 1)
        }
    }

    private func unlockSessionForEditing() {
        session.isSessionCompleted = false
        session.isSessionArchived = false
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }

    private func assignShaftNumberToSelected(_ num: Int?) {
        guard let selId = selectedHitId,
              let persisted = currentEnd.hitsList.first(where: { $0.id == selId }) else { return }
        persisted.arrowNumber = num
        try? modelContext.save()
    }
    
    private func addHitToCurrentEnd(hit: ArrowHit) {
        guard !session.isSessionCompleted else { return }
        if let selId = selectedHitId, let existing = currentEnd.hitsList.first(where: { $0.id == selId }) {
            // Overwrite selected slot directly!
            existing.scoreValue = hit.score
            existing.normalizedX = hit.normalizedX
            existing.normalizedY = hit.normalizedY
            existing.distanceToCenterMm = hit.distanceToCenterMm
            existing.spotIndex = hit.spotIndex
            existing.isInnerTen = hit.isInnerTen
            existing.specialFlag = hit.specialFlag
            if let num = activeArrowNumber { existing.arrowNumber = num }
            selectedHitId = nil
            try? modelContext.save()
            PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
            return
        }

        guard currentEnd.hitsList.count < session.arrowsPerEnd else { return }
        let assignedShaft = hit.arrowNumber ?? activeArrowNumber
        let newPersistedHit = PersistedArrowHit(
            id: hit.id,
            scoreValue: hit.score,
            normalizedX: hit.normalizedX,
            normalizedY: hit.normalizedY,
            distanceToCenterMm: hit.distanceToCenterMm,
            spotIndex: hit.spotIndex,
            arrowNumber: assignedShaft,
            isInnerTen: hit.isInnerTen,
            specialFlag: hit.specialFlag,
            orderIndex: currentEnd.hitsList.count,
            end: currentEnd
        )
        if currentEnd.hits == nil { currentEnd.hits = [] }
        currentEnd.hits?.append(newPersistedHit)
        autoIncrementShaftNumberIfUsed()
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
        checkEndCompletion()
    }

    private func updateMovedHit(_ moved: ArrowHit) {
        guard !session.isSessionCompleted,
              let target = currentEnd.hitsList.first(where: { $0.id == moved.id }) else { return }
        target.scoreValue = moved.score
        target.normalizedX = moved.normalizedX
        target.normalizedY = moved.normalizedY
        target.distanceToCenterMm = moved.distanceToCenterMm
        target.spotIndex = moved.spotIndex
        target.isInnerTen = moved.isInnerTen
        target.specialFlag = moved.specialFlag
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }

    private func replaceCurrentEndHits(with hits: [ArrowHit]) {
        for old in currentEnd.hitsList {
            modelContext.delete(old)
        }
        currentEnd.hits?.removeAll()
        for (idx, h) in hits.prefix(session.arrowsPerEnd).enumerated() {
            let ph = PersistedArrowHit(
                id: h.id,
                scoreValue: h.score,
                normalizedX: h.normalizedX,
                normalizedY: h.normalizedY,
                distanceToCenterMm: h.distanceToCenterMm,
                spotIndex: h.spotIndex,
                arrowNumber: h.arrowNumber,
                isInnerTen: h.isInnerTen,
                specialFlag: h.specialFlag,
                orderIndex: idx,
                end: currentEnd
            )
            if currentEnd.hits == nil { currentEnd.hits = [] }
            currentEnd.hits?.append(ph)
            modelContext.insert(ph)
        }
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func handleKeypadScoreTapped(_ score: ScoreValue) {
        guard !session.isSessionCompleted else { return }
        if let selId = selectedHitId,
           let target = currentEnd.hitsList.first(where: { $0.id == selId }) {
            target.scoreValue = score
            target.isInnerTen = (score == .x)
            if let num = activeArrowNumber { target.arrowNumber = num }
            selectedHitId = nil
            try? modelContext.save()
            PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
            return
        }

        guard currentEnd.hitsList.count < session.arrowsPerEnd else { return }
        let spotIdx: Int? = activeTargetFace.isMultiSpot ? min(currentEnd.hitsList.count, 2) : nil
        let newPersistedHit = PersistedArrowHit(
            scoreValue: score,
            spotIndex: spotIdx,
            arrowNumber: activeArrowNumber,
            isInnerTen: score == .x,
            orderIndex: currentEnd.hitsList.count,
            end: currentEnd
        )
        if currentEnd.hits == nil { currentEnd.hits = [] }
        currentEnd.hits?.append(newPersistedHit)
        autoIncrementShaftNumberIfUsed()
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
        checkEndCompletion()
    }

    private func autoIncrementShaftNumberIfUsed() {
        guard let cur = activeArrowNumber else { return }
        let maxQty = max(6, session.arrowSet?.quantity ?? 12)
        activeArrowNumber = (cur < maxQty) ? (cur + 1) : 1
    }
    
    private func undoOrDeleteSelectedHit() {
        guard !session.isSessionCompleted else { return }
        let ordered = currentEnd.hitsList.sorted { $0.orderIndex < $1.orderIndex }
        if let selId = selectedHitId, let target = ordered.first(where: { $0.id == selId }) {
            modelContext.delete(target)
            currentEnd.hits?.removeAll { $0.id == selId }
            // Re-index remaining arrows cleanly
            for (newIdx, remaining) in currentEnd.hitsList.sorted(by: { $0.orderIndex < $1.orderIndex }).enumerated() {
                remaining.orderIndex = newIdx
            }
            selectedHitId = nil
        } else if let last = ordered.last {
            modelContext.delete(last)
            currentEnd.hits?.removeAll { $0.id == last.id }
        }
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func checkEndCompletion() {
        if currentEnd.hitsList.count == session.arrowsPerEnd {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }
    }
    
    private func advanceToNextEnd() {
        guard !session.isSessionCompleted, isCurrentEndComplete else { return }
        selectedHitId = nil
        if activeArrowNumber != nil {
            activeArrowNumber = 1
        }
        
        let nextEndNumber = sortedEnds.count + 1
        // Sync session top-level distance/face if multi-stage official round transitions to a new distance stage!
        if let nextStage = session.activeStage(forEndNumber: nextEndNumber) {
            session.distanceMeters = nextStage.distanceMeters
            session.targetFace = nextStage.targetFace
            session.arrowsPerEnd = nextStage.arrowsPerEnd
        }

        let newEnd = SessionEnd(endNumber: nextEndNumber, session: session)
        if session.ends == nil { session.ends = [] }
        session.ends?.append(newEnd)
        currentEndIndex = sortedEnds.count - 1
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func finishSession() {
        let emptyEnds = session.endsList.filter { $0.hitsList.isEmpty }
        for emptyEnd in emptyEnds {
            modelContext.delete(emptyEnd)
        }
        session.ends?.removeAll { $0.hitsList.isEmpty }
        
        if session.totalArrowsCount == 0 || session.endsList.isEmpty {
            modelContext.delete(session)
            try? modelContext.save()
            PhoneSyncService.shared.finishSessionOnWatch(sessionId: session.id)
            PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
            dismiss()
            return
        }
        
        if let lastEnd = sortedEnds.last,
           lastEnd.hitsList.count < session.arrowsPerEnd {
            let missingCount = session.arrowsPerEnd - lastEnd.hitsList.count
            for _ in 0..<missingCount {
                let order = lastEnd.hitsList.count
                let spotIdx: Int? = lastEnd.resolvedTargetFace.isMultiSpot ? min(order, 2) : nil
                let missHit = PersistedArrowHit(
                    scoreValue: .miss,
                    spotIndex: spotIdx,
                    orderIndex: order,
                    end: lastEnd
                )
                if lastEnd.hits == nil { lastEnd.hits = [] }
                lastEnd.hits?.append(missHit)
            }
        }
        
        session.isSessionCompleted = true
        session.completedAt = Date()
        try? modelContext.save()
        
        HealthKitService.shared.saveArcheryWorkout(for: session)
        
        PhoneSyncService.shared.finishSessionOnWatch(sessionId: session.id)
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
}

// MARK: - Completed Session Summary View
public struct CompletedSessionSummaryView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable public var session: TrainingSession
    @State private var isEditingTitle = false
    @State private var titleDraft = ""
    @State private var visualizationMode: TargetVisualizationMode = .standard
    @State private var selectedAimTraceShotIndex: Int = 0
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var isShowingPhotoPicker = false
    @State private var isShowingCamera = false
    @State private var showingPhotoSourceDialog = false
    @State private var selectedPhotoForPreview: UIImage? = nil
    @State private var photoForCVDetection: UIImage? = nil
    
    public init(session: TrainingSession) {
        self.session = session
    }
    
    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Session Title, Round Badge & Date
                VStack(spacing: 6) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(session.title)
                            .font(.title2.bold())
                            .multilineTextAlignment(.center)
                        
                        Button(action: {
                            titleDraft = session.title
                            isEditingTitle = true
                        }) {
                            Image(systemName: "pencil.circle.fill")
                                .font(.title3)
                                .foregroundColor(.accentColor)
                        }
                    }

                    if session.roundType != .customPractice {
                        Text(session.roundType.displayName)
                            .font(.caption.bold())
                            .foregroundColor(.cyan)
                    }
                    
                    if let completedDate = session.completedAt {
                        Text(L10n.tr("Завершена: ", "Completed: ") + completedDate.formatted(date: .long, time: .shortened))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.top, 4)
                .alert(L10n.tr("Переименовать тренировку", "Rename Workout"), isPresented: $isEditingTitle) {
                    TextField(L10n.tr("Название тренировки", "Workout Title"), text: $titleDraft)
                    Button(L10n.save) {
                        let trimmed = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            session.title = trimmed
                        }
                    }
                    Button(L10n.cancel, role: .cancel) {}
                }
                
                // Key Stats Grid
                HStack(spacing: 12) {
                    summaryStatCard(
                        title: L10n.tr("Общий счет", "Total Score"),
                        value: "\(session.totalScore)",
                        subtitle: "/ \(session.totalArrowsCount * session.maxPossibleScorePerArrow)",
                        color: .accentColor
                    )
                    
                    summaryStatCard(
                        title: L10n.average,
                        value: String(format: "%.2f", session.averageArrowScore),
                        subtitle: L10n.tr("очков/стрела", "pts/arrow"),
                        color: .purple
                    )
                    
                    summaryStatCard(
                        title: session.isIndoor ? L10n.tr("10-ки / Inner-X", "10s / Inner-X") : L10n.tr("10-ки / X", "10s / X"),
                        value: "\(session.tensCount)",
                        subtitle: "X: \(max(session.xCount, session.innerTenCount))",
                        color: .orange
                    )
                }
                .padding(.horizontal)

                // EVSK Sports Classification & WA Target Award Card
                if let cls = session.classificationEvaluation {
                    classificationCard(cls)
                        .padding(.horizontal)
                }

                // Official Stage Distance Subtotals (30+30, 36+36, FITA 1440 90/70/50/30m)
                let subtotals = session.stageSubtotals
                if subtotals.count >= 2 {
                    stageSubtotalsCard(subtotals)
                        .padding(.horizontal)
                }
                
                // Apple Health & Walking Distance Pill
                HStack(spacing: 8) {
                    if session.hasHealthKitRecord {
                        HStack(spacing: 5) {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.pink)
                            Text(L10n.tr("Apple Здоровье", "Apple Health"))
                                .font(.caption.bold())
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundColor(.green)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.pink.opacity(0.10))
                        .clipShape(Capsule())
                    }

                    if session.effectiveWalkingDistanceMeters >= 30 {
                        HStack(spacing: 5) {
                            Image(systemName: "figure.walk")
                                .font(.system(size: 11))
                                .foregroundColor(.cyan)
                            Text(session.effectiveWalkingDistanceMeters >= 1000
                                 ? String(format: "%.2f %@", session.effectiveWalkingDistanceMeters / 1000.0, L10n.tr("км к щитам", "km walked"))
                                 : String(format: "%d %@", Int(session.effectiveWalkingDistanceMeters), L10n.tr("м к щитам", "m walked")))
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.cyan.opacity(0.10))
                        .clipShape(Capsule())
                    }
                    Spacer()
                }
                .padding(.horizontal)
                
                // Target Face Canvas Summary with Pinch-to-Zoom & Heatmap Switcher
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(L10n.tr("Карта выстрелов", "Shot Map")) (\(session.totalArrowsCount))")
                            .font(.headline)
                        Spacer()
                        Text(L10n.tr("Зум 2× тап / щипок", "Pinch / 2× tap zoom"))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal)

                    Picker("", selection: $visualizationMode) {
                        ForEach(TargetVisualizationMode.allCases) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    
                    TargetCanvasView(
                        targetFace: session.targetFace,
                        division: session.division,
                        isIndoor: session.isIndoor,
                        arrowDiameterMm: session.arrowSet?.diameterMm ?? 5.5,
                        ruleset: session.scoringRuleset,
                        hits: session.effectiveAllHits,
                        showAnalysis: true,
                        isInteractive: false,
                        allowPinchZoom: true,
                        visualizationMode: visualizationMode
                    )
                    .frame(height: 325)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 8)
                }

                // Ballistics, MPI, R50/R95 & Bow-Specific Sight Click Adjustment Card
                if let group = BallisticsAnalytics.analyzeGroup(hits: session.effectiveAllHits, targetFace: session.targetFace) {
                    let sightAdj = group.sightAdjustment(
                        distanceMeters: session.distanceMeters,
                        sightExtensionMeters: session.bow?.effectiveSightExtensionMeters ?? 0.85,
                        mmPerClick: session.bow?.effectiveSightClickMm ?? 0.20
                    )
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.tr("Баллистика, СТП и поправка прицела", "Ballistics, MPI & Sight Adjustment"))
                            .font(.headline)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr("Смещение СТП", "MPI Offset"))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(String(format: "X: %+.1f %@  Y: %+.1f %@", group.centerOfImpactMm.x, L10n.tr("мм", "mm"), group.centerOfImpactMm.y, L10n.tr("мм", "mm")))
                                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                                    .foregroundColor(.accentColor)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("R50 / R95")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(String(format: "%.1f / %.1f %@", group.r50Mm, group.r95Mm, L10n.tr("мм", "mm")))
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundColor(.green)
                            }
                        }

                        Divider()

                        HStack {
                            Image(systemName: "scope")
                                .foregroundColor(.orange)
                                .font(.caption)
                            Text(L10n.tr("Поправка мушки:", "Sight clicks:"))
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(sightAdj.formattedSummary)
                                .font(.caption.bold())
                                .foregroundColor(.orange)
                        }
                    }
                    .padding()
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal)
                }

                // Per-Shaft #1..#12 Grouping & Rogue Arrow Outlier Card
                let shaftPerf = BallisticsAnalytics.analyzeShaftConsistency(hits: session.effectiveAllHits, targetFace: session.targetFace)
                if !shaftPerf.isEmpty {
                    shaftConsistencyCard(shaftPerf)
                        .padding(.horizontal)
                }

                // Apple Watch SCATT-lite Biomechanics, Aim Trace & Psychophysiology Card
                if let avgStab = session.averageStabilityScore {
                    watchSCATTBiomechanicsSection(avgStab: avgStab)
                        .padding(.horizontal)
                }

                // Quick Export Actions Row (PDF WA Scorecard, CSV, Unlock)
                HStack(spacing: 10) {
                    if let pdfURL = BackupExportService.generateOfficialWAPDFScorecard(session: session) {
                        ShareLink(item: pdfURL) {
                            Label(L10n.exportPdfScorecard, systemImage: "doc.richtext")
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity, minHeight: 38)
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    if let csvURL = BackupExportService.generateSessionCSV(session: session) {
                        ShareLink(item: csvURL) {
                            Label(L10n.exportCsv, systemImage: "tablecells")
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity, minHeight: 38)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(.horizontal)
                
                endScoreTrendSection
                    .padding(.horizontal)
                
                scoreDistributionSection
                    .padding(.horizontal)
                
                photosSection
                    .padding(.horizontal)
                
                if let loc = session.location {
                    locationSummarySection(location: loc)
                        .padding(.horizontal)
                }
                
                if session.bow != nil || session.arrowSet != nil || session.bowNameSnapshot != nil || session.arrowSetNameSnapshot != nil {
                    equipmentSummarySection
                        .padding(.horizontal)
                }
                
                endByEndScorecardSection
                    .padding(.horizontal)
                    .padding(.bottom, 24)
            }
        }
        .sheet(item: Binding<PreviewImageItem?>(
            get: { photoForCVDetection.map { PreviewImageItem(image: $0) } },
            set: { photoForCVDetection = $0?.image }
        )) { item in
            TargetPhotoCVReviewSheet(photo: item.image, session: session) { importedHits in
                let nextEndNum = (session.endsList.map { $0.endNumber }.max() ?? 0) + 1
                let newEnd = SessionEnd(endNumber: nextEndNum, session: session)
                if session.ends == nil { session.ends = [] }
                session.ends?.append(newEnd)
                modelContext.insert(newEnd)
                for (idx, h) in importedHits.enumerated() {
                    let ph = PersistedArrowHit(
                        id: h.id, scoreValue: h.score,
                        normalizedX: h.normalizedX, normalizedY: h.normalizedY,
                        distanceToCenterMm: h.distanceToCenterMm, spotIndex: h.spotIndex,
                        isInnerTen: h.isInnerTen, specialFlag: h.specialFlag,
                        orderIndex: idx, end: newEnd
                    )
                    if newEnd.hits == nil { newEnd.hits = [] }
                    newEnd.hits?.append(ph)
                    modelContext.insert(ph)
                }
                try? modelContext.save()
                photoForCVDetection = nil
            }
        }
    }

    // MARK: - Classification, Stage Subtotals, Rogue Shafts & SCATT-lite Cards
    private func classificationCard(_ cls: ClassificationEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "medal.fill")
                    .foregroundColor(.yellow)
                Text(L10n.tr("Выполнение норматива ЕВСК / WA", "Sports Classification & WA Pin"))
                    .font(.subheadline.bold())
                Spacer()
                Text(cls.achievedRank.shortBadge)
                    .font(.caption.weight(.black))
                    .foregroundColor(.black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.yellow)
                    .clipShape(Capsule())
            }

            Text(cls.achievedRank.fullTitle)
                .font(.caption.bold())
                .foregroundColor(.primary)

            if let pin = cls.waTargetAwardPin {
                Text("🏅 \(pin)")
                    .font(.caption2.bold())
                    .foregroundColor(.orange)
            }

            if let nextRank = cls.nextRank, let ptsLeft = cls.pointsToNextRank, let targetPts = cls.nextRankTargetScore {
                Text(L10n.tr("До \(nextRank.shortBadge) (\(targetPts) оч.): ещё +\(ptsLeft) оч.", "Next: \(nextRank.shortBadge) (\(targetPts) pts) — +\(ptsLeft) pts needed"))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func stageSubtotalsCard(_ subtotals: [(stage: RoundStage, score: Int, arrows: Int, tens: Int)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("Подитоги по дистанциям", "Distance / Half Subtotals"))
                .font(.headline)

            ForEach(subtotals, id: \.stage.id) { entry in
                HStack {
                    Text(entry.stage.localizedTitle)
                        .font(.caption.bold())
                    Spacer()
                    Text("10+X: \(entry.tens)")
                        .font(.caption2)
                        .foregroundColor(.orange)
                    Text("\(entry.score) / \(entry.arrows * session.maxPossibleScorePerArrow)")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                }
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func shaftConsistencyCard(_ shafts: [BallisticsAnalytics.ShaftPerformance]) -> some View {
        let rogues = shafts.filter { $0.isOutlierRogue }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "arrow.up.right.and.arrow.down.left.rectangle.fill")
                    .foregroundColor(rogues.isEmpty ? .green : .orange)
                Text(L10n.tr("Анализ древков стрел (#1..#12)", "Individual Shaft Consistency"))
                    .font(.headline)
            }

            if !rogues.isEmpty {
                let nums = rogues.map { "#\($0.arrowNumber)" }.joined(separator: ", ")
                Text(L10n.tr(
                    "⚠️ Отрывные стрелы \(nums): стабильный увод от общей группы. Проверьте посадку хвостовика, оперение и прямолинейность трубки!",
                    "⚠️ Outlier shafts \(nums): consistent offset from main group. Inspect nock indexing, vanes & straightness!"
                ))
                .font(.caption.bold())
                .foregroundColor(.orange)
            }

            ForEach(shafts) { sp in
                HStack {
                    Text("#\(sp.arrowNumber)")
                        .font(.caption.weight(.black))
                        .foregroundColor(sp.isOutlierRogue ? .orange : .primary)
                        .frame(width: 28, alignment: .leading)
                    Text("\(sp.shotCount) \(L10n.tr("выстр.", "shots")) • \(L10n.tr("Ср.", "Avg")) \(String(format: "%.2f", sp.averageScore))")
                        .font(.caption)
                    Spacer()
                    Text(String(format: "ΔX %+.0f, ΔY %+.0f %@", sp.offsetFromGroupMpiMm.x, sp.offsetFromGroupMpiMm.y, L10n.tr("мм", "mm")))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(sp.isOutlierRogue ? .orange : .secondary)
                }
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func watchSCATTBiomechanicsSection(avgStab: Double) -> some View {
        let domainShots = session.domainBiomechanicsShots
        let insights = session.biomechanicsInsights
        let traceShots = domainShots.filter { ($0.aimTracePoints?.count ?? 0) >= 4 }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "applewatch.watchface")
                    .foregroundColor(.cyan)
                Text(L10n.tr("Биомеханика SCATT-lite (Apple Watch)", "SCATT-lite Biomechanics (Apple Watch)"))
                    .font(.headline)
            }

            HStack(spacing: 10) {
                summaryStatCard(
                    title: L10n.stability,
                    value: String(format: "%.0f%%", avgStab),
                    subtitle: "\(domainShots.count) \(L10n.shots.lowercased())",
                    color: .green
                )
                if let ins = insights, ins.meanAimDuration > 0 {
                    summaryStatCard(
                        title: L10n.tr("Ритм кликера", "Clicker Rhythm"),
                        value: String(format: "%.1f%@", ins.meanAimDuration, L10n.tr("с", "s")),
                        subtitle: String(format: "CV %.0f%%", ins.aimConsistencyCVPercent),
                        color: ins.aimConsistencyCVPercent <= 18 ? .green : .orange
                    )
                }
                if let avgHr = session.averageShotHeartRateBpm {
                    summaryStatCard(
                        title: L10n.tr("Пульс", "Heart Rate"),
                        value: "\(Int(avgHr))",
                        subtitle: insights?.optimalHeartRateRangeBpm.map { "\(Int($0.lowerBound))–\(Int($0.upperBound)) opt" } ?? "bpm",
                        color: .red
                    )
                }
            }

            if let ins = insights {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(L10n.tr("Чистый выпуск без срыва:", "Clean release rate:"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.0f%%", ins.cleanReleasePercent))
                            .font(.caption.bold())
                            .foregroundColor(.green)
                    }
                    if let optHr = ins.optimalHeartRateRangeBpm {
                        HStack {
                            Text(L10n.tr("Персональная пульсовая зона десяток:", "Optimal 10-ring HR Zone:"))
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(Int(optHr.lowerBound))–\(Int(optHr.upperBound)) bpm")
                                .font(.caption.bold())
                                .foregroundColor(.pink)
                        }
                    }
                    if let hrDelta = ins.meanCardiacDecelerationBpm {
                        HStack {
                            Text(L10n.tr("Кардио-децелерация при прицеливании:", "Aiming Cardiac Deceleration:"))
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(String(format: "%+.1f bpm", hrDelta))
                                .font(.caption.bold())
                                .foregroundColor(hrDelta <= 0 ? .green : .orange)
                        }
                    }
                }
                .padding(10)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            // Interactive Virtual Sight-Pin Aim Trace Viewer on Target Gold Rings
            if !traceShots.isEmpty {
                let safeIdx = min(max(0, selectedAimTraceShotIndex), traceShots.count - 1)
                let activeShot = traceShots[safeIdx]
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L10n.tr("Траектория удержания мушки", "Virtual Sight-Pin Aim Trace"))
                            .font(.subheadline.bold())
                        Spacer()
                        Stepper(
                            "#\(activeShot.shotNumber)",
                            value: $selectedAimTraceShotIndex,
                            in: 0...(traceShots.count - 1)
                        )
                        .font(.caption.bold())
                    }

                    HStack(spacing: 12) {
                        Canvas { context, size in
                            let c = CGPoint(x: size.width / 2, y: size.height / 2)
                            let r = min(size.width, size.height) / 2 - 6
                            context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(TargetRingColors.red.opacity(0.25)))
                            context.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.65, y: c.y - r * 0.65, width: r * 1.3, height: r * 1.3)), with: .color(TargetRingColors.gold.opacity(0.35)))
                            context.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.32, y: c.y - r * 0.32, width: r * 0.64, height: r * 0.64)), with: .color(.orange), lineWidth: 1)

                            if let pts = activeShot.aimTracePoints {
                                let maxExtent = max(25.0, pts.reduce(0.0) { max($0, max(abs($1.yawMoa), abs($1.pitchMoa))) } * 1.15)
                                var path = Path()
                                for (i, pt) in pts.enumerated() {
                                    let px = c.x + CGFloat(pt.yawMoa / maxExtent) * r
                                    let py = c.y + CGFloat(pt.pitchMoa / maxExtent) * r
                                    if i == 0 { path.move(to: CGPoint(x: px, y: py)) }
                                    else { path.addLine(to: CGPoint(x: px, y: py)) }
                                }
                                context.stroke(path, with: .color(.cyan), lineWidth: 2.0)
                                if let last = pts.last {
                                    let lx = c.x + CGFloat(last.yawMoa / maxExtent) * r
                                    let ly = c.y + CGFloat(last.pitchMoa / maxExtent) * r
                                    context.fill(Path(ellipseIn: CGRect(x: lx - 3.5, y: ly - 3.5, width: 7, height: 7)), with: .color(.red))
                                }
                            }
                        }
                        .frame(width: 110, height: 110)

                        VStack(alignment: .leading, spacing: 4) {
                            if let tag = activeShot.techniqueTag {
                                Text(tag.localizedName)
                                    .font(.caption.bold())
                                    .foregroundColor(tag.isPositive ? .green : .orange)
                            }
                            if let moa = activeShot.aimAngularRMSMoa {
                                Text(String(format: "RMS: ±%.1f MOA", moa))
                                    .font(.caption2.monospaced())
                            }
                            if let cant = activeShot.cantAngleDeg {
                                Text(String(format: "%@: %+.1f°", L10n.bowCant, cant))
                                    .font(.caption2)
                                    .foregroundColor(abs(cant) > 4.5 ? .orange : .secondary)
                            }
                            if let sc = activeShot.score {
                                Text("\(L10n.score): \(sc.displayString)")
                                    .font(.caption.bold())
                            }
                        }
                        Spacer()
                    }
                }
                .padding(12)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }
    
    // MARK: - Photos Gallery Section (Up to 3 photos + CV Detection Action)
    private var photosSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "photo.stack.fill")
                        .foregroundColor(.accentColor)
                    Text(L10n.attachedPhotos)
                        .font(.headline)
                }
                Spacer()
                Text("\(session.photos.count)/3")
                    .font(.caption.bold())
                    .foregroundColor(.secondary)
            }
            
            HStack(spacing: 12) {
                ForEach(Array(session.photos.enumerated()), id: \.offset) { index, data in
                    if let uiImage = UIImage(data: data) {
                        VStack(spacing: 4) {
                            ZStack(alignment: .topTrailing) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 95, height: 95)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .onTapGesture {
                                        selectedPhotoForPreview = uiImage
                                    }
                                
                                Button(action: {
                                    withAnimation {
                                        session.removePhoto(at: index)
                                    }
                                }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 18))
                                        .foregroundColor(.white)
                                        .background(Circle().fill(Color.black.opacity(0.6)))
                                }
                                .offset(x: 4, y: -4)
                            }

                            Button {
                                photoForCVDetection = uiImage
                            } label: {
                                Label("CV", systemImage: "viewfinder")
                                    .font(.caption2.bold())
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                
                if session.photos.count < 3 {
                    Button(action: { showingPhotoSourceDialog = true }) {
                        VStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 26))
                                .foregroundColor(.accentColor)
                            Text(L10n.addPhoto)
                                .font(.caption2.bold())
                                .foregroundColor(.secondary)
                        }
                        .frame(width: 95, height: 95)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                                .foregroundColor(Color.accentColor.opacity(0.4))
                        )
                    }
                    .buttonStyle(.plain)
                    .confirmationDialog(L10n.addPhoto, isPresented: $showingPhotoSourceDialog, titleVisibility: .visible) {
                        Button(action: { isShowingCamera = true }) {
                            Label(L10n.takePhoto, systemImage: "camera")
                        }
                        Button(action: { isShowingPhotoPicker = true }) {
                            Label(L10n.chooseFromLibrary, systemImage: "photo")
                        }
                        Button(L10n.cancel, role: .cancel) {}
                    }
                }
                
                Spacer(minLength: 0)
            }
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .photosPicker(isPresented: $isShowingPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let item = newItem else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data),
                   let compressed = image.jpegData(compressionQuality: 0.85) {
                    await MainActor.run {
                        session.addPhoto(compressed)
                        selectedPhotoItem = nil
                    }
                }
            }
        }
        .sheet(isPresented: $isShowingCamera) {
            CameraPickerView { captured in
                if let compressed = captured.jpegData(compressionQuality: 0.85) {
                    session.addPhoto(compressed)
                }
            }
        }
        .sheet(item: Binding<PreviewImageItem?>(
            get: { selectedPhotoForPreview.map { PreviewImageItem(image: $0) } },
            set: { selectedPhotoForPreview = $0?.image }
        )) { item in
            NavigationStack {
                ZStack {
                    Color.black.ignoresSafeArea()
                    Image(uiImage: item.image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                }
                .navigationTitle(L10n.photos)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.done) {
                            selectedPhotoForPreview = nil
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Existing Charts & Tables
    private func summaryStatCard(title: String, value: String, subtitle: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundColor(color)
            Text(subtitle)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var endScoreTrendSection: some View {
        let validEnds = session.endsList.filter { !$0.hitsList.isEmpty }.sorted { $0.endNumber < $1.endNumber }
        let maxPossibleEndScore = max(1, session.arrowsPerEnd * session.maxPossibleScorePerArrow)
        let avgEndScore = validEnds.isEmpty ? 0.0 : Double(session.totalScore) / Double(validEnds.count)
        
        let minScoreObserved = validEnds.map { $0.totalScore }.min() ?? 0
        let yMin = max(0, minScoreObserved - 3)
        let yMax = maxPossibleEndScore
        let yRange = max(1, yMax - yMin)
        
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.tr("График результатов по сериям", "Score Progression by End"))
                    .font(.headline)
                Spacer()
                Text("\(L10n.tr("Ср. серия:", "Avg End:")) \(String(format: "%.1f", avgEndScore)) / \(maxPossibleEndScore)")
                    .font(.caption.bold())
                    .foregroundColor(.accentColor)
            }
            
            VStack(spacing: 8) {
                if validEnds.count >= 1 {
                    GeometryReader { geo in
                        let w = geo.size.width
                        let h = geo.size.height
                        let horizontalPadding: CGFloat = 28
                        let topPadding: CGFloat = 22
                        let bottomPadding: CGFloat = 24
                        let chartW = max(10, w - horizontalPadding * 2)
                        let chartH = max(10, h - topPadding - bottomPadding)
                        
                        let points: [CGPoint] = validEnds.enumerated().map { index, end in
                            let x: CGFloat = validEnds.count > 1 ? horizontalPadding + chartW * (CGFloat(index) / CGFloat(validEnds.count - 1)) : w / 2
                            let normalized = CGFloat(end.totalScore - yMin) / CGFloat(yRange)
                            let y: CGFloat = topPadding + chartH * (1.0 - normalized)
                            return CGPoint(x: x, y: y)
                        }
                        
                        ZStack {
                            Path { p in
                                p.move(to: CGPoint(x: horizontalPadding, y: topPadding))
                                p.addLine(to: CGPoint(x: w - horizontalPadding, y: topPadding))
                                p.move(to: CGPoint(x: horizontalPadding, y: topPadding + chartH))
                                p.addLine(to: CGPoint(x: w - horizontalPadding, y: topPadding + chartH))
                            }
                            .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
                            
                            if validEnds.count > 1 {
                                let avgNorm = CGFloat(avgEndScore - Double(yMin)) / CGFloat(yRange)
                                let avgY = topPadding + chartH * (1.0 - avgNorm)
                                Path { p in
                                    p.move(to: CGPoint(x: horizontalPadding, y: avgY))
                                    p.addLine(to: CGPoint(x: w - horizontalPadding, y: avgY))
                                }
                                .stroke(Color.orange.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))

                                Path { p in
                                    p.move(to: CGPoint(x: points[0].x, y: topPadding + chartH))
                                    for pt in points { p.addLine(to: pt) }
                                    p.addLine(to: CGPoint(x: points.last!.x, y: topPadding + chartH))
                                    p.closeSubpath()
                                }
                                .fill(LinearGradient(colors: [Color.accentColor.opacity(0.25), Color.accentColor.opacity(0.01)], startPoint: .top, endPoint: .bottom))

                                Path { p in
                                    p.move(to: points[0])
                                    for pt in points.dropFirst() { p.addLine(to: pt) }
                                }
                                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                            }
                            
                            ForEach(Array(validEnds.enumerated()), id: \.element.id) { index, end in
                                let pt = points[index]
                                Circle()
                                    .fill(Color.accentColor)
                                    .frame(width: 8, height: 8)
                                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                                    .position(pt)
                                
                                if validEnds.count <= 16 || index % 2 == 0 {
                                    Text("\(end.totalScore)")
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .foregroundColor(.primary)
                                        .position(x: pt.x, y: pt.y - 11)
                                    
                                    Text("\(L10n.isEnglish ? "E" : "С")\(end.endNumber)")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(.secondary)
                                        .position(x: pt.x, y: topPadding + chartH + 12)
                                }
                            }
                        }
                    }
                    .frame(height: 150)
                } else {
                    Text(L10n.tr("Недостаточно серий для построения графика", "Not enough ends to plot chart"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                }
            }
            .padding(12)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private var scoreDistributionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("Распределение попаданий", "Score Distribution"))
                .font(.headline)
            
            let dist = session.scoreDistribution
            let total = max(1, session.totalArrowsCount)
            let orderedScores: [ScoreValue] = [.x, .ten, .nine, .eight, .seven, .six, .five, .four, .three, .two, .one, .miss]
            
            VStack(spacing: 6) {
                ForEach(orderedScores, id: \.self) { score in
                    let count = dist[score, default: 0]
                    if count > 0 || score == .ten || score == .nine || score == .eight || score == .seven || score == .six || score == .miss {
                        HStack(spacing: 8) {
                            Text(score.displayString)
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundColor(TargetRingColors.textColor(for: score))
                                .frame(width: 26, height: 24)
                                .background(TargetRingColors.color(for: score))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color(uiColor: .tertiarySystemFill))
                                        .frame(height: 14)
                                    Capsule()
                                        .fill(TargetRingColors.color(for: score))
                                        .frame(width: max(8, geo.size.width * CGFloat(count) / CGFloat(total)), height: 14)
                                }
                            }
                            .frame(height: 14)
                            
                            Text("\(count) (\(Int(Double(count) / Double(total) * 100.0))%)")
                                .font(.caption.monospacedDigit())
                                .foregroundColor(.secondary)
                                .frame(width: 60, alignment: .trailing)
                        }
                    }
                }
            }
            .padding()
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private var equipmentSummarySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("Использованный инвентарь", "Equipment Used"))
                .font(.headline)
            
            VStack(spacing: 8) {
                if let bow = session.bow {
                    HStack {
                        Image(systemName: "circle.circle")
                            .foregroundColor(.accentColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(bow.name)
                                .font(.subheadline.bold())
                            Text("\(bow.division.displayName) • \(String(format: "%.1f", bow.drawWeightLbs)) lbs")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                } else if let bowName = session.bowNameSnapshot {
                    HStack {
                        Image(systemName: "circle.circle")
                            .foregroundColor(.secondary)
                        Text(bowName)
                            .font(.subheadline.bold())
                        Spacer()
                    }
                }
                
                if let arrows = session.arrowSet {
                    HStack {
                        Image(systemName: "arrow.up.right.circle")
                            .foregroundColor(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(arrows.name)
                                .font(.subheadline.bold())
                            Text("Ø \(String(format: "%.1f", arrows.diameterMm)) \(L10n.isEnglish ? "mm" : "мм")\(arrows.spine != nil ? " • Spine \(arrows.spine!)" : "")")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                } else if let arrowName = session.arrowSetNameSnapshot {
                    HStack {
                        Image(systemName: "arrow.up.right.circle")
                            .foregroundColor(.secondary)
                        Text(arrowName)
                            .font(.subheadline.bold())
                        Spacer()
                    }
                }
            }
            .padding()
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private func locationSummarySection(location: ArcheryLocation) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("Площадка / Тир", "Venue / Range"))
                .font(.headline)
            
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.12))
                        .frame(width: 40, height: 40)
                    Image(systemName: location.venueType.iconName)
                        .font(.headline)
                        .foregroundColor(.accentColor)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(location.name)
                        .font(.subheadline.bold())
                    let addrSuffix = !(location.address ?? "").isEmpty ? " • \(location.address ?? "")" : ""
                    Text("\(location.venueType.displayName)\(addrSuffix)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer()
            }
            .padding()
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private var endByEndScorecardSection: some View {
        let sortedEnds = session.endsList.sorted { $0.endNumber < $1.endNumber }
        var running = 0
        let rows: [(end: SessionEnd, endScore: Int, runningTotal: Int)] = sortedEnds.map { e in
            let sc = e.totalScore
            running += sc
            return (e, sc, running)
        }

        return VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("Карточка серий (Scorecard)", "Scorecard"))
                .font(.headline)
            
            VStack(spacing: 6) {
                ForEach(rows, id: \.end.id) { row in
                    let eff = row.end.effectiveHits
                    HStack(spacing: 8) {
                        Text("\(L10n.isEnglish ? "E" : "С")\(row.end.endNumber)")
                            .font(.caption.bold())
                            .frame(width: 30, alignment: .leading)
                            .foregroundColor(.secondary)
                        
                        HStack(spacing: 4) {
                            ForEach(eff, id: \.hit.id) { item in
                                Text(item.isPenalized ? "M" : item.score.displayString)
                                    .font(.system(size: 12, weight: .black, design: .rounded))
                                    .foregroundColor(item.isPenalized ? .white : TargetRingColors.textColor(for: item.score))
                                    .frame(width: 22, height: 22)
                                    .background(item.isPenalized ? Color.red : TargetRingColors.color(for: item.score))
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                            }
                        }
                        
                        Spacer()
                        
                        Text("\(row.endScore)")
                            .font(.subheadline.bold())
                            .frame(width: 32, alignment: .trailing)
                        
                        Text("(\(row.runningTotal))")
                            .font(.caption.monospacedDigit())
                            .foregroundColor(.secondary)
                            .frame(width: 46, alignment: .trailing)
                    }
                    .padding(.vertical, 4)
                    
                    if row.end.id != rows.last?.end.id {
                        Divider()
                    }
                }
            }
            .padding()
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}
