import Foundation
import SwiftData
import CoreLocation
import ArcheryCore

public enum ArcheryVenueType: String, CaseIterable, Codable, Identifiable {
    case indoor = "indoor"
    case outdoor = "outdoor"
    case field3D = "3d_field"
    
    public var id: String { rawValue }
    
    public var displayName: String {
        switch self {
        case .indoor: return L10n.isEnglish ? "Indoor Range" : "Зал (Indoor)"
        case .outdoor: return L10n.isEnglish ? "Outdoor Range" : "Улица (Outdoor)"
        case .field3D: return L10n.isEnglish ? "3D / Field Trail" : "3D / Полевое (Field)"
        }
    }
    
    public var iconName: String {
        switch self {
        case .indoor: return "building.2.fill"
        case .outdoor: return "sun.max.fill"
        case .field3D: return "tree.fill"
        }
    }
}

@Model
public final class ArcheryLocation {
    public var id: UUID = UUID()
    public var name: String = ""
    public var venueTypeRaw: String = ArcheryVenueType.indoor.rawValue
    public var latitude: Double = 0.0
    public var longitude: Double = 0.0
    public var address: String? = nil
    public var notes: String? = nil
    public var isFavorite: Bool = false
    public var createdAt: Date = Date()
    
    @Relationship(inverse: \TrainingSession.location)
    public var sessions: [TrainingSession]? = []
    
    public var venueType: ArcheryVenueType {
        get { ArcheryVenueType(rawValue: venueTypeRaw) ?? .indoor }
        set { venueTypeRaw = newValue.rawValue }
    }
    
    public var coordinate: CLLocationCoordinate2D {
        get { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
        set {
            latitude = newValue.latitude
            longitude = newValue.longitude
        }
    }
    
    public init(
        id: UUID = UUID(),
        name: String,
        venueType: ArcheryVenueType = .indoor,
        latitude: Double,
        longitude: Double,
        address: String? = nil,
        notes: String? = nil,
        isFavorite: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.venueTypeRaw = venueType.rawValue
        self.latitude = latitude
        self.longitude = longitude
        self.address = address
        self.notes = notes
        self.isFavorite = isFavorite
        self.createdAt = createdAt
    }
    
    public func distanceFrom(userCoordinate: CLLocationCoordinate2D) -> CLLocationDistance {
        let loc1 = CLLocation(latitude: latitude, longitude: longitude)
        let loc2 = CLLocation(latitude: userCoordinate.latitude, longitude: userCoordinate.longitude)
        return loc1.distance(from: loc2)
    }
}
