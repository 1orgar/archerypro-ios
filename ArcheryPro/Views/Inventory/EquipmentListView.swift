import SwiftUI
import SwiftData
import ArcheryCore

// MARK: - Beautiful Equipment Type Icons
public struct BowDivisionIconView: View {
    public let division: BowDivision
    public var size: CGFloat = 44
    
    public init(division: BowDivision, size: CGFloat = 44) {
        self.division = division
        self.size = size
    }
    
    private var iconConfig: (symbol: String, gradient: [Color], strokeColor: Color, tint: Color) {
        switch division {
        case .recurve:
            return (
                "figure.archery",
                [Color.blue.opacity(0.22), Color.cyan.opacity(0.12)],
                Color.cyan.opacity(0.4),
                Color.cyan
            )
        case .compound:
            return (
                "gearshape.2.fill",
                [Color.orange.opacity(0.25), Color.yellow.opacity(0.12)],
                Color.orange.opacity(0.4),
                Color.orange
            )
        case .barebow:
            return (
                "circle.dashed",
                [Color.purple.opacity(0.22), Color.indigo.opacity(0.12)],
                Color.purple.opacity(0.4),
                Color.purple
            )
        case .longbow:
            return (
                "leaf.fill",
                [Color.brown.opacity(0.25), Color.green.opacity(0.12)],
                Color.brown.opacity(0.4),
                Color(red: 0.78, green: 0.55, blue: 0.35)
            )
        }
    }
    
    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: iconConfig.gradient,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .stroke(iconConfig.strokeColor, lineWidth: 1)
                )
            
            Image(systemName: iconConfig.symbol)
                .font(.system(size: size * 0.44, weight: .bold))
                .foregroundColor(iconConfig.tint)
        }
    }
}

public struct ArrowSetIconView: View {
    public var size: CGFloat = 44
    
    public init(size: CGFloat = 44) {
        self.size = size
    }
    
    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.orange.opacity(0.22), Color.red.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .stroke(Color.orange.opacity(0.4), lineWidth: 1)
                )
            
            Image(systemName: "arrow.up.right")
                .font(.system(size: size * 0.44, weight: .bold))
                .foregroundColor(.orange)
        }
    }
}

public struct EquipmentListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \BowEquipment.createdAt, order: .reverse) private var bows: [BowEquipment]
    @Query(sort: \ArrowSet.createdAt, order: .reverse) private var arrowSets: [ArrowSet]
    @Query private var allSessions: [TrainingSession]
    
    @State private var selectedSection: InventorySection = .bows
    @State private var showingAddBowSheet = false
    @State private var showingAddArrowSheet = false
    @State private var selectedBowForDetail: BowEquipment?
    @State private var selectedArrowSetForDetail: ArrowSet?
    @State private var bowToEdit: BowEquipment?
    @State private var arrowSetToEdit: ArrowSet?
    @State private var blockedDeletionItemName: String? = nil
    
    public enum InventorySection: String, CaseIterable, Identifiable {
        case bows = "bows"
        case arrows = "arrows"
        
        public var id: String { rawValue }
        
        public var displayName: String {
            if L10n.isEnglish {
                switch self {
                case .bows: return "Bows"
                case .arrows: return "Arrows"
                }
            } else {
                switch self {
                case .bows: return "Луки"
                case .arrows: return "Стрелы"
                }
            }
        }
    }
    
    public init() {}
    
    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Section Picker
                Picker(L10n.isEnglish ? "Category" : "Категория", selection: $selectedSection) {
                    ForEach(InventorySection.allCases) { sec in
                        Text(sec.displayName).tag(sec)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)
                
                List {
                    if selectedSection == .bows {
                        bowsSection
                    } else {
                        arrowsSection
                    }
                }
            }
            .navigationTitle(L10n.isEnglish ? "My Equipment" : "Мой инвентарь")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        if selectedSection == .bows {
                            showingAddBowSheet = true
                        } else {
                            showingAddArrowSheet = true
                        }
                    }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddBowSheet) {
                AddBowSheet()
            }
            .sheet(isPresented: $showingAddArrowSheet) {
                AddArrowSetSheet()
            }
            .sheet(item: $selectedBowForDetail) { bow in
                BowDetailSheet(bow: bow)
            }
            .sheet(item: $selectedArrowSetForDetail) { arrows in
                ArrowSetDetailSheet(arrowSet: arrows)
            }
            .sheet(item: $bowToEdit) { bow in
                EditBowSheet(bow: bow)
            }
            .sheet(item: $arrowSetToEdit) { arrows in
                EditArrowSetSheet(arrowSet: arrows)
            }
            .alert(
                L10n.cannotDeleteActiveEquipmentTitle,
                isPresented: Binding(
                    get: { blockedDeletionItemName != nil },
                    set: { if !$0 { blockedDeletionItemName = nil } }
                )
            ) {
                Button("OK", role: .cancel) { blockedDeletionItemName = nil }
            } message: {
                Text("\(blockedDeletionItemName ?? ""): \(L10n.cannotDeleteActiveEquipmentMsg)")
            }
        }
    }
    
    // MARK: - Bows Section
    @ViewBuilder
    private var bowsSection: some View {
        if bows.isEmpty {
            VStack(alignment: .center, spacing: 12) {
                Image(systemName: "circle.circle")
                    .font(.system(size: 44))
                    .foregroundColor(.secondary)
                Text(L10n.isEnglish ? "No bows added" : "Нет добавленных луков")
                    .font(.headline)
                Text(L10n.isEnglish ? "Add your bow with draw weight and length to attach to workouts." : "Добавьте ваш лук с параметрами силы и длины, чтобы привязывать его к тренировкам.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                
                Button(action: { showingAddBowSheet = true }) {
                    Label(L10n.isEnglish ? "Add Bow" : "Добавить лук", systemImage: "plus")
                        .font(.subheadline.bold())
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        } else {
            ForEach(bows) { bow in
                bowRow(bow: bow)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedBowForDetail = bow
                    }
                    .swipeActions(edge: .leading) {
                        Button {
                            setDefaultBow(bow)
                        } label: {
                            Label(L10n.isEnglish ? "Default" : "По умолчанию", systemImage: "star.fill")
                        }
                        .tint(.orange)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            deleteBow(bow)
                        } label: {
                            Label(L10n.delete, systemImage: "trash")
                        }
                        
                        Button {
                            bowToEdit = bow
                        } label: {
                            Label(L10n.isEnglish ? "Edit" : "Изменить", systemImage: "pencil")
                        }
                        .tint(.blue)
                    }
            }
            .onDelete(perform: deleteBows)
        }
    }
    
    private func bowRow(bow: BowEquipment) -> some View {
        let bowSessions = allSessions.filter { $0.bow?.id == bow.id && ($0.isSessionCompleted || $0.isSessionArchived) }
        let totalArrows = bowSessions.reduce(0) { $0 + $1.totalArrowsCount }
        let bestScore = bowSessions.map { $0.totalScore }.max() ?? 0
        let avgScore = bowSessions.isEmpty ? 0.0 : bowSessions.map { $0.averageArrowScore }.reduce(0, +) / Double(bowSessions.count)
        
        return HStack(spacing: 12) {
            // Icon
            BowDivisionIconView(division: bow.division, size: 44)
            
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(bow.name)
                        .font(.headline)
                    if bow.isDefault {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
                
                HStack(spacing: 6) {
                    Text(bow.division.displayName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if bow.drawWeightLbs > 0 {
                        Text("• \(String(format: "%.1f", bow.drawWeightLbs)) lbs")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    if (bow.division == .recurve || bow.division == .compound) && !bow.sightMarksList.isEmpty {
                        Text("• \(bow.sightMarksList.count) \(L10n.isEnglish ? "marks" : "мет.")")
                            .font(.caption2.bold())
                            .foregroundColor(.accentColor)
                    }
                }
                
                if !bow.notes.isEmpty {
                    Text(bow.notes)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            // Stats
            VStack(alignment: .trailing, spacing: 2) {
                Text(bowSessions.count > 0 ? "\(totalArrows) \(L10n.isEnglish ? "shots" : "выстр.")" : (L10n.isEnglish ? "0 sessions" : "0 трен."))
                    .font(.caption.bold())
                    .foregroundColor(.primary)
                
                if bowSessions.count > 0 {
                    Text("\(L10n.isEnglish ? "Avg" : "Ср"): \(String(format: "%.1f", avgScore))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text("\(L10n.isEnglish ? "Record" : "Рекорд"): \(bestScore)")
                        .font(.caption2)
                        .foregroundColor(.orange)
                } else {
                    Text(L10n.isEnglish ? "0 shots" : "0 выстрелов")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
    
    // MARK: - Arrows Section
    @ViewBuilder
    private var arrowsSection: some View {
        if arrowSets.isEmpty {
            VStack(alignment: .center, spacing: 12) {
                Image(systemName: "arrow.up.right.circle")
                    .font(.system(size: 44))
                    .foregroundColor(.secondary)
                Text(L10n.isEnglish ? "No arrow sets added" : "Нет добавленных комплектов стрел")
                    .font(.headline)
                Text(L10n.isEnglish ? "Add your arrows with spine, length and points to attach to workouts." : "Добавьте ваши стрелы с параметрами жесткости (Spine), длины и наконечников.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                
                Button(action: { showingAddArrowSheet = true }) {
                    Label(L10n.isEnglish ? "Add Arrows" : "Добавить стрелы", systemImage: "plus")
                        .font(.subheadline.bold())
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        } else {
            ForEach(arrowSets) { arrows in
                arrowSetRow(arrows: arrows)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedArrowSetForDetail = arrows
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        Button {
                            setDefaultArrows(arrows)
                        } label: {
                            Label(L10n.isEnglish ? "Default" : "По умолчанию", systemImage: "star.fill")
                        }
                        .tint(.orange)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            deleteArrowSet(arrows)
                        } label: {
                            Label(L10n.delete, systemImage: "trash")
                        }
                        
                        Button {
                            arrowSetToEdit = arrows
                        } label: {
                            Label(L10n.isEnglish ? "Edit" : "Изменить", systemImage: "pencil")
                        }
                        .tint(.blue)
                    }
            }
            .onDelete(perform: deleteArrows)
        }
    }
    
    private func arrowSetRow(arrows: ArrowSet) -> some View {
        let arrowSessions = allSessions.filter { $0.arrowSet?.id == arrows.id && ($0.isSessionCompleted || $0.isSessionArchived) }
        let totalArrows = arrowSessions.reduce(0) { $0 + $1.totalArrowsCount }
        let bestScore = arrowSessions.map { $0.totalScore }.max() ?? 0
        let avgScore = arrowSessions.isEmpty ? 0.0 : arrowSessions.map { $0.averageArrowScore }.reduce(0, +) / Double(arrowSessions.count)
        
        return HStack(spacing: 12) {
            // Icon
            ArrowSetIconView(size: 44)
            
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(arrows.name)
                        .font(.headline)
                    if arrows.isDefault {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
                
                HStack(spacing: 6) {
                    if let spine = arrows.spine {
                        Text("Spine \(spine)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    if arrows.quantity > 0 {
                        Text("• \(arrows.quantity) \(L10n.isEnglish ? "pcs" : "шт.")")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    if let length = arrows.lengthInches {
                        Text("• \(String(format: "%.1f\"", length))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    if arrows.diameterMm > 0 {
                        Text("• Ø \(String(format: "%.1f", arrows.diameterMm))\(L10n.isEnglish ? "mm" : "мм")")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                if !arrows.notes.isEmpty {
                    Text(arrows.notes)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            // Stats
            VStack(alignment: .trailing, spacing: 2) {
                Text(arrowSessions.count > 0 ? "\(totalArrows) \(L10n.isEnglish ? "shots" : "выстр.")" : (L10n.isEnglish ? "0 sessions" : "0 трен."))
                    .font(.caption.bold())
                    .foregroundColor(.primary)
                
                if arrowSessions.count > 0 {
                    Text("\(L10n.isEnglish ? "Avg" : "Ср"): \(String(format: "%.1f", avgScore))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text("\(L10n.isEnglish ? "Record" : "Рекорд"): \(bestScore)")
                        .font(.caption2)
                        .foregroundColor(.orange)
                } else {
                    Text(L10n.isEnglish ? "0 shots" : "0 выстрелов")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
    
    // MARK: - Actions
    private func isBowUsedInActiveWorkout(_ bow: BowEquipment) -> Bool {
        allSessions.contains { !$0.isSessionCompleted && !$0.isSessionArchived && $0.bow?.id == bow.id }
    }
    
    private func isArrowSetUsedInActiveWorkout(_ arrows: ArrowSet) -> Bool {
        allSessions.contains { !$0.isSessionCompleted && !$0.isSessionArchived && $0.arrowSet?.id == arrows.id }
    }
    
    private func setDefaultBow(_ bow: BowEquipment) {
        for b in bows { b.isDefault = false }
        bow.isDefault = true
    }
    
    private func setDefaultArrows(_ arrows: ArrowSet) {
        for a in arrowSets { a.isDefault = false }
        arrows.isDefault = true
    }
    
    private func deleteBow(_ bow: BowEquipment) {
        if isBowUsedInActiveWorkout(bow) {
            blockedDeletionItemName = bow.name
            return
        }
        for s in allSessions where s.bow?.id == bow.id {
            if s.bowNameSnapshot == nil { s.bowNameSnapshot = bow.name }
            s.bow = nil
        }
        modelContext.delete(bow)
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func deleteArrowSet(_ arrows: ArrowSet) {
        if isArrowSetUsedInActiveWorkout(arrows) {
            blockedDeletionItemName = arrows.name
            return
        }
        for s in allSessions where s.arrowSet?.id == arrows.id {
            if s.arrowSetNameSnapshot == nil { s.arrowSetNameSnapshot = arrows.name }
            s.arrowSet = nil
        }
        modelContext.delete(arrows)
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func deleteBows(offsets: IndexSet) {
        for index in offsets {
            let bow = bows[index]
            if isBowUsedInActiveWorkout(bow) {
                blockedDeletionItemName = bow.name
                continue
            }
            for s in allSessions where s.bow?.id == bow.id {
                if s.bowNameSnapshot == nil { s.bowNameSnapshot = bow.name }
                s.bow = nil
            }
            modelContext.delete(bow)
        }
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
    
    private func deleteArrows(offsets: IndexSet) {
        for index in offsets {
            let arrows = arrowSets[index]
            if isArrowSetUsedInActiveWorkout(arrows) {
                blockedDeletionItemName = arrows.name
                continue
            }
            for s in allSessions where s.arrowSet?.id == arrows.id {
                if s.arrowSetNameSnapshot == nil { s.arrowSetNameSnapshot = arrows.name }
                s.arrowSet = nil
            }
            modelContext.delete(arrows)
        }
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
}

// MARK: - Add Bow Sheet
public struct AddBowSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var bows: [BowEquipment]
    
    @State private var name: String = ""
    @State private var division: BowDivision = .recurve
    @State private var drawWeightLbs: Double = 38.0
    @State private var bowLengthInches: Double = 68.0
    @State private var riserModel: String = ""
    @State private var limbsModel: String = ""
    @State private var sightModel: String = ""
    @State private var stabilizerModel: String = ""
    @State private var notes: String = ""
    @State private var isDefault: Bool = false
    
    public var onCreated: ((BowEquipment) -> Void)?
    
    public init(onCreated: ((BowEquipment) -> Void)? = nil) {
        self.onCreated = onCreated
    }
    
    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.isEnglish ? "General" : "Основное") {
                    TextField(L10n.isEnglish ? "Name (e.g. Hoyt Formula Xi)" : "Название (напр. Hoyt Formula Xi)", text: $name)
                    
                    Picker(L10n.isEnglish ? "Division (World Archery)" : "Дивизион (World Archery)", selection: $division) {
                        ForEach(BowDivision.allCases, id: \.self) { div in
                            Text(div.displayName).tag(div)
                        }
                    }
                    
                    HStack {
                        Text(L10n.isEnglish ? "Draw Weight" : "Сила натяжения (Draw Weight)")
                        Spacer()
                        Text("\(String(format: "%.1f", drawWeightLbs)) lbs")
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $drawWeightLbs, in: 15...70, step: 0.5)
                    
                    if division != .compound {
                        HStack {
                            Text(L10n.isEnglish ? "Bow Length" : "Длина лука (Bow Length)")
                            Spacer()
                            Text("\(Int(bowLengthInches))\"")
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $bowLengthInches, in: 48...74, step: 1.0)
                    }
                    
                    Toggle(L10n.isEnglish ? "Set as default bow" : "Основной лук по умолчанию", isOn: $isDefault)
                }
                
                if division == .recurve {
                    Section(L10n.isEnglish ? "Recurve Components" : "Компоненты классического лука") {
                        TextField(L10n.isEnglish ? "Riser model" : "Модель рукоятки (Riser)", text: $riserModel)
                        TextField(L10n.isEnglish ? "Limbs model" : "Модель плеч (Limbs)", text: $limbsModel)
                        TextField(L10n.isEnglish ? "Sight" : "Прицел (Sight)", text: $sightModel)
                        TextField(L10n.isEnglish ? "Stabilizer system" : "Система стабилизации", text: $stabilizerModel)
                    }
                } else if division == .compound {
                    Section(L10n.isEnglish ? "Compound Equipment" : "Оснащение блочного лука") {
                        TextField(L10n.isEnglish ? "Sight & Scope" : "Прицел и скоп (Sight & Scope)", text: $sightModel)
                        TextField(L10n.isEnglish ? "Stabilizers" : "Стабилизаторы (Stabilizers)", text: $stabilizerModel)
                    }
                } else if division == .barebow {
                    Section(L10n.isEnglish ? "Barebow Components" : "Компоненты Barebow") {
                        TextField(L10n.isEnglish ? "Riser model" : "Модель рукоятки (Riser)", text: $riserModel)
                        TextField(L10n.isEnglish ? "Limbs model" : "Модель плеч (Limbs)", text: $limbsModel)
                        TextField(L10n.isEnglish ? "Riser weights" : "Грузы рукоятки (Weights)", text: $stabilizerModel)
                    }
                }
                
                Section(L10n.isEnglish ? "Notes & Tuning" : "Заметки и настройки") {
                    TextField(L10n.isEnglish ? "Brace height, tiller, clicker, plunger..." : "База (brace height), тиллер, кликер, плунжер...", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(L10n.isEnglish ? "New Bow" : "Новый лук")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.save) {
                        let shouldBeDefault = isDefault || bows.isEmpty
                        if shouldBeDefault {
                            for b in bows { b.isDefault = false }
                        }
                        
                        let defaultName = L10n.isEnglish ? "\(division.displayName) Bow" : "\(division.displayName) лук"
                        let bow = BowEquipment(
                            name: name.isEmpty ? defaultName : name,
                            division: division,
                            drawWeightLbs: drawWeightLbs,
                            bowLengthInches: division != .compound ? bowLengthInches : nil,
                            riserModel: !riserModel.isEmpty ? riserModel : nil,
                            limbsModel: !limbsModel.isEmpty ? limbsModel : nil,
                            sightModel: !sightModel.isEmpty ? sightModel : nil,
                            stabilizerModel: !stabilizerModel.isEmpty ? stabilizerModel : nil,
                            notes: notes,
                            isDefault: shouldBeDefault
                        )
                        modelContext.insert(bow)
                        try? modelContext.save()
                        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                        onCreated?(bow)
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }
}

// MARK: - Edit Bow Sheet
public struct EditBowSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allSessions: [TrainingSession]
    @Bindable public var bow: BowEquipment
    @State private var showingDeleteAlert = false
    @State private var showingBlockedDeleteAlert = false
    
    private var isBowInActiveWorkout: Bool {
        allSessions.contains { !$0.isSessionCompleted && !$0.isSessionArchived && $0.bow?.id == bow.id }
    }
    
    public init(bow: BowEquipment) {
        self.bow = bow
    }
    
    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.isEnglish ? "General" : "Основное") {
                    TextField(L10n.isEnglish ? "Name" : "Название", text: $bow.name)
                    
                    Picker(L10n.isEnglish ? "Division (World Archery)" : "Дивизион (World Archery)", selection: $bow.division) {
                        ForEach(BowDivision.allCases, id: \.self) { div in
                            Text(div.displayName).tag(div)
                        }
                    }
                    
                    HStack {
                        Text(L10n.isEnglish ? "Draw Weight" : "Сила натяжения")
                        Spacer()
                        TextField("38.0", value: $bow.drawWeightLbs, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 60)
                        Text("lbs")
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $bow.drawWeightLbs, in: 15...70, step: 0.5)
                    
                    if bow.division != .compound {
                        HStack {
                            Text(L10n.isEnglish ? "Bow Length" : "Длина лука")
                            Spacer()
                            Text("\(Int(bow.bowLengthInches ?? 68.0))\"")
                                .foregroundColor(.secondary)
                        }
                        Slider(value: Binding(
                            get: { bow.bowLengthInches ?? 68.0 },
                            set: { bow.bowLengthInches = $0 }
                        ), in: 48...74, step: 1.0)
                    }
                    
                    Toggle(L10n.isEnglish ? "Set as default bow" : "Основной лук по умолчанию", isOn: $bow.isDefault)
                }
                
                // Division Components
                if bow.division == .recurve {
                    Section(L10n.isEnglish ? "Recurve Components" : "Компоненты классического лука") {
                        TextField(L10n.isEnglish ? "Riser model" : "Модель рукоятки (Riser)", text: Binding(
                            get: { bow.riserModel ?? "" },
                            set: { bow.riserModel = $0.isEmpty ? nil : $0 }
                        ))
                        TextField(L10n.isEnglish ? "Limbs model" : "Модель плеч (Limbs)", text: Binding(
                            get: { bow.limbsModel ?? "" },
                            set: { bow.limbsModel = $0.isEmpty ? nil : $0 }
                        ))
                        TextField(L10n.isEnglish ? "Sight" : "Прицел (Sight)", text: Binding(
                            get: { bow.sightModel ?? "" },
                            set: { bow.sightModel = $0.isEmpty ? nil : $0 }
                        ))
                        TextField(L10n.isEnglish ? "Stabilizer system" : "Система стабилизации", text: Binding(
                            get: { bow.stabilizerModel ?? "" },
                            set: { bow.stabilizerModel = $0.isEmpty ? nil : $0 }
                        ))
                    }
                } else if bow.division == .compound {
                    Section(L10n.isEnglish ? "Compound Equipment" : "Оснащение блочного лука") {
                        TextField(L10n.isEnglish ? "Sight & Scope" : "Прицел и скоп (Sight & Scope)", text: Binding(
                            get: { bow.sightModel ?? "" },
                            set: { bow.sightModel = $0.isEmpty ? nil : $0 }
                        ))
                        TextField(L10n.isEnglish ? "Stabilizers" : "Стабилизаторы (Stabilizers)", text: Binding(
                            get: { bow.stabilizerModel ?? "" },
                            set: { bow.stabilizerModel = $0.isEmpty ? nil : $0 }
                        ))
                    }
                } else if bow.division == .barebow {
                    Section(L10n.isEnglish ? "Barebow Components" : "Компоненты Barebow") {
                        TextField(L10n.isEnglish ? "Riser model" : "Модель рукоятки (Riser)", text: Binding(
                            get: { bow.riserModel ?? "" },
                            set: { bow.riserModel = $0.isEmpty ? nil : $0 }
                        ))
                        TextField(L10n.isEnglish ? "Limbs model" : "Модель плеч (Limbs)", text: Binding(
                            get: { bow.limbsModel ?? "" },
                            set: { bow.limbsModel = $0.isEmpty ? nil : $0 }
                        ))
                        TextField(L10n.isEnglish ? "Riser weights" : "Грузы рукоятки (Weights)", text: Binding(
                            get: { bow.stabilizerModel ?? "" },
                            set: { bow.stabilizerModel = $0.isEmpty ? nil : $0 }
                        ))
                    }
                }
                
                // Calibration Status & Visual Waveform Section
                Section(L10n.isEnglish ? "Apple Watch Biomechanics Sensors" : "Калибровка датчиков Apple Watch") {
                    NavigationLink(destination: BowCalibrationEditorView(bow: bow)) {
                        HStack {
                            Image(systemName: "waveform.path.ecg")
                                .foregroundColor(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.isEnglish ? "Motion Calibration & Waveforms" : "Калибровка и графики выстрела")
                                    .font(.body)
                                Text(String(format: L10n.isEnglish ? "Threshold: %.1f G • Tolerance: ±%d%%" : "Порог: %.1f G • Допуск: ±%d%%", bow.recoilThresholdG, Int(bow.calibrationTolerancePercent)))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if bow.calibration != nil {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundColor(.green)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    
                    if let cal = bow.calibration {
                        VStack(alignment: .leading, spacing: 6) {
                            // Signature Data
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(L10n.isEnglish ? "Recoil Peak" : "Пик отдачи")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                    Text(String(format: "%.1f G", cal.avgRecoilG))
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundColor(.orange)
                                }
                                
                                Spacer()
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(L10n.isEnglish ? "Tolerance" : "Допуск")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                    Text(String(format: "%.1f – %.1f G", cal.effectiveMinG, cal.effectiveMaxG))
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundColor(.green)
                                }
                                
                                Spacer()
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(L10n.isEnglish ? "Rotation" : "Вращение")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                    Text(String(format: "%.1f – %.1f \(L10n.isEnglish ? "rad/s" : "рад/с")", cal.minGyroRadS, cal.maxGyroRadS))
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundColor(.cyan)
                                }
                            }
                            .padding(.vertical, 2)
                            
                            Button(role: .destructive) {
                                bow.calibrationJson = nil
                                PhoneSyncService.shared.deleteBowCalibration(bowId: bow.id, bowName: bow.name)
                            } label: {
                                Label(L10n.isEnglish ? "Delete Calibration Data" : "Удалить данные калибровки", systemImage: "trash")
                                    .font(.caption.bold())
                            }
                            .padding(.top, 4)
                        }
                        .padding(.vertical, 2)
                    } else {
                        Text(L10n.isEnglish ? "Shoot 3 test arrows in the Apple Watch app to record custom biomechanics signature." : "Для записи индивидуальной кривой отдачи сделайте 3 контрольных выстрела в приложении Apple Watch.")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                
                Section(L10n.tr("Паспорт настройки лука (Bow Tuning Lab)", "Bow Tuning Passport")) {
                    HStack {
                        Text(L10n.tr("База (Brace Height, мм)", "Brace Height (mm)"))
                        Spacer()
                        TextField("220", value: $bow.braceHeightMm, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 75)
                    }
                    HStack {
                        Text(L10n.tr("Верхний тиллер (мм)", "Upper Tiller (mm)"))
                        Spacer()
                        TextField("178", value: $bow.upperTillerMm, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 75)
                    }
                    HStack {
                        Text(L10n.tr("Нижний тиллер (мм)", "Lower Tiller (mm)"))
                        Spacer()
                        TextField("174", value: $bow.lowerTillerMm, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 75)
                    }
                    HStack {
                        Text(L10n.tr("Высота гнезда (Nocking Pt, мм)", "Nocking Point (mm)"))
                        Spacer()
                        TextField("4.0", value: $bow.nockingPointMm, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 75)
                    }
                    TextField(L10n.isEnglish ? "Brace height, tiller, clicker, plunger..." : "Доп. заметки (кликер, плунжер, пип-сайт)...", text: $bow.notes, axis: .vertical)
                        .lineLimit(2...4)
                }
                
                Section {
                    Button(role: .destructive, action: {
                        if isBowInActiveWorkout {
                            showingBlockedDeleteAlert = true
                        } else {
                            showingDeleteAlert = true
                        }
                    }) {
                        HStack {
                            Spacer()
                            Text(L10n.isEnglish ? "Delete this bow" : "Удалить этот лук")
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle(L10n.isEnglish ? "Bow Settings" : "Настройки лука")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.done) {
                        try? modelContext.save()
                        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                        dismiss()
                    }
                    .bold()
                }
            }
            .alert(L10n.cannotDeleteActiveEquipmentTitle, isPresented: $showingBlockedDeleteAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("\(bow.name): \(L10n.cannotDeleteActiveEquipmentMsg)")
            }
            .confirmationDialog(L10n.isEnglish ? "Delete bow?" : "Удалить лук?", isPresented: $showingDeleteAlert, titleVisibility: .visible) {
                Button(L10n.delete, role: .destructive) {
                    for s in allSessions where s.bow?.id == bow.id {
                        if s.bowNameSnapshot == nil { s.bowNameSnapshot = bow.name }
                        s.bow = nil
                    }
                    modelContext.delete(bow)
                    try? modelContext.save()
                    PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                    dismiss()
                }
                Button(L10n.cancel, role: .cancel) {}
            } message: {
                Text(L10n.isEnglish ? "Bow will be removed from inventory. Past workout statistics will be preserved." : "Лук будет удален из инвентаря. Статистика прошлых тренировок сохранится.")
            }
        }
    }
}

// MARK: - Add Arrow Set Sheet
public struct AddArrowSetSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var arrowSets: [ArrowSet]
    
    @State private var name: String = ""
    @State private var shaftModel: String = ""
    @State private var spine: Int? = 500
    @State private var lengthInches: Double = 29.0
    @State private var pointWeightGrains: Double = 110.0
    @State private var fletchingDescription: String = ""
    @State private var diameterMm: Double = 5.2
    @State private var quantity: Int = 12
    @State private var notes: String = ""
    @State private var isDefault: Bool = false
    
    public var onCreated: ((ArrowSet) -> Void)?
    
    public init(onCreated: ((ArrowSet) -> Void)? = nil) {
        self.onCreated = onCreated
    }
    
    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.isEnglish ? "General" : "Основное") {
                    TextField(L10n.isEnglish ? "Name (e.g. Easton X10 500)" : "Название (напр. Easton X10 500)", text: $name)
                    TextField(L10n.isEnglish ? "Shaft Model" : "Модель трубки (Shaft)", text: $shaftModel)
                    
                    HStack {
                        Text(L10n.isEnglish ? "Spine" : "Жесткость (Spine)")
                        Spacer()
                        TextField("500", value: $spine, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                    
                    HStack {
                        Text(L10n.isEnglish ? "Arrow Length" : "Длина стрелы")
                        Spacer()
                        Text("\(String(format: "%.1f", lengthInches))\"")
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $lengthInches, in: 24...33, step: 0.25)
                    
                    Toggle(L10n.isEnglish ? "Set as default arrow set" : "Основной комплект по умолчанию", isOn: $isDefault)
                }
                
                Section(L10n.isEnglish ? "Arrow Components" : "Компоненты стрелы") {
                    HStack {
                        Text(L10n.isEnglish ? "Point Weight" : "Наконечник (Point Weight)")
                        Spacer()
                        Text("\(Int(pointWeightGrains)) gr")
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $pointWeightGrains, in: 60...200, step: 10.0)
                    
                    TextField(L10n.isEnglish ? "Fletching (e.g. Spin Wing 1.75 / Gas Pro)" : "Оперение (напр. Spin Wing 1.75 / Gas Pro)", text: $fletchingDescription)
                    
                    HStack {
                        Text(L10n.isEnglish ? "Shaft Diameter (mm)" : "Диаметр трубки (мм)")
                        Spacer()
                        TextField("4.5", value: $diameterMm, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                    
                    Stepper("\(L10n.isEnglish ? "Quantity" : "Количество стрел"): \(quantity)", value: $quantity, in: 1...36)
                }
                
                Section(L10n.isEnglish ? "Notes" : "Заметки") {
                    TextField(L10n.isEnglish ? "Arrow numbering, nocks, wraps..." : "Номера стрел, хвостовики (nocks)...", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(L10n.isEnglish ? "New Arrows" : "Новые стрелы")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.save) {
                        let shouldBeDefault = isDefault || arrowSets.isEmpty
                        if shouldBeDefault {
                            for a in arrowSets { a.isDefault = false }
                        }
                        
                        let defaultName = L10n.isEnglish ? "Arrow Set \(shaftModel.isEmpty ? "" : shaftModel)" : "Комплект \(shaftModel.isEmpty ? "стрел" : shaftModel)"
                        let arrows = ArrowSet(
                            name: name.isEmpty ? defaultName : name,
                            shaftModel: !shaftModel.isEmpty ? shaftModel : nil,
                            spine: spine,
                            lengthInches: lengthInches,
                            pointWeightGrains: pointWeightGrains,
                            fletchingDescription: !fletchingDescription.isEmpty ? fletchingDescription : nil,
                            diameterMm: diameterMm,
                            quantity: quantity,
                            notes: notes,
                            isDefault: shouldBeDefault
                        )
                        modelContext.insert(arrows)
                        try? modelContext.save()
                        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                        onCreated?(arrows)
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }
}

// MARK: - Edit Arrow Set Sheet
public struct EditArrowSetSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allSessions: [TrainingSession]
    @Bindable public var arrowSet: ArrowSet
    @State private var showingDeleteAlert = false
    @State private var showingBlockedDeleteAlert = false
    
    private var isArrowSetInActiveWorkout: Bool {
        allSessions.contains { !$0.isSessionCompleted && !$0.isSessionArchived && $0.arrowSet?.id == arrowSet.id }
    }
    
    public init(arrowSet: ArrowSet) {
        self.arrowSet = arrowSet
    }
    
    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.isEnglish ? "General" : "Основное") {
                    TextField(L10n.isEnglish ? "Name" : "Название", text: $arrowSet.name)
                    TextField(L10n.isEnglish ? "Shaft Model" : "Модель трубки (Shaft)", text: Binding(
                        get: { arrowSet.shaftModel ?? "" },
                        set: { arrowSet.shaftModel = $0.isEmpty ? nil : $0 }
                    ))
                    
                    HStack {
                        Text(L10n.isEnglish ? "Spine" : "Жесткость (Spine)")
                        Spacer()
                        TextField("Spine", value: $arrowSet.spine, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                    
                    HStack {
                        Text(L10n.isEnglish ? "Arrow Length" : "Длина стрелы")
                        Spacer()
                        Text("\(String(format: "%.1f", arrowSet.lengthInches ?? 29.0))\"")
                            .foregroundColor(.secondary)
                    }
                    Slider(value: Binding(
                        get: { arrowSet.lengthInches ?? 29.0 },
                        set: { arrowSet.lengthInches = $0 }
                    ), in: 24...33, step: 0.25)
                    
                    Toggle(L10n.isEnglish ? "Set as default arrow set" : "Основной комплект по умолчанию", isOn: $arrowSet.isDefault)
                }
                
                Section(L10n.isEnglish ? "Arrow Components" : "Компоненты стрелы") {
                    HStack {
                        Text(L10n.isEnglish ? "Point Weight" : "Наконечник (Point Weight)")
                        Spacer()
                        Text("\(Int(arrowSet.pointWeightGrains ?? 100.0)) gr")
                            .foregroundColor(.secondary)
                    }
                    Slider(value: Binding(
                        get: { arrowSet.pointWeightGrains ?? 100.0 },
                        set: { arrowSet.pointWeightGrains = $0 }
                    ), in: 60...200, step: 10.0)
                    
                    TextField(L10n.isEnglish ? "Fletching" : "Оперение", text: Binding(
                        get: { arrowSet.fletchingDescription ?? "" },
                        set: { arrowSet.fletchingDescription = $0.isEmpty ? nil : $0 }
                    ))
                    
                    HStack {
                        Text(L10n.isEnglish ? "Shaft Diameter (mm)" : "Диаметр трубки (мм)")
                        Spacer()
                        TextField(L10n.isEnglish ? "Diameter" : "Диаметр", value: $arrowSet.diameterMm, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                    
                    Stepper("\(L10n.isEnglish ? "Quantity" : "Количество стрел"): \(arrowSet.quantity)", value: $arrowSet.quantity, in: 1...36)
                }
                
                Section(L10n.isEnglish ? "Notes" : "Заметки") {
                    TextField(L10n.isEnglish ? "Arrow notes" : "Заметки к стрелам", text: $arrowSet.notes, axis: .vertical)
                        .lineLimit(2...4)
                }
                
                Section {
                    Button(role: .destructive, action: {
                        if isArrowSetInActiveWorkout {
                            showingBlockedDeleteAlert = true
                        } else {
                            showingDeleteAlert = true
                        }
                    }) {
                        HStack {
                            Spacer()
                            Text(L10n.isEnglish ? "Delete this arrow set" : "Удалить этот комплект стрел")
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle(L10n.isEnglish ? "Arrow Settings" : "Настройки стрел")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.done) {
                        try? modelContext.save()
                        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                        dismiss()
                    }
                    .bold()
                }
            }
            .alert(L10n.cannotDeleteActiveEquipmentTitle, isPresented: $showingBlockedDeleteAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("\(arrowSet.name): \(L10n.cannotDeleteActiveEquipmentMsg)")
            }
            .confirmationDialog(L10n.isEnglish ? "Delete arrow set?" : "Удалить комплект стрел?", isPresented: $showingDeleteAlert, titleVisibility: .visible) {
                Button(L10n.delete, role: .destructive) {
                    for s in allSessions where s.arrowSet?.id == arrowSet.id {
                        if s.arrowSetNameSnapshot == nil { s.arrowSetNameSnapshot = arrowSet.name }
                        s.arrowSet = nil
                    }
                    modelContext.delete(arrowSet)
                    try? modelContext.save()
                    PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                    dismiss()
                }
                Button(L10n.cancel, role: .cancel) {}
            } message: {
                Text(L10n.isEnglish ? "Arrow set will be removed from inventory. Past workout statistics will be preserved." : "Комплект стрел будет удален из инвентаря. Статистика прошлых тренировок сохранится.")
            }
        }
    }
}

// MARK: - Bow Detail Sheet
public struct BowDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable public var bow: BowEquipment
    @Query(sort: \TrainingSession.date, order: .reverse) private var allSessions: [TrainingSession]
    
    @State private var showingEditSheet = false
    
    public init(bow: BowEquipment) {
        self.bow = bow
    }
    
    private var bowSessions: [TrainingSession] {
        allSessions.filter { $0.bow?.id == bow.id && ($0.isSessionCompleted || $0.isSessionArchived) }
    }
    
    public var body: some View {
        NavigationStack {
            List {
                // Header Card
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            BowDivisionIconView(division: bow.division, size: 48)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(bow.name)
                                        .font(.title3.bold())
                                    if bow.isDefault {
                                        Image(systemName: "star.fill")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                    }
                                }
                                Text(bow.division.displayName)
                                    .font(.caption.bold())
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        
                        if !bow.notes.isEmpty {
                            Text(bow.notes)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .padding(.top, 2)
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                // Specifications
                Section(L10n.isEnglish ? "Specifications" : "Характеристики") {
                    HStack {
                        Text(L10n.isEnglish ? "Draw Weight" : "Сила натяжения")
                        Spacer()
                        Text("\(String(format: "%.1f", bow.drawWeightLbs)) lbs (\(String(format: "%.1f", bow.drawWeightLbs * 0.453592)) \(L10n.isEnglish ? "kg" : "кг"))")
                            .foregroundColor(.secondary)
                    }
                    
                    if let len = bow.bowLengthInches, len > 0 {
                        HStack {
                            Text(L10n.isEnglish ? "Bow Length" : "Длина лука")
                            Spacer()
                            Text("\(Int(len))\"")
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    if let riser = bow.riserModel, !riser.isEmpty {
                        HStack {
                            Text(L10n.isEnglish ? "Riser" : "Рукоятка")
                            Spacer()
                            Text(riser)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    if let limbs = bow.limbsModel, !limbs.isEmpty {
                        HStack {
                            Text(L10n.isEnglish ? "Limbs" : "Плечи")
                            Spacer()
                            Text(limbs)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    if let sight = bow.sightModel, !sight.isEmpty {
                        HStack {
                            Text(L10n.isEnglish ? "Sight" : "Прицел")
                            Spacer()
                            Text(sight)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    if let stab = bow.stabilizerModel, !stab.isEmpty {
                        HStack {
                            Text(L10n.isEnglish ? "Stabilizer" : "Стабилизатор")
                            Spacer()
                            Text(stab)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                // Sight Marks & Barebow String-Walking Tables
                if bow.division == .recurve || bow.division == .compound || bow.division == .barebow {
                    Section(bow.division == .barebow
                            ? L10n.tr("Таблицы перехватов и прицел", "String-Walking & Sight Marks")
                            : (L10n.isEnglish ? "Sight Marks & Sight Tape" : "Прицельные метки и лента Sight Tape")) {
                        NavigationLink(destination: SightMarksCalculatorView(bow: bow)) {
                            HStack {
                                Image(systemName: "scope")
                                    .foregroundColor(.accentColor)
                                Text(bow.division == .barebow
                                     ? L10n.tr("Таблица перехватов String-Walking", "String-Walking Crawl Table")
                                     : (L10n.isEnglish ? "Sight Marks & Ballistic Tape" : "Баллистический калькулятор и Sight Tape"))
                                    .font(.body)
                                Spacer()
                                Text("\(bow.sightMarksList.count)")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                // String Wear & Tuning Passport Summary
                Section(L10n.tr("Ресурс тетивы и настройки (Tuning Lab)", "String Wear & Tuning Passport")) {
                    let curShots = bow.currentStringShots
                    let maxShots = max(500, bow.stringMaxRecommendedShots ?? 5000)
                    let progress = min(1.0, Double(curShots) / Double(maxShots))

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.tr("Настрел тетивы", "String Shot Count"))
                                .font(.subheadline.bold())
                            Spacer()
                            Text("\(curShots) / \(maxShots)")
                                .font(.caption.monospacedDigit().bold())
                                .foregroundColor(progress >= 0.85 ? .orange : .green)
                        }
                        ProgressView(value: progress)
                            .tint(progress >= 0.85 ? .orange : .green)

                        Button {
                            bow.stringResetAtShotCount = bow.totalLoggedShots
                        } label: {
                            Label(L10n.tr("Установлена новая тетива (сбросить счетчик)", "New String Installed (Reset Counter)"), systemImage: "arrow.counterclockwise")
                                .font(.caption2.bold())
                        }
                        .padding(.top, 2)
                    }
                    .padding(.vertical, 2)

                    if let bh = bow.braceHeightMm {
                        LabeledContent(L10n.tr("База (Brace Height)", "Brace Height"), value: String(format: "%.1f мм", bh))
                    }
                    if let ut = bow.upperTillerMm, let lt = bow.lowerTillerMm {
                        LabeledContent(L10n.tr("Тиллер (В / Н, Δ)", "Tiller (U / L, Δ)"), value: String(format: "%.0f / %.0f (%+.1f мм)", ut, lt, ut - lt))
                    }
                    if let np = bow.nockingPointMm {
                        LabeledContent(L10n.tr("Высота гнезда", "Nocking Point"), value: String(format: "%+.1f мм", np))
                    }
                }
                
                // Calibration & Waveform Tuning
                Section(L10n.isEnglish ? "Apple Watch Biomechanics" : "Биомеханика Apple Watch") {
                    NavigationLink(destination: BowCalibrationEditorView(bow: bow)) {
                        HStack {
                            Image(systemName: "waveform.path.ecg")
                                .foregroundColor(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.isEnglish ? "Motion Calibration & Waveforms" : "Калибровка и графики выстрела")
                                    .font(.body)
                                Text(String(format: L10n.isEnglish ? "Threshold: %.1f G • Tolerance: ±%d%%" : "Порог: %.1f G • Допуск: ±%d%%", bow.recoilThresholdG, Int(bow.calibrationTolerancePercent)))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if bow.calibration != nil {
                                Label(L10n.isEnglish ? "Calibrated" : "Откалиброван", systemImage: "checkmark.seal.fill")
                                    .font(.caption2.bold())
                                    .foregroundColor(.green)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                
                // Stats Card
                Section(L10n.isEnglish ? "Stats with this Bow" : "Статистика с этим луком") {
                    let totalArrows = bowSessions.reduce(0) { $0 + $1.totalArrowsCount }
                    let bestScore = bowSessions.map { $0.totalScore }.max() ?? 0
                    let avgScore = bowSessions.isEmpty ? 0.0 : bowSessions.map { $0.averageArrowScore }.reduce(0, +) / Double(bowSessions.count)
                    
                    HStack {
                        VStack {
                            Text("\(bowSessions.count)")
                                .font(.title3.bold())
                            Text(L10n.isEnglish ? "Workouts" : "Тренировок")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        
                        Divider()
                        
                        VStack {
                            Text("\(totalArrows)")
                                .font(.title3.bold())
                            Text(L10n.shots)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        
                        Divider()
                        
                        VStack {
                            Text(String(format: "%.2f", avgScore))
                                .font(.title3.bold())
                                .foregroundColor(.green)
                            Text(L10n.isEnglish ? "Avg Score" : "Ср. балл")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        
                        Divider()
                        
                        VStack {
                            Text("\(bestScore)")
                                .font(.title3.bold())
                                .foregroundColor(.orange)
                            Text(L10n.isEnglish ? "Record" : "Рекорд")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.vertical, 6)
                }
                
                // Workouts with this Bow
                Section("\(L10n.isEnglish ? "Completed Workouts" : "Завершенные тренировки") (\(bowSessions.count))") {
                    if bowSessions.isEmpty {
                        Text(L10n.isEnglish ? "No completed workouts with this bow yet" : "С этим луком еще нет завершенных тренировок")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(bowSessions) { s in
                            NavigationLink(destination: SessionScoringView(session: s)) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(s.title)
                                            .font(.subheadline.bold())
                                        Text("\(Int(s.distanceMeters))\(L10n.isEnglish ? "m" : "м") • \(s.targetFace.displayName) • \(s.date.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("\(s.totalScore) \(L10n.points)")
                                            .font(.subheadline.bold())
                                            .foregroundColor(.accentColor)
                                        Text("\(L10n.isEnglish ? "Avg" : "Ср"): \(String(format: "%.1f", s.averageArrowScore))")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
            .navigationTitle(bow.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.edit) {
                        showingEditSheet = true
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.isEnglish ? "Close" : "Закрыть") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingEditSheet) {
                EditBowSheet(bow: bow)
            }
        }
    }
}

// MARK: - Arrow Set Detail Sheet
public struct ArrowSetDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable public var arrowSet: ArrowSet
    @Query(sort: \TrainingSession.date, order: .reverse) private var allSessions: [TrainingSession]
    
    @State private var showingEditSheet = false
    
    public init(arrowSet: ArrowSet) {
        self.arrowSet = arrowSet
    }
    
    private var arrowSessions: [TrainingSession] {
        allSessions.filter { $0.arrowSet?.id == arrowSet.id && ($0.isSessionCompleted || $0.isSessionArchived) }
    }
    
    public var body: some View {
        NavigationStack {
            List {
                // Header Card
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            ArrowSetIconView(size: 48)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(arrowSet.name)
                                        .font(.title3.bold())
                                    if arrowSet.isDefault {
                                        Image(systemName: "star.fill")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                    }
                                }
                                if let model = arrowSet.shaftModel, !model.isEmpty {
                                    Text(model)
                                        .font(.caption.bold())
                                        .foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                        }
                        
                        if !arrowSet.notes.isEmpty {
                            Text(arrowSet.notes)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .padding(.top, 2)
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                // Specifications
                Section(L10n.isEnglish ? "Specifications" : "Характеристики") {
                    if let spine = arrowSet.spine {
                        HStack {
                            Text(L10n.isEnglish ? "Spine" : "Спайн (Spine)")
                            Spacer()
                            Text("\(spine)")
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    if let len = arrowSet.lengthInches {
                        HStack {
                            Text(L10n.isEnglish ? "Shaft Length" : "Длина трубки")
                            Spacer()
                            Text("\(String(format: "%.1f", len))\" (\(String(format: "%.1f", len * 2.54)) \(L10n.isEnglish ? "cm" : "см"))")
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    if let wt = arrowSet.pointWeightGrains {
                        HStack {
                            Text(L10n.isEnglish ? "Point Weight" : "Вес наконечника")
                            Spacer()
                            Text("\(Int(wt)) gr (\(String(format: "%.2f", wt * 0.0647989)) \(L10n.isEnglish ? "g" : "г"))")
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    HStack {
                        Text(L10n.isEnglish ? "Shaft Diameter" : "Диаметр трубки")
                        Spacer()
                        Text("\(String(format: "%.1f", arrowSet.diameterMm)) \(L10n.isEnglish ? "mm" : "мм")")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text(L10n.isEnglish ? "Quantity" : "Количество в комплекте")
                        Spacer()
                        Text("\(arrowSet.quantity) \(L10n.isEnglish ? "pcs" : "шт.")")
                            .foregroundColor(.secondary)
                    }
                    
                    if let fletching = arrowSet.fletchingDescription, !fletching.isEmpty {
                        HStack {
                            Text(L10n.isEnglish ? "Fletching" : "Оперение")
                            Spacer()
                            Text(fletching)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // Arrow External Ballistics Passport (FOC %, Mass, Speed, Kinetic Energy)
                Section(L10n.tr("Баллистический паспорт стрелы (FOC & Энергия)", "Arrow Ballistics Passport (FOC & KE)")) {
                    let passport = arrowSet.ballisticsPassport()
                    LabeledContent(L10n.tr("Полная масса стрелы", "Total Arrow Mass"),
                                   value: String(format: "%.0f gr (%.1f г)", passport.totalWeightGrains, passport.totalWeightGrains * 0.0647989))
                    LabeledContent(L10n.tr("Баланс F.O.C.", "Front-of-Center (FOC)"),
                                   value: String(format: "%.1f%%", passport.focPercent))
                    LabeledContent(L10n.tr("Расчетная скорость v₀", "Est. Launch Velocity"),
                                   value: String(format: "%.0f fps (%.1f м/с)", passport.estimatedSpeedFps, passport.estimatedSpeedMps))
                    LabeledContent(L10n.tr("Кинетическая энергия", "Kinetic Energy"),
                                   value: String(format: "%.1f Дж", passport.kineticEnergyJoules))
                }
                
                // Stats Card
                Section(L10n.isEnglish ? "Stats with these Arrows" : "Статистика с этими стрелами") {
                    let totalArrows = arrowSessions.reduce(0) { $0 + $1.totalArrowsCount }
                    let bestScore = arrowSessions.map { $0.totalScore }.max() ?? 0
                    let avgScore = arrowSessions.isEmpty ? 0.0 : arrowSessions.map { $0.averageArrowScore }.reduce(0, +) / Double(arrowSessions.count)
                    
                    HStack {
                        VStack {
                            Text("\(arrowSessions.count)")
                                .font(.title3.bold())
                            Text(L10n.isEnglish ? "Workouts" : "Тренировок")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        
                        Divider()
                        
                        VStack {
                            Text("\(totalArrows)")
                                .font(.title3.bold())
                            Text(L10n.shots)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        
                        Divider()
                        
                        VStack {
                            Text(String(format: "%.2f", avgScore))
                                .font(.title3.bold())
                                .foregroundColor(.green)
                            Text(L10n.isEnglish ? "Avg Score" : "Ср. балл")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        
                        Divider()
                        
                        VStack {
                            Text("\(bestScore)")
                                .font(.title3.bold())
                                .foregroundColor(.orange)
                            Text(L10n.isEnglish ? "Record" : "Рекорд")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.vertical, 6)
                }
                
                // Workouts with these Arrows
                Section("\(L10n.isEnglish ? "Completed Workouts" : "Завершенные тренировки") (\(arrowSessions.count))") {
                    if arrowSessions.isEmpty {
                        Text(L10n.isEnglish ? "No completed workouts with these arrows yet" : "С этими стрелами еще нет завершенных тренировок")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(arrowSessions) { s in
                            NavigationLink(destination: SessionScoringView(session: s)) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(s.title)
                                            .font(.subheadline.bold())
                                        Text("\(s.division.displayName) • \(Int(s.distanceMeters))\(L10n.isEnglish ? "m" : "м") • \(s.date.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("\(s.totalScore) \(L10n.points)")
                                            .font(.subheadline.bold())
                                            .foregroundColor(.accentColor)
                                        Text("\(L10n.isEnglish ? "Avg" : "Ср"): \(String(format: "%.1f", s.averageArrowScore))")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
            .navigationTitle(arrowSet.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.edit) {
                        showingEditSheet = true
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.isEnglish ? "Close" : "Закрыть") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingEditSheet) {
                EditArrowSetSheet(arrowSet: arrowSet)
            }
        }
    }
}

