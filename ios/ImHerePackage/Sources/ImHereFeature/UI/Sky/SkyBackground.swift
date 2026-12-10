import SwiftUI

/// Nền trời sống phủ toàn màn: `SkyMesh` ở dưới (chế độ Tự động trộn màu theo phút M7, điểm giữa thở cực nhẹ),
/// `SkyAtmosphereLayer` (1 Canvas 24fps) ở trên, cả hai dừng hoàn toàn khi Reduce Motion / Low Power / không active.
/// Mọi state hoạt ảnh và power monitor nằm cục bộ trong `SkyBackground` để giữ P2-23 (TabView không vẽ lại theo nhịp).
struct SkyBackground: View {
    var showsCelestialShowcase: Bool = false
    var paused: Bool = false

    @Environment(AttendanceStore.self) private var store
    @Environment(\.clock) private var clock
    @Environment(\.todayStart) private var todayStart
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("skyMode") private var skyMode = Sky.Mode.auto

    @State private var powerMonitor = AmbientPowerMonitor()

    private var isPaused: Bool {
        paused || SkyAtmosphere.isPaused(
            reduceMotion: reduceMotion,
            isLowPower: powerMonitor.isLowPowerModeEnabled,
            isSceneActive: scenePhase == .active
        )
    }

    var body: some View {
        let streak = store.streak(today: todayStart)
        let paused = isPaused

        ZStack {
            if let fixed = skyMode.fixed {
                BreathingSkyMesh(colors: fixed.colors, paused: paused)
                SkyAtmosphereLayer(
                    sky: fixed,
                    hourFloat: fixed.representativeHour,
                    streak: streak,
                    paused: paused,
                    showsCelestialShowcase: showsCelestialShowcase
                )
            } else {
                TimelineView(.everyMinute) { context in
                    let now = clock.adjust(context.date, calendar: store.calendar)
                    let parts = store.calendar.dateComponents([.hour, .minute], from: now)
                    let hour = parts.hour ?? 0
                    let minute = parts.minute ?? 0
                    let activeSky = Sky.forHour(hour)
                    let hourFloat = Double(hour) + Double(minute) / 60.0

                    ZStack {
                        BreathingSkyMesh(colors: Sky.colors(at: now, calendar: store.calendar), paused: paused)
                        SkyAtmosphereLayer(
                            sky: activeSky,
                            hourFloat: hourFloat,
                            streak: streak,
                            paused: paused,
                            showsCelestialShowcase: showsCelestialShowcase
                        )
                    }
                }
            }
        }
        .animation(Motion.skyModeChange, value: skyMode)
        .ignoresSafeArea()
        .task {
            await powerMonitor.observe()
        }
    }
}

/// `SkyMesh` có điểm giữa dao động rất nhẹ (~20fps) khi không paused; khi paused trả về toạ độ gốc `[0.62, 0.38]`.
private struct BreathingSkyMesh: View {
    let colors: [Color]
    let paused: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: paused)) { context in
            let elapsed = paused ? 0 : context.date.timeIntervalSinceReferenceDate
            let drift = SkyAtmosphere.meshCenterOffset(elapsed: elapsed, paused: paused)
            SkyMesh(colors: colors, centerOffset: drift)
        }
    }
}

/// `MeshGradient` 3×3, điểm giữa lệch nhẹ cho cảm giác tự nhiên.
struct SkyMesh: View {
    let colors: [Color]
    var centerOffset: (dx: Float, dy: Float) = (0, 0)

    init(sky: Sky) {
        self.colors = sky.colors
    }

    init(colors: [Color], centerOffset: (dx: Float, dy: Float) = (0, 0)) {
        self.colors = colors
        self.centerOffset = centerOffset
    }

    var body: some View {
        MeshGradient(
            width: 3, height: 3,
            points: [
                [0, 0], [0.5, 0], [1, 0],
                [0, 0.42], [0.62 + centerOffset.dx, 0.38 + centerOffset.dy], [1, 0.46],
                [0, 1], [0.45, 1], [1, 1],
            ],
            colors: colors
        )
    }
}

extension View {
    /// Kính: Liquid Glass trên iOS 26, material mỏng trên iOS 18–25.
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat, enabled: Bool = true) -> some View {
        if !enabled {
            self
        } else if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius))
        }
    }

    /// Viên thuốc kính cho streak pill và nút hành động phụ.
    @ViewBuilder
    func glassPill(interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: .capsule)
            } else {
                self.glassEffect(.regular, in: .capsule)
            }
        } else {
            self.background(.ultraThinMaterial, in: .capsule)
        }
    }

    /// Thẻ kính nổi đục hơn cho khối tóm tắt đầu màn Lịch sử.
    @ViewBuilder
    func summaryGlassCard(cornerRadius: CGFloat, sky: Sky) -> some View {
        if #available(iOS 26.0, *) {
            self
                .background(sky.summaryCardTint, in: .rect(cornerRadius: cornerRadius))
                .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self
                .background(sky.summaryCardTint, in: .rect(cornerRadius: cornerRadius))
                .background(.regularMaterial, in: .rect(cornerRadius: cornerRadius))
        }
    }

    /// Thẻ kính nhẹ cho từng tháng trong Lịch sử (tách độ sâu với thẻ tóm tắt).
    func softGlassCard(cornerRadius: CGFloat, sky: Sky) -> some View {
        self
            .background(sky.softCardSurface, in: .rect(cornerRadius: cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(sky.softCardBorder, lineWidth: 1)
            }
    }
}
