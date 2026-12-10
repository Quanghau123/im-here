import SwiftUI

struct StreakPill: View {
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let streak: Int
    let flame: StreakFlameState
    var bestStreak: Int = 0
    var bounceCount: Int = 0

    var body: some View {
        HStack(spacing: 5) {
            StreakFlame(state: flame, bounceCount: bounceCount)
            Text(title)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(streak)))
                .monospacedDigit()
                .foregroundStyle(sky.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(.footnote, design: .rounded, weight: .semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .glassPill()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var title: String {
        let current = streak > 0 ? "\(streak) ngày" : "Chưa có streak"
        return bestStreak > 0 ? "\(current) · Kỷ lục \(bestStreak)" : current
    }

    private var accessibilityLabel: String {
        var label = streak > 0 ? "Chuỗi \(streak) ngày liên tiếp" : "Chưa có streak"
        if case let .half(status, isToday) = flame {
            let day = isToday ? "hôm nay" : "ngày làm gần nhất"
            label += ", \(day) \(status.label)"
        }
        if bestStreak > 0 {
            label += ", kỷ lục \(bestStreak) ngày"
        }
        return label
    }
}

struct StreakFlame: View {
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var flameSize: CGFloat = 15

    let state: StreakFlameState
    let bounceCount: Int

    var body: some View {
        ZStack {
            if reduceMotion {
                glyph
                    .id(fillFraction)
                    .transition(.opacity)
            } else {
                glyph
                    .symbolEffect(.bounce.up, value: bounceCount)
            }
        }
        .font(.system(size: min(flameSize, 22), weight: .semibold))
        .accessibilityHidden(true)
    }

    private var fillFraction: CGFloat {
        switch state {
        case .empty: 0
        case .half: 0.48
        case .full: 1
        }
    }

    private var glyph: some View {
        ZStack {
            Image(systemName: "flame.fill")
                .foregroundStyle(sky.accent)
                .mask(FlameFillMask(fillFraction: fillFraction))
            Image(systemName: "flame")
                .foregroundStyle(state == .empty ? sky.inkSecondary : sky.accent)
                .opacity(state == .full ? 0 : 1)
        }
    }
}

private struct FlameFillMask: Shape {
    var fillFraction: CGFloat

    var animatableData: CGFloat {
        get { fillFraction }
        set { fillFraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let height = rect.height * min(1, max(0, fillFraction))
        return Path(CGRect(x: rect.minX, y: rect.maxY - height, width: rect.width, height: height))
    }
}
