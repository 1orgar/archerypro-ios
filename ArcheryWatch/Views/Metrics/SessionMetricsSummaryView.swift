import SwiftUI
import ArcheryCore

public struct SessionMetricsSummaryView: View {
    @Bindable public var state: WatchWorkoutState
    @Environment(\.dismiss) private var dismiss
    
    public init(state: WatchWorkoutState) {
        self.state = state
    }
    
    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 32))
                        .foregroundColor(.green)
                        .padding(.top, 4)
                    
                    Text(L10n.tr("Тренировка завершена", "Workout Completed"))
                        .font(.headline)
                    
                    VStack(spacing: 4) {
                        HStack {
                            summaryCard(title: L10n.score, value: "\(state.totalScore)", color: .yellow)
                            summaryCard(title: L10n.arrows, value: "\(state.totalArrowsShot)", color: .blue)
                        }
                        
                        HStack {
                            summaryCard(title: L10n.tr("Стабильность", "Stability"), value: "\(Int(state.averageStabilityScore))%", color: .green)
                            summaryCard(title: L10n.tr("Прицеливание", "Aiming"), value: String(format: "%.1f \(L10n.tr("с", "s"))", state.averageAimDuration), color: .orange)
                        }
                    }
                    
                    if WorkoutManager.shared.isAuthorized {
                        HStack(spacing: 5) {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.pink)
                            Text(L10n.tr("Записано в Apple Здоровье", "Saved to Apple Health"))
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary)
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.green)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.pink.opacity(0.12))
                        .clipShape(Capsule())
                        .padding(.vertical, 2)
                    }
                    
                    if !state.allSessionShots.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(L10n.shots) (\(state.allSessionShots.count))")
                                .font(.caption2.bold())
                                .foregroundColor(.secondary)
                                .padding(.top, 4)
                            
                            ForEach(state.allSessionShots) { shot in
                                NavigationLink(destination: ShotDetailView(shot: shot)) {
                                    HStack {
                                        Text("#\(shot.shotNumber)")
                                            .font(.caption2.bold())
                                        Text("\(Int(shot.stabilityScore))% \(L10n.tr("стаб.", "stab."))")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                        Spacer()
                                        if let score = shot.score {
                                            Text(score.displayString)
                                                .font(.caption2.bold())
                                                .foregroundColor(.yellow)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    
                    Button(L10n.done) {
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                }
                .padding(.horizontal, 4)
            }
        }
    }
    
    private func summaryCard(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.system(size: 9))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.secondary.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
