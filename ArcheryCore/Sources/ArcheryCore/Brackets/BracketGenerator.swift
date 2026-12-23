import Foundation

/// Раунд олимпийской сетки
public enum BracketRoundType: String, Codable, CaseIterable, Sendable {
    case roundOf64 = "1/32"
    case roundOf32 = "1/16"
    case roundOf16 = "1/8"
    case quarterFinals = "1/4"
    case semiFinals = "1/2"
    case bronzeFinal = "Бронзовый финал"
    case goldFinal = "Финал за 1 место"

    public var nextMainRound: BracketRoundType? {
        switch self {
        case .roundOf64: return .roundOf32
        case .roundOf32: return .roundOf16
        case .roundOf16: return .quarterFinals
        case .quarterFinals: return .semiFinals
        case .semiFinals: return .goldFinal
        case .bronzeFinal, .goldFinal: return nil
        }
    }
}

/// Отдельный матч в олимпийской сетке
public struct MatchPlayNode: Codable, Identifiable, Sendable {
    public let id: UUID
    public var matchNumber: Int
    public var round: BracketRoundType
    public var seed1: Int?
    public var seed2: Int?
    public var participant1: ArcherParticipant?
    public var participant2: ArcherParticipant?
    public var setPoints1: Int
    public var setPoints2: Int
    public var cumulativeScore1: Int
    public var cumulativeScore2: Int
    public var winner: ArcherParticipant?
    public var isShootOff: Bool
    public var targetNumber: Int?
    public var usesSetSystem: Bool

    public init(
        id: UUID = UUID(),
        matchNumber: Int,
        round: BracketRoundType,
        seed1: Int? = nil,
        seed2: Int? = nil,
        participant1: ArcherParticipant? = nil,
        participant2: ArcherParticipant? = nil,
        setPoints1: Int = 0,
        setPoints2: Int = 0,
        cumulativeScore1: Int = 0,
        cumulativeScore2: Int = 0,
        winner: ArcherParticipant? = nil,
        isShootOff: Bool = false,
        targetNumber: Int? = nil,
        usesSetSystem: Bool = true
    ) {
        self.id = id
        self.matchNumber = matchNumber
        self.round = round
        self.seed1 = seed1
        self.seed2 = seed2
        self.participant1 = participant1
        self.participant2 = participant2
        self.setPoints1 = setPoints1
        self.setPoints2 = setPoints2
        self.cumulativeScore1 = cumulativeScore1
        self.cumulativeScore2 = cumulativeScore2
        self.winner = winner
        self.isShootOff = isShootOff
        self.targetNumber = targetNumber
        self.usesSetSystem = usesSetSystem
    }

    /// Является ли матч свободным проходом (BYE)
    public var isBye: Bool {
        return (participant1 != nil && participant2 == nil) || (participant1 == nil && participant2 != nil)
    }
}

/// Генератор олимпийских сеток World Archery
public struct BracketGenerator: Sendable {

    /// Стандартные посевные пары первого раунда для сетки на N участников
    public static func seedPairs(bracketSize: Int) -> [(seed1: Int, seed2: Int)] {
        guard bracketSize >= 2 else { return [] }
        var rounds: [[Int]] = [[1, 2]]
        while rounds.count * 2 < bracketSize {
            var nextRound: [[Int]] = []
            let nextTotal = rounds.count * 4
            let currentSum = nextTotal + 1
            for pair in rounds {
                nextRound.append([pair[0], currentSum - pair[0]])
                nextRound.append([currentSum - pair[1], pair[1]])
            }
            rounds = nextRound
        }
        return rounds.map { ($0[0], $0[1]) }
    }

    /// Построение стартового раунда олимпийской сетки из ранжированного списка участников квалификации (макс. топ-64)
    public static func generateBracket(
        rankedParticipants: [ArcherParticipant],
        division: BowDivision,
        startingTarget: Int = 1
    ) -> [MatchPlayNode] {
        let qualified = Array(rankedParticipants.prefix(64))
        let count = qualified.count
        guard count >= 2 else { return [] }

        let bracketSize: Int
        if count <= 2 { bracketSize = 2 }
        else if count <= 4 { bracketSize = 4 }
        else if count <= 8 { bracketSize = 8 }
        else if count <= 16 { bracketSize = 16 }
        else if count <= 32 { bracketSize = 32 }
        else { bracketSize = 64 }

        let initialRound: BracketRoundType
        switch bracketSize {
        case 64: initialRound = .roundOf64
        case 32: initialRound = .roundOf32
        case 16: initialRound = .roundOf16
        case 8: initialRound = .quarterFinals
        case 4: initialRound = .semiFinals
        default: initialRound = .goldFinal
        }

        let pairs = seedPairs(bracketSize: bracketSize)
        let usesSetSystem = division.usesSetSystemInFinals
        var matches: [MatchPlayNode] = []

        for (index, pair) in pairs.enumerated() {
            let p1 = (pair.seed1 <= qualified.count) ? qualified[pair.seed1 - 1] : nil
            let p2 = (pair.seed2 <= qualified.count) ? qualified[pair.seed2 - 1] : nil

            var match = MatchPlayNode(
                matchNumber: index + 1,
                round: initialRound,
                seed1: pair.seed1,
                seed2: pair.seed2,
                participant1: p1,
                participant2: p2,
                targetNumber: startingTarget + index,
                usesSetSystem: usesSetSystem
            )

            if p1 != nil && p2 == nil {
                match.winner = p1
            } else if p2 != nil && p1 == nil {
                match.winner = p2
            }

            matches.append(match)
        }

        return matches
    }

    /// Построение полного дерева олимпийской сетки вплоть до бронзового и золотого финалов с автопродвижением BYE
    public static func generateFullBracketTree(
        rankedParticipants: [ArcherParticipant],
        division: BowDivision,
        startingTarget: Int = 1
    ) -> [MatchPlayNode] {
        let firstRound = generateBracket(
            rankedParticipants: rankedParticipants,
            division: division,
            startingTarget: startingTarget
        )
        guard let initialRoundType = firstRound.first?.round else { return [] }
        guard initialRoundType != .goldFinal else { return firstRound }

        let usesSetSystem = division.usesSetSystemInFinals
        var allMatches = firstRound
        var currentRoundMatches = firstRound
        var nextMatchNumber = firstRound.count + 1
        var currentRound = initialRoundType

        while let nextRound = currentRound.nextMainRound {
            if nextRound == .goldFinal {
                // Из полуфиналов формируются Бронзовый финал и Золотой финал
                let semi1 = currentRoundMatches.indices.contains(0) ? currentRoundMatches[0] : nil
                let semi2 = currentRoundMatches.indices.contains(1) ? currentRoundMatches[1] : nil

                let bronze = MatchPlayNode(
                    matchNumber: nextMatchNumber,
                    round: .bronzeFinal,
                    targetNumber: startingTarget,
                    usesSetSystem: usesSetSystem
                )
                nextMatchNumber += 1

                var gold = MatchPlayNode(
                    matchNumber: nextMatchNumber,
                    round: .goldFinal,
                    participant1: semi1?.winner,
                    participant2: semi2?.winner,
                    targetNumber: startingTarget + 1,
                    usesSetSystem: usesSetSystem
                )
                if gold.participant1 != nil && gold.participant2 == nil && semi2?.isBye == true {
                    gold.winner = gold.participant1
                }
                allMatches.append(bronze)
                allMatches.append(gold)
                break
            } else {
                var nextRoundNodes: [MatchPlayNode] = []
                let pairCount = currentRoundMatches.count / 2
                for i in 0..<pairCount {
                    let m1 = currentRoundMatches[i * 2]
                    let m2 = currentRoundMatches[i * 2 + 1]
                    let node = MatchPlayNode(
                        matchNumber: nextMatchNumber,
                        round: nextRound,
                        seed1: m1.winner != nil ? (m1.winner?.id == m1.participant1?.id ? m1.seed1 : m1.seed2) : nil,
                        seed2: m2.winner != nil ? (m2.winner?.id == m2.participant1?.id ? m2.seed1 : m2.seed2) : nil,
                        participant1: m1.winner,
                        participant2: m2.winner,
                        targetNumber: startingTarget + i,
                        usesSetSystem: usesSetSystem
                    )
                    nextMatchNumber += 1
                    nextRoundNodes.append(node)
                }
                allMatches.append(contentsOf: nextRoundNodes)
                currentRoundMatches = nextRoundNodes
                currentRound = nextRound
            }
        }

        return allMatches
    }
}
