import Foundation

/// Движок спаррингов и олимпийских финалов (Match Play) World Archery
public struct SetSystemEngine: Sendable {

    /// Результат одного сета в спарринге
    public struct SetResult: Sendable {
        public let setNumber: Int
        public let score1: Int
        public let score2: Int
        public let setPoints1: Int // 2 (победа), 1 (ничья), 0 (поражение)
        public let setPoints2: Int

        public init(setNumber: Int, score1: Int, score2: Int, setPoints1: Int, setPoints2: Int) {
            self.setNumber = setNumber
            self.score1 = score1
            self.score2 = score2
            self.setPoints1 = setPoints1
            self.setPoints2 = setPoints2
        }
    }

    /// Результат стрелы перестрелки (Shoot-off)
    public struct ShootOffArrow: Sendable {
        public let score: ScoreValue
        public let distanceToCenterMm: Double

        public init(score: ScoreValue, distanceToCenterMm: Double) {
            self.score = score
            self.distanceToCenterMm = distanceToCenterMm
        }
    }

    /// Расчет очков сета для классического/голого лука (Set System)
    public static func evaluateSet(setNumber: Int, score1: Int, score2: Int) -> SetResult {
        if score1 > score2 {
            return SetResult(setNumber: setNumber, score1: score1, score2: score2, setPoints1: 2, setPoints2: 0)
        } else if score2 > score1 {
            return SetResult(setNumber: setNumber, score1: score1, score2: score2, setPoints1: 0, setPoints2: 2)
        } else {
            return SetResult(setNumber: setNumber, score1: score1, score2: score2, setPoints1: 1, setPoints2: 1)
        }
    }

    /// Проверка завершения матча по сетовой системе (Победа при 6 очках в личном зачете или 5 в командном)
    public static func isMatchFinishedSetSystem(
        totalSetPoints1: Int,
        totalSetPoints2: Int,
        targetPointsToWin: Int = 6,
        setsPlayed: Int,
        maxSets: Int = 5
    ) -> (isFinished: Bool, winnerIndex: Int?, needsShootOff: Bool) {
        if totalSetPoints1 >= targetPointsToWin {
            return (true, 1, false)
        }
        if totalSetPoints2 >= targetPointsToWin {
            return (true, 2, false)
        }
        // Если сыграны все 5 сетов и счет равный (5:5 или 4:4) -> Перестрелка (Shoot-off)
        if setsPlayed >= maxSets {
            if totalSetPoints1 == totalSetPoints2 {
                return (false, nil, true)
            } else {
                return (true, totalSetPoints1 > totalSetPoints2 ? 1 : 2, false)
            }
        }
        return (false, nil, false)
    }

    /// Разрешение перестрелки (Shoot-off) по правилам World Archery
    /// 1. Сравнение очков стрелы (например 10 vs 9 -> побеждает 10)
    /// 2. При равенстве очков побеждает стрела, которая ближе к центру (мм)
    public static func resolveShootOff(arrow1: ShootOffArrow, arrow2: ShootOffArrow) -> Int? {
        if arrow1.score.points > arrow2.score.points {
            return 1
        }
        if arrow2.score.points > arrow1.score.points {
            return 2
        }
        // Очки равны -> сравниваем расстояние до центра в миллиметрах
        if arrow1.distanceToCenterMm < arrow2.distanceToCenterMm {
            return 1
        } else if arrow2.distanceToCenterMm < arrow1.distanceToCenterMm {
            return 2
        }
        // Полное равенство расстояния до центра -> повторная стрела
        return nil
    }
}
