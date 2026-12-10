import SwiftUI

/// Ô chọn linh vật, cùng kiểu viền chọn với `SkyPicker`.
struct CompanionPicker: View {
    @Binding var selection: Companion
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 2 : 3)
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(Companion.allCases) { option in
                let isSelected = selection == option
                Button {
                    withAnimation(reduceMotion ? nil : Motion.pickerSelect) {
                        selection = option
                    }
                } label: {
                    VStack(spacing: 6) {
                        preview(option)
                            .frame(maxWidth: .infinity, minHeight: 64)
                            .background(sky.track.opacity(0.35), in: .rect(cornerRadius: 12))
                            .overlay {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 15)
                                        .strokeBorder(sky.accent, lineWidth: 2.5)
                                        .padding(-4)
                                }
                            }
                        Text(option.title)
                            .font(.caption.weight(isSelected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(isSelected ? sky.ink : sky.inkSecondary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Linh vật \(option.title)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 8)
        .sensoryFeedback(.selection, trigger: selection)
    }

    @ViewBuilder
    private func preview(_ option: Companion) -> some View {
        if option.isVisible {
            CompanionView(sky: sky, mood: .happy, size: 44, kind: option)
        } else {
            Image(systemName: "nosign")
                .font(.title2)
                .foregroundStyle(sky.inkSecondary)
                .accessibilityHidden(true)
        }
    }
}
