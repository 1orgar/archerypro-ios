import SwiftUI
import SwiftData
import MapKit
import CoreLocation
import ArcheryCore

public struct LocationsDashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ArcheryLocation.name) private var locations: [ArcheryLocation]
    @Query(sort: \TrainingSession.date, order: .reverse) private var sessions: [TrainingSession]
    
    @State private var showingAddLocationSheet = false
    @State private var selectedLocationForDetail: ArcheryLocation?
    @State private var locationToEdit: ArcheryLocation?
    @State private var blockedDeletionLocationName: String? = nil
    @State private var mapCameraPosition: MapCameraPosition = .userLocation(fallback: .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 55.7558, longitude: 37.6173), distance: 20000)))
    
    @State private var locationManager = LocationManager.shared
    
    public init() {}
    
    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Interactive Map Header
                Map(position: $mapCameraPosition) {
                    UserAnnotation()
                    
                    ForEach(locations) { loc in
                        Annotation(loc.name, coordinate: loc.coordinate) {
                            Button(action: { selectedLocationForDetail = loc }) {
                                ZStack {
                                    Circle()
                                        .fill(Color.accentColor)
                                        .frame(width: 36, height: 36)
                                        .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                                    
                                    Image(systemName: loc.venueType.iconName)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(.white)
                                }
                            }
                        }
                    }
                }
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                    MapScaleView()
                }
                .frame(height: 240)
                
                // Locations List
                List {
                    if locations.isEmpty {
                        Section {
                            VStack(alignment: .center, spacing: 10) {
                                Image(systemName: "mappin.slash")
                                    .font(.system(size: 40))
                                    .foregroundColor(.secondary)
                                Text(L10n.isEnglish ? "No saved ranges" : "Нет сохраненных стрельбищ")
                                    .font(.headline)
                                Text(L10n.isEnglish ? "Add your home club, indoor range or 3D field trail." : "Добавьте ваш клуб, тир или 3D-трассу.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                        }
                    } else {
                        Section("\(L10n.isEnglish ? "Saved Shooting Ranges" : "Сохраненные стрельбища") (\(locations.count))") {
                            ForEach(locations) { loc in
                                locationRow(loc: loc)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        selectedLocationForDetail = loc
                                    }
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button(role: .destructive) {
                                            deleteLocation(loc)
                                        } label: {
                                            Label(L10n.delete, systemImage: "trash")
                                        }
                                        
                                        Button {
                                            locationToEdit = loc
                                        } label: {
                                            Label(L10n.isEnglish ? "Edit" : "Изменить", systemImage: "pencil")
                                        }
                                        .tint(.blue)
                                    }
                            }
                        }
                    }
                }
            }
            .navigationTitle(L10n.isEnglish ? "Shooting Locations" : "Локации и тиры")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showingAddLocationSheet = true }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showingAddLocationSheet) {
                AddLocationSheet()
            }
            .sheet(item: $selectedLocationForDetail) { loc in
                LocationDetailSheet(location: loc)
            }
            .sheet(item: $locationToEdit) { loc in
                EditLocationSheet(location: loc)
            }
            .alert(
                L10n.cannotDeleteActiveLocationTitle,
                isPresented: Binding(
                    get: { blockedDeletionLocationName != nil },
                    set: { if !$0 { blockedDeletionLocationName = nil } }
                )
            ) {
                Button("OK", role: .cancel) { blockedDeletionLocationName = nil }
            } message: {
                Text("\(blockedDeletionLocationName ?? ""): \(L10n.cannotDeleteActiveLocationMsg)")
            }
            .onAppear {
                locationManager.startUpdating()
            }
            .onDisappear {
                locationManager.stopUpdating()
            }
        }
    }
    
    // MARK: - Location Row
    private func locationRow(loc: ArcheryLocation) -> some View {
        let locSessions = sessions.filter { $0.location?.id == loc.id && ($0.isSessionCompleted || $0.isSessionArchived) }
        let bestScore = locSessions.map { $0.totalScore }.max() ?? 0
        let avgScore = locSessions.isEmpty ? 0.0 : locSessions.map { $0.averageArrowScore }.reduce(0, +) / Double(locSessions.count)
        
        let distanceStr: String? = {
            if let userLoc = locationManager.userLocation {
                let dist = loc.distanceFrom(userCoordinate: userLoc.coordinate)
                if dist < 1000 {
                    return L10n.isEnglish ? "\(Int(dist)) m away" : "\(Int(dist)) м от вас"
                } else {
                    return String(format: L10n.isEnglish ? "%.1f km away" : "%.1f км от вас", dist / 1000.0)
                }
            }
            return nil
        }()
        
        return HStack(spacing: 12) {
            // Icon
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.12))
                    .frame(width: 44, height: 44)
                Image(systemName: loc.venueType.iconName)
                    .font(.title3)
                    .foregroundColor(.accentColor)
            }
            
            // Name, type & address
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(loc.name)
                        .font(.headline)
                    if loc.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
                
                HStack(spacing: 6) {
                    Text(loc.venueType.displayName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if let dist = distanceStr {
                        Text("• \(dist)")
                            .font(.caption)
                            .foregroundColor(.accentColor)
                    }
                }
                
                if let address = loc.address, !address.isEmpty {
                    Text(address)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            // Stats
            VStack(alignment: .trailing, spacing: 2) {
                Text(locSessions.count > 0 ? "\(locSessions.count) \(L10n.isEnglish ? "workouts" : "трен.")" : (L10n.isEnglish ? "0 workouts" : "0 трен."))
                    .font(.caption.bold())
                    .foregroundColor(.primary)
                
                if locSessions.count > 0 {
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
    
    private func isLocationUsedInActiveWorkout(_ loc: ArcheryLocation) -> Bool {
        sessions.contains { !$0.isSessionCompleted && !$0.isSessionArchived && $0.location?.id == loc.id }
    }
    
    private func deleteLocation(_ loc: ArcheryLocation) {
        if isLocationUsedInActiveWorkout(loc) {
            blockedDeletionLocationName = loc.name
            return
        }
        for s in sessions where s.location?.id == loc.id {
            if s.locationNameSnapshot == nil { s.locationNameSnapshot = loc.name }
            s.location = nil
        }
        modelContext.delete(loc)
        try? modelContext.save()
        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
    }
}

// MARK: - Add Location Sheet (Interactive Map Location Picker)
public struct AddLocationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @State private var name: String = ""
    @State private var venueType: ArcheryVenueType = .indoor
    @State private var address: String = ""
    @State private var notes: String = ""
    @State private var isFavorite: Bool = false
    
    @State private var selectedCoordinate: CLLocationCoordinate2D = CLLocationCoordinate2D(latitude: 55.7558, longitude: 37.6173)
    @State private var cameraPosition: MapCameraPosition = .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 55.7558, longitude: 37.6173), distance: 3000))
    
    @State private var searchQuery: String = ""
    @State private var searchResults: [MKMapItem] = []
    @State private var isSearching: Bool = false
    
    @State private var locationManager = LocationManager.shared
    
    public init() {}
    
    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // 1. Search Bar for Places & Addresses
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField(L10n.isEnglish ? "Search range, address or stadium..." : "Поиск тира, адреса или стадиона...", text: $searchQuery)
                            .onSubmit { performSearch() }
                        
                        if !searchQuery.isEmpty {
                            Button(action: {
                                searchQuery = ""
                                searchResults = []
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        if isSearching {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Button(L10n.isEnglish ? "Search" : "Найти") {
                                performSearch()
                            }
                            .font(.caption.bold())
                        }
                    }
                    .padding(10)
                    .background(Color(uiColor: .secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal)
                    
                    // Search Results List (if any)
                    if !searchResults.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.isEnglish ? "Search results:" : "Результаты поиска:")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                                .padding(.horizontal)
                            
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(searchResults, id: \.self) { item in
                                        Button(action: { selectSearchItem(item) }) {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(item.name ?? (L10n.isEnglish ? "Place" : "Место"))
                                                    .font(.caption.bold())
                                                    .foregroundColor(.primary)
                                                if let subtitle = item.placemark.title {
                                                    Text(subtitle)
                                                        .font(.system(size: 9))
                                                        .foregroundColor(.secondary)
                                                        .lineLimit(1)
                                                }
                                            }
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(Color(uiColor: .tertiarySystemBackground))
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.accentColor.opacity(0.3), lineWidth: 1))
                                        }
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                    }
                    
                    // 2. Interactive Map with Target Pin Picker
                    ZStack(alignment: .bottomTrailing) {
                        Map(position: $cameraPosition) {
                            UserAnnotation()
                        }
                        .onMapCameraChange(frequency: .onEnd) { context in
                            let centerCoord = context.camera.centerCoordinate
                            selectedCoordinate = centerCoord
                            reverseGeocode(coordinate: centerCoord)
                        }
                        .frame(height: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color(uiColor: .separator), lineWidth: 1)
                        )
                        .overlay(alignment: .center) {
                            // Target Crosshair / Pin Marker
                            VStack(spacing: 0) {
                                ZStack {
                                    Circle()
                                        .fill(Color.accentColor)
                                        .frame(width: 42, height: 42)
                                        .shadow(color: .black.opacity(0.4), radius: 6, y: 3)
                                    
                                    Image(systemName: venueType.iconName)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundColor(.white)
                                }
                                
                                Image(systemName: "triangle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(.accentColor)
                                    .rotationEffect(.degrees(180))
                                    .offset(y: -4)
                                
                                Circle()
                                    .fill(Color.black.opacity(0.35))
                                    .frame(width: 8, height: 4)
                                    .offset(y: -2)
                            }
                            .offset(y: -22) // Align bottom tip with map center
                        }
                        
                        // "My Location" GPS Button
                        Button(action: centerOnUserLocation) {
                            Image(systemName: "location.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.accentColor)
                                .padding(10)
                                .background(Color(uiColor: .systemBackground).opacity(0.9))
                                .clipShape(Circle())
                                .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                        }
                        .padding(12)
                    }
                    .padding(.horizontal)
                    
                    // Hint
                    HStack(spacing: 6) {
                        Image(systemName: "hand.draw.fill")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text(L10n.isEnglish ? "Move the map — the center marker sets the range coordinates" : "Перемещайте карту — метка по центру определяет координаты тира")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal)
                    
                    // 3. Location Details Form
                    VStack(alignment: .leading, spacing: 14) {
                        // Venue Name
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.isEnglish ? "Location Name" : "Название локации")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            TextField(L10n.isEnglish ? "e.g., Olympic Range, Club Field" : "Например: Тир ЦСКА, Стрельбище ДОСААФ", text: $name)
                                .padding(10)
                                .background(Color(uiColor: .secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        
                        // Venue Type Selector
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.isEnglish ? "Venue Type" : "Тип площадки")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            Picker(L10n.isEnglish ? "Venue Type" : "Тип площадки", selection: $venueType) {
                                ForEach(ArcheryVenueType.allCases) { type in
                                    Label(type.displayName, systemImage: type.iconName).tag(type)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                        
                        // Address
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.isEnglish ? "Address or Landmark" : "Адрес или ориентир")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            TextField(L10n.isEnglish ? "Automatically detected from map" : "Автоматически определяется по карте", text: $address)
                                .padding(10)
                                .background(Color(uiColor: .secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        
                        // Notes
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.isEnglish ? "Range Notes" : "Заметки к локации")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            TextField(L10n.isEnglish ? "Distances, directions, operating hours..." : "Дистанции рубежа, как пройти, график работы...", text: $notes, axis: .vertical)
                                .lineLimit(2...4)
                                .padding(10)
                                .background(Color(uiColor: .secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        
                        // Favorite toggle
                        Toggle(L10n.isEnglish ? "Add to Favorites" : "Добавить в избранные локации", isOn: $isFavorite)
                            .padding(.vertical, 4)
                    }
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
                .padding(.top, 10)
            }
            .navigationTitle(L10n.isEnglish ? "Add Location" : "Добавить локацию")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.save) {
                        let defaultName = L10n.isEnglish ? "Range (\(venueType.displayName))" : "Тир (\(venueType.displayName))"
                        let finalName = name.isEmpty ? (address.isEmpty ? defaultName : address) : name
                        let newLoc = ArcheryLocation(
                            name: finalName,
                            venueType: venueType,
                            latitude: selectedCoordinate.latitude,
                            longitude: selectedCoordinate.longitude,
                            address: !address.isEmpty ? address : nil,
                            notes: !notes.isEmpty ? notes : nil,
                            isFavorite: isFavorite
                        )
                        modelContext.insert(newLoc)
                        try? modelContext.save()
                        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                        dismiss()
                    }
                    .bold()
                }
            }
            .onAppear {
                if let loc = locationManager.userLocation {
                    selectedCoordinate = loc.coordinate
                    cameraPosition = .camera(MapCamera(centerCoordinate: loc.coordinate, distance: 3000))
                    reverseGeocode(coordinate: loc.coordinate)
                }
            }
        }
    }
    
    // MARK: - Helpers
    private func centerOnUserLocation() {
        if let loc = locationManager.userLocation {
            withAnimation(.easeInOut(duration: 0.8)) {
                selectedCoordinate = loc.coordinate
                cameraPosition = .camera(MapCamera(centerCoordinate: loc.coordinate, distance: 2500))
            }
            reverseGeocode(coordinate: loc.coordinate)
        }
    }
    
    private func performSearch() {
        guard !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isSearching = true
        
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchQuery
        request.region = MKCoordinateRegion(center: selectedCoordinate, span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5))
        
        let search = MKLocalSearch(request: request)
        search.start { response, error in
            isSearching = false
            guard let response = response, error == nil else { return }
            searchResults = response.mapItems
            
            if let first = response.mapItems.first {
                selectSearchItem(first)
            }
        }
    }
    
    private func selectSearchItem(_ item: MKMapItem) {
        let coord = item.placemark.coordinate
        withAnimation(.easeInOut(duration: 0.8)) {
            selectedCoordinate = coord
            cameraPosition = .camera(MapCamera(centerCoordinate: coord, distance: 2000))
        }
        
        if name.isEmpty, let itemName = item.name {
            name = itemName
        }
        if let fullAddr = item.placemark.title {
            address = fullAddr
        }
    }
    
    private func reverseGeocode(coordinate: CLLocationCoordinate2D) {
        let loc = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        CLGeocoder().reverseGeocodeLocation(loc) { placemarks, _ in
            guard let pm = placemarks?.first else { return }
            let namePart = pm.name ?? ""
            let thoroughfare = pm.thoroughfare ?? ""
            let locality = pm.locality ?? ""
            
            let addr = [locality, thoroughfare, namePart].filter { !$0.isEmpty }.joined(separator: ", ")
            if !addr.isEmpty {
                self.address = addr
            }
        }
    }
}

// MARK: - Edit Location Sheet (Interactive Map Location Picker)
public struct EditLocationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allSessions: [TrainingSession]
    @Bindable public var location: ArcheryLocation
    
    @State private var cameraPosition: MapCameraPosition
    @State private var searchQuery: String = ""
    @State private var searchResults: [MKMapItem] = []
    @State private var isSearching: Bool = false
    @State private var showingDeleteAlert: Bool = false
    @State private var showingBlockedDeleteAlert: Bool = false
    
    private var addressBinding: Binding<String> {
        Binding(
            get: { location.address ?? "" },
            set: { location.address = $0.isEmpty ? nil : $0 }
        )
    }
    
    private var notesBinding: Binding<String> {
        Binding(
            get: { location.notes ?? "" },
            set: { location.notes = $0.isEmpty ? nil : $0 }
        )
    }
    
    private var isLocationInActiveWorkout: Bool {
        allSessions.contains { !$0.isSessionCompleted && !$0.isSessionArchived && $0.location?.id == location.id }
    }
    
    @State private var locationManager = LocationManager.shared
    
    public init(location: ArcheryLocation) {
        self.location = location
        _cameraPosition = State(initialValue: .camera(MapCamera(centerCoordinate: location.coordinate, distance: 2500)))
    }
    
    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Search Bar
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField(L10n.isEnglish ? "Search address to change..." : "Поиск адреса для изменения...", text: $searchQuery)
                            .onSubmit { performSearch() }
                        
                        if isSearching {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else if !searchQuery.isEmpty {
                            Button(L10n.isEnglish ? "Search" : "Найти") { performSearch() }
                                .font(.caption.bold())
                        }
                    }
                    .padding(10)
                    .background(Color(uiColor: .secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal)
                    
                    // Search Results
                    if !searchResults.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(searchResults, id: \.self) { item in
                                    Button(action: { selectSearchItem(item) }) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.name ?? (L10n.isEnglish ? "Place" : "Место"))
                                                .font(.caption.bold())
                                                .foregroundColor(.primary)
                                            if let subtitle = item.placemark.title {
                                                Text(subtitle)
                                                    .font(.system(size: 9))
                                                    .foregroundColor(.secondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color(uiColor: .tertiarySystemBackground))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.accentColor.opacity(0.3), lineWidth: 1))
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    
                    // Interactive Map with Center Pin
                    ZStack(alignment: .bottomTrailing) {
                        Map(position: $cameraPosition) {
                            UserAnnotation()
                        }
                        .onMapCameraChange(frequency: .onEnd) { context in
                            let centerCoord = context.camera.centerCoordinate
                            location.coordinate = centerCoord
                            reverseGeocode(coordinate: centerCoord)
                        }
                        .frame(height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color(uiColor: .separator), lineWidth: 1)
                        )
                        .overlay(alignment: .center) {
                            VStack(spacing: 0) {
                                ZStack {
                                    Circle()
                                        .fill(Color.accentColor)
                                        .frame(width: 42, height: 42)
                                        .shadow(color: .black.opacity(0.4), radius: 6, y: 3)
                                    Image(systemName: location.venueType.iconName)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundColor(.white)
                                }
                                Image(systemName: "triangle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(.accentColor)
                                    .rotationEffect(.degrees(180))
                                    .offset(y: -4)
                                Circle()
                                    .fill(Color.black.opacity(0.35))
                                    .frame(width: 8, height: 4)
                                    .offset(y: -2)
                            }
                            .offset(y: -22)
                        }
                        
                        // GPS center button
                        Button(action: centerOnUserLocation) {
                            Image(systemName: "location.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.accentColor)
                                .padding(10)
                                .background(Color(uiColor: .systemBackground).opacity(0.9))
                                .clipShape(Circle())
                                .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                        }
                        .padding(12)
                    }
                    .padding(.horizontal)
                    
                    // Form fields
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.isEnglish ? "Location Name" : "Название локации")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            TextField(L10n.isEnglish ? "Location Name" : "Название", text: $location.name)
                                .padding(10)
                                .background(Color(uiColor: .secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.isEnglish ? "Venue Type" : "Тип площадки")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            Picker(L10n.isEnglish ? "Venue Type" : "Тип площадки", selection: $location.venueType) {
                                ForEach(ArcheryVenueType.allCases) { type in
                                    Label(type.displayName, systemImage: type.iconName).tag(type)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.isEnglish ? "Address" : "Адрес")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            TextField(L10n.isEnglish ? "Address" : "Адрес", text: addressBinding)
                                .padding(10)
                                .background(Color(uiColor: .secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.isEnglish ? "Notes" : "Заметки")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            TextField(L10n.isEnglish ? "Range notes" : "Заметки к тиру", text: notesBinding, axis: .vertical)
                                .lineLimit(2...4)
                                .padding(10)
                                .background(Color(uiColor: .secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        
                        Toggle(L10n.isEnglish ? "Favorite Location" : "Избранная локация", isOn: $location.isFavorite)
                            .padding(.vertical, 4)
                        
                        Button(role: .destructive, action: {
                            if isLocationInActiveWorkout {
                                showingBlockedDeleteAlert = true
                            } else {
                                showingDeleteAlert = true
                            }
                        }) {
                            HStack {
                                Spacer()
                                Text(L10n.isEnglish ? "Delete this location" : "Удалить эту локацию")
                                Spacer()
                            }
                            .padding(.vertical, 6)
                        }
                    }
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
                .padding(.top, 10)
            }
            .navigationTitle(L10n.isEnglish ? "Edit Location" : "Редактировать локацию")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.isEnglish ? "Done" : "Готово") {
                        try? modelContext.save()
                        PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                        dismiss()
                    }
                    .bold()
                }
            }
            .alert(L10n.cannotDeleteActiveLocationTitle, isPresented: $showingBlockedDeleteAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("\(location.name): \(L10n.cannotDeleteActiveLocationMsg)")
            }
            .confirmationDialog(L10n.isEnglish ? "Delete location?" : "Удалить локацию?", isPresented: $showingDeleteAlert, titleVisibility: .visible) {
                Button(L10n.delete, role: .destructive) {
                    for s in allSessions where s.location?.id == location.id {
                        if s.locationNameSnapshot == nil { s.locationNameSnapshot = location.name }
                        s.location = nil
                    }
                    modelContext.delete(location)
                    try? modelContext.save()
                    PhoneSyncService.shared.syncInventoryAndLocations(from: modelContext)
                    dismiss()
                }
                Button(L10n.cancel, role: .cancel) {}
            } message: {
                Text(L10n.isEnglish ? "Location will be deleted. Workout history will preserve venue names." : "Локация будет удалена. Тренировки сохранят название тира в истории.")
            }
        }
    }
    
    private func centerOnUserLocation() {
        if let loc = locationManager.userLocation {
            withAnimation(.easeInOut(duration: 0.8)) {
                location.coordinate = loc.coordinate
                cameraPosition = .camera(MapCamera(centerCoordinate: loc.coordinate, distance: 2500))
            }
            reverseGeocode(coordinate: loc.coordinate)
        }
    }
    
    private func performSearch() {
        guard !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isSearching = true
        
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchQuery
        request.region = MKCoordinateRegion(center: location.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5))
        
        let search = MKLocalSearch(request: request)
        search.start { response, error in
            isSearching = false
            guard let response = response, error == nil else { return }
            searchResults = response.mapItems
            
            if let first = response.mapItems.first {
                selectSearchItem(first)
            }
        }
    }
    
    private func selectSearchItem(_ item: MKMapItem) {
        let coord = item.placemark.coordinate
        withAnimation(.easeInOut(duration: 0.8)) {
            location.coordinate = coord
            cameraPosition = .camera(MapCamera(centerCoordinate: coord, distance: 2000))
        }
        
        if let fullAddr = item.placemark.title {
            location.address = fullAddr
        }
    }
    
    private func reverseGeocode(coordinate: CLLocationCoordinate2D) {
        let loc = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        CLGeocoder().reverseGeocodeLocation(loc) { placemarks, _ in
            guard let pm = placemarks?.first else { return }
            let namePart = pm.name ?? ""
            let thoroughfare = pm.thoroughfare ?? ""
            let locality = pm.locality ?? ""
            
            let addr = [locality, thoroughfare, namePart].filter { !$0.isEmpty }.joined(separator: ", ")
            if !addr.isEmpty {
                self.location.address = addr
            }
        }
    }
}

// MARK: - Location Detail Sheet
public struct LocationDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    public let location: ArcheryLocation
    @Query(sort: \TrainingSession.date, order: .reverse) private var allSessions: [TrainingSession]
    
    @State private var showingEditSheet = false
    
    public init(location: ArcheryLocation) {
        self.location = location
    }
    
    private var locationSessions: [TrainingSession] {
        allSessions.filter { $0.location?.id == location.id && ($0.isSessionCompleted || $0.isSessionArchived) }
    }
    
    public var body: some View {
        NavigationStack {
            List {
                // Mini Map Section
                Section {
                    Map(initialPosition: .camera(MapCamera(centerCoordinate: location.coordinate, distance: 1500))) {
                        Annotation(location.name, coordinate: location.coordinate) {
                            ZStack {
                                Circle()
                                    .fill(Color.accentColor)
                                    .frame(width: 36, height: 36)
                                    .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                                Image(systemName: location.venueType.iconName)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }
                    }
                    .frame(height: 160)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                }
                
                // Header Details Card
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: location.venueType.iconName)
                                .font(.title2)
                                .foregroundColor(.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(location.name)
                                        .font(.title3.bold())
                                    if location.isFavorite {
                                        Image(systemName: "star.fill")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                    }
                                }
                                Text(location.venueType.displayName)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        
                        if let addr = location.address, !addr.isEmpty {
                            Label(addr, systemImage: "mappin.and.ellipse")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        if let notes = location.notes, !notes.isEmpty {
                            Text(notes)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .padding(.top, 2)
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                // Stats Card
                Section(L10n.isEnglish ? "Stats at this Venue" : "Статистика на этой площадке") {
                    let totalArrows = locationSessions.reduce(0) { $0 + $1.totalArrowsCount }
                    let bestScore = locationSessions.map { $0.totalScore }.max() ?? 0
                    let avgScore = locationSessions.isEmpty ? 0.0 : locationSessions.map { $0.averageArrowScore }.reduce(0, +) / Double(locationSessions.count)
                    
                    HStack {
                        VStack {
                            Text("\(locationSessions.count)")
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
                
                // Session List
                Section("\(L10n.isEnglish ? "Completed Workouts Here" : "Завершенные тренировки здесь") (\(locationSessions.count))") {
                    if locationSessions.isEmpty {
                        Text(L10n.isEnglish ? "No completed workouts at this venue yet" : "На этой площадке еще нет завершенных тренировок")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(locationSessions) { s in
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
            .navigationTitle(location.name)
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
                EditLocationSheet(location: location)
            }
        }
    }
}
