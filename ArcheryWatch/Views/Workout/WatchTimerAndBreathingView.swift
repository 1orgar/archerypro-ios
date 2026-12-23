import SwiftUI
import WatchKit
import ArcheryCore

/// Вкладка официального стрелкового таймера рубежа WA (120с/240с/20с) и тактильного дыхательного пейсера (0.1 Гц) для сброса пульса
public struct WatchTimerAndBreathingView: View {
    @Bindable public var state: WatchWorkoutState

    @State private var mode: Int = 0 // 0: WA Line Timer, 1: Haptic Breathing Pacer
    @State private var timerState: WALineTimerState = WALineTimerState()
    @State private var tickTimer: Timer? = nil

    // Breathing pacer (4s inhale / 6s exhale = 6 breaths/min HRV resonance)
    @State private var isBreathingActive = false
    @State private var breathElapsed: Double = 0.0
    @State private var breathTimer: Timer? = nil

    public init(state: WatchWorkoutState) {
        self.state = state
    }

    public var body: some View {
        VStack(spacing: 4) {
            Picker("", selection: $mode) {
                Text(L10n.tr("Таймер WA", "WA Timer")).tag(0)
                Text(L10n.breathingPacer).tag(1)
            }
            .labelsHidden()
            .frame(height: 22)

            if mode == 0 {
                waLineTimerContent
            } else {
                breathingPacerContent
            }
        }
        .padding(.horizontal, 4)
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--MarketingDemo") {
                timerState = WALineTimerState(
                    preset: .qualification6Arrows240s,
                    phase: .shootingGreen,
                    remainingSeconds: 184,
                    isPaused: false,
                    shootingLineLabel: "AB"
                )
                return
            }
            #endif
            if timerState.phase == .idle {
                let rec = WALineTimerPreset.recommended(forArrowsPerEnd: state.arrowsPerEnd)
                timerState = WALineTimerState(preset: rec, remainingSeconds: rec.shootingSeconds)
            }
        }
        .onDisappear {
            stopTickTimer()
            stopBreathing()
        }
    }

    // MARK: - 1. Official WA Shooting Line Timer
    private var waLineTimerContent: some View {
        VStack(spacing: 5) {
            // Preset cycle pill
            Button(action: cyclePreset) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(lightColor)
                        .frame(width: 8, height: 8)
                    Text(phaseLabel)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(lightColor)
                    Spacer()
                    Text("\(timerState.preset.shootingSeconds)\(L10n.tr("с", "s")) ↻")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.08))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            // Big Countdown Clock
            Text("\(timerState.remainingSeconds)")
                .font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundColor(lightColor)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2)
                .background(lightColor.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            // Controls
            HStack(spacing: 6) {
                if timerState.phase == .idle || timerState.phase == .stopRed {
                    Button(action: startWALineCycle) {
                        Label(L10n.tr("Старт 10с", "Start 10s"), systemImage: "play.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                } else {
                    if timerState.phase == .preparationRed {
                        Button(action: {
                            let sig = timerState.skipPreparationToShooting()
                            playWhistleHaptic(sig)
                        }) {
                            Text(L10n.tr("Сразу огонь", "Shoot Now"))
                                .font(.system(size: 10.5, weight: .bold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)
                    } else {
                        Button(action: {
                            timerState.isPaused.toggle()
                            WKInterfaceDevice.current().play(.click)
                        }) {
                            Image(systemName: timerState.isPaused ? "play.fill" : "pause.fill")
                                .font(.system(size: 12, weight: .bold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.yellow)
                    }

                    Button(role: .destructive, action: {
                        let sig = timerState.stopImmediately()
                        playWhistleHaptic(sig)
                        stopTickTimer()
                    }) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }
            }
        }
    }

    private var lightColor: Color {
        switch timerState.phase {
        case .idle: return .cyan
        case .preparationRed, .stopRed: return .red
        case .shootingGreen: return .green
        case .warningYellow: return .yellow
        }
    }

    private var phaseLabel: String {
        switch timerState.phase {
        case .idle: return L10n.tr("Готов", "Ready")
        case .preparationRed: return L10n.tr("Подготовка (2 св.)", "Prep (2 whistles)")
        case .shootingGreen: return L10n.tr("ОГОНЬ (1 св.)", "SHOOT (1 whistle)")
        case .warningYellow: return L10n.tr("Внимание ≤30с", "Warning")
        case .stopRed: return L10n.tr("СТОП (3 св.)", "STOP (3 whistles)")
        }
    }

    private func cyclePreset() {
        let all = WALineTimerPreset.allCases
        let idx = all.firstIndex(of: timerState.preset) ?? 0
        let next = all[(idx + 1) % all.count]
        stopTickTimer()
        timerState = WALineTimerState(preset: next, remainingSeconds: next.shootingSeconds)
        WKInterfaceDevice.current().play(.click)
    }

    private func startWALineCycle() {
        stopTickTimer()
        let sig = timerState.startCycle()
        playWhistleHaptic(sig)
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if let whistle = timerState.tickOneSecond() {
                playWhistleHaptic(whistle)
                if whistle == .threeWhistlesStop {
                    stopTickTimer()
                }
            }
        }
    }

    private func stopTickTimer() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    private func playWhistleHaptic(_ signal: WAWhistleSignal) {
        switch signal {
        case .twoWhistlesStartPrep:
            WKInterfaceDevice.current().play(.notification)
        case .oneWhistleStartShoot:
            WKInterfaceDevice.current().play(.start)
        case .yellowWarningAlert:
            WKInterfaceDevice.current().play(.retry)
        case .threeWhistlesStop:
            WKInterfaceDevice.current().play(.stop)
        }
    }

    // MARK: - 2. 0.1 Hz Resonance Breathing Pacer (4s Inhale / 6s Exhale)
    private var breathingPacerContent: some View {
        let cyclePos = breathElapsed.truncatingRemainder(dividingBy: 10.0)
        let isInhale = cyclePos < 4.0
        let scale: CGFloat = isBreathingActive
            ? (isInhale ? CGFloat(0.60 + 0.40 * (cyclePos / 4.0)) : CGFloat(1.0 - 0.40 * ((cyclePos - 4.0) / 6.0)))
            : 0.72

        return VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(Color.cyan.opacity(0.22))
                    .frame(width: 74, height: 74)
                    .scaleEffect(scale)
                    .animation(.linear(duration: 0.2), value: scale)

                VStack(spacing: 1) {
                    Text(isBreathingActive
                         ? (isInhale ? L10n.tr("ВДОХ 4с", "INHALE 4s") : L10n.tr("ВЫДОХ 6с", "EXHALE 6s"))
                         : L10n.tr("Сброс ЧСС", "Calm HR"))
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                        .foregroundColor(.cyan)
                    if WorkoutManager.shared.heartRate > 0 {
                        Text("❤️ \(Int(WorkoutManager.shared.heartRate))")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
            }
            .frame(height: 76)

            Button(action: {
                isBreathingActive ? stopBreathing() : startBreathing()
            }) {
                Text(isBreathingActive ? L10n.tr("Остановить", "Stop") : L10n.tr("Дыхание 40с", "Breathe 40s"))
                    .font(.system(size: 11.5, weight: .bold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(isBreathingActive ? .orange : .cyan)
        }
    }

    private func startBreathing() {
        stopBreathing()
        isBreathingActive = true
        breathElapsed = 0.0
        WKInterfaceDevice.current().play(.directionUp)
        var lastPhaseInhale = true
        breathTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in
            breathElapsed += 0.25
            let pos = breathElapsed.truncatingRemainder(dividingBy: 10.0)
            let nowInhale = pos < 4.0
            if nowInhale != lastPhaseInhale {
                lastPhaseInhale = nowInhale
                WKInterfaceDevice.current().play(nowInhale ? .directionUp : .directionDown)
            }
            if breathElapsed >= 40.0 {
                WKInterfaceDevice.current().play(.success)
                stopBreathing()
            }
        }
    }

    private func stopBreathing() {
        breathTimer?.invalidate()
        breathTimer = nil
        isBreathingActive = false
    }
}
