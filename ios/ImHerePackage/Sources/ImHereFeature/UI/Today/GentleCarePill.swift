import SwiftUI

struct GentleCarePill: View {
    @Environment(\.sky) private var sky
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(Companion.storageKey) private var companion = Companion.dom

    let prompt: CarePrompt
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 8) {
            if typeSize < .accessibility3 {
                Group {
                    if companion.isVisible {
                        CompanionView(sky: sky, mood: .waiting, size: 26, kind: companion, isStatic: true)
                    } else {
                        Image(systemName: prompt.kind == .missed ? "sun.haze.fill" : "moon.stars.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(sky.inkSecondary)
                            .frame(width: 26)
                    }
                }
                .accessibilityHidden(true)
            }

            Text(prompt.message)
                .font(.footnote.weight(.medium))
                .foregroundStyle(sky.ink)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.85)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(sky.inkSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ẩn lời hỏi thăm")
            .accessibilityHint("Không hiện lại cho ngày này")
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .glassCard(cornerRadius: 20)
    }
}
