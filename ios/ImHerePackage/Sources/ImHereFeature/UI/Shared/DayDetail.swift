import SwiftUI
import UIKit

/// Một ngày đã có mặt được chọn để xem lớn.
struct DaySelection: Identifiable, Equatable {
    let dayKey: DayKey
    var id: DayKey { dayKey }
}

extension View {
    /// Sheet xem ảnh lớn với zoom transition (M5), dùng chung cho Hôm nay và Lịch sử.
    func dayDetailSheet(_ selection: Binding<DaySelection?>, namespace: Namespace.ID) -> some View {
        sheet(item: selection) { day in
            DayDetail(dayKey: day.dayKey)
                .presentationDetents([.large])
                .presentationBackground(Sky.detailBackground)
                .navigationTransition(.zoom(sourceID: day.dayKey, in: namespace))
        }
    }
}

/// Xem lớn: xấp thẻ lật được (vào / ra), nút Chụp lại, Thêm/Sửa giờ ra, và tổng giờ làm.
struct DayDetail: View {
    let dayKey: DayKey

    @Environment(AttendanceStore.self) private var store
    @Environment(\.clock) private var clock
    @Environment(\.todayStart) private var todayStart
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var topKind: PhotoKind = .checkIn
    @State private var checkInOffset: CGSize = .zero
    @State private var checkOutOffset: CGSize = .zero
    @State private var isAnimatingFlip = false
    @State private var flipHapticCount = 0

    @State private var showsRetakeCamera = false
    @State private var showsCheckOutTimeSheet = false
    @State private var pickedCheckOutTime: Date = .now
    @State private var errorMessage: String?
    @State private var isVisible = true
    @State private var playOnceToken = 0
    @State private var isPlayingOnce = false

    private var checkIn: CheckIn? { store.data.checkins[dayKey] }
    private var hasTwoPhotos: Bool { checkIn?.checkOut?.photoFile != nil }
    private var todayKey: DayKey { store.calendar.dayKey(for: todayStart) }

    var body: some View {
        ZStack {
            Sky.detailBackground.ignoresSafeArea()
            if let checkIn {
                VStack(spacing: 16) {
                    topBar
                    cardStack(checkIn: checkIn)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if hasTwoPhotos {
                        pageDots
                    }
                    // Chữ và nút giữ đủ chỗ trước, thẻ ảnh co lại khi chữ lớn.
                    summarySection(checkIn: checkIn)
                        .layoutPriority(1)
                    actionBar(checkIn: checkIn)
                        .layoutPriority(1)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 20)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            isVisible = true
        }
        .onDisappear {
            isVisible = false
            isPlayingOnce = false
        }
        .selfieCapture(
            isPresented: $showsRetakeCamera,
            isCheckOut: topKind == .checkOut,
            onCapture: handleRetake
        )
        .sheet(isPresented: $showsCheckOutTimeSheet) {
            checkOutTimeSheet
                .presentationDetents([.height(300)])
                .presentationBackground(Sky.detailBackground)
                .presentationDragIndicator(.visible)
        }
        .alert("Không lưu được", isPresented: errorAlertBinding) {
            Button("Đóng", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: flipHapticCount)
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    // MARK: - Thanh trên

    private var topBar: some View {
        HStack {
            Text(dateLabel)
                .font(.headline)
                .foregroundStyle(Sky.onPhoto)
            Spacer()
            Button("Đóng", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .font(.headline)
                .foregroundStyle(Sky.onPhoto)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.circle)
                .glassCard(cornerRadius: 22)
        }
        .padding(.horizontal, 4)
    }

    private var dateLabel: String {
        guard let date = store.calendar.date(for: dayKey) else { return dayKey }
        return DayText.long(date, calendar: store.calendar)
    }

    // MARK: - Xấp thẻ lật được

    private func cardStack(checkIn: CheckIn) -> some View {
        let canFlip = hasTwoPhotos
        let topHasVideo = store.videoURL(for: dayKey, kind: topKind) != nil
        return ZStack {
            ZStack {
                if canFlip {
                    photoSlide(kind: .checkOut, checkIn: checkIn)
                }
                photoSlide(kind: .checkIn, checkIn: checkIn)
            }
            .contentShape(.rect)
            .gesture(canFlip ? flipDragGesture : nil)
            .onTapGesture {
                // Chạm cũng lật được: thay thế một chạm cho thao tác vuốt (WCAG 2.5.1).
                guard canFlip else { return }
                flipProgrammatically()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(stackAccessibilityLabel(checkIn: checkIn))
            .accessibilityHint(canFlip ? "Chạm hoặc vuốt ngang để xem ảnh còn lại" : "")
            .accessibilityAction(named: "Ảnh tiếp") {
                guard canFlip else { return }
                flipProgrammatically()
            }

            if reduceMotion, topHasVideo, !isPlayingOnce {
                Button {
                    isPlayingOnce = true
                    playOnceToken += 1
                } label: {
                    Image(systemName: "play.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Sky.onPhoto)
                        .offset(x: 1.5)
                        .frame(width: 56, height: 56)
                        .background(Sky.photoScrim.opacity(0.6), in: .circle)
                        .glassCard(cornerRadius: 28)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Phát video")
                .accessibilityHint("Phát clip một lần, tắt tiếng")
            }
        }
        .aspectRatio(7 / 10, contentMode: .fit)
        .padding(.horizontal, canFlip ? 12 : 4)
        .onChange(of: topKind) { _, _ in
            isPlayingOnce = false
        }
    }

    private func photoSlide(kind: PhotoKind, checkIn: CheckIn) -> some View {
        let isTop = (kind == topKind) || !hasTwoPhotos
        let drag = offset(for: kind)
        let rotation = max(-12.0, min(12.0, Double(drag.width) / 20.0))

        let restingOffset: CGSize = isTop ? .zero : CGSize(width: 10, height: -6)
        let restingRotation: Double = isTop ? 0 : 5
        let restingScale: CGFloat = isTop ? 1 : 0.95
        let videoURL = store.videoURL(for: dayKey, kind: kind)
        let videoRevision = ThumbnailCache.shared.revision(for: dayKey, kind: kind)
        let isVideoActive = isTop && isVisible && !showsRetakeCamera

        return Color.clear
            .overlay {
                SelfieImage(dayKey: dayKey, kind: kind, checkIn: checkIn, size: .full) { MissingPhoto() }
            }
            .overlay {
                if let videoURL {
                    LoopingVideoView(
                        url: videoURL,
                        revision: videoRevision,
                        isActive: isVideoActive,
                        loops: !reduceMotion,
                        playOnceToken: isTop ? playOnceToken : 0,
                        onPlayOnceFinished: {
                            isPlayingOnce = false
                        }
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if isTop {
                    Text(slideBadge(kind: kind, checkIn: checkIn))
                        .font(.system(.title3, design: .rounded, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Sky.onPhoto)
                        .lineLimit(1)
                        // Nhãn nằm trên thẻ đã co nhỏ; giờ đầy đủ vẫn phóng to ở dòng tóm tắt bên dưới.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.opacity)
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            Sky.bottomTextScrim
                        )
                }
            }
            .clipShape(.rect(cornerRadius: Metrics.cardCorner))
            .shadow(color: Sky.shadow.opacity(0.35), radius: 20, y: 10)
            .scaleEffect(reduceMotion ? 1 : restingScale)
            .rotationEffect(.degrees(reduceMotion ? 0 : (isTop ? rotation : restingRotation + rotation * 0.4)))
            .offset(
                x: reduceMotion ? 0 : (restingOffset.width + drag.width),
                y: reduceMotion ? 0 : (restingOffset.height + drag.height)
            )
            .opacity(reduceMotion && hasTwoPhotos ? (isTop ? 1 : 0) : 1)
            .zIndex(isTop ? 1 : 0)
    }

    private func slideBadge(kind: PhotoKind, checkIn: CheckIn) -> String {
        switch kind {
        case .checkIn:
            return "Vào \(DayText.clock(checkIn.time, calendar: store.calendar))"
        case .checkOut:
            if let outTime = checkIn.checkOut?.time {
                return "Ra \(DayText.clock(outTime, calendar: store.calendar))"
            }
            return "Ra —"
        }
    }

    private func offset(for kind: PhotoKind) -> CGSize {
        kind == .checkIn ? checkInOffset : checkOutOffset
    }

    private func setOffset(_ value: CGSize, for kind: PhotoKind) {
        if kind == .checkIn {
            checkInOffset = value
        } else {
            checkOutOffset = value
        }
    }

    private var flipDragGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard !isAnimatingFlip else { return }
                if !reduceMotion {
                    setOffset(value.translation, for: topKind)
                }
            }
            .onEnded { value in
                guard !isAnimatingFlip else { return }
                let dx = value.translation.width
                let vx = value.velocity.width
                if reduceMotion {
                    if abs(dx) > 40 || abs(vx) > 300 {
                        flipCardReducedMotion()
                    }
                    return
                }
                if abs(dx) > 100 || abs(vx) > 600 {
                    let direction: CGFloat = (dx != 0 ? (dx > 0 ? 1 : -1) : (vx >= 0 ? 1 : -1))
                    performFlip(direction: direction, verticalDrift: value.translation.height * 0.35)
                } else {
                    withAnimation(Motion.flipCancel) {
                        setOffset(.zero, for: topKind)
                    }
                }
            }
    }

    private func performFlip(direction: CGFloat, verticalDrift: CGFloat) {
        let outgoing = topKind
        isAnimatingFlip = true
        withAnimation(Motion.flipFlyOut) {
            setOffset(CGSize(width: direction * 360, height: verticalDrift), for: outgoing)
        } completion: {
            topKind = outgoing.other
            flipHapticCount += 1
            withAnimation(Motion.flipReturn) {
                setOffset(.zero, for: outgoing)
            } completion: {
                isAnimatingFlip = false
            }
        }
    }

    private func flipCardReducedMotion() {
        withAnimation(Motion.reducedFlip) {
            topKind = topKind.other
        }
        flipHapticCount += 1
    }

    private func flipProgrammatically() {
        if reduceMotion {
            flipCardReducedMotion()
        } else if !isAnimatingFlip {
            performFlip(direction: -1, verticalDrift: 0)
        }
    }

    // MARK: - 2 chấm vị trí & tổng giờ làm

    private var pageDots: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(topKind == .checkIn ? Sky.onPhoto : Sky.onPhotoDotInactive)
                .frame(width: 7, height: 7)
            Circle()
                .fill(topKind == .checkOut ? Sky.onPhoto : Sky.onPhotoDotInactive)
                .frame(width: 7, height: 7)
        }
        .accessibilityHidden(true)
    }

    private func summarySection(checkIn: CheckIn) -> some View {
        let inClock = DayText.clock(checkIn.time, calendar: store.calendar)
        let arrivalMinutes = StreakRules.minutesFromStart(checkIn.time, data: store.data, calendar: store.calendar)
        let arrivalNote = TodayState.arrival(arrivalMinutes)

        return VStack(spacing: 4) {
            if let checkOut = checkIn.checkOut, let worked = StreakRules.workedMinutes(checkIn) {
                let outClock = DayText.clock(checkOut.time, calendar: store.calendar)
                Text("\(inClock) → \(outClock) · \(DayText.duration(minutes: worked))")
                    .font(.system(.headline, design: .rounded, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Sky.onPhoto)
            } else {
                // Quên ra về: ghi "8:12 → —", không màu cảnh báo.
                Text("\(inClock) → —")
                    .font(.system(.headline, design: .rounded, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Sky.onPhoto)
            }
            Text("Có mặt \(arrivalNote)")
                .font(.footnote)
                .foregroundStyle(Sky.onPhotoSecondary)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .glassCard(cornerRadius: 22)
    }

    // MARK: - Nút hành động (Chụp lại / Thêm giờ ra)

    private func actionBar(checkIn: CheckIn) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Button {
                showsRetakeCamera = true
            } label: {
                Label(topKind == .checkOut ? "Chụp lại ảnh ra" : "Chụp lại ảnh vào", systemImage: "camera")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Sky.onPhoto)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .glassCard(cornerRadius: 22)
            }
            .buttonStyle(PressScaleButtonStyle())

            if checkIn.checkOut == nil {
                Button {
                    openCheckOutTimeSheet(for: checkIn)
                } label: {
                    Label("Thêm giờ ra", systemImage: "clock")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Sky.onPhoto)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .glassCard(cornerRadius: 22)
                }
                .buttonStyle(PressScaleButtonStyle())
            } else {
                Button {
                    openCheckOutTimeSheet(for: checkIn)
                } label: {
                    Label("Sửa giờ ra", systemImage: "clock")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Sky.onPhoto)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .glassCard(cornerRadius: 22)
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }

    private func openCheckOutTimeSheet(for checkIn: CheckIn) {
        if let existing = checkIn.checkOut?.time {
            pickedCheckOutTime = existing
        } else if let dayDate = store.calendar.date(for: dayKey) {
            let workEnd = store.calendar.date(
                bySettingHour: store.data.workEndHour,
                minute: store.data.workEndMinute,
                second: 0,
                of: dayDate
            ) ?? checkIn.time.addingTimeInterval(8 * 3600)
            pickedCheckOutTime = workEnd > checkIn.time
                ? workEnd
                : checkIn.time.addingTimeInterval(60)
        } else {
            pickedCheckOutTime = checkIn.time.addingTimeInterval(8 * 3600)
        }
        showsCheckOutTimeSheet = true
    }

    private var checkOutTimeSheet: some View {
        VStack(spacing: 8) {
            HStack {
                Button("Huỷ") {
                    showsCheckOutTimeSheet = false
                }
                Spacer()
                Text("Giờ ra về")
                    .font(.headline)
                Spacer()
                Button("Lưu") {
                    savePickedCheckOutTime()
                }
                .fontWeight(.semibold)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            DatePicker(
                "Giờ ra về",
                selection: $pickedCheckOutTime,
                in: checkOutTimeRange,
                displayedComponents: .hourAndMinute
            )
            .datePickerStyle(.wheel)
            .labelsHidden()
            .frame(maxHeight: 220)
        }
    }

    /// Giờ ra chỉ chọn được từ sau giờ vào 1 phút tới hết ngày, nên không thể lưu giờ ra sai.
    private var checkOutTimeRange: ClosedRange<Date> {
        guard let checkIn, let dayDate = store.calendar.date(for: dayKey) else { return Date.distantPast...Date.distantFuture }
        let endOfDay = store.calendar.date(bySettingHour: 23, minute: 59, second: 0, of: dayDate) ?? checkIn.time
        let earliest = min(checkIn.time.addingTimeInterval(60), endOfDay)
        return earliest...max(earliest, endOfDay)
    }

    private func savePickedCheckOutTime() {
        guard let checkIn, let dayDate = store.calendar.date(for: dayKey) else {
            showsCheckOutTimeSheet = false
            return
        }
        let parts = store.calendar.dateComponents([.hour, .minute], from: pickedCheckOutTime)
        guard let targetDate = store.calendar.date(
            bySettingHour: parts.hour ?? store.data.workEndHour,
            minute: parts.minute ?? store.data.workEndMinute,
            second: 0,
            of: dayDate
        ) else {
            errorMessage = "Giờ ra không hợp lệ."
            return
        }

        do {
            try store.setCheckOutTime(targetDate, for: dayKey)
            showsCheckOutTimeSheet = false
        } catch AttendanceStoreError.checkOutBeforeCheckIn {
            showsCheckOutTimeSheet = false
            let inClock = DayText.clock(checkIn.time, calendar: store.calendar)
            errorMessage = "Giờ ra phải sau giờ vào (\(inClock))."
        } catch {
            showsCheckOutTimeSheet = false
            errorMessage = "Không lưu được giờ ra. Thử lại nhé."
        }
    }

    private func handleRetake(_ media: CapturedMedia) {
        guard let checkIn else {
            if case let .video(url) = media {
                SelfieCaptureCleanup.removeIfTemporary(url)
            }
            return
        }
        let kind = topKind
        Task {
            defer {
                if case let .video(url) = media {
                    SelfieCaptureCleanup.removeIfTemporary(url)
                }
            }
            do {
                switch kind {
                case .checkIn:
                    let time = checkIn.time
                    // Lưu trước rồi mới nạp cache: lưu lỗi thì không hiện ảnh chưa được ghi.
                    let poster: UIImage
                    switch media {
                    case let .photo(photo):
                        try store.checkIn(photo: photo, at: time)
                        poster = photo
                    case let .video(url):
                        poster = try await store.checkIn(video: url, at: time)
                    }
                    isPlayingOnce = false
                    ThumbnailCache.shared.bumpRevision(dayKey: dayKey, kind: .checkIn)
                    let fullKey = ThumbnailCache.shared.key(dayKey: dayKey, kind: .checkIn, time: time, size: .full)
                    let cardKey = ThumbnailCache.shared.key(dayKey: dayKey, kind: .checkIn, time: time, size: .card)
                    await ThumbnailCache.shared.prime(poster, key: fullKey, size: .full)
                    await ThumbnailCache.shared.prime(poster, key: cardKey, size: .card)

                case .checkOut:
                    // Chụp lại chỉ thay ảnh/video: giữ giờ ra đã có, như chụp lại ảnh vào.
                    let time: Date = {
                        if let existing = checkIn.checkOut?.time { return existing }
                        if dayKey == todayKey {
                            let now = clock.now(calendar: store.calendar)
                            return now > checkIn.time ? now : checkIn.time.addingTimeInterval(1)
                        }
                        return checkIn.checkOut?.time ?? checkIn.time.addingTimeInterval(8 * 3600)
                    }()
                    // Lưu trước rồi mới nạp cache: lưu lỗi thì không hiện ảnh chưa được ghi.
                    let poster: UIImage?
                    switch media {
                    case let .photo(photo):
                        try store.checkOut(photo: photo, at: time)
                        poster = photo
                    case let .video(url):
                        poster = try await store.checkOut(video: url, at: time)
                    }
                    isPlayingOnce = false
                    ThumbnailCache.shared.bumpRevision(dayKey: dayKey, kind: .checkOut)
                    if let poster {
                        let fullKey = ThumbnailCache.shared.key(dayKey: dayKey, kind: .checkOut, time: time, size: .full)
                        let cardKey = ThumbnailCache.shared.key(dayKey: dayKey, kind: .checkOut, time: time, size: .card)
                        await ThumbnailCache.shared.prime(poster, key: fullKey, size: .full)
                        await ThumbnailCache.shared.prime(poster, key: cardKey, size: .card)
                    }
                }
            } catch AttendanceStoreError.checkOutBeforeCheckIn {
                let inClock = DayText.clock(checkIn.time, calendar: store.calendar)
                errorMessage = "Giờ ra phải sau giờ vào (\(inClock))."
            } catch AttendanceStoreError.videoExportFailed {
                errorMessage = "Không xuất được video. Thử quay lại nhé."
            } catch {
                errorMessage = "Không lưu được ảnh. Thử chụp lại nhé."
            }
        }
    }

    private func stackAccessibilityLabel(checkIn: CheckIn) -> String {
        let currentBadge = slideBadge(kind: topKind, checkIn: checkIn)
        let isVideo = store.videoURL(for: dayKey, kind: topKind) != nil
        if hasTwoPhotos {
            let index = topKind == .checkIn ? 1 : 2
            let mediaWord = isVideo ? "video" : "ảnh"
            return "\(dateLabel), \(currentBadge), \(mediaWord) \(index) trên 2"
        }
        return isVideo ? "\(dateLabel), \(currentBadge), video" : "\(dateLabel), \(currentBadge)"
    }
}
