import SwiftUI
import SwiftData
import ArcheryCore
import CoreLocation

public struct NewSessionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \BowEquipment.createdAt, order: .reverse) private var bows: [BowEquipment]
    @Query(sort: \ArrowSet.createdAt, order: .reverse) private var arrowSets: [ArrowSet]
    @Query(sort: \ArcheryLocation.name) private var locations: [ArcheryLocation]
    
    @State private var title: String = L10n.workout
    @State private var roundType: RoundType = .customPractice
    @State private var scoringRuleset: ScoringRuleset = .waStandard
    @State private var trackInnerXInIndoor: Bool = true
    @State private var division: BowDivision = .recurve
    @State private var targetFace: TargetFace = .wa122
    @State private var distanceMeters: Double = 70.0
    @State private var isIndoor: Bool = false
    @State private var arrowsPerEnd: Int = 6
    
    @State private var selectedBowId: UUID?
    @State private var selectedArrowSetId: UUID?
    @State private var selectedLocationId: UUID?
    
    @State private var weatherConditions: String = ""
    @State private var notes: String = ""
    
    @State private var showingAddBowSheet = false
    @State private var showingAddArrowSheet = false
    @State private var showingAddLocationSheet = false
    
    @State private var locationManager = LocationManager.shared
    
    public var onSessionCreated: ((TrainingSession) -> Void)?
    
    public init(onSessionCreated: ((TrainingSession) -> Void)? = nil) {
        self.onSessionCreated = onSessionCreated
    }
    
    private var isReadyToCreate: Bool {
        selectedBowId != nil && selectedArrowSetId != nil && selectedLocationId != nil
    }
    
    public var body: some View {
        NavigationStack {
            Form {
                // 0. 1-Tap Auto-Setup Banner if requirements are missing (zero onboarding friction!)
                if !isReadyToCreate {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: "bolt.circle.fill")
                                    .foregroundColor(.orange)
                                Text(L10n.equipmentRequired)
                                    .font(.subheadline.bold())
                                    .foregroundColor(.orange)
                            }
                            
                            Text(L10n.selectRequiredItemsPrompt)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            HStack(spacing: 12) {
                                requirementBadge(title: L10n.bow, isSatisfied: selectedBowId != nil)
                                requirementBadge(title: L10n.arrows, isSatisfied: selectedArrowSetId != nil)
                                requirementBadge(title: L10n.location, isSatisfied: selectedLocationId != nil)
                            }

                            Button(action: seedDefaultEquipmentAndStart) {
                                Label(L10n.tr("⚡ Автопрофиль и старт в 1 касание", "⚡ 1-Tap Auto-Setup & Start"), systemImage: "play.fill")
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)
                            .padding(.top, 2)
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Color.orange.opacity(0.10))
                }
                
                // 1. Official WA / FITA Round Selector
                Section(L10n.roundFormat) {
                    Picker(L10n.roundFormat, selection: $roundType) {
                        ForEach(RoundType.allCases) { rt in
                            Text(rt.displayName).tag(rt)
                        }
                    }
                    .onChange(of: roundType) { _, newRound in
                        applyRoundPreset(newRound)
                    }

                    if roundType != .customPractice {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundColor(.green)
                            Text(L10n.tr(
                                "Официальный формат: \(roundType.totalEnds) серий • \(roundType.totalArrows) стрел (макс. \(roundType.maxPossibleScore))",
                                "Official format: \(roundType.totalEnds) ends • \(roundType.totalArrows) arrows (max \(roundType.maxPossibleScore))"
                            ))
                            .font(.caption.bold())
                            .foregroundColor(.secondary)
                        }
                    }

                    Picker(L10n.tr("Регламент очков", "Scoring Rules"), selection: $scoringRuleset) {
                        ForEach(ScoringRuleset.allCases) { rs in
                            Text(rs.displayName).tag(rs)
                        }
                    }
                }

                // 2. Session Title Section
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "pencil.line")
                                .font(.subheadline.bold())
                                .foregroundColor(.accentColor)
                            Text(L10n.isEnglish ? "WORKOUT NAME" : "НАЗВАНИЕ ТРЕНИРОВКИ")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                        }
                        
                        HStack {
                            TextField(L10n.isEnglish ? "e.g., WA 720 Qualifier, 18m Tuning..." : "Например: WA 720 Пристрелка, 18м Зал...", text: $title)
                                .font(.headline)
                                .submitLabel(.done)
                            
                            if !title.isEmpty {
                                Button(action: { title = "" }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary.opacity(0.6))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(10)
                        .background(Color(uiColor: .tertiarySystemFill))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .padding(.vertical, 4)
                }
                
                // 3. Location / Venue Selection
                Section(L10n.isEnglish ? "Location & Range" : "Локация / Стрельбище") {
                    if locations.isEmpty {
                        Button(action: { showingAddLocationSheet = true }) {
                            Label(L10n.isEnglish ? "Add shooting range" : "Добавить тир / стрельбище", systemImage: "mappin.and.ellipse")
                                .font(.subheadline.bold())
                        }
                    } else {
                        Picker(L10n.location, selection: $selectedLocationId) {
                            Text(L10n.isEnglish ? "Select a location..." : "Выберите локацию...").tag(nil as UUID?)
                            ForEach(locations) { loc in
                                Text("\(loc.name) • \(loc.venueType.displayName)\(locationDistanceText(for: loc))")
                                    .tag(loc.id as UUID?)
                            }
                        }
                        .onChange(of: selectedLocationId) { _, newId in
                            guard roundType == .customPractice,
                                  let chosenId = newId,
                                  let chosen = locations.first(where: { $0.id == chosenId }) else { return }
                            applyLocationPreset(chosen)
                        }
                    }
                }
                
                // 4. Equipment Selection + Live Predicted Sight Mark
                Section(L10n.isEnglish ? "Workout Equipment" : "Инвентарь для тренировки") {
                    if bows.isEmpty {
                        Button(action: { showingAddBowSheet = true }) {
                            Label(L10n.isEnglish ? "Create Bow" : "Создать лук", systemImage: "plus.circle.fill")
                                .font(.subheadline.bold())
                        }
                    } else {
                        Picker(L10n.bow, selection: $selectedBowId) {
                            Text(L10n.isEnglish ? "Select bow..." : "Выберите лук...").tag(nil as UUID?)
                            ForEach(bows) { b in
                                Text(b.isDefault ? "★ \(b.name) (\(b.division.displayName))" : "\(b.name) (\(b.division.displayName))")
                                    .tag(b.id as UUID?)
                            }
                        }
                        .onChange(of: selectedBowId) { _, newId in
                            if let chosen = bows.first(where: { $0.id == newId }) {
                                division = chosen.division
                                if roundType == .customPractice {
                                    let rec = TargetFace.recommendedSetup(for: chosen.division, isIndoor: isIndoor, currentDistance: distanceMeters)
                                    distanceMeters = rec.distance
                                    targetFace = rec.face
                                    arrowsPerEnd = rec.arrowsPerEnd
                                }
                            }
                        }

                        if let chosenBow = bows.first(where: { $0.id == selectedBowId }),
                           let estMark = chosenBow.estimatedMark(for: distanceMeters) {
                            HStack {
                                Image(systemName: "scope")
                                    .foregroundColor(.orange)
                                Text(L10n.tr("Прицельная метка на \(Int(distanceMeters))м:", "Sight mark for \(Int(distanceMeters))m:"))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(String(format: "%.2f", estMark))
                                    .font(.system(size: 14, weight: .black, design: .monospaced))
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                    
                    if arrowSets.isEmpty {
                        Button(action: { showingAddArrowSheet = true }) {
                            Label(L10n.isEnglish ? "Create arrow set" : "Создать комплект стрел", systemImage: "plus.circle.fill")
                                .font(.subheadline.bold())
                        }
                    } else {
                        Picker(L10n.arrows, selection: $selectedArrowSetId) {
                            Text(L10n.isEnglish ? "Select arrows..." : "Выберите стрелы...").tag(nil as UUID?)
                            ForEach(arrowSets) { a in
                                Text(a.isDefault ? "★ \(a.name) (Ø \(String(format: "%.1f", a.diameterMm))mm)" : "\(a.name) (Ø \(String(format: "%.1f", a.diameterMm))mm)")
                                    .tag(a.id as UUID?)
                            }
                        }
                    }
                }
                
                // 5. Shooting Parameters
                Section(L10n.isEnglish ? "Shooting Parameters" : "Параметры стрельбы") {
                    HStack {
                        Text(L10n.division)
                        Spacer()
                        Text(division.displayName)
                            .font(.subheadline.bold())
                            .foregroundColor(.secondary)
                    }
                    
                    Toggle(L10n.tr("Стрельба в зале (Indoor)", "Indoor Shooting"), isOn: $isIndoor)
                        .disabled(roundType != .customPractice)
                        .onChange(of: isIndoor) { _, newValue in
                            guard roundType == .customPractice else { return }
                            let rec = TargetFace.recommendedSetup(for: division, isIndoor: newValue)
                            distanceMeters = rec.distance
                            targetFace = rec.face
                            arrowsPerEnd = rec.arrowsPerEnd
                        }
                    
                    let availableTargetFaces = isIndoor ? TargetFace.indoorFaces : TargetFace.outdoorFaces
                    Picker(L10n.targetFace, selection: $targetFace) {
                        ForEach(availableTargetFaces, id: \.self) { face in
                            Text(face.displayName).tag(face)
                        }
                    }
                    .onChange(of: targetFace) { _, newFace in
                        if newFace.isMultiSpot && arrowsPerEnd > 3 {
                            arrowsPerEnd = 3
                        }
                        if newFace == .waField {
                            scoringRuleset = .waField
                        }
                    }

                    if isIndoor {
                        Toggle(L10n.tr("Тренерский учет Inner-10 (X) в зале", "Track Inner-10 (X) in Indoor"), isOn: $trackInnerXInIndoor)
                            .font(.subheadline)
                    }
                }
                
                // 6. Distance & Arrows per End
                Section(L10n.isEnglish ? "Distance & Arrows per End" : "Дистанция и стрелы в серии") {
                    if isIndoor {
                        Picker(L10n.distance, selection: $distanceMeters) {
                            Text("18m").tag(18.0)
                            Text("25m").tag(25.0)
                        }
                        .pickerStyle(.segmented)
                        .disabled(roundType != .customPractice)
                        .onChange(of: distanceMeters) { _, newDist in
                            guard roundType == .customPractice else { return }
                            if abs(newDist - 25.0) < 0.5 && (targetFace == .wa40_triple_vertical || targetFace == .wa40_single) {
                                targetFace = .wa60_triple_vertical
                            } else if abs(newDist - 18.0) < 0.5 && (targetFace == .wa60_triple_vertical || targetFace == .wa60) {
                                targetFace = .wa40_triple_vertical
                            }
                        }
                    } else {
                        Picker(L10n.distance, selection: $distanceMeters) {
                            Text("30m").tag(30.0)
                            Text("40m").tag(40.0)
                            Text("50m").tag(50.0)
                            Text("60m").tag(60.0)
                            Text("70m").tag(70.0)
                            Text("90m").tag(90.0)
                        }
                        .pickerStyle(.segmented)
                        .disabled(roundType != .customPractice)
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.arrowsPerEnd)
                            Spacer()
                            Text("\(arrowsPerEnd) \(L10n.arrows.lowercased())")
                                .foregroundColor(.secondary)
                        }
                        if targetFace.isMultiSpot {
                            Picker(L10n.arrowsPerEnd, selection: $arrowsPerEnd) {
                                Text("1").tag(1)
                                Text("3").tag(3)
                            }
                            .pickerStyle(.segmented)
                            .disabled(roundType != .customPractice)
                        } else {
                            Picker(L10n.arrowsPerEnd, selection: $arrowsPerEnd) {
                                Text("1").tag(1)
                                Text("3").tag(3)
                                Text("6").tag(6)
                            }
                            .pickerStyle(.segmented)
                            .disabled(roundType != .customPractice)
                        }
                    }
                    .padding(.vertical, 2)
                }
                
                Section(L10n.isEnglish ? "Conditions & Notes" : "Условия и заметки") {
                    if !isIndoor {
                        TextField(L10n.isEnglish ? "Weather (wind, light, temp)" : "Погода (ветер, освещение, t°)", text: $weatherConditions)
                    }
                    TextField(L10n.isEnglish ? "Workout Notes" : "Заметки к тренировке", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle(L10n.newWorkout)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.isEnglish ? "Start" : "Начать") {
                        createSession()
                    }
                    .bold()
                    .disabled(!isReadyToCreate)
                }
            }
            .sheet(isPresented: $showingAddBowSheet) {
                AddBowSheet { newBow in
                    selectedBowId = newBow.id
                    division = newBow.division
                }
            }
            .sheet(isPresented: $showingAddArrowSheet) {
                AddArrowSetSheet { newArrows in
                    selectedArrowSetId = newArrows.id
                }
            }
            .sheet(isPresented: $showingAddLocationSheet) {
                AddLocationSheet()
            }
            .onAppear {
                setupDefaults()
            }
            .onDisappear {
                locationManager.stopUpdating()
            }
        }
    }

    private func applyRoundPreset(_ newRound: RoundType) {
        guard newRound != .customPractice else { return }
        isIndoor = newRound.isIndoor
        distanceMeters = newRound.initialDistanceMeters
        targetFace = newRound.defaultTargetFace
        arrowsPerEnd = newRound.arrowsPerEnd
        scoringRuleset = newRound.defaultRuleset
        if title == L10n.workout || RoundType.allCases.contains(where: { $0.displayName == title }) {
            title = newRound.displayName
        }
    }
    
    private func locationDistanceText(for loc: ArcheryLocation) -> String {
        guard let userLoc = locationManager.userLocation else { return "" }
        let d = loc.distanceFrom(userCoordinate: userLoc.coordinate)
        return d < 1000 ? " (\(Int(d))m)" : String(format: " (%.1fkm)", d / 1000.0)
    }
    
    private func requirementBadge(title: String, isSatisfied: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: isSatisfied ? "checkmark.circle.fill" : "circle")
                .foregroundColor(isSatisfied ? .green : .secondary)
            Text(title)
                .font(.caption2.bold())
                .foregroundColor(isSatisfied ? .primary : .secondary)
        }
    }

    private func applyLocationPreset(_ loc: ArcheryLocation) {
        isIndoor = (loc.venueType == .indoor)
        let rec = TargetFace.recommendedSetup(for: division, isIndoor: isIndoor)
        distanceMeters = rec.distance
        targetFace = rec.face
        arrowsPerEnd = rec.arrowsPerEnd
    }
    
    private func setupDefaults() {
        locationManager.startUpdating()
        
        if let defaultBow = bows.first(where: { $0.isDefault }) ?? bows.first {
            selectedBowId = defaultBow.id
            division = defaultBow.division
        }
        if let defaultArrow = arrowSets.first(where: { $0.isDefault }) ?? arrowSets.first {
            selectedArrowSetId = defaultArrow.id
        }
        
        if let nearest = locationManager.findNearestLocation(from: locations), nearest.distanceMeters < 2500 {
            selectedLocationId = nearest.location.id
            applyLocationPreset(nearest.location)
        } else if let fav = locations.first(where: { $0.isFavorite }) ?? locations.first {
            selectedLocationId = fav.id
            applyLocationPreset(fav)
        } else {
            let rec = TargetFace.recommendedSetup(for: division, isIndoor: isIndoor)
            distanceMeters = rec.distance
            targetFace = rec.face
            arrowsPerEnd = rec.arrowsPerEnd
        }
    }

    private func seedDefaultEquipmentAndStart() {
        if selectedBowId == nil {
            if let existing = bows.first {
                selectedBowId = existing.id
                division = existing.division
            } else {
                let defBow = BowEquipment(name: L10n.tr("Основной лук", "Primary Bow"), division: .recurve, drawWeightLbs: 36.0, isDefault: true)
                modelContext.insert(defBow)
                selectedBowId = defBow.id
                division = defBow.division
            }
        }
        if selectedArrowSetId == nil {
            if let existing = arrowSets.first {
                selectedArrowSetId = existing.id
            } else {
                let defArr = ArrowSet(name: L10n.tr("Карбон 5.5мм", "Carbon 5.5mm"), spine: 600, diameterMm: 5.5, isDefault: true)
                modelContext.insert(defArr)
                selectedArrowSetId = defArr.id
            }
        }
        if selectedLocationId == nil {
            if let existing = locations.first {
                selectedLocationId = existing.id
            } else {
                let defLoc = ArcheryLocation(
                    name: isIndoor ? L10n.tr("Стрелковый тир", "Indoor Range") : L10n.tr("Открытое поле", "Outdoor Field"),
                    venueType: isIndoor ? .indoor : .outdoor,
                    latitude: locationManager.userLocation?.coordinate.latitude ?? 55.7558,
                    longitude: locationManager.userLocation?.coordinate.longitude ?? 37.6173,
                    isFavorite: true
                )
                modelContext.insert(defLoc)
                selectedLocationId = defLoc.id
            }
        }
        try? modelContext.save()
        createSession()
    }
    
    private func createSession() {
        guard isReadyToCreate,
              let chosenBow = bows.first(where: { $0.id == selectedBowId }),
              let chosenArrowSet = arrowSets.first(where: { $0.id == selectedArrowSetId }),
              let chosenLocation = locations.first(where: { $0.id == selectedLocationId }) else {
            return
        }
        
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle: String
        if trimmedTitle.isEmpty || trimmedTitle == "Тренировка" || trimmedTitle == "Workout" {
            let formatter = DateFormatter()
            formatter.locale = Locale.current
            formatter.dateFormat = "dd.MM.yyyy HH:mm"
            finalTitle = "\(roundType == .customPractice ? L10n.workout : roundType.displayName) \(formatter.string(from: Date()))"
        } else {
            finalTitle = trimmedTitle
        }
        
        let session = TrainingSession(
            title: finalTitle,
            notes: notes,
            division: division,
            targetFace: targetFace,
            roundType: roundType,
            scoringRuleset: scoringRuleset,
            trackInnerXInIndoor: trackInnerXInIndoor,
            distanceMeters: distanceMeters,
            isIndoor: isIndoor,
            arrowsPerEnd: arrowsPerEnd,
            weatherConditions: weatherConditions.isEmpty ? nil : weatherConditions,
            bow: chosenBow,
            arrowSet: chosenArrowSet,
            location: chosenLocation
        )
        
        let initialEnd = SessionEnd(endNumber: 1, session: session)
        if session.ends == nil { session.ends = [] }
        session.ends?.append(initialEnd)
        
        modelContext.insert(session)
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
        onSessionCreated?(session)
        dismiss()
    }
}
