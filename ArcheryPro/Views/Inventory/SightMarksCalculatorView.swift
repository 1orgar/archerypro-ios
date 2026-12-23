import SwiftUI
import SwiftData
import ArcheryCore

public struct SightMarksCalculatorView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable public var bow: BowEquipment
    
    @State private var targetEstimatorDistance: Double = 50.0
    @State private var newMarkDistance: Double = 70.0
    @State private var newMarkVertical: Double = 4.5
    @State private var newMarkHorizontal: Double = 0.0
    @State private var showingAddMarkSheet = false
    
    public init(bow: BowEquipment) {
        self.bow = bow
    }
    
    private var sortedMarks: [SightMark] {
        bow.sightMarksList.sorted { $0.distanceMeters < $1.distanceMeters }
    }
    
    public var body: some View {
        List {
            // 1. Interactive Parabolic-Drag Ballistic Estimator
            Section(L10n.tr("Баллистический расчет метки (Парабола + Drag)", "Parabolic-Drag Sight Estimator")) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(L10n.isEnglish ? "Distance:" : "Дистанция:")
                            .font(.headline)
                        Spacer()
                        Text("\(Int(targetEstimatorDistance)) \(L10n.isEnglish ? "meters" : "метров")")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(.accentColor)
                    }
                    
                    Slider(value: $targetEstimatorDistance, in: 10...90, step: 1.0)
                    
                    Divider()
                    
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.isEnglish ? "Predicted Sight Mark" : "Расчетная метка шкалы")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            if let estimated = bow.estimatedMark(for: targetEstimatorDistance) {
                                Text(String(format: "%.2f", estimated))
                                    .font(.system(size: 28, weight: .black, design: .monospaced))
                                    .foregroundColor(.green)
                            } else {
                                Text("—")
                                    .font(.title2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        Spacer()
                        
                        if bow.sightMarksList.count < 2 {
                            Text(L10n.tr("Добавьте 2–3 пристрелочные метки (напр. 18м и 50м) для точной параболы", "Add 2–3 anchor marks (e.g. 18m & 50m) for ballistic curve"))
                                .font(.caption2)
                                .foregroundColor(.orange)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 175)
                        } else {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(L10n.tr("Скорость v₀", "Est. Speed v₀"))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(String(format: "%.1f м/с", bow.estimatedArrowSpeedMps))
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundColor(.cyan)
                            }
                        }
                    }
                }
                .padding(.vertical, 6)
            }

            // 2. Generated Sight Tape & Barebow String-Walking Crawl Table (10m..90m)
            Section(bow.division == .barebow
                    ? L10n.tr("Таблица перехватов String-Walking (10–70м)", "Barebow String-Walking Crawl Table")
                    : L10n.tr("Прицельная лента Sight Tape (10–90м)", "Generated Sight Tape (10–90m)")) {
                let tape = bow.generateSightTape()
                ForEach(tape) { row in
                    HStack {
                        HStack(spacing: 5) {
                            Text("\(Int(row.distanceMeters))\(L10n.tr("м", "m"))")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .frame(width: 44, alignment: .leading)
                            if row.isMeasuredAnchor {
                                Image(systemName: "pin.fill")
                                    .font(.caption2)
                                    .foregroundColor(.orange)
                            }
                        }
                        Spacer()
                        if bow.division == .barebow {
                            Text(String(format: "-%.1f %@", row.barebowCrawlMm, L10n.tr("мм ниже гнезда", "mm crawl")))
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(.purple)
                        } else if !bow.sightMarksList.isEmpty {
                            Text(String(format: "%.2f", row.predictedMark))
                                .font(.system(size: 15, weight: row.isMeasuredAnchor ? .black : .semibold, design: .monospaced))
                                .foregroundColor(row.isMeasuredAnchor ? .orange : .primary)
                        } else {
                            Text("—")
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            
            // 3. Stored Anchor Sight Marks Table
            Section(L10n.isEnglish ? "Saved Anchor Sight Marks" : "Опорные пристрелочные метки") {
                if sortedMarks.isEmpty {
                    Text(L10n.isEnglish ? "No sight marks yet. Tap \"+\" to add one." : "Нет сохраненных меток. Нажмите «+» для добавления.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    ForEach(sortedMarks) { mark in
                        HStack {
                            Text("\(Int(mark.distanceMeters))\(L10n.isEnglish ? "m" : "м")")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .frame(width: 48, alignment: .leading)
                            
                            Spacer()
                            
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(String(format: "%.2f", mark.verticalElevation))
                                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                                
                                if abs(mark.horizontalWindage) > 0.001 {
                                    Text(String(format: "Wind: %+.2f", mark.horizontalWindage))
                                        .font(.caption2.monospaced())
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete(perform: deleteMark)
                }
            }
            
            // 4. Sight Geometry Calibration (Sight Extension & Click Step)
            Section(L10n.tr("Геометрия прицела (для расчета кликов)", "Sight Geometry (for Click Advice)")) {
                HStack {
                    Text(L10n.tr("Вынос прицела (глаз–мушка, мм)", "Sight Extension (eye–pin, mm)"))
                        .font(.subheadline)
                    Spacer()
                    TextField("850", value: Binding(
                        get: { bow.sightExtensionMm ?? 850.0 },
                        set: { bow.sightExtensionMm = $0; try? modelContext.save() }
                    ), format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 72)
                }

                HStack {
                    Text(L10n.tr("Шаг 1 клика микровинта (мм)", "1 Click Step (mm)"))
                        .font(.subheadline)
                    Spacer()
                    TextField("0.20", value: Binding(
                        get: { bow.sightClickMm ?? 0.20 },
                        set: { bow.sightClickMm = $0; try? modelContext.save() }
                    ), format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 72)
                }
            }
        }
        .navigationTitle(bow.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { showingAddMarkSheet = true }) {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddMarkSheet) {
            NavigationStack {
                Form {
                    Section(L10n.isEnglish ? "New Sight Mark" : "Новая метка") {
                        HStack {
                            Text(L10n.distance)
                            Spacer()
                            Text("\(Int(newMarkDistance))\(L10n.isEnglish ? "m" : "м")")
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $newMarkDistance, in: 10...90, step: 1.0)
                        
                        HStack {
                            Text(L10n.isEnglish ? "Elevation (Vertical)" : "Положение шкалы (Vertical)")
                            Spacer()
                            TextField("4.75", value: $newMarkVertical, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }
                        
                        HStack {
                            Text(L10n.isEnglish ? "Windage (Horizontal)" : "Горизонталь (Windage)")
                            Spacer()
                            TextField("0.0", value: $newMarkHorizontal, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }
                    }
                }
                .navigationTitle(L10n.isEnglish ? "Add Sight Mark" : "Добавить метку")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.cancel) { showingAddMarkSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.save) {
                            let mark = SightMark(
                                distanceMeters: newMarkDistance,
                                verticalElevation: newMarkVertical,
                                horizontalWindage: newMarkHorizontal,
                                bow: bow
                            )
                            if bow.sightMarks == nil { bow.sightMarks = [] }
                            bow.sightMarks?.append(mark)
                            modelContext.insert(mark)
                            try? modelContext.save()
                            PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                            showingAddMarkSheet = false
                        }
                        .bold()
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
    
    private func deleteMark(offsets: IndexSet) {
        for index in offsets {
            let mark = sortedMarks[index]
            modelContext.delete(mark)
            bow.sightMarks?.removeAll(where: { $0.id == mark.id })
        }
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
}
