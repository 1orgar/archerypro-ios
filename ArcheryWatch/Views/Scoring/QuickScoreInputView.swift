import SwiftUI
import WatchKit
import ArcheryCore

public struct QuickScoreInputView: View {
    @Bindable public var state: WatchWorkoutState
    @State private var detector = MotionShotDetector.shared
    @State private var keypadSelectedSpotIndex: Int = 0
    @State private var crownValue: Double = 0.0
    @FocusState private var isCrownFocused: Bool
    
    public init(state: WatchWorkoutState) {
        self.state = state
    }
    
    private enum KeypadItem: Identifiable {
        case score(ScoreValue, label: String)
        case delete
        
        var id: String {
            switch self {
            case .score(let val, let label): return "\(val.displayString)_\(label)"
            case .delete: return "delete"
            }
        }
    }

    private var selectableScores: [ScoreValue] {
        if state.targetFace == .waField {
            return [.six, .five, .four, .three, .two, .one, .miss]
        }
        var scores: [ScoreValue] = []
        if !state.isIndoor && !state.targetFace.isMultiSpot {
            scores.append(.x)
        }
        if state.targetFace.isMultiSpot || state.targetFace == .wa80_5ring {
            scores.append(contentsOf: [.ten, .nine, .eight, .seven, .six, .miss])
        } else if state.targetFace == .wa80_6ring {
            scores.append(contentsOf: [.ten, .nine, .eight, .seven, .six, .five, .miss])
        } else {
            scores.append(contentsOf: [.ten, .nine, .eight, .seven, .six, .five, .four, .three, .two, .one, .miss])
        }
        return scores
    }

    private var crownHighlightedScore: ScoreValue {
        let list = selectableScores
        guard !list.isEmpty else { return .ten }
        let idx = max(0, min(list.count - 1, Int(round(crownValue))))
        return list[idx]
    }
    
    private var keypadItems: [KeypadItem] {
        var items = selectableScores.map { KeypadItem.score($0, label: $0.displayString) }
        items.append(.delete)
        return items
    }
    
    private let gridColumns = [
        GridItem(.flexible(), spacing: 5),
        GridItem(.flexible(), spacing: 5)
    ]
    
    public var body: some View {
        VStack(spacing: 0) {
            // MARK: - 1. Compact Header
            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    Text("\(L10n.end) \(state.currentEndNumber)")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(.secondary)
                    
                    if !state.currentEndHits.isEmpty {
                        Button(action: {
                            guard !state.isPaused, !WorkoutManager.shared.isPaused else { return }
                            state.removeLastHit()
                            if state.targetFace.isMultiSpot {
                                keypadSelectedSpotIndex = min(state.currentEndHits.count, 2)
                            }
                            WKInterfaceDevice.current().play(.click)
                        }) {
                            Image(systemName: "delete.left.fill")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(.red)
                                .padding(2.5)
                                .background(Color.red.opacity(0.18))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .disabled(state.isPaused || WorkoutManager.shared.isPaused)
                        .opacity((state.isPaused || WorkoutManager.shared.isPaused) ? 0.3 : 1.0)
                    }
                    
                    if state.isPaused || WorkoutManager.shared.isPaused {
                        Text(L10n.isEnglish ? "PAUSED" : "ПАУЗА")
                            .font(.system(size: 8.5, weight: .black))
                            .foregroundColor(.yellow)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.yellow.opacity(0.25))
                            .clipShape(Capsule())
                    }
                    
                    Spacer()
                    
                    Text("\(state.currentEndScore) \(L10n.points) (\(state.totalScore))")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundColor(.yellow)
                    
                    Button(action: toggleScoringMode) {
                        Image(systemName: detector.settings.scoringInputMode == .buttons ? "target" : "circle.grid.3x3.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(detector.settings.scoringInputMode == .visualTarget ? .orange : .white.opacity(0.8))
                            .padding(2.5)
                            .background(Color.white.opacity(0.12))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                
                // Line 2: Arrow Slots
                HStack(spacing: 3) {
                    let effective = state.effectiveCurrentHits
                    ForEach(0..<state.arrowsPerEnd, id: \.self) { index in
                        if index < effective.count {
                            let item = effective[index]
                            let displayScore = item.effectiveScore
                            let isPenalized = item.isPenalized
                            
                            ZStack {
                                Text(isPenalized ? "M" : displayScore.displayString)
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .foregroundColor(isPenalized ? .white : TargetRingColors.textColor(for: displayScore))
                                    .frame(maxWidth: .infinity, minHeight: 16, maxHeight: 16)
                                    .background(isPenalized ? Color.red.opacity(0.85) : TargetRingColors.color(for: displayScore))
                                    .clipShape(RoundedRectangle(cornerRadius: 3))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 3)
                                            .stroke(isPenalized ? Color.red : Color.clear, lineWidth: 1)
                                    )
                                
                                if isPenalized {
                                    Rectangle()
                                        .fill(Color.white)
                                        .frame(height: 1.5)
                                        .padding(.horizontal, 2)
                                }
                            }
                        } else {
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(Color.secondary.opacity(0.4), lineWidth: 1)
                                .frame(maxWidth: .infinity, minHeight: 16, maxHeight: 16)
                        }
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 1)
            .padding(.bottom, 2)
            .background(Color.black.opacity(0.85))
            
            Divider()
            
            // MARK: - 2. Input View
            if detector.settings.scoringInputMode == .visualTarget {
                WatchVisualTargetCanvasView(state: state)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .zIndex(10)
            } else {
                VStack(spacing: 3) {
                    // Hands-Free Digital Crown + Double Tap Quick Bar (ideal when wearing finger tab / release)
                    if !state.isCurrentEndFull {
                        Button(action: confirmCrownScoreOrEnd) {
                            HStack(spacing: 5) {
                                Image(systemName: "digitalcrown.arrow.clockwise.fill")
                                    .font(.system(size: 9.5))
                                    .foregroundColor(.cyan)
                                Text(L10n.tr("Коронка:", "Crown:"))
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(.secondary)
                                Text(crownHighlightedScore.displayString)
                                    .font(.system(size: 11.5, weight: .black, design: .rounded))
                                    .foregroundColor(TargetRingColors.textColor(for: crownHighlightedScore))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(TargetRingColors.color(for: crownHighlightedScore))
                                    .clipShape(Capsule())
                                Spacer()
                                Text(L10n.tr("Ввод ⏎", "Log ⏎"))
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(.cyan)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.cyan.opacity(0.12))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .watchPrimaryDoubleTapAction()
                        .padding(.horizontal, 6)
                        .padding(.top, 2)
                    }

                    if state.targetFace.isMultiSpot {
                        HStack(spacing: 12) {
                            Button(action: {
                                guard keypadSelectedSpotIndex > 0, !state.isPaused, !WorkoutManager.shared.isPaused else { return }
                                keypadSelectedSpotIndex -= 1
                                WKInterfaceDevice.current().play(.click)
                            }) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundColor(.white)
                                    .frame(width: 24, height: 20)
                                    .background(keypadSelectedSpotIndex > 0 ? Color.white.opacity(0.18) : Color.clear)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .disabled(keypadSelectedSpotIndex <= 0 || state.isPaused || WorkoutManager.shared.isPaused)
                            .opacity((keypadSelectedSpotIndex <= 0 || state.isPaused || WorkoutManager.shared.isPaused) ? 0.12 : 1.0)
                            
                            HStack(spacing: 4) {
                                ForEach(0..<3, id: \.self) { idx in
                                    Circle()
                                        .fill(idx == keypadSelectedSpotIndex ? Color.orange : Color.white.opacity(0.25))
                                        .frame(width: 5, height: 5)
                                }
                            }
                            
                            Button(action: {
                                guard keypadSelectedSpotIndex < 2, !state.isPaused, !WorkoutManager.shared.isPaused else { return }
                                keypadSelectedSpotIndex += 1
                                WKInterfaceDevice.current().play(.click)
                            }) {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundColor(.white)
                                    .frame(width: 24, height: 20)
                                    .background(keypadSelectedSpotIndex < 2 ? Color.white.opacity(0.18) : Color.clear)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .disabled(keypadSelectedSpotIndex >= 2 || state.isPaused || WorkoutManager.shared.isPaused)
                            .opacity((keypadSelectedSpotIndex >= 2 || state.isPaused || WorkoutManager.shared.isPaused) ? 0.12 : 1.0)
                        }
                        .padding(.top, 1)
                    }
                    
                    ScrollView {
                        LazyVGrid(columns: gridColumns, spacing: 5) {
                            ForEach(keypadItems) { item in
                                switch item {
                                case .score(let score, let label):
                                    scoreButton(score, label: label, isCrownHighlighted: score == crownHighlightedScore)
                                case .delete:
                                    deleteButton
                                }
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                    }
                }
                .focusable()
                .focused($isCrownFocused)
                .digitalCrownRotation(
                    $crownValue,
                    from: 0.0,
                    through: Double(max(0, selectableScores.count - 1)),
                    by: 1.0,
                    sensitivity: .medium,
                    isContinuous: false,
                    isHapticFeedbackEnabled: true
                )
            }
            
            // MARK: - 3. Finish End Button (also supports Double Tap when end is full!)
            if state.isCurrentEndFull {
                Button(action: finishCurrentEndAction) {
                    HStack(spacing: 4) {
                        Image(systemName: (state.isPaused || WorkoutManager.shared.isPaused) ? "pause.circle.fill" : "checkmark.circle.fill")
                        Text((state.isPaused || WorkoutManager.shared.isPaused) ? (L10n.isEnglish ? "Paused" : "Пауза") : L10n.completeEnd)
                    }
                    .font(.system(size: 12.5, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background((state.isPaused || WorkoutManager.shared.isPaused) ? Color.secondary.opacity(0.3) : Color.green)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .watchPrimaryDoubleTapAction()
                .disabled(state.isPaused || WorkoutManager.shared.isPaused)
                .opacity((state.isPaused || WorkoutManager.shared.isPaused) ? 0.45 : 1.0)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.black.opacity(0.9))
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            isCrownFocused = (detector.settings.scoringInputMode == .buttons)
            if state.targetFace.isMultiSpot {
                keypadSelectedSpotIndex = min(state.currentEndHits.count, 2)
            }
        }
        .onChange(of: state.currentEndNumber) { _, _ in
            if state.targetFace.isMultiSpot {
                keypadSelectedSpotIndex = 0
            }
        }
    }

    private func confirmCrownScoreOrEnd() {
        guard !state.isPaused, !WorkoutManager.shared.isPaused else { return }
        if state.isCurrentEndFull {
            finishCurrentEndAction()
        } else {
            logScore(crownHighlightedScore)
        }
    }

    private func finishCurrentEndAction() {
        guard !state.isPaused, !WorkoutManager.shared.isPaused else { return }
        WatchSyncService.shared.sendCompletedEnd(
            state: state,
            endNumber: state.currentEndNumber,
            hits: state.currentEndHits,
            detailedHits: state.currentEndDetailedHits,
            shots: state.currentEndShots
        )
        state.completeCurrentEnd()
        keypadSelectedSpotIndex = 0
        WKInterfaceDevice.current().play(.click)
    }

    private func logScore(_ score: ScoreValue) {
        guard !state.isCurrentEndFull, !state.isPaused, !WorkoutManager.shared.isPaused else { return }
        state.recordHit(
            score,
            spotIndex: state.targetFace.isMultiSpot ? keypadSelectedSpotIndex : nil
        )
        if state.targetFace.isMultiSpot && keypadSelectedSpotIndex < 2 {
            keypadSelectedSpotIndex += 1
        }
        WKInterfaceDevice.current().play(.click)
    }
    
    private func toggleScoringMode() {
        let newMode: ScoringInputMode = detector.settings.scoringInputMode == .buttons ? .visualTarget : .buttons
        detector.settings.scoringInputMode = newMode
        detector.saveSettings()
        isCrownFocused = (newMode == .buttons)
        WKInterfaceDevice.current().play(.click)
    }
    
    @ViewBuilder
    private func scoreButton(_ score: ScoreValue, label: String, isCrownHighlighted: Bool = false) -> some View {
        Button(action: {
            logScore(score)
        }) {
            Text(label)
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundColor(TargetRingColors.textColor(for: score))
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(TargetRingColors.color(for: score))
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(isCrownHighlighted ? Color.cyan : Color.clear, lineWidth: isCrownHighlighted ? 2.0 : 0)
                )
                .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
        }
        .buttonStyle(.plain)
        .disabled(state.isPaused || WorkoutManager.shared.isPaused)
        .opacity((state.isPaused || WorkoutManager.shared.isPaused) ? 0.35 : 1.0)
    }
    
    private var deleteButton: some View {
        Button(action: {
            guard !state.currentEndHits.isEmpty, !state.isPaused, !WorkoutManager.shared.isPaused else { return }
            state.removeLastHit()
            if state.targetFace.isMultiSpot {
                keypadSelectedSpotIndex = min(state.currentEndHits.count, 2)
            }
            WKInterfaceDevice.current().play(.click)
        }) {
            Image(systemName: "delete.left.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(Color.red.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .disabled(state.currentEndHits.isEmpty || state.isPaused || WorkoutManager.shared.isPaused)
        .opacity((state.currentEndHits.isEmpty || state.isPaused || WorkoutManager.shared.isPaused) ? 0.3 : 1.0)
    }
}
