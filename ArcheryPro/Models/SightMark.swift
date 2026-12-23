import Foundation
import SwiftData
import ArcheryCore

// MARK: - Sight Mark Model
@Model
public final class SightMark {
    public var id: UUID = UUID()
    public var distanceMeters: Double = 18.0
    public var verticalElevation: Double = 5.0
    public var horizontalWindage: Double = 0.0
    public var notes: String? = nil
    public var dateRecorded: Date = Date()
    public var bow: BowEquipment? = nil
    
    public init(
        id: UUID = UUID(),
        distanceMeters: Double,
        verticalElevation: Double,
        horizontalWindage: Double = 0.0,
        notes: String? = nil,
        dateRecorded: Date = Date(),
        bow: BowEquipment? = nil
    ) {
        self.id = id
        self.distanceMeters = distanceMeters
        self.verticalElevation = verticalElevation
        self.horizontalWindage = horizontalWindage
        self.notes = notes
        self.dateRecorded = dateRecorded
        self.bow = bow
    }
}
