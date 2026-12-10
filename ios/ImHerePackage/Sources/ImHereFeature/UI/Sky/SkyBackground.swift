import SwiftUI

/// Nền trời phủ toàn màn. Chế độ Tự động trộn màu theo phút (M7) trong phạm vi nền mà không vẽ lại nội dung tab (P2-23);
/// chỉ animate khi người dùng đổi chế độ trong Cài đặt.
struct SkyBackground: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.clock) private var clock
    @AppStorage("skyMode") private var skyMode = Sky.Mode.auto

    var body: some View {
        Group {
            if let fixed = skyMode.fixed {
                SkyMesh(colors: fixed.colors)
            } else {
                TimelineView(.everyMinute) { context in
                    let now = clock.adjust(context.date, calendar: store.calendar)
                    SkyMesh(colors: Sky.colors(at: now, calendar: store.calendar))
                }
            }
        }
        .animation(Motion.skyModeChange, value: skyMode)
        .ignoresSafeArea()
    }
}

/// `MeshGradient` 3×3, điểm giữa lệch nhẹ cho cảm giác tự nhiên.
struct SkyMesh: View {
    let colors: [Color]

    init(sky: Sky) {
        self.colors = sky.colors
    }

    init(colors: [Color]) {
        self.colors = colors
    }

    var body: some View {
        MeshGradient(
            width: 3, height: 3,
            points: [
                [0, 0], [0.5, 0], [1, 0],
                [0, 0.42], [0.62, 0.38], [1, 0.46],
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
}
