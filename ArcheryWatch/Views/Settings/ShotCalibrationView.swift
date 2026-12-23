import SwiftUI
import ArcheryCore
import WatchKit

public struct ShotCalibrationView: View {
    @State private var detector = MotionShotDetector.shared
    @State private var recorder = ShotCalibrationRecorder.shared
    @Environment(\.dismiss) private var dismiss
    
    public init() {}
    
    public var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                switch recorder.state {
                case .idle:
                    idleView
                case .recording(let shotIndex):
                    recordingView(shotIndex: shotIndex)
                case .selectingPeaks, .completed:
                    summaryView
                }
            }
            .padding(.horizontal, 6)
        }
        .navigationTitle(L10n.calibration)
        .onDisappear {
            if case .recording = recorder.state {
                recorder.nextShotOrFinish()
            }
        }
    }
    
    // MARK: - 1. Idle View
    private var idleView: some View {
        VStack(spacing: 8) {
            // Bow Header
            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: "figure.archery")
                        .foregroundColor(.accentColor)
                    Text(detector.settings.bowName.isEmpty ? (L10n.isEnglish ? "No bow selected" : "Лук не выбран") : detector.settings.bowName)
                        .font(.caption.bold())
                        .lineLimit(1)
                }
                
                Text("\(detector.settings.bowDivision.displayName) \(L10n.division.lowercased())")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                let cal = detector.settings.currentCalibration
                if let date = cal.lastCalibratedAt {
                    Text("\(L10n.calibrated): \(date.formatted(date: .numeric, time: .shortened))")
                        .font(.system(size: 8))
                        .foregroundColor(.green)
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(Color.secondary.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            
            // Description Card
            VStack(alignment: .leading, spacing: 4) {
                Label(L10n.isEnglish ? "3 shots measurement" : "Замер 3 выстрелов", systemImage: "waveform.path.ecg")
                    .font(.caption.bold())
                    .foregroundColor(.orange)
                
                Text(L10n.isEnglish ? "1. Make 3 test shots.\n2. Watch automatically captures hold, release and recoil.\n3. Detailed waveform graphs are available in iPhone app." : "1. Сделайте 3 выстрела подряд.\n2. Часы автоматически зафиксируют удержание, спуск и отдачу.\n3. Тонкая настройка графиков и допуска — в приложении на iPhone.")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(white: 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            
            // Start Button
            Button(action: {
                recorder.startCalibration()
            }) {
                Label(L10n.isEnglish ? "Start (3 shots)" : "Начать (3 выстрела)", systemImage: "play.circle.fill")
                    .font(.system(size: 12, weight: .bold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .padding(.top, 4)
        }
    }
    
    // MARK: - 2. Recording View (Live 3-Shot Capture)
    private func recordingView(shotIndex: Int) -> some View {
        VStack(spacing: 8) {
            // Live Status Header
            HStack {
                Circle()
                    .fill(Color.red)
                    .frame(width: 8, height: 8)
                Text(L10n.isEnglish ? "SHOT \(shotIndex) OF 3" : "ВЫСТРЕЛ \(shotIndex) ИЗ 3")
                    .font(.caption.bold())
                    .foregroundColor(.red)
                Spacer()
                Text(String(format: "%.1f s", recorder.liveDuration))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 4)
            
            // Live Sensor Gauges
            VStack(spacing: 6) {
                // Acceleration Gauge
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(L10n.isEnglish ? "Accelerometer" : "Акселерометр")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2f G", recorder.liveAccelG))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.orange)
                    }
                    ProgressView(value: min(1.0, recorder.liveAccelG / 5.0))
                        .tint(.orange)
                }
                
                // Gyroscope Gauge
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(L10n.isEnglish ? "Gyroscope (rotation)" : "Гироскоп (вращение)")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.1f rad/s", recorder.liveGyroRadS))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.cyan)
                    }
                    ProgressView(value: min(1.0, recorder.liveGyroRadS / 8.0))
                        .tint(.cyan)
                }
            }
            .padding(8)
            .background(Color(white: 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            
            Text(L10n.isEnglish ? "Execute shot, then tap below:" : "Сделайте выстрел, затем нажмите:")
                .font(.system(size: 9))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            // Next / Finish Button
            Button(action: {
                recorder.nextShotOrFinish()
            }) {
                if shotIndex < 3 {
                    Label(L10n.isEnglish ? "Next shot ➔" : "Следующий выстрел ➔", systemImage: "arrow.right.circle.fill")
                        .font(.system(size: 12, weight: .bold))
                        .frame(maxWidth: .infinity)
                } else {
                    Label(L10n.isEnglish ? "Finish recording 🏁" : "Завершить запись 🏁", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(shotIndex < 3 ? .blue : .green)
        }
    }
    
    // MARK: - 4. Final Summary & 1.0s Range Curve View
    private var summaryView: some View {
        let finalCal = recorder.computeFinalCalibration()
        
        return VStack(spacing: 6) {
            Text(L10n.isEnglish ? "Calibration Summary (1.0s window)" : "Итог калибровки (1.0с диапазон)")
                .font(.caption.bold())
                .foregroundColor(.green)
            
            // 1.0s Mean Curve with Envelope Graph
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(L10n.isEnglish ? "Reference 1.0s curve with tolerance:" : "Эталонная 1.0с кривая с допуском:")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(L10n.isEnglish ? "3 shots" : "3 выстрела")
                        .font(.system(size: 8))
                        .foregroundColor(.green)
                }
                
                EnvelopeWaveformCanvas(samples: finalCal.timeSeriesCurve)
                    .frame(height: 52)
                    .background(Color.black.opacity(0.6))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                
                HStack(spacing: 6) {
                    HStack(spacing: 2) {
                        Circle().fill(Color.orange).frame(width: 5, height: 5)
                        Text(L10n.isEnglish ? "Acceleration (G)" : "Ускорение (G)").font(.system(size: 7.5)).foregroundColor(.secondary)
                    }
                    HStack(spacing: 2) {
                        Circle().fill(Color.cyan).frame(width: 5, height: 5)
                        Text(L10n.isEnglish ? "Gyro (rad/s)" : "Гироскоп (рад/с)").font(.system(size: 7.5)).foregroundColor(.secondary)
                    }
                }
            }
            .padding(4)
            .background(Color(white: 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            
            // Result Signature Stats Card
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(L10n.isEnglish ? "Recoil Peak (min/avg/max):" : "Пик отдачи (мин/ср/макс):")
                        .font(.caption2)
                    Spacer()
                    Text(String(format: "%.1f / %.1f / %.1f G", finalCal.minRecoilG, finalCal.avgRecoilG, finalCal.maxRecoilG))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.orange)
                }
                
                HStack {
                    Text(L10n.isEnglish ? "Tolerance range ±30%:" : "Диапазон допуска ±30%:")
                        .font(.caption2)
                    Spacer()
                    Text(String(format: "%.1f – %.1f G", finalCal.effectiveMinG, finalCal.effectiveMaxG))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.green)
                }
                
                HStack {
                    Text(L10n.isEnglish ? "Wrist rotation:" : "Вращение кисти:")
                        .font(.caption2)
                    Spacer()
                    Text(String(format: "%.1f – %.1f rad/s", finalCal.minGyroRadS, finalCal.maxGyroRadS))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.cyan)
                }
            }
            .padding(6)
            .background(Color(white: 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            
            // Save Button
            Button(action: {
                detector.settings.currentCalibration = finalCal
                detector.saveSettings()
                WatchSyncService.shared.saveBowCalibrationToPhone(
                    bowId: detector.settings.bowId,
                    bowName: detector.settings.bowName,
                    calibration: finalCal
                )
                recorder.state = .idle
                WKInterfaceDevice.current().play(.success)
                dismiss()
            }) {
                Label(L10n.save1_0sProfile, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .bold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .padding(.top, 2)
        }
    }
}

// MARK: - Full Recording Waveform Canvas
private struct WaveformCanvas: View {
    let points: [CalibrationPoint]
    let maxTime: Double
    
    var body: some View {
        Canvas { context, size in
            guard points.count > 1, maxTime > 0 else { return }
            
            let maxAcc = max(4.0, points.map { $0.accelMagnitude }.max() ?? 4.0)
            let maxGyro = max(6.0, points.map { $0.gyroMagnitude }.max() ?? 6.0)
            
            // Path 1: Acceleration (Orange)
            var accPath = Path()
            for (index, pt) in points.enumerated() {
                let x = (pt.time / maxTime) * size.width
                let y = size.height - (pt.accelMagnitude / maxAcc) * size.height
                if index == 0 {
                    accPath.move(to: CGPoint(x: x, y: y))
                } else {
                    accPath.addLine(to: CGPoint(x: x, y: y))
                }
            }
            context.stroke(accPath, with: .color(.orange), lineWidth: 1.5)
            
            // Path 2: Gyroscope (Cyan)
            var gyroPath = Path()
            for (index, pt) in points.enumerated() {
                let x = (pt.time / maxTime) * size.width
                let y = size.height - (pt.gyroMagnitude / maxGyro) * size.height
                if index == 0 {
                    gyroPath.move(to: CGPoint(x: x, y: y))
                } else {
                    gyroPath.addLine(to: CGPoint(x: x, y: y))
                }
            }
            context.stroke(gyroPath, with: .color(.cyan.opacity(0.8)), lineWidth: 1.0)
        }
    }
}

// MARK: - Zoomed 1.0s Waveform Canvas Subview
private struct Zoomed1_0sCanvas: View {
    let points: [CalibrationPoint]
    
    var body: some View {
        Canvas { context, size in
            guard points.count > 1 else { return }
            let maxAcc = max(4.0, points.map { $0.accelMagnitude }.max() ?? 4.0)
            let maxGyro = max(6.0, points.map { $0.gyroMagnitude }.max() ?? 6.0)
            
            // Vertical grid lines representing hold (0.3s) and release
            let releaseX = (0.3 / 1.0) * size.width
            var gridPath = Path()
            gridPath.move(to: CGPoint(x: releaseX, y: 0))
            gridPath.addLine(to: CGPoint(x: releaseX, y: size.height))
            context.stroke(gridPath, with: .color(.yellow.opacity(0.5)), lineWidth: 1)
            
            // Accel Path
            var accPath = Path()
            for (index, pt) in points.enumerated() {
                let x = (pt.time / 1.0) * size.width
                let y = size.height - (pt.accelMagnitude / maxAcc) * size.height
                if index == 0 {
                    accPath.move(to: CGPoint(x: x, y: y))
                } else {
                    accPath.addLine(to: CGPoint(x: x, y: y))
                }
            }
            context.stroke(accPath, with: .color(.orange), lineWidth: 1.5)
            
            // Gyro Path
            var gyroPath = Path()
            for (index, pt) in points.enumerated() {
                let x = (pt.time / 1.0) * size.width
                let y = size.height - (pt.gyroMagnitude / maxGyro) * size.height
                if index == 0 {
                    gyroPath.move(to: CGPoint(x: x, y: y))
                } else {
                    gyroPath.addLine(to: CGPoint(x: x, y: y))
                }
            }
            context.stroke(gyroPath, with: .color(.cyan.opacity(0.8)), lineWidth: 1.0)
        }
    }
}

// MARK: - 1.0s Mean Envelope Range Canvas
private struct EnvelopeWaveformCanvas: View {
    let samples: [TimeSeriesSample]
    
    var body: some View {
        Canvas { context, size in
            guard samples.count > 1 else { return }
            let maxAcc = max(4.0, samples.map { $0.maxAccelG }.max() ?? 4.0)
            
            // 1. Shaded Range Envelope Band for Accel
            var envPath = Path()
            for (index, s) in samples.enumerated() {
                let x = (s.relativeTime / 1.0) * size.width
                let yTop = size.height - (s.maxAccelG / maxAcc) * size.height
                if index == 0 {
                    envPath.move(to: CGPoint(x: x, y: yTop))
                } else {
                    envPath.addLine(to: CGPoint(x: x, y: yTop))
                }
            }
            for s in samples.reversed() {
                let x = (s.relativeTime / 1.0) * size.width
                let yBottom = size.height - (s.minAccelG / maxAcc) * size.height
                envPath.addLine(to: CGPoint(x: x, y: yBottom))
            }
            envPath.closeSubpath()
            context.fill(envPath, with: .color(.orange.opacity(0.25)))
            
            // 2. Mean Accel Curve Line
            var accLine = Path()
            for (index, s) in samples.enumerated() {
                let x = (s.relativeTime / 1.0) * size.width
                let y = size.height - (s.accelMagnitude / maxAcc) * size.height
                if index == 0 {
                    accLine.move(to: CGPoint(x: x, y: y))
                } else {
                    accLine.addLine(to: CGPoint(x: x, y: y))
                }
            }
            context.stroke(accLine, with: .color(.orange), lineWidth: 1.8)
            
            // 3. Mean Gyro Curve Line
            let maxGyro = max(6.0, samples.map { $0.maxGyroRadS }.max() ?? 6.0)
            var gyroLine = Path()
            for (index, s) in samples.enumerated() {
                let x = (s.relativeTime / 1.0) * size.width
                let y = size.height - (s.gyroMagnitude / maxGyro) * size.height
                if index == 0 {
                    gyroLine.move(to: CGPoint(x: x, y: y))
                } else {
                    gyroLine.addLine(to: CGPoint(x: x, y: y))
                }
            }
            context.stroke(gyroLine, with: .color(.cyan.opacity(0.85)), lineWidth: 1.2)
        }
    }
}
