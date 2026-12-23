import SwiftUI
import WatchKit
import ArcheryCore

public struct ShotCounterView: View {
    @State private var counter = ShotCounterState.shared
    @State private var detector = MotionShotDetector.shared
    @State private var crownAccumulator: Double = 0.0
    @State private var showingResetConfirm: Bool = false
    
    public init() {}
    
    private var isCalibrated: Bool {
        detector.settings.hasCalibrationForSelectedBow
    }
    
    public var body: some View {
        VStack(spacing: 4) {
            // Centered Auto-Detection Toggle Pill
            Button(action: {
                counter.toggleAutoDetection()
            }) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(counter.isAutoDetectionEnabled ? Color.green : Color.secondary.opacity(0.6))
                        .frame(width: 7, height: 7)
                    
                    Text(counter.isAutoDetectionEnabled ? L10n.autoDetectOn : L10n.autoDetectOff)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(counter.isAutoDetectionEnabled ? .green : .secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(counter.isAutoDetectionEnabled ? Color.green.opacity(0.18) : Color.secondary.opacity(0.15))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(counter.isAutoDetectionEnabled ? Color.green.opacity(0.4) : Color.clear, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            
            let cal = detector.settings.currentCalibration
            HStack(spacing: 3) {
                if isCalibrated {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 7.5))
                        .foregroundColor(.green)
                    Text("\(L10n.calibrated) 1.0s (\(detector.settings.bowName))")
                        .font(.system(size: 7.5))
                        .foregroundColor(.green)
                } else {
                    Text("\(L10n.baseProfile): \(detector.settings.bowDivision.displayName) • \(String(format: "%.1f", cal.effectiveMinG))G")
                        .font(.system(size: 7.5))
                        .foregroundColor(.secondary)
                }
            }
            .lineLimit(1)
            
            // Giant Main Counter Circle
            Button(action: {
                counter.countShot()
            }) {
                ZStack {
                    // Ambient Gradient Fill
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    counter.isAutoDetectionEnabled ? Color.green.opacity(0.25) : Color.blue.opacity(0.3),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: 10,
                                endRadius: 65
                            )
                        )
                        .frame(width: 128, height: 128)
                    
                    // Outer Ring
                    Circle()
                        .stroke(
                            counter.isAutoDetectionEnabled
                                ? LinearGradient(colors: [.green, .blue], startPoint: .topLeading, endPoint: .bottomTrailing)
                                : LinearGradient(colors: [.blue, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 3
                        )
                        .frame(width: 124, height: 124)
                        .shadow(color: counter.isAutoDetectionEnabled ? .green.opacity(0.4) : .blue.opacity(0.4), radius: 5)
                    
                    // Counter Text
                    VStack(spacing: 0) {
                        Text("\(counter.totalCount)")
                            .font(.system(size: 48, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        
                        Text(L10n.shots.uppercased())
                            .font(.system(size: 8.5, weight: .black))
                            .foregroundColor(counter.isAutoDetectionEnabled ? .green.opacity(0.9) : .blue.opacity(0.9))
                            .tracking(0.5)
                    }
                }
                .frame(width: 128, height: 128)
            }
            .buttonStyle(.plain)
            .focusable()
            .digitalCrownRotation(
                $crownAccumulator,
                from: -100.0,
                through: 100.0,
                by: 1.0,
                sensitivity: .medium,
                isContinuous: true
            )
            .onChange(of: crownAccumulator) { oldValue, newValue in
                let diff = newValue - oldValue
                if diff >= 1.0 {
                    counter.countShot()
                    crownAccumulator = 0
                } else if diff <= -1.0 {
                    counter.decrement()
                    crownAccumulator = 0
                }
            }
            
            // Bottom Action Controls: Undo (-1) and Reset
            HStack(spacing: 12) {
                // Decrement / Undo (-1)
                Button(action: { counter.decrement() }) {
                    HStack(spacing: 3) {
                        Image(systemName: "minus.circle.fill")
                        Text("-1")
                    }
                    .font(.system(size: 11, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 28)
                    .background(Color.secondary.opacity(0.25))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(counter.totalCount == 0)
                
                // Reset Button
                Button(action: { showingResetConfirm = true }) {
                    HStack(spacing: 3) {
                        Image(systemName: "trash.fill")
                        Text(L10n.reset)
                    }
                    .font(.system(size: 11, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 28)
                    .background(Color.red.opacity(0.2))
                    .foregroundColor(.red)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(counter.totalCount == 0)
            }
            .padding(.horizontal, 8)
        }
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(L10n.resetCounterPrompt, isPresented: $showingResetConfirm, titleVisibility: .visible) {
            Button(L10n.resetToZero, role: .destructive) {
                counter.reset()
            }
            Button(L10n.cancel, role: .cancel) {}
        }
        .onAppear {
            if detector.isDetecting || WorkoutManager.shared.isRunning {
                counter.isAutoDetectionEnabled = true
            }
        }
    }
}
