import SwiftUI
import ArcheryCore

public struct ScoreButtonsBar: View {
    public let availableScores: [ScoreValue]
    public let onScoreSelected: (ScoreValue) -> Void
    public let onUndo: (() -> Void)?
    public let onClear: (() -> Void)?
    
    public init(
        availableScores: [ScoreValue] = [.x, .ten, .nine, .eight, .seven, .six, .five, .four, .three, .two, .one, .miss],
        onScoreSelected: @escaping (ScoreValue) -> Void,
        onUndo: (() -> Void)? = nil,
        onClear: (() -> Void)? = nil
    ) {
        self.availableScores = availableScores
        self.onScoreSelected = onScoreSelected
        self.onUndo = onUndo
        self.onClear = onClear
    }
    
    public var body: some View {
        VStack(spacing: 8) {
            if availableScores.count <= 6 {
                // Single Row for 6-ring or Indoor 3-spot (10, 9, 8, 7, 6, M)
                HStack(spacing: 6) {
                    ForEach(availableScores, id: \.self) { score in
                        scoreButton(for: score)
                    }
                    
                    if let onUndo = onUndo {
                        undoButton(onUndo: onUndo)
                    }
                }
            } else {
                // First Row: High Scores (6 buttons)
                let row1 = availableScores.prefix(6)
                HStack(spacing: 6) {
                    ForEach(row1, id: \.self) { score in
                        scoreButton(for: score)
                    }
                }
                
                // Second Row: Low Scores + Controls
                let row2 = availableScores.dropFirst(6)
                HStack(spacing: 6) {
                    ForEach(row2, id: \.self) { score in
                        scoreButton(for: score)
                    }
                    
                    if let onUndo = onUndo {
                        undoButton(onUndo: onUndo)
                    }
                }
            }
        }
        .padding(.horizontal, 8)
    }
    
    private func undoButton(onUndo: @escaping () -> Void) -> some View {
        Button(action: {
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
            onUndo()
        }) {
            Image(systemName: "arrow.uturn.backward")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Color(uiColor: .secondarySystemFill))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
    
    private func scoreButton(for score: ScoreValue) -> some View {
        Button(action: {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            onScoreSelected(score)
        }) {
            Text(score.displayString)
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundColor(TargetRingColors.textColor(for: score))
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(TargetRingColors.color(for: score))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.black.opacity(0.15), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
        }
    }
}
