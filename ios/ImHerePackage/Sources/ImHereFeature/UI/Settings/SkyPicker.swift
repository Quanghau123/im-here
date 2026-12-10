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
                .overlay {
                    SkyMiniScene(sky: fixed)
                }
        } else {
            HStack(spacing: 0) {
                ForEach([Sky.dawn, .day, .dusk, .night], id: \.self) { slice in
                    SkyMesh(sky: slice)
                }
            }
            .overlay {
                Circle()
                    .fill(Sky.autoBadgeFill)
                    .frame(width: 22, height: 22)
                    .shadow(color: Sky.shadow.opacity(0.2), radius: 3, y: 1)
                    .overlay {
                        Image(systemName: "clock")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Sky.autoBadgeInk)
                    }
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Cảnh quang học tĩnh thu nhỏ bên trong 4 ô xem trước cố định của `SkyPicker` (mặt trời, mây, hoàng hôn, trăng & sao).
private struct SkyMiniScene: View {
    let sky: Sky

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                switch sky {
                case .dawn:
                    // Mặt trời mọc dịu ở giữa + vệt mây mỏng phía trên
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [sky.sunCore.opacity(0.95), sky.sunGlow.opacity(0.28), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: w * 0.24
                            )
                        )
                        .frame(width: w * 0.48, height: w * 0.48)
                        .position(x: w * 0.5, y: h * 0.54)

                    Ellipse()
                        .fill(
                            RadialGradient(
                                colors: [sky.cloudTint.opacity(0.55), sky.cloudTint.opacity(0.22), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: w * 0.36
                            )
                        )
                        .frame(width: w * 0.72, height: max(8, h * 0.16))
                        .position(x: w * 0.44, y: h * 0.27)

                case .day:
                    // Mặt trời nhỏ góc trên phải + dải mây trắng mềm
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [sky.sunCore, sky.sunGlow.opacity(0.32), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: w * 0.19
                            )
                        )
                        .frame(width: w * 0.38, height: w * 0.38)
                        .position(x: w * 0.74, y: h * 0.22)

                    Ellipse()
                        .fill(
                            RadialGradient(
                                colors: [sky.cloudTint.opacity(0.75), sky.cloudTint.opacity(0.32), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: w * 0.36
                            )
                        )
                        .frame(width: w * 0.72, height: max(9, h * 0.18))
                        .position(x: w * 0.40, y: h * 0.48)

                case .dusk:
                    // Vầng mặt trời lặn ấm gần chân trời
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [sky.sunCore.opacity(0.95), sky.sunGlow.opacity(0.32), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: w * 0.27
                            )
                        )
                        .frame(width: w * 0.54, height: w * 0.54)
                        .position(x: w * 0.5, y: h * 0.68)

                case .night:
                    // Trăng lưỡi liềm góc trên phải + 3 chấm sao nhỏ
                    Image(systemName: "moon.fill")
                        .font(.system(size: max(9, w * 0.21)))
                        .foregroundStyle(sky.moonColor)
                        .position(x: w * 0.75, y: h * 0.22)

                    Circle()
                        .fill(sky.starColor)
                        .frame(width: 2.2, height: 2.2)
                        .position(x: w * 0.26, y: h * 0.28)
                    Circle()
                        .fill(sky.starColor.opacity(0.75))
                        .frame(width: 2.0, height: 2.0)
                        .position(x: w * 0.46, y: h * 0.46)
                    Circle()
                        .fill(sky.starColor.opacity(0.60))
                        .frame(width: 1.8, height: 1.8)
                        .position(x: w * 0.22, y: h * 0.62)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
