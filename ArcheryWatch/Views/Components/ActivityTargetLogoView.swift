import SwiftUI

public struct ActivityTargetLogoView: View {
    public let size: CGFloat
    
    public init(size: CGFloat = 56) {
        self.size = size
    }
    
    public var body: some View {
        ZStack {
            // Outer Blue Ring
            Circle()
                .stroke(Color(red: 0.0, green: 0.55, blue: 1.0).opacity(0.25), lineWidth: size * 0.1)
                .frame(width: size * 0.95, height: size * 0.95)
            Circle()
                .trim(from: 0.0, to: 0.88)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            Color(red: 0.0, green: 0.4, blue: 1.0),
                            Color(red: 0.0, green: 0.9, blue: 1.0)
                        ]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size * 0.95, height: size * 0.95)
            
            // Middle Red Ring
            Circle()
                .stroke(Color(red: 0.95, green: 0.1, blue: 0.3).opacity(0.25), lineWidth: size * 0.1)
                .frame(width: size * 0.72, height: size * 0.72)
            Circle()
                .trim(from: 0.0, to: 0.76)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            Color(red: 0.95, green: 0.05, blue: 0.25),
                            Color(red: 1.0, green: 0.4, blue: 0.55)
                        ]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size * 0.72, height: size * 0.72)
            
            // Inner Gold Ring
            Circle()
                .stroke(Color(red: 1.0, green: 0.65, blue: 0.0).opacity(0.25), lineWidth: size * 0.1)
                .frame(width: size * 0.48, height: size * 0.48)
            Circle()
                .trim(from: 0.0, to: 0.65)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            Color(red: 1.0, green: 0.55, blue: 0.0),
                            Color(red: 1.0, green: 0.95, blue: 0.15)
                        ]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size * 0.48, height: size * 0.48)
            
            // Central Bullseye Glow
            Circle()
                .fill(Color(red: 1.0, green: 0.9, blue: 0.25))
                .frame(width: size * 0.12, height: size * 0.12)
                .shadow(color: Color.yellow.opacity(0.8), radius: 4)
        }
        .frame(width: size, height: size)
    }
}
