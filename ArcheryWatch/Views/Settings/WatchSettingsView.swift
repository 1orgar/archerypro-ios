import SwiftUI
import ArcheryCore

public struct WatchSettingsView: View {
    @State private var detector = MotionShotDetector.shared
    @State private var workoutManager = WorkoutManager.shared
    
    public init() {}
    
    public var body: some View {
        Form {
            // 0. Apple Health (HealthKit) Integration Section
            Section {
                Button(action: {
                    if !workoutManager.isAuthorized {
                        workoutManager.requestAuthorization { _ in }
                    }
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill")
                            .foregroundColor(.pink)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Apple Health")
                                .font(.caption.bold())
                            Text(workoutManager.isAuthorized
                                 ? L10n.tr("Тренировки, пульс, калории", "Workouts, HR & Calories")
                                 : L10n.tr("Нажмите для разрешения", "Tap to authorize"))
                                .font(.system(size: 8.5))
                                .foregroundColor(workoutManager.isAuthorized ? .secondary : .orange)
                        }
                        Spacer()
                        Image(systemName: workoutManager.isAuthorized ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundColor(workoutManager.isAuthorized ? .green : .orange)
                            .font(.caption)
                    }
                }
                .buttonStyle(.plain)
            } header: {
                Text(L10n.tr("Apple Здоровье (HealthKit)", "Apple Health (HealthKit)"))
            } footer: {
                Text(L10n.tr("Сохранение тренировок Archery, активных калорий и замер пульса в реальном времени.", "Records Archery workouts, active calories & real-time heart rate."))
                    .font(.system(size: 8))
            }
            
            // 1. Master Toggle: Score Tracking vs Shot Counter Only
            Section {
                Toggle(L10n.tr("Подсчет очков", "Score Tracking"), isOn: Binding(
                    get: { detector.settings.isScoreTrackingEnabled },
                    set: {
                        detector.settings.isScoreTrackingEnabled = $0
                        detector.saveSettings()
                    }
                ))
            } footer: {
                Text(detector.settings.isScoreTrackingEnabled
                     ? L10n.tr("Запись очков в дневник, расчет серий и попаданий.", "Record score in diary, calculate ends & hits.")
                     : L10n.tr("Режим только счетчика выстрелов и датчиков движения.", "Shot counter and motion sensors mode only."))
                    .font(.system(size: 8))
            }
            
            if detector.settings.isScoreTrackingEnabled {
                Section(L10n.location) {
                    if detector.settings.availableLocations.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "mappin.and.ellipse")
                                .foregroundColor(.red)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(L10n.tr("Тир / Площадка", "Range / Venue"))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(detector.settings.locationName.isEmpty ? L10n.tr("Не настроено", "Not configured") : detector.settings.locationName)
                                    .font(.caption.bold())
                                    .foregroundColor(detector.settings.locationName.isEmpty ? .red : .primary)
                            }
                        }
                    } else {
                        Picker(L10n.location, selection: Binding(
                            get: { detector.settings.locationName },
                            set: { newName in
                                detector.settings.locationName = newName
                                if let match = detector.settings.availableLocations.first(where: { $0.name == newName }) {
                                    detector.settings.locationId = match.id
                                    detector.settings.isIndoor = match.isIndoor
                                    if match.isIndoor {
                                        detector.settings.distanceMeters = 18.0
                                        detector.settings.targetFace = .wa40_triple_vertical
                                        detector.settings.arrowsPerEnd = 3
                                    } else {
                                        detector.settings.distanceMeters = 70.0
                                        detector.settings.targetFace = .wa122
                                        detector.settings.arrowsPerEnd = 6
                                    }
                                }
                                detector.saveSettings()
                            }
                        )) {
                            ForEach(detector.settings.availableLocations) { loc in
                                HStack {
                                    Image(systemName: loc.isIndoor ? "building.2.fill" : "sun.max.fill")
                                    Text(loc.name)
                                }
                                .tag(loc.name)
                            }
                        }
                    }
                }
                
                Section(L10n.inventory) {
                    if detector.settings.availableBows.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "figure.archery")
                                .foregroundColor(.accentColor)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(L10n.bow)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(detector.settings.bowName.isEmpty ? L10n.tr("Не настроено", "Not configured") : detector.settings.bowName)
                                    .font(.caption.bold())
                                    .foregroundColor(detector.settings.bowName.isEmpty ? .red : .primary)
                            }
                        }
                    } else {
                        Picker(L10n.bow, selection: Binding(
                            get: { detector.settings.bowName },
                            set: { newName in
                                detector.settings.bowName = newName
                                if let bow = detector.settings.availableBows.first(where: { $0.name == newName }) {
                                    detector.settings.bowId = bow.id
                                    detector.settings.bowDivision = bow.division
                                }
                                detector.saveSettings()
                            }
                        )) {
                            ForEach(detector.settings.availableBows) { bow in
                                Text("\(bow.name) (\(bow.division.displayName))").tag(bow.name)
                            }
                        }
                    }
                    
                    if detector.settings.availableArrowSets.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.up.right")
                                .foregroundColor(.accentColor)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(L10n.arrows)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(detector.settings.arrowSetName.isEmpty ? L10n.tr("Не настроено", "Not configured") : detector.settings.arrowSetName)
                                    .font(.caption.bold())
                                    .foregroundColor(detector.settings.arrowSetName.isEmpty ? .red : .primary)
                            }
                        }
                    } else {
                        Picker(L10n.arrows, selection: Binding(
                            get: { detector.settings.arrowSetName },
                            set: { newName in
                                detector.settings.arrowSetName = newName
                                if let arrow = detector.settings.availableArrowSets.first(where: { $0.name == newName }) {
                                    detector.settings.arrowSetId = arrow.id
                                    detector.settings.arrowDiameterMm = arrow.diameterMm
                                }
                                detector.saveSettings()
                            }
                        )) {
                            ForEach(detector.settings.availableArrowSets) { arrow in
                                Text(arrow.name).tag(arrow.name)
                            }
                        }
                    }
                }
                
                Section(L10n.tr("Формат и мишень", "Format & Target")) {
                    Toggle(L10n.tr("В помещении (Indoor)", "Indoor Range"), isOn: Binding(
                        get: { detector.settings.isIndoor },
                        set: {
                            detector.settings.isIndoor = $0
                            let rec = TargetFace.recommendedSetup(for: detector.settings.bowDivision, isIndoor: $0)
                            detector.settings.distanceMeters = rec.distance
                            detector.settings.targetFace = rec.face
                            detector.settings.arrowsPerEnd = rec.arrowsPerEnd
                            detector.saveSettings()
                        }
                    ))
                    
                    let availableTargetFaces = detector.settings.isIndoor ? TargetFace.indoorFaces : TargetFace.outdoorFaces
                    Picker(L10n.targetFace, selection: Binding(
                        get: { detector.settings.targetFace },
                        set: {
                            detector.settings.targetFace = $0
                            if $0.isMultiSpot && detector.settings.arrowsPerEnd > 3 {
                                detector.settings.arrowsPerEnd = 3
                            }
                            detector.saveSettings()
                        }
                    )) {
                        ForEach(availableTargetFaces, id: \.self) { face in
                            Text(face.displayName).tag(face)
                        }
                    }
                    
                    if detector.settings.isIndoor {
                        Picker(L10n.distance, selection: Binding(
                            get: { detector.settings.distanceMeters },
                            set: {
                                detector.settings.distanceMeters = $0
                                if abs($0 - 25.0) < 0.5 && (detector.settings.targetFace == .wa40_triple_vertical || detector.settings.targetFace == .wa40_single) {
                                    detector.settings.targetFace = .wa60_triple_vertical
                                } else if abs($0 - 18.0) < 0.5 && (detector.settings.targetFace == .wa60_triple_vertical || detector.settings.targetFace == .wa60) {
                                    detector.settings.targetFace = .wa40_triple_vertical
                                }
                                detector.saveSettings()
                            }
                        )) {
                            Text("18 m").tag(18.0)
                            Text("25 m").tag(25.0)
                        }
                    } else {
                        Picker(L10n.distance, selection: Binding(
                            get: { detector.settings.distanceMeters },
                            set: {
                                detector.settings.distanceMeters = $0
                                detector.saveSettings()
                            }
                        )) {
                            Text("30 m").tag(30.0)
                            Text("50 m").tag(50.0)
                            Text("60 m").tag(60.0)
                            Text("70 m").tag(70.0)
                            Text("90 m").tag(90.0)
                        }
                    }
                }
                
                Section(L10n.scoringInputMode) {
                    Picker(L10n.scoringInputMode, selection: Binding(
                        get: { detector.settings.scoringInputMode },
                        set: {
                            detector.settings.scoringInputMode = $0
                            detector.saveSettings()
                        }
                    )) {
                        ForEach(ScoringInputMode.allCases, id: \.self) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                }
                
                Section(L10n.arrowsPerEnd) {
                    Picker(L10n.arrowsPerEnd, selection: Binding(
                        get: { detector.settings.arrowsPerEnd },
                        set: {
                            detector.settings.arrowsPerEnd = $0
                            detector.saveSettings()
                        }
                    )) {
                        Text(L10n.tr("3 стрелы", "3 arrows")).tag(3)
                        if !detector.settings.targetFace.isMultiSpot {
                            Text(L10n.tr("6 стрел", "6 arrows")).tag(6)
                        }
                        Text(L10n.tr("1 стрела", "1 arrow")).tag(1)
                    }
                }
            } else {
                Section(L10n.tr("Инвентарь (для счетчика)", "Equipment (for counter)")) {
                    if detector.settings.availableBows.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "figure.archery")
                                .foregroundColor(.accentColor)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(L10n.bow)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(detector.settings.bowName.isEmpty ? L10n.tr("Не настроено", "Not configured") : detector.settings.bowName)
                                    .font(.caption.bold())
                                    .foregroundColor(detector.settings.bowName.isEmpty ? .red : .primary)
                            }
                        }
                    } else {
                        Picker(L10n.bow, selection: Binding(
                            get: { detector.settings.bowName },
                            set: { newName in
                                detector.settings.bowName = newName
                                if let bow = detector.settings.availableBows.first(where: { $0.name == newName }) {
                                    detector.settings.bowId = bow.id
                                    detector.settings.bowDivision = bow.division
                                }
                                detector.saveSettings()
                            }
                        )) {
                            ForEach(detector.settings.availableBows) { bow in
                                Text("\(bow.name) (\(bow.division.displayName))").tag(bow.name)
                            }
                        }
                    }
                }
            }
            
            // Biomechanics & Calibration Section
            Section(L10n.tr("Биомеханика и калибровка", "Biomechanics & Calibration")) {
                Picker(L10n.tr("Рука с часами", "Watch Wrist"), selection: Binding(
                    get: { detector.settings.watchHand },
                    set: {
                        detector.settings.watchHand = $0
                        detector.saveSettings()
                    }
                )) {
                    ForEach(WatchHand.allCases) { hand in
                        Text(hand.displayName).tag(hand)
                    }
                }

                Picker(L10n.tr("Чувствительность", "Sensitivity"), selection: Binding(
                    get: { detector.settings.sensitivity },
                    set: {
                        detector.settings.sensitivity = $0
                        detector.saveSettings()
                    }
                )) {
                    ForEach(MotionSensitivity.allCases) { sense in
                        Text(sense.displayName).tag(sense)
                    }
                }
                
                Toggle(L10n.tr("Виброотклик (Haptic)", "Haptic Feedback"), isOn: Binding(
                    get: { detector.settings.hapticFeedbackEnabled },
                    set: {
                        detector.settings.hapticFeedbackEnabled = $0
                        detector.saveSettings()
                    }
                ))
                
                NavigationLink(destination: ShotCalibrationView()) {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform.badge.magnifyingglass")
                            .foregroundColor(.orange)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("Калибровка выстрела", "Shot Calibration"))
                                .font(.caption.bold())
                            
                            if detector.settings.hasCalibrationForSelectedBow {
                                let cal = detector.settings.currentCalibration
                                Text("\(L10n.tr("Откалиброван", "Calibrated")) (\(String(format: "%.1f–%.1fG", cal.effectiveMinG, cal.effectiveMaxG)))")
                                    .font(.system(size: 8.5))
                                    .foregroundColor(.green)
                            } else {
                                Text("\(L10n.tr("Требуется калибровка для", "Calibration required for")) «\(detector.settings.bowName.isEmpty ? (L10n.isEnglish ? "bow" : "лука") : detector.settings.bowName)»")
                                    .font(.system(size: 8.5))
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle(L10n.settings)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            workoutManager.checkAuthorizationStatus()
        }
    }
}
