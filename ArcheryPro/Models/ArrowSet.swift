import Foundation
import SwiftData
import ArcheryCore

// MARK: - Arrow Set Model
@Model
public final class ArrowSet {
    public var id: UUID = UUID()
    public var name: String = ""
    public var shaftModel: String? = nil
    public var spine: Int? = nil
    public var lengthInches: Double? = 28.5
    public var pointWeightGrains: Double? = 110.0
    public var shaftWeightGpi: Double? = 7.4
    public var rearComponentsGrains: Double? = 24.0
    public var balancePointFromTipMm: Double? = nil
    public var fletchingDescription: String? = nil
    public var diameterMm: Double = 5.5
    public var quantity: Int = 12
    public var notes: String = ""
    public var isDefault: Bool = false
    public var createdAt: Date = Date()
    
    @Relationship(deleteRule: .nullify, inverse: \TrainingSession.arrowSet)
    public var sessions: [TrainingSession]? = []
    
    public init(
        id: UUID = UUID(),
        name: String,
        shaftModel: String? = nil,
        spine: Int? = nil,
        lengthInches: Double? = 28.5,
        pointWeightGrains: Double? = 110.0,
        shaftWeightGpi: Double? = 7.4,
        rearComponentsGrains: Double? = 24.0,
        balancePointFromTipMm: Double? = nil,
        fletchingDescription: String? = nil,
        diameterMm: Double = 5.5,
        quantity: Int = 12,
        notes: String = "",
        isDefault: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.shaftModel = shaftModel
        self.spine = spine
        self.lengthInches = lengthInches
        self.pointWeightGrains = pointWeightGrains
        self.shaftWeightGpi = shaftWeightGpi
        self.rearComponentsGrains = rearComponentsGrains
        self.balancePointFromTipMm = balancePointFromTipMm
        self.fletchingDescription = fletchingDescription
        self.diameterMm = diameterMm
        self.quantity = quantity
        self.notes = notes
        self.isDefault = isDefault
        self.createdAt = createdAt
    }

    public var totalLoggedShots: Int {
        (sessions ?? []).reduce(0) { $0 + $1.totalArrowsCount }
    }

    public func ballisticsPassport(bowDrawWeightLbs: Double = 38.0, division: BowDivision = .recurve) -> ArrowPhysicsCalculator.ArrowBallisticsPassport {
        ArrowPhysicsCalculator.compute(
            lengthInches: lengthInches ?? 28.5,
            shaftGpi: shaftWeightGpi ?? 7.4,
            pointWeightGrains: pointWeightGrains ?? 110.0,
            rearComponentsGrains: rearComponentsGrains ?? 24.0,
            balancePointFromTipMm: balancePointFromTipMm,
            bowDrawWeightLbs: bowDrawWeightLbs,
            division: division
        )
    }
}
