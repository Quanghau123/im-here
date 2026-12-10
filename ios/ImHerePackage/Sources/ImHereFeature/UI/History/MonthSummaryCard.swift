import SwiftUI

/// Thẻ tóm tắt nhịp tháng hiện tại đầu màn Lịch sử (Hướng B):
/// vòng tỉ lệ ngày làm + tiêu đề "Nhịp tháng N" + huy hiệu sớm TB (nếu sớm) + cặp giờ đến / giờ làm TB.
struct MonthSummaryCard: View {
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    let summary: HistorySummary

    @ScaledMetric(relativeTo: .body) private var ringDiameter: CGFloat = 72
    @ScaledMetric(relativeTo: .headline) private var ringValueSize: CGFloat = 18
    @ScaledMetric(relativeTo: .caption2) private var ringCaptionSize: CGFloat = 11

    private var clampedRingSize: CGFloat { min(ringDiameter, 96) }

    var body: some View {
        let rootLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 16))

        rootLayout {
            attendanceRing
            infoBlock
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .summaryGlassCard(cornerRadius: Metrics.summaryCardCorner, sky: sky)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var attendanceRing: some View {
        let size = clampedRingSize
        let strokeWidth: CGFloat = 6.5
        return ZStack {
            Circle()
                .stroke(sky.track, lineWidth: strokeWidth)
                .padding(strokeWidth / 2)
            Circle()
                .trim(from: 0, to: summary.attendanceRatio)
                .stroke(sky.accent, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(strokeWidth / 2)
                .animation(reduceMotion ? nil : Motion.numericSmooth, value: summary.attendanceRatio)
            VStack(spacing: 1) {
                Text("\(summary.presentDays)/\(summary.requiredDays)")
                    .font(.system(size: min(ringValueSize, 24), weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(sky.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("ngày")
                    .font(.system(size: min(ringCaptionSize, 14), weight: .medium))
                    .foregroundStyle(sky.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(10)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var infoBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                headerRow
                if summary.presentDays > 0 {
                    completionRow
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(sky.inkSecondary)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(summary.completeDays)))
                        .animation(Motion.numericSmooth, value: summary.completeDays)
                        .accessibilityHidden(true)
                }
            }
            statsPair
        }
    }

    private var headerRow: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))

        return layout {
            Text("Nhịp tháng \(summary.month)")
                .font(.system(.callout, design: .rounded, weight: .semibold))
                .foregroundStyle(sky.ink)
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 4)
            }
            if let badge = summary.earlyBadgeText {
                Text(badge)
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(sky.inkSecondary)
                    .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
            }
        }
    }

    private var statsPair: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))

        return layout {
            statColumn(
                value: summary.averageArrivalText,
                label: "Giờ đến TB",
                numericValue: Double(summary.averageArrivalTotalMinutes ?? 0)
            )
            .frame(maxWidth: .infinity, alignment: .leading)

            statColumn(
                value: summary.averageWorkedText,
                label: "Giờ làm TB",
                numericValue: Double(summary.averageWorkedMinutes ?? 0)
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func statColumn(value: String, label: String, numericValue: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(.title2, design: .rounded, weight: .bold).monospacedDigit())
                .foregroundStyle(sky.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: numericValue))
                .animation(Motion.numericSmooth, value: value)
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(sky.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var completionRow: Text {
        var counts = Text("\(summary.completeDays) ngày trọn vẹn")
        for status in HalfDayStatus.allCases {
            if let count = summary.pastHalfDays[status] {
                counts = Text("\(counts) · \(count) nửa ngày") // Không chèn SF Symbol trong Text: Accessibility Audit báo nhầm "Text clipped"; dấu ◐ đã có ngay ở ô lưới bên dưới.
            }
        }
        return counts
    }

    private var accessibilityLabel: String {
        var parts = [
            "Nhịp tháng \(summary.month)",
            "có mặt \(summary.presentDays) trên \(summary.requiredDays) ngày",
        ]
        if summary.presentDays > 0 {
            parts.append("\(summary.completeDays) ngày trọn vẹn")
        }
        for status in HalfDayStatus.allCases {
            if let count = summary.pastHalfDays[status] {
                parts.append("\(count) nửa ngày, \(status.label)")
            }
        }
        if let early = summary.earlyAverageMinutes, early > 0 {
            parts.append("sớm trung bình \(DayText.duration(minutes: early))")
        }
        if summary.averageArrivalHour != nil {
            parts.append("giờ đến trung bình \(summary.averageArrivalText)")
        } else {
            parts.append("chưa có giờ đến trung bình")
        }
        if let worked = summary.averageWorkedMinutes {
            parts.append("giờ làm trung bình \(DayText.duration(minutes: worked))")
        } else {
            parts.append("chưa có giờ làm trung bình")
        }
        return parts.joined(separator: ", ")
    }
}
