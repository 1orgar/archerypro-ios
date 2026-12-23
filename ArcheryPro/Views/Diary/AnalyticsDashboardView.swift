import SwiftUI
import SwiftData
import ArcheryCore

public struct AnalyticsDashboardView: View {
    @Query(sort: \TrainingSession.date, order: .reverse) private var sessions: [TrainingSession]
    @Query private var bows: [BowEquipment]
    @Query private var arrowSets: [ArrowSet]
    
    // Filters
    @State private var timeRange: TimeRangeFilter = .thirtyDays
    @State private var customStartDate: Date = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    @State private var customEndDate: Date = Date()
    
    @State private var venueFilter: VenueFilter = .all
    @State private var selectedDivision: BowDivision?
    @State private var distanceFilter: Double?
    @State private var selectedBowId: UUID?
    @State private var selectedArrowSetId: UUID?
    @State private var showingHealthSheet = false
    @State private var healthService = HealthKitService.shared
    
    public init() {}
    
    public enum VenueFilter: String, CaseIterable, Identifiable {
        case all = "all"
        case indoor = "indoor"
        case outdoor = "outdoor"
        
        public var id: String { rawValue }
        
        public var displayName: String {
            switch self {
            case .all: return L10n.all
            case .indoor: return L10n.isEnglish ? "🏢 Indoor" : "🏢 Зал"
            case .outdoor: return L10n.isEnglish ? "☀️ Outdoor" : "☀️ Улица"
            }
        }
    }
    
    public enum TimeRangeFilter: String, CaseIterable, Identifiable {
        case sevenDays = "7d"
        case thirtyDays = "30d"
        case year = "1y"
        case custom = "custom"
        
        public var id: String { rawValue }
        
        public var displayName: String {
            switch self {
            case .sevenDays: return L10n.isEnglish ? "7 Days" : "7 дней"
            case .thirtyDays: return L10n.isEnglish ? "30 Days" : "30 дней"
            case .year: return L10n.isEnglish ? "Year" : "Год"
            case .custom: return L10n.isEnglish ? "Custom" : "Произвольный"
            }
        }
    }
    
    // Filtered Sessions (Completed active history only — excludes archived and empty 0-arrow drafts)
    private var filteredSessions: [TrainingSession] {
        let calendar = Calendar.current
        let now = Date()
        
        return sessions.filter { session in
            guard !session.isSessionArchived, session.totalArrowsCount > 0 else { return false }

            // 1. Date Range Filter
            switch timeRange {
            case .sevenDays:
                guard let cutoff = calendar.date(byAdding: .day, value: -7, to: now), session.date >= cutoff else {
                    return false
                }
            case .thirtyDays:
                guard let cutoff = calendar.date(byAdding: .day, value: -30, to: now), session.date >= cutoff else {
                    return false
                }
            case .year:
                guard let cutoff = calendar.date(byAdding: .day, value: -365, to: now), session.date >= cutoff else {
                    return false
                }
            case .custom:
                let startOfDay = calendar.startOfDay(for: customStartDate)
                guard let endOfDay = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: customEndDate) else { return false }
                if session.date < startOfDay || session.date > endOfDay {
                    return false
                }
            }
            
            // 2. Venue filter
            if venueFilter == .indoor && !session.isIndoor { return false }
            if venueFilter == .outdoor && session.isIndoor { return false }
            
            // 3. Division filter
            if let div = selectedDivision, session.division != div { return false }
            
            // 4. Distance filter
            if let dist = distanceFilter, session.distanceMeters != dist { return false }
            
            // 5. Bow filter
            if let bowId = selectedBowId, session.bow?.id != bowId { return false }
            
            // 6. ArrowSet filter
            if let arrowId = selectedArrowSetId, session.arrowSet?.id != arrowId { return false }
            
            return true
        }
    }
    
    private var allFilteredHits: [ArrowHit] {
        filteredSessions.flatMap { $0.effectiveAllHits }
    }
    
    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Multi-dimensional Filter Bar (2 Rows)
                    filterSection
                    
                    if filteredSessions.isEmpty || allFilteredHits.isEmpty {
                        emptyAnalyticsView
                    } else {
                        // 1. Comprehensive KPI Cards Matrix
                        kpiMetricsGrid
                        
                        // 2. Apple Health Integration, CNS Readiness (HRV) & Psychophysiology Card
                        appleHealthSection
                        cnsAndBiomechanicsInsightsSection
                        
                        // 3. Score Progression Line Chart (Over Time / Sessions)
                        scoreProgressionChartSection
                        
                        // 4. Training Volume & Arrow Count Bar Chart
                        volumeChartSection
                        
                        // 5. World Archery Zone Accuracy Breakdown (Gold/Red/Blue/Black/White)
                        zoneAccuracySection
                        
                        // 6. Performance by Distance Comparison
                        distanceComparisonSection
                        
                        // 7. Personal Bests & Records (WA Standards)
                        personalBestsSection
                        
                        // 8. Equipment Performance Comparison
                        if bows.count > 1 || arrowSets.count > 1 {
                            equipmentComparisonSection
                        }
                        
                        // 9. Ballistics, CTP Drift & Grouping Analysis (accurate per-face millimeter normalization)
                        if let analysis = BallisticsAnalytics.analyzeSessions(filteredSessions.map { ($0.effectiveAllHits, $0.targetFace) }) {
                            ballisticsAnalysisSection(analysis: analysis)
                        }
                        
                        // 10. Detailed Hit Distribution
                        detailedScoreDistributionSection
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 70)
            }
            .navigationTitle(L10n.isEnglish ? "Shooting Analytics" : "Аналитика стрельбы")
            .background(Color(uiColor: .systemGroupedBackground))
            .sheet(isPresented: $showingHealthSheet) {
                AppleHealthInfoSheet()
            }
            .onAppear {
                healthService.checkAuthorizationStatus()
                healthService.fetchWeeklyHealthStats()
            }
        }
    }
    
    // MARK: - 1. Filter Section (2-Row Design)
    private var filterSection: some View {
        VStack(spacing: 10) {
            // Row 1: Date Range Filter (7 days / 30 days / Year / Custom)
            VStack(spacing: 8) {
                Picker(L10n.isEnglish ? "Date Range" : "Диапазон дат", selection: $timeRange) {
                    ForEach(TimeRangeFilter.allCases) { filter in
                        Text(filter.displayName).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                
                // Custom Date Picker sub-row when Custom is selected
                if timeRange == .custom {
                    HStack(spacing: 12) {
                        DatePicker(L10n.isEnglish ? "From" : "С", selection: $customStartDate, displayedComponents: .date)
                            .labelsHidden()
                        Text("—")
                            .foregroundColor(.secondary)
                        DatePicker(L10n.isEnglish ? "To" : "По", selection: $customEndDate, displayedComponents: .date)
                            .labelsHidden()
                    }
                    .padding(8)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            
            // Row 2: Filter Tag Cloud with (+) Add Filter Button
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    // (+) Add Filter Button
                    Menu {
                        // Venue Submenu
                        Menu(L10n.isEnglish ? "📍 Venue" : "📍 Стрельбище") {
                            Button(L10n.isEnglish ? "🏢 Indoor" : "🏢 Зал (Indoor)") { venueFilter = .indoor }
                            Button(L10n.isEnglish ? "☀️ Outdoor" : "☀️ Улица (Outdoor)") { venueFilter = .outdoor }
                        }
                        
                        // Division Submenu
                        Menu(L10n.isEnglish ? "🎯 Bow Division" : "🎯 Дивизион лука") {
                            ForEach(BowDivision.allCases, id: \.self) { div in
                                Button(div.displayName) { selectedDivision = div }
                            }
                        }
                        
                         // Distance Submenu
                        Menu(L10n.isEnglish ? "📏 Distance" : "📏 Дистанция") {
                            ForEach([18.0, 25.0, 30.0, 50.0, 60.0, 70.0, 90.0], id: \.self) { dist in
                                Button("\(Int(dist)) \(L10n.isEnglish ? "meters" : "метров")") { distanceFilter = dist }
                            }
                        }
                        
                        // Bow Equipment Submenu
                        if !bows.isEmpty {
                            Menu(L10n.isEnglish ? "🏹 Bow" : "🏹 Лук") {
                                ForEach(bows) { bow in
                                    Button(bow.name) { selectedBowId = bow.id }
                                }
                            }
                        }
                        
                        // Arrow Set Submenu
                        if !arrowSets.isEmpty {
                            Menu(L10n.isEnglish ? "🎯 Arrow Set" : "🎯 Комплект стрел") {
                                ForEach(arrowSets) { arrows in
                                    Button(arrows.name) { selectedArrowSetId = arrows.id }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle.fill")
                            Text(L10n.isEnglish ? "Filter" : "Фильтр")
                        }
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.accentColor)
                        .clipShape(Capsule())
                    }
                    
                    // Active Filter Tags with Remove (xmark)
                    if venueFilter != .all {
                        activeFilterTag(
                            title: venueFilter == .indoor ? (L10n.isEnglish ? "🏢 Indoor" : "🏢 Зал") : (L10n.isEnglish ? "☀️ Outdoor" : "☀️ Улица"),
                            onRemove: { venueFilter = .all }
                        )
                    }
                    
                    if let div = selectedDivision {
                        activeFilterTag(
                            title: "🎯 \(div.displayName)",
                            onRemove: { selectedDivision = nil }
                        )
                    }
                    
                    if let dist = distanceFilter {
                        activeFilterTag(
                            title: "📏 \(Int(dist))\(L10n.isEnglish ? "m" : "м")",
                            onRemove: { distanceFilter = nil }
                        )
                    }
                    
                    if let bowId = selectedBowId, let bow = bows.first(where: { $0.id == bowId }) {
                        activeFilterTag(
                            title: "🏹 \(bow.name)",
                            onRemove: { selectedBowId = nil }
                        )
                    }
                    
                    if let arrowId = selectedArrowSetId, let arrows = arrowSets.first(where: { $0.id == arrowId }) {
                        activeFilterTag(
                            title: "🎯 \(arrows.name)",
                            onRemove: { selectedArrowSetId = nil }
                        )
                    }
                    
                    // Reset all filters button if any active
                    if hasActiveFilters {
                        Button(action: resetFilters) {
                            HStack(spacing: 3) {
                                Image(systemName: "arrow.counterclockwise")
                                Text(L10n.isEnglish ? "Reset" : "Сбросить")
                            }
                            .font(.caption2.bold())
                            .foregroundColor(.red)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.red.opacity(0.12))
                            .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
            }
        }
        .padding(.horizontal)
    }
    
    private func activeFilterTag(title: String, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .font(.caption.bold())
            
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            }
        }
        .foregroundColor(.primary)
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .padding(.vertical, 5)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
        )
    }
    
    private var hasActiveFilters: Bool {
        venueFilter != .all || selectedDivision != nil || distanceFilter != nil || selectedBowId != nil || selectedArrowSetId != nil
    }
    
    private func resetFilters() {
        venueFilter = .all
        selectedDivision = nil
        distanceFilter = nil
        selectedBowId = nil
        selectedArrowSetId = nil
    }
    
    // MARK: - 2. KPI Metrics Grid
    private var kpiMetricsGrid: some View {
        let totalArrows = allFilteredHits.count
        let totalPoints = allFilteredHits.reduce(0) { $0 + $1.score.points }
        let avgScore = totalArrows > 0 ? Double(totalPoints) / Double(totalArrows) : 0.0
        
        let goldHits = allFilteredHits.filter { $0.score == .x || $0.score == .ten || $0.score == .nine }.count
        let goldRatio = totalArrows > 0 ? (Double(goldHits) / Double(totalArrows)) * 100.0 : 0.0
        
        let tensHits = allFilteredHits.filter { $0.score == .x || $0.score == .ten }.count
        let tensRatio = totalArrows > 0 ? (Double(tensHits) / Double(totalArrows)) * 100.0 : 0.0
        
        return VStack(spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                kpiCard(title: L10n.shots, value: "\(totalArrows)", subtitle: "\(filteredSessions.count) \(L10n.isEnglish ? "workouts" : "тренировок")", icon: "arrow.up.right.circle.fill", color: .blue)
                kpiCard(title: L10n.isEnglish ? "Avg Score" : "Ср. балл", value: String(format: "%.2f", avgScore), subtitle: L10n.isEnglish ? "out of 10.0 pts" : "из 10.0 очков", icon: "chart.line.uptrend.xyaxis", color: .green)
                kpiCard(title: "Gold (10-9)", value: String(format: "%.1f%%", goldRatio), subtitle: "\(goldHits) \(L10n.isEnglish ? "in gold" : "в золото")", icon: "star.circle.fill", color: .yellow)
            }
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                let xCount = allFilteredHits.filter { $0.score == .x || $0.isInnerTen }.count
                kpiCard(title: L10n.isEnglish ? "Tens (10/X)" : "Десятки (10/X)", value: "\(tensHits)", subtitle: "\(L10n.isEnglish ? "Inner-X" : "X / Inner-10"): \(xCount) (\(String(format: "%.1f%%", tensRatio)))", icon: "target", color: .orange)
                
                let misses = allFilteredHits.filter { $0.score == .miss }.count
                let missRatio = totalArrows > 0 ? (Double(misses) / Double(totalArrows)) * 100.0 : 0.0
                kpiCard(title: L10n.isEnglish ? "Misses (Miss)" : "Промахи (Miss)", value: "\(misses)", subtitle: "\(String(format: "%.1f%%", missRatio)) \(L10n.isEnglish ? "of shots" : "от выстрелов")", icon: "xmark.circle.fill", color: misses > 0 ? .red : .gray)
            }
        }
        .padding(.horizontal)
    }
    
    private func kpiCard(title: String, value: String, subtitle: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.caption)
                Spacer()
            }
            Text(value)
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundColor(.primary)
            Text(title)
                .font(.caption2.bold())
                .foregroundColor(.secondary)
            Text(subtitle)
                .font(.system(size: 9))
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .padding(10)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: Color.black.opacity(0.04), radius: 3, y: 1)
    }
    
    // MARK: - Apple Health Integration Section
    private var appleHealthSection: some View {
        Button(action: { showingHealthSheet = true }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [Color.pink, Color.red], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 38, height: 38)
                            .shadow(color: Color.pink.opacity(0.3), radius: 4, y: 2)
                        
                        Image(systemName: "heart.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Apple Health")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            if healthService.isAuthorized {
                                HStack(spacing: 3) {
                                    Circle().fill(Color.green).frame(width: 6, height: 6)
                                    Text(L10n.isEnglish ? "Synced" : "Подключено")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.green)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.12))
                                .clipShape(Capsule())
                            } else {
                                HStack(spacing: 3) {
                                    Circle().fill(Color.orange).frame(width: 6, height: 6)
                                    Text(L10n.isEnglish ? "Setup" : "Настроить")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.orange)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.12))
                                .clipShape(Capsule())
                            }
                        }
                        
                        Text(L10n.isEnglish
                             ? "Archery Workouts, Active Energy & Heart Rate"
                             : "Синхронизация тренировок по стрельбе из лука, калорий и пульса")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                }
                
                Divider()
                
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.isEnglish ? "Weekly Energy" : "Энергия за 7 дн.")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                        Text("\(Int(healthService.weeklyActiveCalories)) kcal")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.orange)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.isEnglish ? "Weekly Archery Time" : "Время стрельбы (7 дн.)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                        let mins = Int(healthService.weeklyArcheryDurationSeconds / 60)
                        Text("\(mins / 60)h \(mins % 60)m")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.pink)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
            .padding(.horizontal)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2B. CNS Readiness (HRV) & Watch SCATT-lite Psychophysiology Section
    @ViewBuilder
    private var cnsAndBiomechanicsInsightsSection: some View {
        let allBioShots = filteredSessions.flatMap { $0.domainBiomechanicsShots }
        let bioInsights = BiomechanicsDSP.analyzeSessionInsights(shots: allBioShots)
        let readiness = healthService.cnsReadinessScore

        if readiness != nil || bioInsights != nil {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "waveform.path.ecg.rectangle.fill")
                        .foregroundColor(.cyan)
                    Text(L10n.tr("Готовность ЦНС и Биомеханика SCATT-lite", "CNS Readiness & SCATT-lite Biomechanics"))
                        .font(.subheadline.bold())
                }

                if let cns = readiness {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("Индекс готовности ЦНС (ВСР / ЧСС покоя)", "CNS Readiness (HRV / Resting HR)"))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            HStack(spacing: 8) {
                                if let hrv = healthService.latestHRVMs {
                                    Text(String(format: "HRV: %.0f мс", hrv))
                                        .font(.caption.bold())
                                }
                                if let rhr = healthService.latestRestingHRBpm {
                                    Text(String(format: "RHR: %.0f bpm", rhr))
                                        .font(.caption.bold())
                                }
                            }
                        }
                        Spacer()
                        Text("\(cns)%")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundColor(cns >= 75 ? .green : (cns >= 58 ? .yellow : .orange))
                    }
                    if bioInsights != nil {
                        Divider()
                    }
                }

                if let ins = bioInsights {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("Чистый выпуск", "Clean Release"))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Text(String(format: "%.0f%%", ins.cleanReleasePercent))
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(.green)
                        }
                        Spacer()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("Ритм кликера (CV)", "Clicker Rhythm CV"))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Text(String(format: "%.1fс (±%.0f%%)", ins.meanAimDuration, ins.aimConsistencyCVPercent))
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(ins.aimConsistencyCVPercent <= 18 ? .green : .orange)
                        }
                        if let optHr = ins.optimalHeartRateRangeBpm {
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(L10n.tr("Пульс 10-к", "10-Ring HR"))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text("\(Int(optHr.lowerBound))–\(Int(optHr.upperBound))")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundColor(.pink)
                            }
                        }
                    }
                }
            }
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
            .padding(.horizontal)
        }
    }
    
    // MARK: - 3. Score Progression Line Chart
    private var scoreProgressionChartSection: some View {
        let chronologicalSessions = filteredSessions.reversed()
        let sessionData: [(title: String, avg: Double, date: Date)] = chronologicalSessions.map { s in
            let hits = s.effectiveAllHits
            let avg = hits.isEmpty ? 0.0 : Double(hits.reduce(0) { $0 + $1.score.points }) / Double(hits.count)
            return (title: s.title, avg: avg, date: s.date)
        }
        
        let avgOverall = sessionData.isEmpty ? 0.0 : sessionData.map { $0.avg }.reduce(0, +) / Double(sessionData.count)
        let minObservedAvg = sessionData.map { $0.avg }.min() ?? 5.0
        let yMinScore: Double = minObservedAvg < 5.0 ? 0.0 : 5.0
        let ySpanScore: Double = max(1.0, 10.0 - yMinScore)
        let gridTicks: [Int] = yMinScore == 0.0 ? [0, 2, 4, 6, 8, 10] : [6, 7, 8, 9, 10]
        
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.isEnglish ? "Average Score Trend" : "Динамика среднего балла")
                    .font(.headline)
                Spacer()
                Text("\(L10n.isEnglish ? "Trend:" : "Тренд:") \(String(format: "%.2f", avgOverall)) \(L10n.isEnglish ? "pts" : "оч.")")
                    .font(.caption.bold())
                    .foregroundColor(.green)
            }
            
            VStack(spacing: 8) {
                // Line chart canvas
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let padding: CGFloat = 20
                    let chartW = max(10, w - padding * 2)
                    let chartH = max(10, h - padding * 2)
                    
                    ZStack {
                        // Dynamic Background Grid Lines
                        ForEach(gridTicks, id: \.self) { score in
                            let yPos = padding + chartH * (1.0 - CGFloat(Double(score) - yMinScore) / CGFloat(ySpanScore))
                            Path { p in
                                p.move(to: CGPoint(x: padding, y: yPos))
                                p.addLine(to: CGPoint(x: w - padding, y: yPos))
                            }
                            .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
                            
                            Text("\(score)")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(.secondary)
                                .position(x: 10, y: yPos)
                        }
                        
                        // Average dashed baseline
                        let avgNorm = CGFloat(max(0, min(ySpanScore, avgOverall - yMinScore)) / ySpanScore)
                        let avgY = padding + chartH * (1.0 - avgNorm)
                        Path { p in
                            p.move(to: CGPoint(x: padding, y: avgY))
                            p.addLine(to: CGPoint(x: w - padding, y: avgY))
                        }
                        .stroke(Color.green.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        
                        // Trend Line & Gradient Area
                        if sessionData.count > 1 {
                            let pts: [CGPoint] = sessionData.enumerated().map { index, item in
                                let x = padding + chartW * (CGFloat(index) / CGFloat(sessionData.count - 1))
                                let norm = CGFloat(max(0, min(ySpanScore, item.avg - yMinScore)) / ySpanScore)
                                let y = padding + chartH * (1.0 - norm)
                                return CGPoint(x: x, y: y)
                            }
                            
                            // Area Gradient
                            Path { p in
                                p.move(to: CGPoint(x: pts[0].x, y: padding + chartH))
                                for pt in pts {
                                    p.addLine(to: pt)
                                }
                                p.addLine(to: CGPoint(x: pts.last!.x, y: padding + chartH))
                                p.closeSubpath()
                            }
                            .fill(
                                LinearGradient(
                                    colors: [Color.green.opacity(0.2), Color.green.opacity(0.01)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            
                            // Line Path
                            Path { p in
                                p.move(to: pts[0])
                                for pt in pts.dropFirst() {
                                    p.addLine(to: pt)
                                }
                            }
                            .stroke(Color.green, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                            
                            // Highlight Dots
                            ForEach(Array(pts.enumerated()), id: \.offset) { _, pt in
                                Circle()
                                    .fill(Color.green)
                                    .frame(width: 6, height: 6)
                                    .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                                    .position(pt)
                            }
                        } else if let single = sessionData.first {
                            let norm = CGFloat(max(0, min(ySpanScore, single.avg - yMinScore)) / ySpanScore)
                            let pt = CGPoint(x: w / 2, y: padding + chartH * (1.0 - norm))
                            Circle()
                                .fill(Color.green)
                                .frame(width: 8, height: 8)
                                .overlay(Circle().stroke(Color.white, lineWidth: 2))
                                .position(pt)
                        }
                    }
                }
                .frame(height: 140)
                
                HStack {
                    Text("\(sessionData.count) \(L10n.isEnglish ? "sessions" : "сессий")")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(L10n.isEnglish ? "Overall Avg:" : "Общее среднее:") \(String(format: "%.2f", avgOverall))")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.green)
                }
            }
            .padding(12)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
        }
        .padding(.horizontal)
    }
    
    // MARK: - 4. Volume Chart (Arrows per session)
    private var volumeChartSection: some View {
        let chronologicalSessions = Array(filteredSessions.reversed())
        let maxArrows = max(1, chronologicalSessions.map { $0.totalArrowsCount }.max() ?? 1)
        
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.isEnglish ? "Shot Volume by Workout" : "Объем настрела по тренировкам")
                    .font(.headline)
                Spacer()
                Text("\(L10n.isEnglish ? "Max:" : "Макс:") \(maxArrows) \(L10n.isEnglish ? "arr." : "стр")")
                    .font(.caption.bold())
                    .foregroundColor(.secondary)
            }
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(chronologicalSessions) { s in
                        let count = s.totalArrowsCount
                        let fraction = CGFloat(count) / CGFloat(maxArrows)
                        
                        VStack(spacing: 4) {
                            Text("\(count)")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.primary)
                            
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color(uiColor: .tertiarySystemFill))
                                    .frame(width: 24, height: 80)
                                
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(s.isIndoor ? Color.purple : Color.blue)
                                    .frame(width: 24, height: max(6, 80 * fraction))
                            }
                            
                            Text(s.date.formatted(.dateTime.day().month(.defaultDigits)))
                                .font(.system(size: 8, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 6)
            }
            .padding(12)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
        }
        .padding(.horizontal)
    }
    
    // MARK: - 5. World Archery Zone Accuracy Breakdown
    private var zoneAccuracySection: some View {
        let total = max(1, allFilteredHits.count)
        let goldCount = allFilteredHits.filter { $0.score == .x || $0.score == .ten || $0.score == .nine }.count
        let redCount = allFilteredHits.filter { $0.score == .eight || $0.score == .seven }.count
        let blueCount = allFilteredHits.filter { $0.score == .six || $0.score == .five }.count
        let blackCount = allFilteredHits.filter { $0.score == .four || $0.score == .three }.count
        let whiteCount = allFilteredHits.filter { $0.score == .two || $0.score == .one }.count
        let missCount = allFilteredHits.filter { $0.score == .miss }.count
        
        return VStack(alignment: .leading, spacing: 10) {
            Text(L10n.isEnglish ? "Accuracy by World Archery Zones" : "Точность по зонам World Archery")
                .font(.headline)
            
            VStack(spacing: 8) {
                zoneRow(name: L10n.isEnglish ? "Gold (10, X, 9)" : "Золото (10, X, 9)", count: goldCount, total: total, color: TargetRingColors.gold, textColor: .black)
                zoneRow(name: L10n.isEnglish ? "Red Ring (8, 7)" : "Красная зона (8, 7)", count: redCount, total: total, color: TargetRingColors.red, textColor: .white)
                zoneRow(name: L10n.isEnglish ? "Blue Ring (6, 5)" : "Синяя зона (6, 5)", count: blueCount, total: total, color: TargetRingColors.blue, textColor: .white)
                zoneRow(name: L10n.isEnglish ? "Black Ring (4, 3)" : "Черная зона (4, 3)", count: blackCount, total: total, color: TargetRingColors.black, textColor: .white)
                zoneRow(name: L10n.isEnglish ? "White Ring (2, 1)" : "Белая зона (2, 1)", count: whiteCount, total: total, color: TargetRingColors.white, textColor: .black)
                if missCount > 0 {
                    zoneRow(name: L10n.isEnglish ? "Misses (Miss)" : "Промахи (Miss)", count: missCount, total: total, color: Color.gray, textColor: .white)
                }
            }
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
        }
        .padding(.horizontal)
    }
    
    private func zoneRow(name: String, count: Int, total: Int, color: Color, textColor: Color) -> some View {
        let pct = Double(count) / Double(total) * 100.0
        return HStack(spacing: 10) {
            Circle()
                .fill(color)
                .frame(width: 14, height: 14)
                .overlay(Circle().stroke(Color.black.opacity(0.2), lineWidth: 1))
            
            Text(name)
                .font(.subheadline)
            
            Spacer()
            
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(uiColor: .tertiarySystemFill))
                        .frame(height: 12)
                    
                    Capsule()
                        .fill(color)
                        .frame(width: max(4, geo.size.width * CGFloat(count) / CGFloat(total)), height: 12)
                }
            }
            .frame(width: 80, height: 12)
            
            Text("\(count) (\(Int(pct))%)")
                .font(.caption.monospacedDigit().bold())
                .foregroundColor(.secondary)
                .frame(width: 60, alignment: .trailing)
        }
    }
    
    // MARK: - 6. Distance Comparison Section
    private var distanceComparisonSection: some View {
        let distances = Array(Set(filteredSessions.map { $0.distanceMeters })).sorted()
        
        return VStack(alignment: .leading, spacing: 10) {
            Text(L10n.isEnglish ? "Comparison by Distance" : "Сравнение по дистанциям")
                .font(.headline)
            
            VStack(spacing: 10) {
                ForEach(distances, id: \.self) { dist in
                    let distSessions = filteredSessions.filter { $0.distanceMeters == dist }
                    let distHits = distSessions.flatMap { $0.effectiveAllHits }
                    let avg = distHits.isEmpty ? 0.0 : Double(distHits.reduce(0) { $0 + $1.score.points }) / Double(distHits.count)
                    let tens = distHits.filter { $0.score == .ten || $0.score == .x }.count
                    let tensPct = distHits.isEmpty ? 0.0 : Double(tens) / Double(distHits.count) * 100.0
                    
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(Int(dist)) \(L10n.isEnglish ? "meters" : "метров")")
                                .font(.subheadline.bold())
                            Text("\(distHits.count) \(L10n.isEnglish ? "shots" : "выстрелов") • \(distSessions.count) \(L10n.isEnglish ? "sessions" : "сессий")")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(String(format: "%.2f \(L10n.isEnglish ? "pts" : "оч.")", avg))
                                .font(.headline.bold())
                                .foregroundColor(.accentColor)
                            Text("10/X: \(Int(tensPct))%")
                                .font(.caption2)
                                .foregroundColor(.orange)
                        }
                    }
                    
                    if dist != distances.last {
                        Divider()
                    }
                }
            }
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
        }
        .padding(.horizontal)
    }
    
    // MARK: - 7. Personal Bests (P.B.)
    private var personalBestsSection: some View {
        let maxSessionScore = filteredSessions.map { $0.totalScore }.max() ?? 0
        let bestAvgSession = filteredSessions.map { $0.averageArrowScore }.max() ?? 0.0
        let maxEndScore = filteredSessions.flatMap { $0.endsList }.map { $0.totalScore }.max() ?? 0
        
        return VStack(alignment: .leading, spacing: 10) {
            Text(L10n.isEnglish ? "Personal Bests" : "Личные рекорды (Personal Bests)")
                .font(.headline)
            
            VStack(spacing: 8) {
                HStack {
                    recordTile(title: L10n.isEnglish ? "Max Workout" : "Макс. тренировка", value: "\(maxSessionScore)", subtitle: L10n.isEnglish ? "pts in session" : "очков за сессию", icon: "trophy.fill", color: .yellow)
                    recordTile(title: L10n.isEnglish ? "Best Avg Score" : "Лучший ср. балл", value: String(format: "%.2f", bestAvgSession), subtitle: L10n.isEnglish ? "pts/arrow" : "очков/стрела", icon: "flame.fill", color: .orange)
                    recordTile(title: L10n.isEnglish ? "Best End" : "Лучшая серия", value: "\(maxEndScore)", subtitle: L10n.isEnglish ? "pts in end" : "очков в серии", icon: "crown.fill", color: .purple)
                }

                // Official WA Round Records & Highest EVSK Classification
                let officialRounds = Dictionary(grouping: filteredSessions.filter { $0.roundType != .customPractice }) { $0.roundType }
                if !officialRounds.isEmpty {
                    Divider()
                    ForEach(officialRounds.keys.sorted(by: { $0.rawValue < $1.rawValue })) { rt in
                        if let best = officialRounds[rt]?.max(by: { $0.totalScore < $1.totalScore }) {
                            HStack {
                                Text(rt.displayName)
                                    .font(.caption.bold())
                                    .lineLimit(1)
                                Spacer()
                                if let cls = best.classificationEvaluation, cls.achievedRank != .unranked {
                                    Text(cls.achievedRank.shortBadge)
                                        .font(.system(size: 9.5, weight: .black))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.yellow)
                                        .clipShape(Capsule())
                                }
                                Text("\(best.totalScore) / \(rt.maxPossibleScore)")
                                    .font(.caption.monospacedDigit().bold())
                                    .foregroundColor(.accentColor)
                            }
                        }
                    }
                }
            }
            .padding(10)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
        }
        .padding(.horizontal)
    }
    
    private func recordTile(title: String, value: String, subtitle: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: icon)
                .foregroundColor(color)
                .font(.subheadline)
            Text(value)
                .font(.system(size: 18, weight: .black, design: .rounded))
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.secondary)
            Text(subtitle)
                .font(.system(size: 8))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color(uiColor: .tertiarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
    
    // MARK: - 8. Equipment Performance Comparison
    private var equipmentComparisonSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.isEnglish ? "Equipment Performance" : "Сравнение инвентаря")
                .font(.headline)
            
            VStack(spacing: 10) {
                if !bows.isEmpty {
                    Text(L10n.isEnglish ? "Bows:" : "Луки:")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                    
                    ForEach(bows) { bow in
                        let bowSessions = filteredSessions.filter { $0.bow?.id == bow.id }
                        let bowHits = bowSessions.flatMap { $0.effectiveAllHits }
                        let avg = bowHits.isEmpty ? 0.0 : Double(bowHits.reduce(0) { $0 + $1.score.points }) / Double(bowHits.count)
                        
                        HStack {
                            Image(systemName: "circle.circle")
                                .foregroundColor(.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(bow.name)
                                    .font(.subheadline.bold())
                                Text("\(bowHits.count) \(L10n.isEnglish ? "shots" : "выстрелов") • \(bow.division.displayName)")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text(String(format: "%.2f \(L10n.points)", avg))
                                .font(.subheadline.bold())
                                .foregroundColor(.accentColor)
                        }
                    }
                }
                
                if !arrowSets.isEmpty {
                    Divider()
                    Text(L10n.isEnglish ? "Arrows:" : "Стрелы:")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                    
                    ForEach(arrowSets) { arrows in
                        let arrowSessions = filteredSessions.filter { $0.arrowSet?.id == arrows.id }
                        let arrowHits = arrowSessions.flatMap { $0.effectiveAllHits }
                        let avg = arrowHits.isEmpty ? 0.0 : Double(arrowHits.reduce(0) { $0 + $1.score.points }) / Double(arrowHits.count)
                        
                        HStack {
                            Image(systemName: "arrow.up.right.circle")
                                .foregroundColor(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(arrows.name)
                                    .font(.subheadline.bold())
                                Text("\(arrowHits.count) \(L10n.isEnglish ? "shots" : "выстрелов")")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text(String(format: "%.2f \(L10n.points)", avg))
                                .font(.subheadline.bold())
                                .foregroundColor(.orange)
                        }
                    }
                }
            }
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
        }
        .padding(.horizontal)
    }
    
    // MARK: - 9. Ballistics & Grouping Analysis
    private func ballisticsAnalysisSection(analysis: BallisticsAnalytics.GroupAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.isEnglish ? "Ballistics & Grouping (Center of Impact)" : "Баллистика и кучность (СТП)")
                .font(.headline)
            
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.isEnglish ? "Center of Impact Shift" : "Смещение СТП")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(String(format: "X: %+.1f \(L10n.isEnglish ? "mm" : "мм")  Y: %+.1f \(L10n.isEnglish ? "mm" : "мм")", analysis.centerOfImpactMm.x, analysis.centerOfImpactMm.y))
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .foregroundColor(.accentColor)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(L10n.isEnglish ? "Group Radius" : "Радиус кучности")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(String(format: "%.1f \(L10n.isEnglish ? "mm" : "мм")", analysis.groupRadiusMm))
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .foregroundColor(.green)
                    }
                }
                
                Divider()
                
                HStack {
                    Text(L10n.isEnglish ? "R50 / R95 & Axis Dispersion:" : "R50 / R95 и дисперсия по осям:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(String(format: "R50=%.1f  R95=%.1f  |  σX=%.1f  σY=%.1f", analysis.r50Mm, analysis.r95Mm, analysis.standardDeviationX, analysis.standardDeviationY))
                        .font(.caption2.monospacedDigit().bold())
                        .foregroundColor(.primary)
                }
            }
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
        }
        .padding(.horizontal)
    }
    
    // MARK: - 10. Detailed Score Distribution
    private var detailedScoreDistributionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.isEnglish ? "Detailed Score Distribution" : "Детальное распределение по очкам")
                .font(.headline)
            
            let counts = scoreCounts
            let total = max(1, allFilteredHits.count)
            let orderedScores: [ScoreValue] = [.x, .ten, .nine, .eight, .seven, .six, .five, .four, .three, .two, .one, .miss]
            
            VStack(spacing: 6) {
                ForEach(orderedScores, id: \.self) { score in
                    let count = counts[score, default: 0]
                    if count > 0 || score == .ten || score == .nine || score == .eight || score == .seven || score == .six || score == .miss {
                        HStack(spacing: 8) {
                            Text(score.displayString)
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundColor(TargetRingColors.textColor(for: score))
                                .frame(width: 26, height: 24)
                                .background(TargetRingColors.color(for: score))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color(uiColor: .tertiarySystemFill))
                                        .frame(height: 14)
                                    
                                    Capsule()
                                        .fill(TargetRingColors.color(for: score))
                                        .frame(width: max(8, geo.size.width * CGFloat(count) / CGFloat(total)), height: 14)
                                }
                            }
                            .frame(height: 14)
                            
                            Text("\(count) (\(Int(Double(count) / Double(total) * 100.0))%)")
                                .font(.caption.monospacedDigit())
                                .foregroundColor(.secondary)
                                .frame(width: 60, alignment: .trailing)
                        }
                    }
                }
            }
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.04), radius: 4, y: 2)
        }
        .padding(.horizontal)
    }
    
    private var scoreCounts: [ScoreValue: Int] {
        var dict: [ScoreValue: Int] = [:]
        for hit in allFilteredHits {
            dict[hit.score, default: 0] += 1
        }
        return dict
    }
    
    private var emptyAnalyticsView: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
                .padding(.top, 40)
            
            Text(L10n.isEnglish ? "No data for selected filters" : "Нет данных для выбранных фильтров")
                .font(.headline)
            
            Text(L10n.isEnglish ? "Try resetting filters or log new workout ends." : "Попробуйте сбросить фильтры или добавьте новые тренировочные серии.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            
            if hasActiveFilters {
                Button(L10n.isEnglish ? "Reset Filters" : "Сбросить фильтры") {
                    resetFilters()
                }
                .font(.subheadline.bold())
                .padding(.top, 8)
            }
        }
        .padding()
    }
}

// MARK: - Apple Health Info & Transparency Sheet
public struct AppleHealthInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var healthService = HealthKitService.shared
    @State private var isRequesting = false
    
    public init() {}
    
    public var body: some View {
        NavigationStack {
            List {
                // Header Hero
                Section {
                    VStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(LinearGradient(colors: [Color.pink, Color.red], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 68, height: 68)
                                .shadow(color: Color.pink.opacity(0.4), radius: 10, y: 5)
                            
                            Image(systemName: "heart.fill")
                                .font(.system(size: 34))
                                .foregroundColor(.white)
                        }
                        .padding(.top, 8)
                        
                        Text("Apple Health")
                            .font(.title2.bold())
                        
                        Text(L10n.isEnglish
                             ? "ArcheryPro integrates with Apple Health to record and sync your archery training sessions, active energy, and heart rate data."
                             : "ArcheryPro интегрирован с Apple Health (Здоровье) для сохранения тренировок по стрельбе из лука, подсчета сожженных калорий и анализа пульса.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .listRowBackground(Color.clear)
                
                // Status Section
                Section(L10n.isEnglish ? "Connection Status" : "Статус подключения") {
                    HStack {
                        Label {
                            Text(L10n.isEnglish ? "HealthKit Integration" : "Синхронизация HealthKit")
                        } icon: {
                            Image(systemName: "heart.text.square.fill")
                                .foregroundColor(.pink)
                        }
                        Spacer()
                        if healthService.isAuthorized {
                            HStack(spacing: 4) {
                                Circle().fill(Color.green).frame(width: 8, height: 8)
                                Text(L10n.isEnglish ? "Connected" : "Подключено")
                                    .font(.subheadline.bold())
                                    .foregroundColor(.green)
                            }
                        } else {
                            HStack(spacing: 4) {
                                Circle().fill(Color.orange).frame(width: 8, height: 8)
                                Text(L10n.isEnglish ? "Not Authorized" : "Не настроено")
                                    .font(.subheadline.bold())
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                    
                    if !healthService.isAuthorized {
                        Button {
                            isRequesting = true
                            healthService.requestAuthorization { _ in
                                isRequesting = false
                            }
                        } label: {
                            HStack {
                                Spacer()
                                if isRequesting {
                                    ProgressView()
                                } else {
                                    Text(L10n.isEnglish ? "Connect to Apple Health" : "Подключить к Apple Здоровье")
                                        .bold()
                                }
                                Spacer()
                            }
                        }
                    }
                }
                
                // Health Data Types
                Section(L10n.isEnglish ? "Data Synchronized with Apple Health" : "Данные, передаваемые в Apple Здоровье") {
                    healthDataRow(
                        icon: "figure.archery",
                        color: .yellow,
                        title: L10n.isEnglish ? "Archery Workouts (HKWorkout)" : "Тренировки (Стрельба из лука)",
                        description: L10n.isEnglish ? "Saves duration, total arrows shot, and score." : "Запись времени тренировки, количества выстрелов и набранных очков."
                    )
                    
                    healthDataRow(
                        icon: "flame.fill",
                        color: .orange,
                        title: L10n.isEnglish ? "Active Energy (Calories)" : "Активная энергия (Калории)",
                        description: L10n.isEnglish ? "Calculates active calories burned during training." : "Подсчет и сохранение сожженных килокалорий за тренировку."
                    )
                    
                    healthDataRow(
                        icon: "heart.fill",
                        color: .red,
                        title: L10n.isEnglish ? "Heart Rate (BPM)" : "Пульс (ЧСС в реальном времени)",
                        description: L10n.isEnglish ? "Monitors heart rate during aiming and release from Apple Watch." : "Отслеживание пульса в фазе удержания и выстрела с Apple Watch."
                    )
                }
                
                // Transparency Notice
                Section(L10n.isEnglish ? "Privacy & Transparency" : "Конфиденциальность и безопасность") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.isEnglish
                             ? "Your health data remains strictly private and stored locally on your devices. ArcheryPro does not share or sell your health metrics to third parties."
                             : "Все данные вашего здоровья хранятся строго локально на ваших устройствах. ArcheryPro никогда не передает и не продает данные вашего здоровья третьим лицам.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Apple Health")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.isEnglish ? "Done" : "Готово") {
                        dismiss()
                    }
                    .bold()
                }
            }
            .onAppear {
                healthService.checkAuthorizationStatus()
                healthService.fetchWeeklyHealthStats()
            }
        }
    }
    
    private func healthDataRow(icon: String, color: Color, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)
                .frame(width: 28, height: 28)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.bold())
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
