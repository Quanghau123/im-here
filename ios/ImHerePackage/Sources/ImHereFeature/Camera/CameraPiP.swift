import SwiftUI

struct CameraPiP<Content: View>: View {
    let facing: CameraFacing
    @Binding var corner: PiPCorner
    @Binding var isDragging: Bool
    let isEnabled: Bool
    let swap: () -> Void
    @ViewBuilder let content: Content

    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var isTouching = false
    @State private var translation: CGSize = .zero
    @State private var target: PiPCorner?
    @State private var landings = 0

    private let threshold: CGFloat = 10

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let anchor = PhotoPiPStyle.camera.rect(in: size, corner: corner)
            let animatesSwap = !reduceMotion && !isDragging
            let center = CGPoint(
                x: rubberBand(anchor.midX + translation.width, min: anchor.width / 2, max: size.width - anchor.width / 2),
                y: rubberBand(anchor.midY + translation.height, min: anchor.height / 2, max: size.height - anchor.height / 2)
            )
            ZStack {
                if isDragging {
                    ForEach(PiPCorner.allCases, id: \.self) { candidate in
                        targetGuide(candidate, in: size)
                    }
                }
                PhotoPiPFrame(style: .camera, corner: corner, showsSwap: true, lifted: isDragging) { content }
                    .frame(width: anchor.width, height: anchor.height)
                    .scaleEffect(!reduceMotion && isDragging ? 1.04 : 1)
                    .modifier(PiPSwapMotion(
                        trigger: facing == .back, enabled: animatesSwap, duration: 0.32, bounce: 0.14
                    ))
                    .position(center)
                    .zIndex(1)
                    .gesture(drag(from: anchor, in: size))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Ô nhỏ: \(facing.label), góc \(corner.spoken)")
                    .accessibilityHint("Chạm hai lần để đổi làm ảnh chính, hoặc vuốt lên xuống để chuyển góc")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("selfie.pip")
                    .accessibilityAction { if isEnabled { swap() } }
                    .accessibilityActions {
                        if isEnabled {
                            Button("Đổi ảnh chính", action: swap)
                            ForEach(PiPCorner.allCases.filter { $0 != corner }, id: \.self) { candidate in
                                Button("Chuyển ô nhỏ sang góc \(candidate.spoken)") {
                                    settle(at: candidate, announce: true)
                                }
                            }
                        }
                    }
            }
            .frame(width: size.width, height: size.height)
            .coordinateSpace(name: "viewfinder")
        }
        .onChange(of: isTouching) { _, touching in
            if !touching && isDragging { settle(at: corner) }
        }
        .onDisappear { isDragging = false }
        .sensoryFeedback(.impact(weight: .light), trigger: isDragging) { _, began in began }
        .sensoryFeedback(.selection, trigger: target) { old, new in old != nil && new != nil }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: landings)
    }

    private func targetGuide(_ candidate: PiPCorner, in size: CGSize) -> some View {
        let rect = PhotoPiPStyle.camera.rect(in: size, corner: candidate)
        let selected = candidate == target
        let shape = RoundedRectangle(cornerRadius: 18)
        return shape
            .fill(selected ? sky.accent.opacity(0.22) : .black.opacity(0.16))
            .overlay {
                shape.strokeBorder(
                    selected ? sky.accent : Sky.onPhoto.opacity(0.55),
                    style: StrokeStyle(lineWidth: selected ? 2.5 : 1, dash: [5, 4])
                )
            }
            .overlay {
                if selected {
                    Text(candidate.spoken.capitalized)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Sky.onPhoto)
                        .padding(5)
                        .background(Sky.photoScrim.opacity(0.6), in: .capsule)
                }
            }
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
            .transition(.opacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func drag(from anchor: CGRect, in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("viewfinder"))
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                guard isEnabled, isDragging || hypot(value.translation.width, value.translation.height) >= threshold
                else { return }
                if !isDragging {
                    withAnimation(.easeOut(duration: reduceMotion ? 0.12 : 0.15)) { isDragging = true }
                }
                translation = value.translation
                target = destination(value, from: anchor, in: size)
            }
            .onEnded { value in
                guard isEnabled else { return }
                if !isDragging && hypot(value.translation.width, value.translation.height) < threshold {
                    swap()
                } else {
                    settle(at: destination(value, from: anchor, in: size))
                }
            }
    }

    private func destination(_ value: DragGesture.Value, from anchor: CGRect, in size: CGSize) -> PiPCorner {
        let extraX = value.predictedEndLocation.x - value.location.x
        let extraY = value.predictedEndLocation.y - value.location.y
        let distance = hypot(extraX, extraY)
        let cap = distance > 120 ? 120 / distance : 1
        let x = anchor.midX + value.translation.width + extraX * cap
        let y = anchor.midY + value.translation.height + extraY * cap
        if y < size.height / 2 { return x < size.width / 2 ? .topLeading : .topTrailing }
        return x < size.width / 2 ? .bottomLeading : .bottomTrailing
    }

    private func settle(at destination: PiPCorner, announce: Bool = false) {
        if destination != corner { landings += 1 }
        withAnimation(.easeOut(duration: reduceMotion ? 0.12 : 0.15)) { isDragging = false }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.38, bounce: 0.18)) {
            corner = destination
            translation = .zero
        }
        target = nil
        if announce {
            AccessibilityNotification.Announcement("Đã chuyển ô nhỏ sang góc \(destination.spoken)").post()
        }
    }

    private func rubberBand(_ value: CGFloat, min lower: CGFloat, max upper: CGFloat) -> CGFloat {
        let clamped = min(upper, max(lower, value))
        let excess = value - clamped
        return clamped + 12 * excess / (12 + abs(excess))
    }
}
