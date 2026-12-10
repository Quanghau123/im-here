import SwiftUI

struct SettingsValueRow: View {
    @Environment(\.sky) private var sky
    @Environment(\.dynamicTypeSize) private var typeSize

    let title: String
    let value: String

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                valueText
            }
        } else {
            LabeledContent {
                valueText
            } label: {
                Text(title)
            }
        }
    }

    private var valueText: some View {
        Text(value)
            .foregroundStyle(sky.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
