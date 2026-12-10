import SwiftUI

/// Logic thuần của lớp khí quyển (Bầu trời sống) — tách riêng để kiểm thử bằng Swift Testing.
enum SkyAtmosphere {
    /// Cổng dừng hoạt ảnh nền: Reduce Motion HOẶC Low Power Mode HOẶC app không ở trạng thái active.
    static func isPaused(reduceMotion: Bool, isLowPower: Bool, isSceneActive: Bool) -> Bool {
        reduceMotion || isLowPower || !isSceneActive
    }

    /// Số sao nối chòm sao ban đêm: `min(streak, 7)` (kẹp không âm).
    static func constellationStarCount(streak: Int) -> Int {
        min(max(streak, 0), 7)
    }

    /// Tiến độ 0…1 của mặt trời (5:00–19:00) hoặc mặt trăng (19:00–5:00) theo giờ thực.
    static func celestialProgress(hourFloat: Double, isNight: Bool) -> Double {
        if isNight {
            let shifted = hourFloat >= 19 ? (hourFloat - 19) : (hourFloat + 5)
            return min(1, max(0, shifted / 10.0))
        } else {
            return min(1, max(0, (hourFloat - 5.0) / 14.0))
        }
    }

    /// Toạ độ chuẩn hoá (0…1) cho mặt trời hoặc mặt trăng theo cung giờ thật.
    /// Ban đêm giữ trăng ở khoảng trời thoáng giữa thẻ nhịp ngày và thẻ hôm nay (tránh pill streak và thẻ kính).
    static func celestialPoint(hourFloat: Double, isNight: Bool) -> CGPoint {
        let p = celestialProgress(hourFloat: hourFloat, isNight: isNight)
        if isNight {
            let x = 0.77 + p * 0.12
            let arc = sin(p * .pi)
            let y = 0.366 - arc * 0.016
            return CGPoint(x: x, y: y)
        } else {
            let x = 0.14 + p * 0.72
            let arc = sin(p * .pi)
            let y = 0.22 - arc * 0.11
            return CGPoint(x: x, y: y)
        }
    }

    /// Độ lệch rất nhẹ cho điểm giữa của `MeshGradient` (trả về `(0, 0)` khi paused).
    static func meshCenterOffset(elapsed: TimeInterval, paused: Bool) -> (dx: Float, dy: Float) {
        guard !paused else { return (0, 0) }
        let dx = Float(sin(elapsed * 0.28) * 0.035)
        let dy = Float(cos(elapsed * 0.22) * 0.025)
        return (dx, dy)
    }

    /// Chu kỳ sao băng hiếm (45s ≥ 40s, chỉ lướt 0.75s mỗi chu kỳ; không vẽ khi paused).
    static let shootingStarPeriod: TimeInterval = 45.0
    static let shootingStarDuration: TimeInterval = 0.75

    /// Tiến độ 0…1 của vệt sao băng hiện tại, hoặc `nil` nếu đang nghỉ / paused.
    static func shootingStarProgress(elapsed: TimeInterval, paused: Bool) -> Double? {
        guard !paused else { return nil }
        let phase = elapsed.truncatingRemainder(dividingBy: shootingStarPeriod)
        let normalized = phase < 0 ? phase + shootingStarPeriod : phase
        let startOffset = shootingStarPeriod - 3.5
        guard normalized >= startOffset, normalized <= startOffset + shootingStarDuration else {
            return nil
        }
        return (normalized - startOffset) / shootingStarDuration
    }

    /// Tối đa opacity cho mây/sao/hạt sau vùng chữ để giữ tương phản WCAG AA ≥ 4.5:1.
    static let maxTextRegionOpacity: Double = 0.14
}

/// Một `Canvas` duy nhất trong `TimelineView` 24fps vẽ toàn bộ lớp khí quyển:
/// - Ban ngày / sáng sớm / hoàng hôn: mặt trời cung giờ thật, tia sáng mềm, mây lụa trôi chậm, hạt nắng, vầng chân trời ấm.
/// - Ban đêm: trăng lưỡi liềm cung giờ thật, sao lấp lánh, chòm sao streak (≤ 7 sao nối), sao băng hiếm (≤ 1 lần / 45s).
/// Khi `paused == true` vẫn vẽ một khung tĩnh đầy đủ ở mốc nghỉ (`elapsed = 0`), không trống trơn.
struct SkyAtmosphereLayer: View {
    let sky: Sky
    let hourFloat: Double
    let streak: Int
    let paused: Bool
    /// Hiện đầy đủ lõi mặt trời, mặt trăng lưỡi liềm và chòm sao streak ở màn có khoảng trời thoáng (Hôm nay);
    /// màn có lưới/form phủ kín (Lịch sử, Cài đặt) chỉ vẽ lớp khí quyển mềm ≤ 14% để không cắt qua chữ.
    var showsCelestialShowcase: Bool = false

    private struct CloudSeed: Sendable {
        let baseX: CGFloat
        let y: CGFloat
        let width: CGFloat
        let height: CGFloat
        let speed: CGFloat
        let opacity: Double
    }

    private struct MoteSeed: Sendable {
        let x: CGFloat
        let y: CGFloat
        let radius: CGFloat
        let phase: Double
        let speed: Double
    }

    private struct StarSeed: Sendable {
        let x: CGFloat
        let y: CGFloat
        let radius: CGFloat
        let phase: Double
        let freq: Double
        let warm: Bool
    }

    // Hạt giống cố định — không cấp phát bộ nhớ trong Canvas mỗi frame.
    private static let clouds: [CloudSeed] = [
        CloudSeed(baseX: 0.12, y: 0.24, width: 0.76, height: 0.10, speed: 0.0055, opacity: 0.14),
        CloudSeed(baseX: 0.72, y: 0.36, width: 0.66, height: 0.085, speed: -0.0042, opacity: 0.13),
        CloudSeed(baseX: 0.34, y: 0.58, width: 0.58, height: 0.075, speed: 0.0038, opacity: 0.11),
        CloudSeed(baseX: 0.62, y: 0.80, width: 0.82, height: 0.105, speed: -0.0048, opacity: 0.12),
    ]

    private static let motes: [MoteSeed] = [
        MoteSeed(x: 0.09, y: 0.21, radius: 2.4, phase: 0.3, speed: 0.55),
        MoteSeed(x: 0.22, y: 0.33, radius: 2.0, phase: 1.4, speed: 0.45),
        MoteSeed(x: 0.80, y: 0.30, radius: 2.8, phase: 2.1, speed: 0.60),
        MoteSeed(x: 0.89, y: 0.37, radius: 1.9, phase: 3.0, speed: 0.50),
        MoteSeed(x: 0.11, y: 0.48, radius: 2.3, phase: 0.8, speed: 0.48),
        MoteSeed(x: 0.87, y: 0.55, radius: 2.4, phase: 4.1, speed: 0.58),
        MoteSeed(x: 0.13, y: 0.68, radius: 2.0, phase: 2.6, speed: 0.42),
        MoteSeed(x: 0.83, y: 0.74, radius: 2.6, phase: 5.0, speed: 0.52),
        MoteSeed(x: 0.32, y: 0.80, radius: 1.9, phase: 1.9, speed: 0.46),
        MoteSeed(x: 0.68, y: 0.82, radius: 2.3, phase: 3.8, speed: 0.54),
        MoteSeed(x: 0.47, y: 0.36, radius: 1.8, phase: 4.7, speed: 0.44),
        MoteSeed(x: 0.60, y: 0.78, radius: 2.0, phase: 0.5, speed: 0.49),
    ]

    private static let stars: [StarSeed] = [
        StarSeed(x: 0.07, y: 0.09, radius: 1.2, phase: 0.2, freq: 1.3, warm: false),
        StarSeed(x: 0.19, y: 0.12, radius: 0.9, phase: 1.1, freq: 1.6, warm: false),
        StarSeed(x: 0.36, y: 0.10, radius: 1.0, phase: 2.0, freq: 1.2, warm: true),
        StarSeed(x: 0.54, y: 0.08, radius: 1.2, phase: 3.1, freq: 1.5, warm: false),
        StarSeed(x: 0.69, y: 0.11, radius: 0.9, phase: 4.0, freq: 1.8, warm: false),
        StarSeed(x: 0.81, y: 0.15, radius: 1.3, phase: 0.7, freq: 1.1, warm: true),
        StarSeed(x: 0.91, y: 0.20, radius: 1.0, phase: 2.4, freq: 1.4, warm: false),
        StarSeed(x: 0.11, y: 0.21, radius: 0.9, phase: 3.5, freq: 1.7, warm: false),
        StarSeed(x: 0.09, y: 0.29, radius: 1.0, phase: 1.5, freq: 1.2, warm: false),
        StarSeed(x: 0.92, y: 0.28, radius: 1.2, phase: 4.8, freq: 1.5, warm: true),
        StarSeed(x: 0.08, y: 0.41, radius: 0.9, phase: 0.9, freq: 1.3, warm: false),
        StarSeed(x: 0.91, y: 0.44, radius: 1.2, phase: 2.8, freq: 1.6, warm: false),
        StarSeed(x: 0.13, y: 0.55, radius: 1.1, phase: 3.9, freq: 1.2, warm: true),
        StarSeed(x: 0.88, y: 0.59, radius: 0.9, phase: 1.7, freq: 1.4, warm: false),
        StarSeed(x: 0.09, y: 0.70, radius: 1.2, phase: 5.2, freq: 1.5, warm: false),
        StarSeed(x: 0.90, y: 0.72, radius: 1.0, phase: 0.4, freq: 1.8, warm: false),
        StarSeed(x: 0.21, y: 0.78, radius: 1.2, phase: 2.2, freq: 1.3, warm: true),
        StarSeed(x: 0.78, y: 0.79, radius: 1.1, phase: 4.3, freq: 1.2, warm: false),
        StarSeed(x: 0.37, y: 0.82, radius: 0.9, phase: 1.3, freq: 1.7, warm: false),
        StarSeed(x: 0.63, y: 0.83, radius: 1.0, phase: 3.4, freq: 1.4, warm: false),
        StarSeed(x: 0.49, y: 0.37, radius: 0.9, phase: 5.5, freq: 1.6, warm: false),
        StarSeed(x: 0.74, y: 0.39, radius: 1.0, phase: 2.9, freq: 1.1, warm: true),
        StarSeed(x: 0.19, y: 0.38, radius: 0.9, phase: 0.6, freq: 1.5, warm: false),
        StarSeed(x: 0.73, y: 0.19, radius: 1.0, phase: 4.5, freq: 1.3, warm: false),
    ]

    /// 7 đỉnh chòm sao uốn mềm trong khoảng trời thoáng phía trên khung ngắm (bên trái mặt trăng).
    private static let constellationNodes: [CGPoint] = [
        CGPoint(x: 0.09, y: 0.364),
        CGPoint(x: 0.19, y: 0.348),
        CGPoint(x: 0.30, y: 0.369),
        CGPoint(x: 0.41, y: 0.350),
        CGPoint(x: 0.52, y: 0.367),
        CGPoint(x: 0.62, y: 0.351),
        CGPoint(x: 0.70, y: 0.365),
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: paused)) { context in
            let elapsed = paused ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas(opaque: false, rendersAsynchronously: true) { ctx, size in
                if sky.isDark {
                    drawNight(in: &ctx, size: size, elapsed: elapsed)
                } else {
                    drawDaylight(in: &ctx, size: size, elapsed: elapsed)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Ban ngày / Sáng sớm / Hoàng hôn

    private func drawDaylight(in ctx: inout GraphicsContext, size: CGSize, elapsed: TimeInterval) {
        let w = size.width
        let h = size.height
        let normalizedSun = SkyAtmosphere.celestialPoint(hourFloat: hourFloat, isNight: false)
        let sunCenter = CGPoint(x: normalizedSun.x * w, y: normalizedSun.y * h)
        let pulse = paused ? 1.0 : (0.96 + 0.06 * (0.5 + 0.5 * sin(elapsed * 0.52)))

        // 1. Vầng sáng mặt trời dịu phía sau lớp kính (opacity kẹp ≤ 14% ở vùng phủ rộng)
        let outerRadius = min(w, h) * 0.42 * pulse
        let outerRect = CGRect(
            x: sunCenter.x - outerRadius,
            y: sunCenter.y - outerRadius,
            width: outerRadius * 2,
            height: outerRadius * 2
        )
        ctx.fill(
            Path(ellipseIn: outerRect),
            with: .radialGradient(
                Gradient(colors: [
                    sky.sunCore.opacity(0.14),
                    sky.sunGlow.opacity(0.10),
                    sky.sunGlow.opacity(0.0),
                ]),
                center: sunCenter,
                startRadius: 0,
                endRadius: outerRadius
            )
        )

        // Lõi mặt trời nhỏ mềm chỉ hiện trên màn có khoảng trời thoáng (không cắt qua tiêu đề Lịch sử/Cài đặt)
        if showsCelestialShowcase {
            let coreRadius: CGFloat = 18
            let coreRect = CGRect(
                x: sunCenter.x - coreRadius,
                y: sunCenter.y - coreRadius,
                width: coreRadius * 2,
                height: coreRadius * 2
            )
            ctx.fill(
                Path(ellipseIn: coreRect),
                with: .radialGradient(
                    Gradient(colors: [
                        sky.sunCore.opacity(0.45),
                        sky.sunGlow.opacity(0.16),
                        sky.sunGlow.opacity(0.0),
                    ]),
                    center: sunCenter,
                    startRadius: 0,
                    endRadius: coreRadius
                )
            )
        }

        // 2. Mây lụa trôi chậm (gradient mềm trong 1 Canvas, không dùng .blur SwiftUI, opacity ≤ 14%)
        for cloud in Self.clouds {
            let drift = paused ? 0 : CGFloat(elapsed) * cloud.speed
            var nx = (cloud.baseX + drift).truncatingRemainder(dividingBy: 1.5)
            if nx < -0.25 { nx += 1.5 }
            if nx > 1.25 { nx -= 1.5 }
            let cx = nx * w
            let cy = cloud.y * h
            let cw = cloud.width * w
            let ch = cloud.height * h

            drawSoftCloud(
                in: &ctx,
                center: CGPoint(x: cx, y: cy),
                width: cw,
                height: ch,
                tint: sky.cloudTint,
                opacity: min(cloud.opacity, SkyAtmosphere.maxTextRegionOpacity)
            )
        }

        // 3. Chân trời ấm nhẹ ở đáy màn (≤ 12%)
        let horizonCenter = CGPoint(x: w * 0.5, y: h * 0.96)
        let horizonRadius = max(w * 0.65, 240)
        ctx.fill(
            Path(ellipseIn: CGRect(
                x: horizonCenter.x - horizonRadius,
                y: horizonCenter.y - horizonRadius * 0.55,
                width: horizonRadius * 2,
                height: horizonRadius * 1.1
            )),
            with: .radialGradient(
                Gradient(colors: [
                    sky.horizonGlow.opacity(0.12),
                    sky.horizonGlow.opacity(0.0),
                ]),
                center: horizonCenter,
                startRadius: 0,
                endRadius: horizonRadius
            )
        )

        // 4. Hạt nắng lơ lửng chậm (≤ 14% opacity phía sau vùng chữ)
        for mote in Self.motes {
            let swayX = paused ? 0 : CGFloat(sin(elapsed * mote.speed + mote.phase)) * 8
            let swayY = paused ? 0 : CGFloat(cos(elapsed * mote.speed * 0.8 + mote.phase)) * 10
            let alpha = paused
                ? 0.12
                : (0.06 + 0.08 * (0.5 + 0.5 * sin(elapsed * mote.speed * 1.2 + mote.phase)))
            let center = CGPoint(x: mote.x * w + swayX, y: mote.y * h + swayY)
            let r = mote.radius * 2.2
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                with: .radialGradient(
                    Gradient(colors: [
                        sky.sunCore.opacity(min(alpha, SkyAtmosphere.maxTextRegionOpacity)),
                        sky.sunGlow.opacity(0),
                    ]),
                    center: center,
                    startRadius: 0,
                    endRadius: r
                )
            )
        }
    }

    private func drawSoftCloud(
        in ctx: inout GraphicsContext,
        center: CGPoint,
        width: CGFloat,
        height: CGFloat,
        tint: Color,
        opacity: Double
    ) {
        ctx.drawLayer { layer in
            layer.translateBy(x: center.x, y: center.y)
            layer.scaleBy(x: 1.0, y: max(0.2, height / max(1, width)))
            let r = width * 0.5
            let circle = Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
            layer.fill(
                circle,
                with: .radialGradient(
                    Gradient(colors: [
                        tint.opacity(opacity),
                        tint.opacity(opacity * 0.45),
                        tint.opacity(0),
                    ]),
                    center: .zero,
                    startRadius: 0,
                    endRadius: r
                )
            )
        }
    }

    // MARK: - Ban đêm

    private func drawNight(in ctx: inout GraphicsContext, size: CGSize, elapsed: TimeInterval) {
        let w = size.width
        let h = size.height

        // 1. Sương đêm mềm phía dưới (≤ 12%)
        let hazeCenter = CGPoint(x: w * 0.5, y: h * 0.94)
        let hazeRadius = max(w * 0.62, 220)
        ctx.fill(
            Path(ellipseIn: CGRect(
                x: hazeCenter.x - hazeRadius,
                y: hazeCenter.y - hazeRadius * 0.5,
                width: hazeRadius * 2,
                height: hazeRadius
            )),
            with: .radialGradient(
                Gradient(colors: [
                    sky.horizonGlow.opacity(0.12),
                    sky.horizonGlow.opacity(0),
                ]),
                center: hazeCenter,
                startRadius: 0,
                endRadius: hazeRadius
            )
        )

        // 2. Quầng trăng dịu (≤ 14%); mặt trăng lưỡi liềm sắc nét chỉ vẽ trên khoảng trời thoáng màn Hôm nay
        let normalizedMoon = SkyAtmosphere.celestialPoint(hourFloat: hourFloat, isNight: true)
        let moonCenter = CGPoint(x: normalizedMoon.x * w, y: normalizedMoon.y * h)
        let glowRadius: CGFloat = 76
        ctx.fill(
            Path(ellipseIn: CGRect(
                x: moonCenter.x - glowRadius,
                y: moonCenter.y - glowRadius,
                width: glowRadius * 2,
                height: glowRadius * 2
            )),
            with: .radialGradient(
                Gradient(colors: [
                    sky.moonGlow.opacity(0.14),
                    sky.moonGlow.opacity(0.05),
                    sky.moonGlow.opacity(0),
                ]),
                center: moonCenter,
                startRadius: 0,
                endRadius: glowRadius
            )
        )
        if showsCelestialShowcase {
            drawCrescentMoon(in: &ctx, center: moonCenter, radius: 11.5)
        }

        // 3. Sao nền lấp lánh (giữ dịu ≤ 14% sau vùng chữ)
        for star in Self.stars {
            let twinkle = paused ? 0.72 : (0.35 + 0.65 * (0.5 + 0.5 * sin(elapsed * star.freq + star.phase)))
            let opacity = min(0.14, 0.05 + 0.09 * twinkle)
            let p = CGPoint(x: star.x * w, y: star.y * h)
            let r = star.radius
            let color = star.warm ? sky.starWarmColor : sky.starColor
            ctx.fill(
                Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                with: .color(color.opacity(opacity))
            )
        }

        // 4. Chòm sao streak ban đêm (số sao nối = min(streak, 7)) trên khoảng trời thoáng màn Hôm nay
        let count = SkyAtmosphere.constellationStarCount(streak: streak)
        if showsCelestialShowcase && count > 0 {
            let points = Self.constellationNodes.prefix(count).map {
                CGPoint(x: $0.x * w, y: $0.y * h)
            }
            if points.count >= 2 {
                var line = Path()
                line.move(to: points[0])
                for pt in points.dropFirst() {
                    line.addLine(to: pt)
                }
                ctx.stroke(
                    line,
                    with: .color(sky.starColor.opacity(0.14)),
                    style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [2, 3.5])
                )
            }
            for (idx, pt) in points.enumerated() {
                let twinkle = paused ? 0.85 : (0.6 + 0.4 * (0.5 + 0.5 * sin(elapsed * 1.1 + Double(idx) * 0.9)))
                let haloR: CGFloat = 5.5
                ctx.fill(
                    Path(ellipseIn: CGRect(x: pt.x - haloR, y: pt.y - haloR, width: haloR * 2, height: haloR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [sky.starWarmColor.opacity(0.14 * twinkle), .clear]),
                        center: pt,
                        startRadius: 0,
                        endRadius: haloR
                    )
                )
                let dotR: CGFloat = idx.isMultiple(of: 2) ? 2.0 : 1.6
                let dotColor = idx.isMultiple(of: 2) ? sky.starWarmColor : sky.starColor
                ctx.fill(
                    Path(ellipseIn: CGRect(x: pt.x - dotR, y: pt.y - dotR, width: dotR * 2, height: dotR * 2)),
                    with: .color(dotColor.opacity(0.72 * twinkle))
                )
            }
        }

        // 5. Sao băng hiếm (≤ 1 lần / 45s, tắt khi paused)
        if let shoot = SkyAtmosphere.shootingStarProgress(elapsed: elapsed, paused: paused) {
            let eased = 1 - pow(1 - shoot, 3)
            let start = CGPoint(x: w * 0.14, y: h * 0.14)
            let travel = CGPoint(x: w * 0.36, y: h * 0.11)
            let head = CGPoint(x: start.x + travel.x * eased, y: start.y + travel.y * eased)
            let tailLength: CGFloat = 58
            let angle = atan2(travel.y, travel.x)
            let tail = CGPoint(
                x: head.x - cos(angle) * tailLength,
                y: head.y - sin(angle) * tailLength
            )
            let fade = sin(shoot * .pi)
            var trail = Path()
            trail.move(to: tail)
            trail.addLine(to: head)
            ctx.stroke(
                trail,
                with: .linearGradient(
                    Gradient(colors: [
                        sky.shootingStarColor.opacity(0),
                        sky.shootingStarColor.opacity(0.65 * fade),
                    ]),
                    startPoint: tail,
                    endPoint: head
                ),
                style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
            )
        }
    }

    /// Vẽ trăng lưỡi liềm sắc nét bằng phép trừ hình tròn (destinationOut trong layer cục bộ).
    private func drawCrescentMoon(in ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        ctx.drawLayer { layer in
            let full = Path(ellipseIn: CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            ))
            layer.fill(full, with: .color(sky.moonColor.opacity(0.88)))
            layer.blendMode = .destinationOut
            let cutout = Path(ellipseIn: CGRect(
                x: center.x - radius * 0.45,
                y: center.y - radius * 1.18,
                width: radius * 1.85,
                height: radius * 1.85
            ))
            layer.fill(cutout, with: .color(.white))
        }
    }
}
