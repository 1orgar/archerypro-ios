import SwiftUI
import ArcheryCore

public struct ShotPhaseBannerView: View {
    public let phase: ShotPhase
    
    public init(phase: ShotPhase) {
        self.phase = phase
    }
    
    private var phaseColor: Color {
        switch phase {
        case .idle: return .secondary
        case .setup: return .blue
        case .draw: return .purple
        case .holdAim: return .yellow
        case .release: return .orange
        case .followThrough: return .green
        case .completed: return .green
        }
    }
    
    public var body: some View {
        HStack(spacing: 4) {
            Image(systemName: phase.iconName)
                .font(.system(size: 11, weight: .bold))
            Text(phase.displayName)
                .font(.system(size: 11, weight: .bold))
        }
        .foregroundColor(phaseColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(phaseColor.opacity(0.18))
        .clipShape(Capsule())
        .animation(.easeInOut(duration: 0.2), value: phase)
    }
}
