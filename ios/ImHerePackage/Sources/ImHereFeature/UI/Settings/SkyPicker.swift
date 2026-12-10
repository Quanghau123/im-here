import SwiftUI

/// 5 ô xem trước chế độ bầu trời: Tự động (4 dải trời ghép + đồng hồ) và 4 khung cố định.
/// Có viền trong 1pt cho ô Đêm (P2-20) và viền chọn trượt mượt bằng `matchedGeometryEffect` (M14).
struct SkyPicker: View {
    @Binding var mode: Sky.Mode
    @Environment(\.sky) private var sky
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Namespace private var selectionNamespace

    var body: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 10),
            count: typeSize.isAccessibilitySize ? 3 : 5
        )
        LazyVGrid(columns: columns, spacing: 16) {
            ForEach(Sky.Mode.allCases) { option in
                let isSelected = mode == option
                Button {
                    if reduceMotion {
                        mode = option
                    } else {
                        withAnimation(Motion.pickerSelect) {
                            mode = option
                        }
                    }
                } label: {
                    VStack(spacing: 6) {
                        preview(option)
                            .aspectRatio(3 / 4, contentMode: .fit)
                            .clipShape(.rect(cornerRadius: 12))
                            .overlay {
                                // P2-20: viền trong white 12% 1pt giúp ô Đêm không chìm vào nền đêm.
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(Sky.previewInnerBorder, lineWidth: 1)
                            }
                            .overlay {
                                if isSelected {
                                    selectionRing
                                }
                            }
                        Text(option.title)
                            .font(.caption2.weight(isSelected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                            .foregroundStyle(isSelected ? sky.ink : sky.inkSecondary)
                    }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Bầu trời \(option.title)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 8)
        .sensoryFeedback(.selection, trigger: mode)
    }

    @ViewBuilder
    private var selectionRing: some View {
        let ring = RoundedRectangle(cornerRadius: 15)
            .strokeBorder(sky.accent, lineWidth: 2.5)
            .padding(-4)

        if reduceMotion {
            ring
        } else {
            ring.matchedGeometryEffect(id: "sel", in: selectionNamespace)
        }
    }

    @ViewBuilder
    private func preview(_ option: Sky.Mode) -> some View {
        if let fixed = option.fixed {
            SkyMesh(sky: fixed)
        } else {
            HStack(spacing: 0) {
                ForEach([Sky.dawn, .day, .dusk, .night], id: \.self) { slice in
                    SkyMesh(sky: slice)
                }
            }
            .overlay {
                Image(systemName: "clock.fill")
                    .font(.footnote)
                    .foregroundStyle(Sky.onPhoto)
                    .shadow(color: Sky.shadow.opacity(0.4), radius: 2)
            }
        }
    }
}
