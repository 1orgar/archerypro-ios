import SwiftUI
import ArcheryCore

public struct StabilityRingView: View {
    public let stabilityScore: Double // 0..100
    public let aimDuration: TimeInterval
    public let phase: ShotPhase
    
    public init(stabilityScore: Double, aimDuration: TimeInterval, phase: ShotPhase) {
        self.stabilityScore = stabilityScore
        self.aimDuration = aimDuration
        self.phase = phase
    }
    
    private var ringColor: Color {
        if stabilityScore >= 85.0 { return .green }
        if stabilityScore >= 70.0 { return .yellow }
        if stabilityScore >= 55.0 { return .orange }
        return .red
    }
    
    private var progress: Double {
        min(1.0, max(0.0, stabilityScore / 100.0))
    }
    
    public var body: some View {
        ZStack {
            // Background Track
            Circle()
                .stroke(ringColor.opacity(0.2), lineWidth: 8)
            
            // Active Progress Ring
            Circle()
                .trim(from: 0.0, to: progress)
                .stroke(
                    ringColor,
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.2), value: stabilityScore)
            
            // Center Metric
            VStack(spacing: 0) {
                if phase == .holdAim {
                    Text(String(format: "%.1f", aimDuration))
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundColor(.primary)
                    Text("сек")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                } else if phase == .release || phase == .followThrough {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 18, weight: .black))
                        .foregroundColor(.orange)
                    Text("Выпуск")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.orange)
                } else {
                    Text("\(Int(stabilityScore))%")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(ringColor)
                    Text("стабильность")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }
        }
        .frame(width: 86, height: 86)
    }
}
