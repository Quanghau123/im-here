import SwiftUI

/// Vòng sáng accent bung từ viền thẻ hôm nay khi vừa có mặt / ra về (Sunburst Ripple, ≤ 0.72s).
/// Reduce Motion: chỉ một nhịp sáng mờ tĩnh, không bung scale.
struct SunburstRingOverlay: View {
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let trigger: Int

    private struct RingFrame {
        var scale: CGFloat = 1.0
        var opacity: Double = 0
        var lineWidth: CGFloat = 3
    }

    var body: some View {
        Group {
            if reduceMotion {
                RoundedRectangle(cornerRadius: Metrics.cardCorner)
                    .strokeBorder(sky.sunburstGlow, lineWidth: 2.5)
                    .keyframeAnimator(initialValue: 0.0, trigger: trigger) { content, opacity in
                        content.opacity(opacity)
                    } keyframes: { _ in
                        LinearKeyframe(0.32, duration: Motion.reducedCelebrationDuration * 0.4)
                        LinearKeyframe(0, duration: Motion.reducedCelebrationDuration * 0.6)
                    }
            } else {
                RoundedRectangle(cornerRadius: Metrics.cardCorner)
                    .strokeBorder(sky.sunburstGlow, lineWidth: 2.5)
                    .keyframeAnimator(initialValue: RingFrame(), trigger: trigger) { content, frame in
                        content
                            .scaleEffect(frame.scale)
                            .opacity(frame.opacity)
                    } keyframes: { _ in
                        KeyframeTrack(\.scale) {
                            MoveKeyframe(1.0)
                            CubicKeyframe(1.24, duration: Motion.sunburstRingDuration)
                        }
                        KeyframeTrack(\.opacity) {
                            MoveKeyframe(0.88)
                            CubicKeyframe(0.0, duration: Motion.sunburstRingDuration)
                        }
                    }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 8 hạt nắng mảnh bay cong từ đỉnh thẻ selfie về phía pill streak khi vừa có mặt / ra về (≤ 1.05s).
/// Tự dừng hoàn toàn khi hết chu kỳ để không tiêu thụ CPU/GPU khi nhàn rỗi; tắt hạt khi Reduce Motion.
struct SunburstMotesOverlay: View {
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let trigger: Int

    @State private var burstStart: Date?

    private struct MoteSpec: Sendable {
        let startOffsetX: CGFloat
        let startOffsetY: CGFloat
        let curveLift: CGFloat
        let delay: TimeInterval
        let duration: TimeInterval
        let radius: CGFloat
    }

    private static let specs: [MoteSpec] = [
        MoteSpec(startOffsetX: -72, startOffsetY: 0, curveLift: -42, delay: 0.06, duration: 0.70, radius: 3.4),
        MoteSpec(startOffsetX: -48, startOffsetY: -10, curveLift: -54, delay: 0.09, duration: 0.74, radius: 2.8),
        MoteSpec(startOffsetX: -22, startOffsetY: 6, curveLift: -38, delay: 0.12, duration: 0.68, radius: 3.6),
        MoteSpec(startOffsetX: 4, startOffsetY: -6, curveLift: -48, delay: 0.14, duration: 0.76, radius: 3.0),
        MoteSpec(startOffsetX: 28, startOffsetY: 4, curveLift: -32, delay: 0.17, duration: 0.72, radius: 3.5),
        MoteSpec(startOffsetX: 52, startOffsetY: -8, curveLift: -44, delay: 0.19, duration: 0.78, radius: 2.9),
        MoteSpec(startOffsetX: 74, startOffsetY: 2, curveLift: -28, delay: 0.22, duration: 0.74, radius: 3.2),
        MoteSpec(startOffsetX: -10, startOffsetY: -14, curveLift: -58, delay: 0.24, duration: 0.78, radius: 2.7),
    ]

    var body: some View {
        Group {
            if !reduceMotion, let burstStart {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                    let elapsed = context.date.timeIntervalSince(burstStart)
                    Canvas(opaque: false) { ctx, size in
                        guard elapsed >= 0, elapsed <= Motion.sunburstDuration else { return }
                        let origin = CGPoint(x: size.width * 0.5, y: size.height * 0.48)
                        let target = CGPoint(x: size.width - 56, y: 26)

                        for spec in Self.specs {
                            let local = elapsed - spec.delay
                            guard local >= 0, local <= spec.duration else { continue }
                            let t = local / spec.duration
                            let eased = 1 - pow(1 - t, 3)

                            let p0 = CGPoint(x: origin.x + spec.startOffsetX, y: origin.y + spec.startOffsetY)
                            let p1 = CGPoint(
                                x: (p0.x + target.x) * 0.5 + spec.startOffsetX * 0.25,
                                y: min(p0.y, target.y) + spec.curveLift
                            )
                            let p2 = target

                            // Đường cong Bezier bậc 2 từ đỉnh thẻ về pill streak
                            let inv = 1 - eased
                            let x = inv * inv * p0.x + 2 * inv * eased * p1.x + eased * eased * p2.x
                            let y = inv * inv * p0.y + 2 * inv * eased * p1.y + eased * eased * p2.y

                            let fadeIn = min(1, t / 0.22)
                            let fadeOut = min(1, (1 - t) / 0.45)
                            let alpha = fadeIn * fadeOut
                            let r = spec.radius * (0.65 + 0.5 * eased)

                            let center = CGPoint(x: x, y: y)
                            let rect = CGRect(x: center.x - r * 2, y: center.y - r * 2, width: r * 4, height: r * 4)
                            ctx.fill(
                                Path(ellipseIn: rect),
                                with: .radialGradient(
                                    Gradient(colors: [
                                        sky.sunburstCore.opacity(0.95 * alpha),
                                        sky.sunburstGlow.opacity(0.55 * alpha),
                                        sky.sunburstGlow.opacity(0),
                                    ]),
                                    center: center,
                                    startRadius: 0,
                                    endRadius: r * 2
                                )
                            )
                        }
                    }
                }
            }
        }
        .task(id: trigger) {
            guard trigger > 0, !reduceMotion else {
                burstStart = nil
                return
            }
            burstStart = .now
            try? await Task.sleep(for: .seconds(Motion.sunburstDuration))
            if !Task.isCancelled {
                burstStart = nil
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
