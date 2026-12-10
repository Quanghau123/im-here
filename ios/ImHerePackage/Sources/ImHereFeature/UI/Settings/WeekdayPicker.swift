import SwiftUI

/// 7 nút tròn T2…CN ánh xạ sang `Calendar` weekday (2…7, 1). Luôn giữ ít nhất 1 ngày làm việc.
struct WeekdayPicker: View {
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let workDays: Set<Int>
    let onChange: (Set<Int>) -> Void

    private static let options: [(short: String, weekday: Int)] = [
        ("T2", 2),
        ("T3", 3),
        ("T4", 4),
        ("T5", 5),
        ("T6", 6),
        ("T7", 7),
        ("CN", 1),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Self.options, id: \.weekday) { option in
                let isSelected = workDays.contains(option.weekday)
                Button {
                    toggle(option.weekday)
                } label: {
                    Text(option.short)
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 40, height: 40)
                        .foregroundStyle(isSelected ? sky.inkInverse : sky.inkSecondary)
                        .background(isSelected ? sky.ink : sky.ink.opacity(0.08), in: .circle)
                        // M14: nền nút chuyển mượt; Reduce Motion đổi tức thì.
                        .animation(reduceMotion ? nil : Motion.pickerSelect, value: isSelected)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityShowsLargeContentViewer {
                    Text(option.short)
                }
                .accessibilityLabel(DayText.weekdayName(option.weekday))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: workDays)
        .padding(.vertical, 4)
    }

    private func toggle(_ weekday: Int) {
        var updated = workDays
        if updated.contains(weekday) {
            guard updated.count > 1 else { return }
            updated.remove(weekday)
        } else {
            updated.insert(weekday)
        }
        onChange(updated)
    }
}
