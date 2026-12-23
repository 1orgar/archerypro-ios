import SwiftUI
import AVFoundation
import UIKit
import ArcheryCore

/// Встроенный синтезатор судейского свистка рубежа World Archery (чистый PCM синус ~2750 Гц без внешних аудиофайлов)
public final class WAWhistleAudioSynthesizer {
    public static let shared = WAWhistleAudioSynthesizer()
    private var activePlayer: AVAudioPlayer?

    private init() {}

    public func play(_ signal: WAWhistleSignal) {
        let generator = UINotificationFeedbackGenerator()
        switch signal {
        case .twoWhistlesStartPrep:
            generator.notificationOccurred(.warning)
            playToneBursts(count: 2, burstDuration: 0.28, gapDuration: 0.16, frequencyHz: 2720)
        case .oneWhistleStartShoot:
            generator.notificationOccurred(.success)
            playToneBursts(count: 1, burstDuration: 0.55, gapDuration: 0.0, frequencyHz: 2780)
        case .yellowWarningAlert:
            let impact = UIImpactFeedbackGenerator(style: .heavy)
            impact.impactOccurred()
            playToneBursts(count: 1, burstDuration: 0.18, gapDuration: 0.0, frequencyHz: 1850)
        case .threeWhistlesStop:
            generator.notificationOccurred(.error)
            playToneBursts(count: 3, burstDuration: 0.26, gapDuration: 0.14, frequencyHz: 2720)
        }
    }

    private func playToneBursts(count: Int, burstDuration: Double, gapDuration: Double, frequencyHz: Double) {
        let sampleRate = 44100
        let totalDuration = Double(count) * burstDuration + Double(max(0, count - 1)) * gapDuration + 0.05
        let numSamples = Int(totalDuration * Double(sampleRate))
        guard numSamples > 0 else { return }

        var pcm = [Int16](repeating: 0, count: numSamples)
        for b in 0..<count {
            let startSec = Double(b) * (burstDuration + gapDuration)
            let startIdx = Int(startSec * Double(sampleRate))
            let len = Int(burstDuration * Double(sampleRate))
            for i in 0..<len where (startIdx + i) < numSamples {
                let t = Double(i) / Double(sampleRate)
                // Envelope to eliminate clicks + slight referee pea-whistle trill (26 Hz AM)
                let attack = min(1.0, t / 0.015)
                let release = min(1.0, (burstDuration - t) / 0.025)
                let trill = 0.82 + 0.18 * sin(2.0 * .pi * 26.0 * t)
                let wave = sin(2.0 * .pi * frequencyHz * t)
                let sampleVal = wave * trill * attack * release * 0.45
                pcm[startIdx + i] = Int16(max(-32767.0, min(32767.0, sampleVal * 32767.0)))
            }
        }

        let wavData = buildMono16BitWAV(samples: pcm, sampleRate: UInt32(sampleRate))
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        activePlayer = try? AVAudioPlayer(data: wavData)
        activePlayer?.prepareToPlay()
        activePlayer?.play()
    }

    private func buildMono16BitWAV(samples: [Int16], sampleRate: UInt32) -> Data {
        let dataSize = UInt32(samples.count * 2)
        let chunkSize = 36 + dataSize
        var data = Data()
        data.append("RIFF".data(using: .ascii)!)
        var leChunk = chunkSize.littleEndian
        data.append(Data(bytes: &leChunk, count: 4))
        data.append("WAVEfmt ".data(using: .ascii)!)
        var subchunk1: UInt32 = UInt32(16).littleEndian
        var audioFormat: UInt16 = UInt16(1).littleEndian
        var numChannels: UInt16 = UInt16(1).littleEndian
        var leRate = sampleRate.littleEndian
        var byteRate = (sampleRate * 2).littleEndian
        var blockAlign: UInt16 = UInt16(2).littleEndian
        var bitsPerSample: UInt16 = UInt16(16).littleEndian
        data.append(Data(bytes: &subchunk1, count: 4))
        data.append(Data(bytes: &audioFormat, count: 2))
        data.append(Data(bytes: &numChannels, count: 2))
        data.append(Data(bytes: &leRate, count: 4))
        data.append(Data(bytes: &byteRate, count: 4))
        data.append(Data(bytes: &blockAlign, count: 2))
        data.append(Data(bytes: &bitsPerSample, count: 2))
        data.append("data".data(using: .ascii)!)
        var leDataSize = dataSize.littleEndian
        data.append(Data(bytes: &leDataSize, count: 4))
        samples.withUnsafeBufferPointer { buf in
            data.append(UnsafeBufferPointer(start: UnsafeRawPointer(buf.baseAddress!)
                .assumingMemoryBound(to: UInt8.self), count: Int(dataSize)))
        }
        return data
    }
}

/// Экран официального стрелкового светофора-таймера рубежа World Archery (10с подготовка + 120с/240с/20с/30с + свистки)
public struct WALineTimerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var timerState: WALineTimerState
    @State private var soundEnabled: Bool = true
    @State private var tickTimer: Timer? = nil

    public init(arrowsPerEnd: Int = 3, initialState: WALineTimerState? = nil) {
        if let initialState {
            _timerState = State(initialValue: initialState)
        } else {
            let preset = WALineTimerPreset.recommended(forArrowsPerEnd: arrowsPerEnd)
            _timerState = State(initialValue: WALineTimerState(preset: preset, remainingSeconds: preset.shootingSeconds))
        }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Picker(L10n.lineTimer, selection: Binding(
                    get: { timerState.preset },
                    set: { newPreset in
                        stopTimer()
                        timerState = WALineTimerState(preset: newPreset, remainingSeconds: newPreset.shootingSeconds, shootingLineLabel: timerState.shootingLineLabel)
                    }
                )) {
                    ForEach(WALineTimerPreset.allCases) { p in
                        Text(p.displayName).tag(p)
                    }
                }
                .pickerStyle(.menu)
                .padding(.top, 8)

                // AB / CD Line Toggle + Sound Toggle
                HStack(spacing: 16) {
                    Button {
                        timerState.shootingLineLabel = (timerState.shootingLineLabel == "AB") ? "CD" : "AB"
                    } label: {
                        Label("\(L10n.tr("Смена", "Line")) \(timerState.shootingLineLabel)", systemImage: "person.2.fill")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color(uiColor: .secondarySystemFill))
                            .clipShape(Capsule())
                    }

                    Toggle(isOn: $soundEnabled) {
                        Label(L10n.tr("Свистки судьи", "Audio Whistles"), systemImage: soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .font(.subheadline)
                    }
                    .toggleStyle(.button)
                }

                // Giant Official WA Traffic Light Clock
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(phaseColor.opacity(0.16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .stroke(phaseColor, lineWidth: 4)
                        )

                    VStack(spacing: 8) {
                        Text(phaseBannerTitle)
                            .font(.title3.weight(.black))
                            .foregroundColor(phaseColor)
                            .tracking(1.2)

                        Text("\(timerState.remainingSeconds)")
                            .font(.system(size: 112, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(phaseColor)

                        Text("\(L10n.tr("Линия", "Line")) \(timerState.shootingLineLabel) • \(whistleHint)")
                            .font(.caption.bold())
                            .foregroundColor(.secondary)
                    }
                    .padding(24)
                }
                .frame(maxHeight: 300)
                .padding(.horizontal)

                // Controls
                HStack(spacing: 14) {
                    if timerState.phase == .idle || timerState.phase == .stopRed {
                        Button(action: startFullCycle) {
                            Label(L10n.tr("Старт (10с подготовка)", "Start (10s Prep)"), systemImage: "play.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 54)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)
                    } else {
                        if timerState.phase == .preparationRed {
                            Button {
                                let sig = timerState.skipPreparationToShooting()
                                emit(sig)
                            } label: {
                                Label(L10n.tr("Сразу стрельба", "Skip Prep"), systemImage: "forward.fill")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity, minHeight: 54)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)
                        } else {
                            Button {
                                timerState.isPaused.toggle()
                            } label: {
                                Label(timerState.isPaused ? L10n.resume : L10n.pause, systemImage: timerState.isPaused ? "play.fill" : "pause.fill")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity, minHeight: 54)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.orange)
                        }

                        Button(role: .destructive) {
                            stopTimer()
                            let sig = timerState.stopImmediately()
                            emit(sig)
                        } label: {
                            Label(L10n.tr("Стоп (3 св.)", "Stop"), systemImage: "stop.fill")
                                .font(.headline)
                                .frame(minHeight: 54)
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
                    }
                }
                .padding(.horizontal)

                Spacer()
            }
            .navigationTitle(L10n.lineTimer)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.done) { dismiss() }
                }
            }
            .onAppear {
                UIApplication.shared.isIdleTimerDisabled = true
            }
            .onDisappear {
                stopTimer()
                UIApplication.shared.isIdleTimerDisabled = false
            }
        }
    }

    private var phaseColor: Color {
        switch timerState.phase {
        case .idle: return .accentColor
        case .preparationRed, .stopRed: return .red
        case .shootingGreen: return .green
        case .warningYellow: return .yellow
        }
    }

    private var phaseBannerTitle: String {
        switch timerState.phase {
        case .idle: return L10n.tr("ГОТОВНОСТЬ РУБЕЖА", "LINE READY")
        case .preparationRed: return L10n.tr("ПОДГОТОВКА • ВЫХОД НА ЛИНИЮ", "PREPARATION • STEP TO LINE")
        case .shootingGreen: return L10n.tr("СТРЕЛЬБА РАЗРЕШЕНА", "SHOOTING")
        case .warningYellow: return L10n.tr("ВНИМАНИЕ • ОСТАЛОСЬ ≤\(timerState.preset.warningThresholdSeconds)С", "WARNING • FINISHING")
        case .stopRed: return L10n.tr("СТРЕЛЬБА ОКОНЧЕНА", "STOP SHOOTING")
        }
    }

    private var whistleHint: String {
        switch timerState.phase {
        case .idle: return L10n.tr("Стандарт World Archery Art. 13.4", "World Archery Art. 13.4")
        case .preparationRed: return L10n.tr("2 свистка", "2 whistles")
        case .shootingGreen: return L10n.tr("1 свисток", "1 whistle")
        case .warningYellow: return L10n.tr("Желтая зона", "Yellow zone")
        case .stopRed: return L10n.tr("3 свистка — подход к мишеням", "3 whistles — score & pull")
        }
    }

    private func startFullCycle() {
        stopTimer()
        let sig = timerState.startCycle()
        emit(sig)
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if let whistle = timerState.tickOneSecond() {
                emit(whistle)
                if whistle == .threeWhistlesStop {
                    stopTimer()
                }
            }
        }
    }

    private func stopTimer() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    private func emit(_ signal: WAWhistleSignal) {
        if soundEnabled {
            WAWhistleAudioSynthesizer.shared.play(signal)
        }
    }
}
