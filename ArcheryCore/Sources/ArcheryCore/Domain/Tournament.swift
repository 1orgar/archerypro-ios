import Foundation

/// Участник соревнования
public struct ArcherParticipant: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var bibNumber: String
    public var firstName: String
    public var lastName: String
    public var division: BowDivision
    public var gender: Gender
    public var ageClass: AgeClass
    public var clubOrRegion: String

    public init(
        id: UUID = UUID(),
        bibNumber: String,
        firstName: String,
        lastName: String,
        division: BowDivision,
        gender: Gender,
        ageClass: AgeClass = .senior,
        clubOrRegion: String = ""
    ) {
        self.id = id
        self.bibNumber = bibNumber
        self.firstName = firstName
        self.lastName = lastName
        self.division = division
        self.gender = gender
        self.ageClass = ageClass
        self.clubOrRegion = clubOrRegion
    }

    public var fullName: String {
        return "\(lastName) \(firstName)"
    }
}

/// Позиция лучника на щите (A, B, C, D)
public enum TargetLetter: String, Codable, CaseIterable, Comparable, Sendable {
    case a = "A"
    case b = "B"
    case c = "C"
    case d = "D"

    public static func < (lhs: TargetLetter, rhs: TargetLetter) -> Bool {
        return lhs.rawValue < rhs.rawValue
    }
}

/// Назначение лучника на конкретный щит
public struct TargetAssignment: Codable, Identifiable, Hashable, Sendable {
    public var id: String { "\(targetNumber)\(letter.rawValue)" }
    public var targetNumber: Int
    public var letter: TargetLetter
    public var archer: ArcherParticipant

    public init(targetNumber: Int, letter: TargetLetter, archer: ArcherParticipant) {
        self.targetNumber = targetNumber
        self.letter = letter
        self.archer = archer
    }
}

/// Состояние щита на соревновании для радара секретариата (Range Radar)
public enum TargetShootingStatus: String, Codable, Sendable {
    /// Стрельба идет / щит в процессе ввода
    case shooting = "shooting"
    /// Все лучники щита завершили серию и сверили результат
    case completed = "completed"
    /// Зафиксирован спорный момент / вызван судья
    case judgeDispute = "judgeDispute"
    /// Планшет щита не на связи
    case offline = "offline"
}
