import SwiftUI
import SwiftData
import ArcheryCore

/// Соло-тренажер олимпийских спаррингов («Ghost Match Play»): сетовая система 0–6 (Recurve/Barebow) и накопительная сумма 150 (Compound) с перестрелкой Shoot-off в мм
public struct MatchPlaySimulatorView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \TrainingSession.date, order: .reverse) private var pastSessions: [TrainingSession]

    public enum OpponentLevel: String, CaseIterable, Identifiable {
        case ghostSelf = "ghost"
        case firstClass = "c1"
        case kms = "kms"
        case ms = "ms"
        case olympicFinal = "olympic"

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .ghostSelf: return L10n.tr("👻 Мой призрак (прошлые серии)", "👻 My Ghost (Past Ends)")
            case .firstClass: return L10n.tr("I разряд (~25.5 / 30)", "Class I (~25.5 / 30)")
            case .kms: return L10n.tr("КМС (~27.3 / 30)", "Candidate Master (~27.3 / 30)")
            case .ms: return L10n.tr("Мастер спорта (~28.4 / 30)", "Master of Sport (~28.4 / 30)")
            case .olympicFinal: return L10n.tr("Финал ОИ (~29.2 / 30)", "Olympic Final (~29.2 / 30)")
            }
        }

        public var meanArrowScore: Double {
            switch self {
            case .ghostSelf: return 9.0
            case .firstClass: return 8.5
            case .kms: return 9.1
            case .ms: return 9.48
            case .olympicFinal: return 9.74
            }
        }
    }

    @State private var division: BowDivision = .recurve
    @State private var isIndoor: Bool = true
    @State private var opponent: OpponentLevel = .kms

    @State private var currentSetNumber: Int = 1
    @State private var currentHits: [ArrowHit] = []
    @State private var completedSets: [SetSystemEngine.SetResult] = []
    @State private var cumulativeUser: Int = 0
    @State private var cumulativeOpponent: Int = 0
    @State private var setPointsUser: Int = 0
    @State private var setPointsOpponent: Int = 0

    @State private var needsShootOff: Bool = false
    @State private var shootOffResultText: String? = nil
    @State private var matchWinnerIndex: Int? = nil // 1 = User, 2 = Opponent
    @State private var showingTimerSheet = false

    public init() {}

    private var activeTargetFace: TargetFace {
        if isIndoor {
            return .wa40_triple_vertical
        }
        return division == .compound ? .wa80_6ring : .wa122
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Match Config Header (locked once set 1 starts)
                    if completedSets.isEmpty && currentHits.isEmpty && matchWinnerIndex == nil {
                        VStack(spacing: 10) {
                            Picker(L10n.division, selection: $division) {
                                ForEach(BowDivision.allCases) { div in
                                    Text(div.shortDisplayName).tag(div)
                                }
                            }
                            .pickerStyle(.segmented)

                            Toggle(L10n.tr("Зал 18м (Тройник WA 40см)", "Indoor 18m (WA 40cm 3-Spot)"), isOn: $isIndoor)
                                .font(.subheadline)

                            Picker(L10n.tr("Соперник", "Opponent"), selection: $opponent) {
                                ForEach(OpponentLevel.allCases) { lvl in
                                    Text(lvl.displayName).tag(lvl)
                                }
                            }
                            .pickerStyle(.menu)
                        }
                        .padding(12)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .padding(.horizontal)
                    }

                    // Live Match Scoreboard Banner
                    scoreboardCard

                    if let winner = matchWinnerIndex {
                        matchOutcomeCard(winner: winner)
                    } else if needsShootOff {
                        shootOffPromptBanner
                    }

                    // Interactive Target Face for Current 3-Arrow Set (or 1-Arrow Shoot-off)
                    if matchWinnerIndex == nil {
                        VStack(spacing: 8) {
                            HStack {
                                Text(needsShootOff
                                     ? L10n.tr("🎯 ПЕРЕСТРЕЛКА: 1 стрела ближе к центру!", "🎯 SHOOT-OFF: 1 arrow closest to center!")
                                     : "\(division.usesSetSystemInFinals ? L10n.tr("Сет", "Set") : L10n.end) #\(currentSetNumber) • \(currentHits.count)/\(needsShootOff ? 1 : 3)")
                                    .font(.subheadline.bold())
                                    .foregroundColor(needsShootOff ? .orange : .primary)
                                Spacer()
                                Button {
                                    showingTimerSheet = true
                                } label: {
                                    Label("20s", systemImage: "timer")
                                        .font(.caption.bold())
                                }
                                .buttonStyle(.bordered)
                            }
                            .padding(.horizontal)

                            TargetCanvasView(
                                targetFace: activeTargetFace,
                                division: division,
                                isIndoor: isIndoor,
                                arrowDiameterMm: 5.5,
                                hits: currentHits,
                                showAnalysis: true,
                                onHitAdded: { hit in
                                    handleArrowPlotted(hit)
                                }
                            )
                            .frame(height: 310)
                            .padding(.horizontal, 12)

                            let targetArrows = needsShootOff ? 1 : 3
                            if currentHits.count >= targetArrows {
                                Button(action: commitCurrentSetOrShootOff) {
                                    Label(needsShootOff
                                          ? L10n.tr("Разрешить перестрелку (Shoot-off)", "Resolve Shoot-off")
                                          : L10n.tr("Завершить сет #\(currentSetNumber)", "Finish Set #\(currentSetNumber)"),
                                          systemImage: "flag.checkered")
                                        .font(.headline)
                                        .frame(maxWidth: .infinity, minHeight: 46)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.green)
                                .padding(.horizontal)
                            } else if !currentHits.isEmpty {
                                Button(role: .destructive) {
                                    currentHits.removeLast()
                                } label: {
                                    Label(L10n.tr("Отменить последнюю стрелу", "Undo Last Arrow"), systemImage: "arrow.uturn.backward")
                                        .font(.caption.bold())
                                }
                            }
                        }
                    }

                    // Set-by-Set History Table
                    if !completedSets.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.tr("Протокол матча", "Match Sets Log"))
                                .font(.subheadline.bold())
                            ForEach(completedSets, id: \.setNumber) { s in
                                HStack {
                                    Text("#\(s.setNumber)")
                                        .font(.caption.bold())
                                        .frame(width: 28, alignment: .leading)
                                    Text("\(s.score1) : \(s.score2)")
                                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                                    Spacer()
                                    if division.usesSetSystemInFinals {
                                        Text("(\(s.setPoints1) : \(s.setPoints2))")
                                            .font(.caption.bold())
                                            .foregroundColor(s.setPoints1 > s.setPoints2 ? .green : (s.setPoints1 < s.setPoints2 ? .red : .orange))
                                    }
                                }
                                .padding(.vertical, 4)
                                Divider()
                            }
                        }
                        .padding(12)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical, 8)
            }
            .navigationTitle(L10n.matchPlaySimulator)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.done) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.reset) { resetMatch() }
                }
            }
            .sheet(isPresented: $showingTimerSheet) {
                WALineTimerSheet(arrowsPerEnd: 1)
            }
            .onAppear {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--MarketingDemo") && completedSets.isEmpty {
                    division = .recurve
                    isIndoor = false
                    opponent = .ms
                    completedSets = [
                        SetSystemEngine.SetResult(setNumber: 1, score1: 29, score2: 28, setPoints1: 2, setPoints2: 0),
                        SetSystemEngine.SetResult(setNumber: 2, score1: 28, score2: 28, setPoints1: 1, setPoints2: 1),
                        SetSystemEngine.SetResult(setNumber: 3, score1: 29, score2: 27, setPoints1: 2, setPoints2: 0)
                    ]
                    setPointsUser = 5
                    setPointsOpponent = 1
                    cumulativeUser = 86
                    cumulativeOpponent = 83
                    currentSetNumber = 4
                    currentHits = [
                        ArrowHit(score: .x, normalizedX: 0.02, normalizedY: -0.015, distanceToCenterMm: 15.2, isInnerTen: true),
                        ArrowHit(score: .ten, normalizedX: -0.055, normalizedY: 0.032, distanceToCenterMm: 38.8, isInnerTen: false)
                    ]
                }
                #endif
            }
        }
    }

    private var scoreboardCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.tr("ВЫ", "YOU"))
                    .font(.caption.bold())
                    .foregroundColor(.green)
                Text(division.usesSetSystemInFinals ? "\(setPointsUser)" : "\(cumulativeUser)")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundColor(.primary)
                if division.usesSetSystemInFinals {
                    Text("\(L10n.total): \(cumulativeUser)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
            VStack(spacing: 2) {
                Text(division.usesSetSystemInFinals ? L10n.tr("СЕТЫ (до 6)", "SET PTS (to 6)") : L10n.tr("СУММА (5×3)", "CUMULATIVE"))
                    .font(.caption2.bold())
                    .foregroundColor(.secondary)
                Text("VS")
                    .font(.headline.weight(.black))
                    .foregroundColor(.orange)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(L10n.tr("СОПЕРНИК", "OPPONENT"))
                    .font(.caption.bold())
                    .foregroundColor(.cyan)
                Text(division.usesSetSystemInFinals ? "\(setPointsOpponent)" : "\(cumulativeOpponent)")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundColor(.primary)
                if division.usesSetSystemInFinals {
                    Text("\(L10n.total): \(cumulativeOpponent)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
    }

    private var shootOffPromptBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "flame.fill")
                .foregroundColor(.orange)
            Text(L10n.tr("Ничья в матче! Назначена перестрелка (1 стрела с замером мм до центра).", "Match Tied! 1-arrow Shoot-off by millimeter distance to center."))
                .font(.caption.bold())
                .foregroundColor(.orange)
        }
        .padding(10)
        .background(Color.orange.opacity(0.14))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal)
    }

    private func matchOutcomeCard(winner: Int) -> some View {
        VStack(spacing: 8) {
            Text(winner == 1
                 ? L10n.tr("🏆 ПОБЕДА В МАТЧЕ!", "🏆 MATCH VICTORY!")
                 : L10n.tr("Спарринг завершен — победа соперника", "Match Complete — Opponent Wins"))
                .font(.headline.weight(.black))
                .foregroundColor(winner == 1 ? .green : .orange)

            if let soText = shootOffResultText {
                Text(soText)
                    .font(.caption.bold())
                    .foregroundColor(.secondary)
            }

            Button(action: resetMatch) {
                Label(L10n.tr("Новый спарринг", "New Match"), systemImage: "arrow.clockwise")
                    .font(.subheadline.bold())
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background((winner == 1 ? Color.green : Color.orange).opacity(0.14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .padding(.horizontal)
    }

    private func handleArrowPlotted(_ hit: ArrowHit) {
        let cap = needsShootOff ? 1 : 3
        guard currentHits.count < cap else { return }
        currentHits.append(hit)
    }

    private func commitCurrentSetOrShootOff() {
        if needsShootOff {
            guard let userHit = currentHits.first else { return }
            let userDist = userHit.distanceToCenterMm ?? 25.0
            let oppArrow = generateOpponentShootOffArrow()
            let userSO = SetSystemEngine.ShootOffArrow(score: userHit.score, distanceToCenterMm: userDist)
            let winner = SetSystemEngine.resolveShootOff(arrow1: userSO, arrow2: oppArrow) ?? 1
            if division.usesSetSystemInFinals {
                if winner == 1 { setPointsUser += 1 } else { setPointsOpponent += 1 }
            }
            shootOffResultText = String(
                format: "Shoot-off: %@ (%.1f mm) vs %@ (%.1f mm)",
                userHit.score.displayString, userDist,
                oppArrow.score.displayString, oppArrow.distanceToCenterMm
            )
            matchWinnerIndex = winner
            needsShootOff = false
            currentHits.removeAll()
            return
        }

        let evaluated = activeTargetFace.isMultiSpot
            ? ArcheryRulesEngine.applyMultiSpotRule(hits: currentHits, targetFace: activeTargetFace).map { $0.effectiveScore }
            : currentHits.map { $0.score }
        let userSetScore = evaluated.reduce(0) { $0 + $1.points }
        let oppSetScore = generateOpponent3ArrowScore()

        let setRes = SetSystemEngine.evaluateSet(setNumber: currentSetNumber, score1: userSetScore, score2: oppSetScore)
        completedSets.append(setRes)
        cumulativeUser += userSetScore
        cumulativeOpponent += oppSetScore
        setPointsUser += setRes.setPoints1
        setPointsOpponent += setRes.setPoints2
        currentHits.removeAll()

        if division.usesSetSystemInFinals {
            let status = SetSystemEngine.isMatchFinishedSetSystem(
                totalSetPoints1: setPointsUser,
                totalSetPoints2: setPointsOpponent,
                targetPointsToWin: 6,
                setsPlayed: completedSets.count,
                maxSets: 5
            )
            if status.isFinished {
                matchWinnerIndex = status.winnerIndex
            } else if status.needsShootOff {
                needsShootOff = true
            } else {
                currentSetNumber += 1
            }
        } else {
            // Compound Cumulative: 5 ends of 3 arrows (15 arrows total)
            if completedSets.count >= 5 {
                if cumulativeUser == cumulativeOpponent {
                    needsShootOff = true
                } else {
                    matchWinnerIndex = cumulativeUser > cumulativeOpponent ? 1 : 2
                }
            } else {
                currentSetNumber += 1
            }
        }
    }

    private func generateOpponent3ArrowScore() -> Int {
        if opponent == .ghostSelf {
            let threeArrowEnds = pastSessions
                .filter { $0.division == division }
                .flatMap { $0.endsList }
                .filter { $0.hitsList.count == 3 }
            if let randomPastEnd = threeArrowEnds.randomElement() {
                return randomPastEnd.totalScore
            }
        }
        var sum = 0
        for _ in 0..<3 {
            let jitter = Double.random(in: -0.95...0.75)
            let pts = max(6, min(10, Int(round(opponent.meanArrowScore + jitter))))
            sum += pts
        }
        return sum
    }

    private func generateOpponentShootOffArrow() -> SetSystemEngine.ShootOffArrow {
        let baseRadiusMm: Double = isIndoor ? 14.0 : 48.0
        let skillFactor = max(0.35, (10.2 - opponent.meanArrowScore))
        let distMm = max(2.0, baseRadiusMm * skillFactor * Double.random(in: 0.45...1.45))
        let sc = ArcheryRulesEngine.evaluateScore(
            distanceFromCenterMm: distMm,
            targetFace: activeTargetFace,
            division: division,
            isIndoor: isIndoor
        )
        return SetSystemEngine.ShootOffArrow(score: sc, distanceToCenterMm: distMm)
    }

    private func resetMatch() {
        currentSetNumber = 1
        currentHits.removeAll()
        completedSets.removeAll()
        cumulativeUser = 0
        cumulativeOpponent = 0
        setPointsUser = 0
        setPointsOpponent = 0
        needsShootOff = false
        shootOffResultText = nil
        matchWinnerIndex = nil
    }
}
