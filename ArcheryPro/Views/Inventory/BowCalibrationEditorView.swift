import SwiftUI
import SwiftData
import ArcheryCore

public struct BowCalibrationEditorView: View {
    @Bindable public var bow: BowEquipment
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    // Active shot tab: 1, 2, or 3
    @State private var selectedShotIndex: Int = 1
    
    // 3 calibration recordings with full 5-second timelines
    @State private var recordings: [ShotCalibrationRecording] = []
    
    // Settings & Corridors
    @State private var recoilThreshold: Double = 2.2
    @State private var tolerancePercent: Double = 25.0
    @State private var showingResetAlert: Bool = false
    
    public init(bow: BowEquipment) {
        self.bow = bow
        _recoilThreshold = State(initialValue: bow.recoilThresholdG)
        _tolerancePercent = State(initialValue: bow.calibrationTolerancePercent)
    }
    
    // Computed live combined calibration
    private var liveCalibration: BowCalibration {
        BowCalibration.computeFromRecordings(recordings, tolerancePercent: tolerancePercent)
    }
    
    // Current active recording
    private var activeRecording: ShotCalibrationRecording? {
        recordings.first(where: { $0.shotNumber == selectedShotIndex })
    }
    
    private var activeRecordingIndex: Int? {
        recordings.firstIndex(where: { $0.shotNumber == selectedShotIndex })
    }
    
    public var body: some View {
        List {
            // 1. Bow Header Status
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "waveform.path.ecg")
                            .font(.title2)
                            .foregroundColor(.orange)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(bow.name)
                                .font(.headline)
                            Text("\(bow.division.displayName) • \(Int(bow.drawWeightLbs)) lbs")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        if bow.calibration != nil {
                            Label(L10n.isEnglish ? "Calibrated" : "Откалиброван", systemImage: "checkmark.seal.fill")
                                .font(.caption.bold())
                                .foregroundColor(.green)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.green.opacity(0.15))
                                .clipShape(Capsule())
                        } else {
                            Label(L10n.isEnglish ? "Default Profile" : "Базовый замер", systemImage: "waveform.badge.magnifyingglass")
                                .font(.caption.bold())
                                .foregroundColor(.orange)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.orange.opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }
                    
                    if let date = bow.calibration?.lastCalibratedAt {
                        Text(L10n.isEnglish ? "Last calibrated: \(date.formatted(date: .abbreviated, time: .shortened))" : "Замер с Apple Watch: \(date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    } else {
                        Text(L10n.isEnglish ? "You can fine-tune the release moment for each of the 3 test shots below." : "Вы можете точно скорректировать момент спуска для каждого из 3 выстрелов ниже.")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            
            // 2. 3-Shot Segmented Selector & Timeline Editor
            Section(L10n.isEnglish ? "Fine-Tune 3 Calibration Shots" : "Редактирование 3 калибровочных выстрелов") {
                VStack(alignment: .leading, spacing: 10) {
                    // Segmented Shot Switcher
                    Picker("Shot", selection: $selectedShotIndex) {
                        Text(L10n.isEnglish ? "Shot 1" : "Выстрел 1").tag(1)
                        Text(L10n.isEnglish ? "Shot 2" : "Выстрел 2").tag(2)
                        Text(L10n.isEnglish ? "Shot 3" : "Выстрел 3").tag(3)
                    }
                    .pickerStyle(.segmented)
                    
                    if let rec = activeRecording, let recIdx = activeRecordingIndex {
                        let maxTime = max(1.0, rec.points.last?.time ?? 5.0)
                        
                        // Current Shot Sub-header
                        HStack {
                            Text(String(format: L10n.isEnglish ? "Shot %d Timeline (0.0s – %.1fs)" : "Таймлайн выстрела %d (0.0с – %.1fс)", selectedShotIndex, maxTime))
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(String(format: "⏱ t = %.2f с", rec.selectedPeakTime))
                                .font(.caption.monospaced().bold())
                                .foregroundColor(.orange)
                        }
                        
                        // 1. Full Recording Timeline Canvas (Drag & Touch to scrub)
                        FullTimelineScrubberCanvas(
                            points: rec.points,
                            maxTime: maxTime,
                            selectedTime: rec.selectedPeakTime,
                            onScrub: { newTime in
                                updatePeakTime(at: recIdx, to: newTime)
                            }
                        )
                        .frame(height: 120)
                        .background(Color.black.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                        )
                        
                        // Timeline Controls: Step Backward, Slider, Step Forward
                        HStack(spacing: 8) {
                            Button(action: {
                                let newT = max(0.3, rec.selectedPeakTime - 0.05)
                                updatePeakTime(at: recIdx, to: newT)
                            }) {
                                Image(systemName: "backward.frame.fill")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.secondary.opacity(0.15))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                            
                            Slider(
                                value: Binding(
                                    get: { rec.selectedPeakTime },
                                    set: { updatePeakTime(at: recIdx, to: $0) }
                                ),
                                in: 0.3...max(0.4, maxTime - 0.7),
                                step: 0.05
                            )
                            .tint(.orange)
                            
                            Button(action: {
                                let newT = min(maxTime - 0.7, rec.selectedPeakTime + 0.05)
                                updatePeakTime(at: recIdx, to: newT)
                            }) {
                                Image(systemName: "forward.frame.fill")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.secondary.opacity(0.15))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                        }
                        
                        // Scrubber Sub-hint
                        HStack {
                            Text(L10n.isEnglish ? "Drag along timeline to set release peak moment" : "Ведите по графику для выбора пика выпуска")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        
                        // 2. Extracted 1.0s Window Preview
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(L10n.isEnglish ? "Extracted 1.0s Profile (Hold ➔ Spike ➔ Recoil):" : "Вырезанный профиль 1.0с (Удержание ➔ Пик ➔ Отдача):")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(L10n.isEnglish ? "21 samples" : "21 точка")
                                    .font(.system(size: 9))
                                    .foregroundColor(.secondary)
                            }
                            
                            let windowPts = BowCalibration.extract1_0sWindow(from: rec.points, centeredAt: rec.selectedPeakTime)
                            ExtractedWindowCanvas(points: windowPts)
                                .frame(height: 90)
                                .background(Color.black.opacity(0.05))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        
                        // Point metrics pills
                        HStack(spacing: 8) {
                            statPill(label: L10n.isEnglish ? "Peak Time" : "Момент спуска", value: String(format: "%.2f \(L10n.isEnglish ? "s" : "с")", rec.selectedPeakTime), color: .orange)
                            statPill(label: L10n.isEnglish ? "Recoil Peak" : "Пик отдачи", value: String(format: "%.1f G", rec.peakAccelG), color: .green)
                            statPill(label: L10n.isEnglish ? "Wrist Rotation" : "Вращение кисти", value: String(format: "%.1f \(L10n.isEnglish ? "rad/s" : "рад/с")", rec.gyroAtPeak), color: .cyan)
                        }
                        .padding(.top, 2)
                    }
                }
                .padding(.vertical, 4)
            }
            
            // 3. Combined Signature Canvas
            Section(L10n.isEnglish ? "Combined 3-Shot Signature & Tolerance" : "Итоговая эталонная кривая и допуск (3 выстрела)") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L10n.isEnglish ? "Merged Reference Profile with Corridor" : "Усредненная кривая с коридором")
                            .font(.caption.bold())
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "±%d%% \(L10n.isEnglish ? "tolerance" : "допуск")", Int(tolerancePercent)))
                            .font(.caption.bold())
                            .foregroundColor(.accentColor)
                    }
                    
                    let refSamples = BowCalibration.computeFromRecordings(recordings, tolerancePercent: tolerancePercent).timeSeriesCurve
                    CombinedEnvelopeCanvas(
                        samples: refSamples,
                        thresholdG: recoilThreshold,
                        tolerancePercent: tolerancePercent
                    )
                    .frame(height: 140)
                    .background(Color.black.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    
                    // Legend
                    HStack(spacing: 12) {
                        legendItem(color: .orange, label: L10n.isEnglish ? "Recoil G" : "Отдача (G)")
                        legendItem(color: .cyan, label: L10n.isEnglish ? "Gyro" : "Гироскоп")
                        legendItem(color: .orange.opacity(0.25), label: L10n.isEnglish ? "Tolerance Corridor" : "Коридор допуска")
                    }
                    .padding(.top, 2)
                }
                .padding(.vertical, 4)
            }
            
            // 4. Sliders & Adjustments
            Section(L10n.isEnglish ? "Detection Sensitivity" : "Порог срабатывания и допуск") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.isEnglish ? "Recoil Trigger Threshold" : "Порог детекции выстрела")
                            .font(.subheadline)
                        Spacer()
                        Text(String(format: "%.1f G", recoilThreshold))
                            .font(.subheadline.bold())
                            .foregroundColor(.orange)
                    }
                    Slider(value: $recoilThreshold, in: 1.0...6.0, step: 0.1)
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.isEnglish ? "Tolerance Corridor" : "Коридор погрешности биомеханики")
                            .font(.subheadline)
                        Spacer()
                        Text(String(format: "±%d%%", Int(tolerancePercent)))
                            .font(.subheadline.bold())
                            .foregroundColor(.accentColor)
                    }
                    Slider(value: $tolerancePercent, in: 10.0...50.0, step: 5.0)
                }
                
                // Quick Presets
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.isEnglish ? "Quick Presets" : "Быстрые пресеты по типу лука")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 8) {
                        presetButton(title: L10n.isEnglish ? "Recurve" : "Классика", g: 2.2, tol: 25.0)
                        presetButton(title: L10n.isEnglish ? "Compound" : "Блочный", g: 3.2, tol: 20.0)
                        presetButton(title: L10n.isEnglish ? "Barebow" : "Баребоу", g: 1.8, tol: 30.0)
                        presetButton(title: L10n.isEnglish ? "Longbow" : "Традиция", g: 1.6, tol: 35.0)
                    }
                }
                .padding(.vertical, 2)
            }
            
            // 5. Final Result Signature Card
            Section(L10n.isEnglish ? "Signature Metrics" : "Итоговые параметры детекции") {
                let cal = liveCalibration
                HStack {
                    Text(L10n.isEnglish ? "Recoil Peak (min/avg/max)" : "Пик отдачи (мин/ср/макс)")
                        .font(.subheadline)
                    Spacer()
                    Text(String(format: "%.1f / %.1f / %.1f G", cal.minRecoilG, cal.avgRecoilG, cal.maxRecoilG))
                        .font(.subheadline.bold())
                        .foregroundColor(.orange)
                }
                
                HStack {
                    Text(L10n.isEnglish ? "Acceptable Range" : "Допустимый диапазон")
                        .font(.subheadline)
                    Spacer()
                    Text(String(format: "%.1f – %.1f G", cal.effectiveMinG, cal.effectiveMaxG))
                        .font(.subheadline.bold())
                        .foregroundColor(.green)
                }
                
                HStack {
                    Text(L10n.isEnglish ? "Wrist Rotation" : "Вращение кисти")
                        .font(.subheadline)
                    Spacer()
                    Text(String(format: "%.1f – %.1f \(L10n.isEnglish ? "rad/s" : "рад/с")", cal.minGyroRadS, cal.maxGyroRadS))
                        .font(.subheadline.bold())
                        .foregroundColor(.cyan)
                }
            }
            
            // 6. Reset
            Section {
                Button(role: .destructive) {
                    showingResetAlert = true
                } label: {
                    HStack {
                        Spacer()
                        Label(L10n.isEnglish ? "Reset to Default Mathematical Curve" : "Сбросить к базовой кривой", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.bold())
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle(L10n.isEnglish ? "Motion Calibration" : "Калибровка отдачи")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L10n.isEnglish ? "Save" : "Сохранить") {
                    saveChanges()
                }
                .bold()
            }
        }
        .onAppear {
            initializeRecordings()
        }
        .alert(L10n.isEnglish ? "Reset Calibration?" : "Сбросить калибровку?", isPresented: $showingResetAlert) {
            Button(L10n.isEnglish ? "Cancel" : "Отмена", role: .cancel) {}
            Button(L10n.isEnglish ? "Reset" : "Сбросить", role: .destructive) {
                recordings = BowCalibration.defaultRecordings(peakRecoilG: 2.2)
                recoilThreshold = 2.2
                tolerancePercent = 25.0
                saveChanges()
            }
        } message: {
            Text(L10n.isEnglish ? "This will reset all 3 shots to default reference curves." : "Все 3 выстрела вернутся к эталонным математическим кривым.")
        }
    }
    
    // MARK: - Helper Methods
    private func initializeRecordings() {
        if let cal = bow.calibration, !cal.rawRecordings.isEmpty {
            recordings = cal.rawRecordings
        } else {
            recordings = BowCalibration.defaultRecordings(peakRecoilG: bow.recoilThresholdG)
        }
    }
    
    private func updatePeakTime(at index: Int, to newTime: Double) {
        guard index < recordings.count else { return }
        recordings[index].selectedPeakTime = newTime
        
        // Find nearest point for peak values
        let pts = recordings[index].points
        if let nearest = pts.min(by: { abs($0.time - newTime) < abs($1.time - newTime) }) {
            recordings[index].peakAccelG = nearest.accelMagnitude
            recordings[index].gyroAtPeak = nearest.gyroMagnitude
            recoilThreshold = recordings.map { $0.peakAccelG }.reduce(0.0, +) / Double(recordings.count)
        }
    }
    
    private func statPill(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text(value)
                .font(.caption.bold())
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.secondary.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
    
    private func presetButton(title: String, g: Double, tol: Double) -> some View {
        Button(action: {
            recoilThreshold = g
            tolerancePercent = tol
            recordings = BowCalibration.defaultRecordings(peakRecoilG: g)
        }) {
            Text(title)
                .font(.caption2.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.15))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
    
    private func saveChanges() {
        bow.recoilThresholdG = recoilThreshold
        bow.calibrationTolerancePercent = tolerancePercent
        
        var finalCal = BowCalibration.computeFromRecordings(recordings, tolerancePercent: tolerancePercent)
        finalCal.avgRecoilG = recoilThreshold
        finalCal.minRecoilG = min(finalCal.minRecoilG, recoilThreshold)
        finalCal.maxRecoilG = max(finalCal.maxRecoilG, recoilThreshold)
        finalCal.tolerancePercent = tolerancePercent
        finalCal.lastCalibratedAt = Date()
        
        bow.calibration = finalCal
        
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
        dismiss()
    }
}

// MARK: - 1. Full 5-Second Timeline Scrubber Canvas (with Touch & Drag)
struct FullTimelineScrubberCanvas: View {
    let points: [CalibrationPoint]
    let maxTime: Double
    let selectedTime: Double
    let onScrub: (Double) -> Void
    
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Waveform Canvas
                Canvas { context, size in
                    guard points.count > 1, maxTime > 0 else { return }
                    
                    let maxAcc = max(4.0, points.map { $0.accelMagnitude }.max() ?? 4.0)
                    let maxGyro = max(6.0, points.map { $0.gyroMagnitude }.max() ?? 6.0)
                    
                    // Background grid lines
                    var gridPath = Path()
                    for i in 0...3 {
                        let y = (CGFloat(i) / 3.0) * size.height
                        gridPath.move(to: CGPoint(x: 0, y: y))
                        gridPath.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(gridPath, with: .color(.secondary.opacity(0.15)), lineWidth: 0.5)
                    
                    // Gyroscope line (Cyan)
                    var gyroPath = Path()
                    for (index, pt) in points.enumerated() {
                        let x = (pt.time / maxTime) * size.width
                        let y = size.height - (pt.gyroMagnitude / maxGyro) * (size.height * 0.85) - 4
                        if index == 0 { gyroPath.move(to: CGPoint(x: x, y: y)) }
                        else { gyroPath.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    context.stroke(gyroPath, with: .color(.cyan.opacity(0.7)), lineWidth: 1.5)
                    
                    // Acceleration line (Orange)
                    var accPath = Path()
                    for (index, pt) in points.enumerated() {
                        let x = (pt.time / maxTime) * size.width
                        let y = size.height - (pt.accelMagnitude / maxAcc) * (size.height * 0.88) - 4
                        if index == 0 { accPath.move(to: CGPoint(x: x, y: y)) }
                        else { accPath.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    context.stroke(accPath, with: .color(.orange), lineWidth: 2.2)
                }
                
                // 1.0-Second Highlight Window
                let startX = (max(0.0, selectedTime - 0.3) / maxTime) * geo.size.width
                let endX = (min(maxTime, selectedTime + 0.7) / maxTime) * geo.size.width
                let windowWidth = max(4.0, endX - startX)
                
                Rectangle()
                    .fill(Color.yellow.opacity(0.2))
                    .frame(width: windowWidth, height: geo.size.height)
                    .position(x: startX + windowWidth / 2, y: geo.size.height / 2)
                    .overlay(
                        Rectangle()
                            .stroke(Color.yellow.opacity(0.8), lineWidth: 1.5)
                            .frame(width: windowWidth, height: geo.size.height)
                            .position(x: startX + windowWidth / 2, y: geo.size.height / 2)
                    )
                
                // Peak Time Scrub Marker
                let peakX = min(geo.size.width, max(0.0, (selectedTime / maxTime) * geo.size.width))
                Rectangle()
                    .fill(Color.white)
                    .frame(width: 2.5, height: geo.size.height)
                    .position(x: peakX, y: geo.size.height / 2)
                    .shadow(color: .white, radius: 3)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let clampedX = max(0.0, min(geo.size.width, value.location.x))
                        let newTime = (clampedX / geo.size.width) * maxTime
                        onScrub(max(0.3, min(maxTime - 0.7, newTime)))
                    }
            )
        }
    }
}

// MARK: - 2. Zoomed 1.0-Second Extracted Window Canvas
struct ExtractedWindowCanvas: View {
    let points: [CalibrationPoint]
    
    var body: some View {
        Canvas { context, size in
            guard points.count > 1 else { return }
            let maxAcc = max(4.0, points.map { $0.accelMagnitude }.max() ?? 4.0)
            
            // Hold Phase (0.0 - 0.3s) Background Tint
            let holdW = (0.3 / 1.0) * size.width
            let holdRect = CGRect(x: 0, y: 0, width: holdW, height: size.height)
            context.fill(Path(holdRect), with: .color(.blue.opacity(0.12)))
            
            // Recoil Phase (0.3 - 1.0s) Background Tint
            let recoilRect = CGRect(x: holdW, y: 0, width: size.width - holdW, height: size.height)
            context.fill(Path(recoilRect), with: .color(.orange.opacity(0.08)))
            
            // Release Spike Line Marker (at t = 0.3s)
            var spikeLine = Path()
            spikeLine.move(to: CGPoint(x: holdW, y: 0))
            spikeLine.addLine(to: CGPoint(x: holdW, y: size.height))
            context.stroke(spikeLine, with: .color(.yellow.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            
            // Waveform Path
            var path = Path()
            for (index, pt) in points.enumerated() {
                let x = (pt.time / 1.0) * size.width
                let y = size.height - (pt.accelMagnitude / maxAcc) * (size.height * 0.85) - 4
                if index == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            context.stroke(path, with: .color(.orange), lineWidth: 2.0)
        }
    }
}

// MARK: - 3. Combined Envelope & Tolerance Canvas
struct CombinedEnvelopeCanvas: View {
    let samples: [TimeSeriesSample]
    let thresholdG: Double
    let tolerancePercent: Double
    
    var body: some View {
        Canvas { context, size in
            guard samples.count > 1 else { return }
            let maxG: CGFloat = 5.0
            
            // 1. Tolerance Corridor Fill Envelope
            var corridorPath = Path()
            for (index, s) in samples.enumerated() {
                let x = (CGFloat(s.relativeTime) / 1.0) * size.width
                let yMax = size.height - (CGFloat(s.maxAccelG) / maxG) * (size.height * 0.85) - 4
                if index == 0 { corridorPath.move(to: CGPoint(x: x, y: yMax)) }
                else { corridorPath.addLine(to: CGPoint(x: x, y: yMax)) }
            }
            for s in samples.reversed() {
                let x = (CGFloat(s.relativeTime) / 1.0) * size.width
                let yMin = size.height - (CGFloat(s.minAccelG) / maxG) * (size.height * 0.85) - 4
                corridorPath.addLine(to: CGPoint(x: x, y: yMin))
            }
            corridorPath.closeSubpath()
            context.fill(corridorPath, with: .color(.green.opacity(0.18)))
            
            // 2. Mean Acceleration Curve (Orange)
            var meanPath = Path()
            for (index, s) in samples.enumerated() {
                let x = (CGFloat(s.relativeTime) / 1.0) * size.width
                let y = size.height - (CGFloat(s.accelMagnitude) / maxG) * (size.height * 0.85) - 4
                if index == 0 { meanPath.move(to: CGPoint(x: x, y: y)) }
                else { meanPath.addLine(to: CGPoint(x: x, y: y)) }
            }
            context.stroke(meanPath, with: .color(.orange), lineWidth: 2.5)
            
            // 3. Gyroscope Curve (Cyan)
            var gyroPath = Path()
            for (index, s) in samples.enumerated() {
                let x = (CGFloat(s.relativeTime) / 1.0) * size.width
                let y = size.height - (CGFloat(s.gyroMagnitude) / 7.0) * (size.height * 0.8) - 4
                if index == 0 { gyroPath.move(to: CGPoint(x: x, y: y)) }
                else { gyroPath.addLine(to: CGPoint(x: x, y: y)) }
            }
            context.stroke(gyroPath, with: .color(.cyan.opacity(0.8)), lineWidth: 1.5)
        }
    }
}
