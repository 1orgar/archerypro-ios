import SwiftUI
import ArcheryCore

public struct ShotDetailView: View {
    public let shot: ShotBiomechanics
    
    public init(shot: ShotBiomechanics) {
        self.shot = shot
    }
    
    public var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                // Header
                HStack {
                    Text("\(L10n.tr("Выстрел", "Shot")) #\(shot.shotNumber)")
                        .font(.headline)
                    Spacer()
                    if let score = shot.score {
                        Text(score.displayString)
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(TargetRingColors.color(for: score))
                            .foregroundColor(TargetRingColors.textColor(for: score))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }

                // Technique Diagnosis Tag Pill
                if let tag = shot.techniqueTag {
                    HStack(spacing: 5) {
                        Image(systemName: tag.isPositive ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(tag.isPositive ? .green : .orange)
                        Text(tag.localizedName)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(tag.isPositive ? .green : .orange)
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background((tag.isPositive ? Color.green : Color.orange).opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                // Mini SCATT-lite Virtual Sight-Pin Aim Trace Canvas
                if let trace = shot.aimTracePoints, trace.count >= 4 {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.tr("Трек мушки (1.2с)", "Aim Trace (1.2s)"))
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(.secondary)
                            Spacer()
                            if let moa = shot.aimAngularRMSMoa {
                                Text(String(format: "±%.0f MOA", moa))
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(.cyan)
                            }
                        }

                        Canvas { context, size in
                            let c = CGPoint(x: size.width / 2, y: size.height / 2)
                            let r = min(size.width, size.height) / 2 - 4
                            context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(.yellow.opacity(0.18)))
                            context.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(.yellow.opacity(0.45)), lineWidth: 1)
                            context.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.5, y: c.y - r * 0.5, width: r, height: r)), with: .color(.orange.opacity(0.5)), lineWidth: 0.8)

                            let maxExtent = max(25.0, trace.reduce(0.0) { max($0, max(abs($1.yawMoa), abs($1.pitchMoa))) } * 1.15)
                            var path = Path()
                            for (idx, pt) in trace.enumerated() {
                                let px = c.x + CGFloat(pt.yawMoa / maxExtent) * r
                                let py = c.y + CGFloat(pt.pitchMoa / maxExtent) * r
                                if idx == 0 {
                                    path.move(to: CGPoint(x: px, y: py))
                                } else {
                                    path.addLine(to: CGPoint(x: px, y: py))
                                }
                            }
                            context.stroke(path, with: .color(.cyan), lineWidth: 1.5)
                            if let last = trace.last {
                                let lx = c.x + CGFloat(last.yawMoa / maxExtent) * r
                                let ly = c.y + CGFloat(last.pitchMoa / maxExtent) * r
                                context.fill(Path(ellipseIn: CGRect(x: lx - 2.5, y: ly - 2.5, width: 5, height: 5)), with: .color(.red))
                            }
                        }
                        .frame(height: 68)
                    }
                    .padding(8)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                
                // Stability, Cant & Recoil Card
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(L10n.tr("Стабильность:", "Stability:"))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("\(Int(shot.stabilityScore))% (\(shot.stabilityRating.localizedName))")
                            .font(.caption.bold())
                            .foregroundColor(ratingColor(shot.stabilityRating))
                    }

                    if let cant = shot.cantAngleDeg {
                        HStack {
                            Text(L10n.tr("Завал лука:", "Bow Cant:"))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(String(format: "%+.1f°", cant))
                                .font(.caption.bold())
                                .foregroundColor(abs(cant) > 4.5 ? .orange : .green)
                        }
                    }
                    
                    HStack {
                        Text(L10n.tr("Отдача выпуска:", "Release Recoil:"))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.1f G", shot.releaseRecoilPeakG))
                            .font(.caption.bold())
                    }
                    
                    if let hr = shot.heartRateBpm {
                        HStack {
                            Text(L10n.tr("ЧСС выпуска:", "Release HR:"))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Spacer()
                            if let delta = shot.heartRateDeltaBpm {
                                Text(String(format: "%d bpm (%+.0f)", Int(hr), delta))
                                    .font(.caption.bold())
                                    .foregroundColor(delta <= 0 ? .green : .red)
                            } else {
                                Text("\(Int(hr)) \(L10n.tr("уд/м", "bpm"))")
                                    .font(.caption.bold())
                                    .foregroundColor(.red)
                            }
                        }
                    }

                    if let sway = shot.posturalSwayRatio {
                        let swayPct = Int(round(sway * 100))
                        HStack {
                            Text(L10n.tr("Спектр:", "Spectrum:"))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(L10n.tr("Стойка \(swayPct)% / Тремор \(100 - swayPct)%", "Sway \(swayPct)% / Tremor \(100 - swayPct)%"))
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(.cyan)
                        }
                    }
                }
                .padding(8)
                .background(Color.secondary.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                
                // Phase Timing Breakdown
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("Тайминги фаз", "Phase Timings"))
                        .font(.caption2.bold())
                        .foregroundColor(.secondary)
                    
                    timingRow(label: L10n.tr("Изготовка", "Setup"), duration: shot.setupDuration, color: .blue)
                    timingRow(label: L10n.tr("Растяжка", "Draw"), duration: shot.drawDuration, color: .purple)
                    timingRow(label: L10n.tr("Прицеливание", "Aim"), duration: shot.aimDuration, color: .yellow)
                    timingRow(label: L10n.tr("Доводка", "Follow-through"), duration: shot.followThroughDuration, color: .green)
                }
                .padding(8)
                .background(Color.secondary.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle(L10n.tr("Анализ выстрела", "Shot Analysis"))
    }
    
    private func ratingColor(_ rating: StabilityRating) -> Color {
        switch rating {
        case .excellent: return .green
        case .good: return .yellow
        case .moderate: return .orange
        case .unstable: return .red
        }
    }
    
    private func timingRow(label: String, duration: TimeInterval, color: Color) -> some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.caption2)
            Spacer()
            Text(String(format: "%.1f \(L10n.tr("с", "s"))", duration))
                .font(.caption2.bold())
        }
    }
}
