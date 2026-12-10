import SwiftUI
import UIKit

/// Màn Hôm nay: ngày, giờ lớn đổi theo trạng thái, dòng trạng thái, cuộn phim, streak và hành động phụ.
/// Chỉ riêng màn này đọc đồng hồ theo phút (P2-23).
struct TodayView: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky
    @Environment(\.todayStart) private var todayStart
    @Environment(\.clock) private var clock
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var onFirstCheckIn: () -> Void = {}
    var onOpenSettings: () -> Void = {}

    @ScaledMetric(relativeTo: .largeTitle) private var clockSize: CGFloat = 88

    @Namespace private var detailNamespace
    @Namespace private var cameraNamespace

    private enum CaptureMode {
        case checkIn
        case checkOut
    }

    // Trạng thái giữ 1 giây (M1, P1-1)
    @State private var holdProgress: CGFloat = 0
    @State private var holdBorderOpacity: Double = 1
    @State private var holdBorderLineWidth: CGFloat = 5
    @State private var isHolding = false
    @State private var holdLightHapticCount = 0
    @State private var holdCompletedCount = 0
    @State private var holdLightHapticTask: Task<Void, Never>?

    // Camera & ra về sớm
    @State private var showsCamera = false
    @State private var captureMode: CaptureMode = .checkIn
    @State private var earlyCheckOutTime: Date?

    // Nhịp M4 (ảnh → trạng thái → streak tăng → xin quyền thông báo) & M13 (icon nghỉ)
    @State private var displayedStreakOverride: Int?
    @State private var displayedStatusOverride: String?
    @State private var flameBounceCount = 0
    @State private var checkInSuccessCount = 0
    @State private var secondaryActionCount = 0
    @State private var offBounceTrigger = 0

    // Ra về: giữ ảnh mới trên đỉnh 0.8s rồi chia bài lùi ra sau
    @State private var checkOutPhotoOnTop = false
    @State private var checkOutInFrontZIndex = false
    @State private var checkOutDealTrigger = 0

    // Xem lớn & lỗi
    @State private var selectedDay: DaySelection?
    @State private var errorMessage: String?

    private var todayKey: DayKey { store.calendar.dayKey(for: todayStart) }
    private var todayCheckIn: CheckIn? { store.data.checkins[todayKey] }
    private var items: [FilmItem] { FilmStripPlan.items(data: store.data, today: todayStart, calendar: store.calendar) }
    private var liveStreak: Int { store.streak(today: todayStart) }
    private var shownStreak: Int { displayedStreakOverride ?? liveStreak }
    private var bestStreak: Int { store.bestStreak(today: todayStart) }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = clock.adjust(context.date, calendar: store.calendar)
            let state = TodayState.make(data: store.data, now: now, calendar: store.calendar)
            content(now: now, state: state)
        }
        .selfieCapture(
            isPresented: $showsCamera,
            isCheckOut: captureMode == .checkOut,
            zoomSource: CameraZoomSource(id: FilmItem.todayID, namespace: cameraNamespace),
            onCapture: handleCapture,
            onCancel: resetHoldBorderAfterCancel
        )
        .dayDetailSheet($selectedDay, namespace: detailNamespace)
        .confirmationDialog(
            earlyCheckOutDialogTitle,
            isPresented: earlyCheckOutBinding,
            titleVisibility: .visible
        ) {
            Button("Ra về") {
                earlyCheckOutTime = nil
                captureMode = .checkOut
                showsCamera = true
            }
            Button("Huỷ", role: .cancel) {
                earlyCheckOutTime = nil
                resetHoldBorderAfterCancel()
            }
        }
        .alert("Không lưu được ảnh", isPresented: errorAlertBinding) {
            Button("Đóng", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .sensoryFeedback(.impact(weight: .light), trigger: holdLightHapticCount)
        .sensoryFeedback(.impact(weight: .medium), trigger: holdCompletedCount)
        .sensoryFeedback(.success, trigger: checkInSuccessCount)
        .sensoryFeedback(.selection, trigger: secondaryActionCount)
    }

    private func content(now: Date, state: TodayState) -> some View {
        ZStack {
            SkyBackground()
            GeometryReader { geo in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        header(now: now, state: state)
                        // P2-15: phần dư tập trung giữa header và thẻ để streak bám sát thẻ (16pt) và nút phụ cách tab bar 8pt.
                        Spacer(minLength: 16)
                        FilmStrip(
                            items: items,
                            todayKey: todayKey,
                            todayCheckIn: todayCheckIn,
                            todayState: state,
                            holdProgress: holdProgress,
                            holdBorderOpacity: holdBorderOpacity,
                            holdBorderLineWidth: holdBorderLineWidth,
                            isHolding: isHolding,
                            offBounceTrigger: offBounceTrigger,
                            checkOutPhotoOnTop: checkOutPhotoOnTop,
                            checkOutInFrontZIndex: checkOutInFrontZIndex,
                            checkOutDealTrigger: checkOutDealTrigger,
                            detailNamespace: detailNamespace,
                            cameraNamespace: cameraNamespace,
                            onPressing: handlePressing,
                            onComplete: { completeHold(now: now, state: state) },
                            onSelectPhoto: { selectedDay = $0 }
                        )
                        streakRow
                            .padding(.horizontal, 24)
                            .padding(.top, 16)
                        Spacer(minLength: 12)
                        secondaryAction(state.action)
                    }
                    .frame(minHeight: geo.size.height)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private var earlyCheckOutDialogTitle: String {
        guard let time = earlyCheckOutTime else { return "Ra về bây giờ?" }
        return "Ra về lúc \(DayText.clock(time, calendar: store.calendar))?"
    }

    private var earlyCheckOutBinding: Binding<Bool> {
        Binding(
            get: { earlyCheckOutTime != nil },
            set: { if !$0 { earlyCheckOutTime = nil } }
        )
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func header(now: Date, state: TodayState) -> some View {
        let statusText = displayedStatusOverride ?? state.status
        return VStack(alignment: .leading, spacing: 2) {
            Text(DayText.header(now, calendar: store.calendar))
                .font(.footnote.weight(.semibold))
                .tracking(1.2)
                .foregroundStyle(sky.inkSecondary)
            // Mục 9: giờ lớn đổi theo trạng thái; chỉ animate numericText khi displayMode đổi, không animate mỗi phút.
            Text(state.bigDisplay)
                .font(.system(size: min(clockSize, 124), weight: .semibold, design: .rounded))
                .monospacedDigit()
                .tracking(-2.5)
                .foregroundStyle(sky.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(reduceMotion ? .opacity : .numericText())
                .animation(reduceMotion ? Motion.reducedReveal : Motion.numericSmooth, value: state.displayMode)
                .padding(.top, -4)
            Text(statusText)
                .font(.title3.weight(.medium))
                .foregroundStyle(sky.inkSecondary)
                .contentTransition(.opacity)
                .fixedSize(horizontal: false, vertical: true)
            if state.kind == .firstDay {
                firstDayScheduleHint
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }

    /// P1-10: ngày đầu hiện dòng nhỏ "Giờ vào 9:00 · Đổi" mở tab Cài đặt.
    private var firstDayScheduleHint: some View {
        let start = DayText.clock(hour: store.data.workStartHour, minute: store.data.workStartMinute)
        return Button(action: onOpenSettings) {
            HStack(spacing: 4) {
                Text("Giờ vào \(start) ·")
                    .foregroundStyle(sky.inkSecondary)
                Text("Đổi")
                    .foregroundStyle(sky.ink)
                    .underline()
            }
            .font(.footnote.weight(.medium))
        }
        .buttonStyle(.plain)
        .padding(.top, 6)
        .accessibilityLabel("Giờ vào làm \(start), đổi trong Cài đặt")
    }

    private var streakRow: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        return layout {
            Label {
                Text(shownStreak > 0 ? "\(shownStreak) ngày liên tiếp" : "Chưa có streak")
                    .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(shownStreak)))
            } icon: {
                Image(systemName: "flame.fill")
                    .foregroundStyle(sky.accent.opacity(shownStreak > 0 ? 1 : 0.45))
                    .symbolEffect(.bounce.up, value: reduceMotion ? 0 : flameBounceCount)
            }
            .font(.headline)
            .foregroundStyle(sky.ink)
            if !typeSize.isAccessibilitySize { Spacer() }
            if bestStreak > 0 {
                Text("Kỷ lục \(bestStreak)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(sky.inkSecondary)
                    .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(bestStreak)))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func secondaryAction(_ action: TodayState.Action?) -> some View {
        Button {
            guard let action else { return }
            perform(action)
        } label: {
            Text(action?.title ?? "Hôm nay nghỉ")
                .contentTransition(.opacity)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(sky.inkSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
                .padding(.bottom, 8)
        }
        .opacity(action == nil ? 0 : 1)
        .disabled(action == nil)
        .accessibilityHidden(action == nil)
    }

    // MARK: - Giữ 1 giây (M1, P1-1)

    private func handlePressing(_ pressing: Bool) {
        if pressing {
            isHolding = true
            holdBorderOpacity = 1
            holdBorderLineWidth = 5
            withAnimation(Motion.hold) {
                holdProgress = 1
            }
            holdLightHapticTask?.cancel()
            holdLightHapticTask = Task {
                try? await Task.sleep(for: Motion.holdLightHapticDelay)
                guard !Task.isCancelled, isHolding else { return }
                holdLightHapticCount += 1
            }
        } else {
            holdLightHapticTask?.cancel()
            holdLightHapticTask = nil
            isHolding = false
            if !showsCamera && earlyCheckOutTime == nil {
                resetHoldBorderAfterCancel()
            }
        }
    }

    private func completeHold(now: Date, state: TodayState) {
        holdLightHapticTask?.cancel()
        holdLightHapticTask = nil
        holdCompletedCount += 1

        // M1: đủ 1s thì nét 5→7pt, thẻ bật về 1.0 trước khi mở camera.
        withAnimation(reduceMotion ? nil : Motion.holdPop) {
            isHolding = false
            holdBorderLineWidth = 7
        }

        if state.canHoldToCheckIn {
            captureMode = .checkIn
            showsCamera = true
        } else if state.canHoldToCheckOut {
            if state.isNearWorkEnd {
                captureMode = .checkOut
                showsCamera = true
            } else {
                earlyCheckOutTime = now
            }
        }
    }

    private func resetHoldBorderAfterCancel() {
        isHolding = false
        withAnimation(Motion.release) {
            holdProgress = 0
            holdBorderLineWidth = 5
        }
    }

    /// P1-1: chụp thành công thì viền cam mờ đi trong 0.2s rồi đặt trim = 0 không animate.
    private func fadeOutHoldBorderOnSuccess() {
        withAnimation(Motion.borderFade) {
            holdBorderOpacity = 0
        } completion: {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                holdProgress = 0
                holdBorderLineWidth = 5
                holdBorderOpacity = 1
            }
        }
    }

    // MARK: - Lưu ảnh có mặt / ra về (P1-2, P1-3, M3, M4, chia bài)

    private func handleCapture(_ photo: UIImage) {
        switch captureMode {
        case .checkIn:
            handleCheckInCapture(photo)
        case .checkOut:
            handleCheckOutCapture(photo)
        }
    }

    private func handleCheckInCapture(_ photo: UIImage) {
        let captureTime = clock.now(calendar: store.calendar)
        let dayKey = store.calendar.dayKey(for: captureTime)
        let wasFirstCheckIn = store.data.checkins.isEmpty
        let previousStreak = liveStreak
        let previousStatus = TodayState.make(data: store.data, now: captureTime, calendar: store.calendar).status

        Task {
            ThumbnailCache.shared.bumpRevision(dayKey: dayKey, kind: .checkIn)
            let cacheKey = ThumbnailCache.shared.key(dayKey: dayKey, kind: .checkIn, time: captureTime, size: .card)
            await ThumbnailCache.shared.prime(photo, key: cacheKey, size: .card)

            // Giữ trạng thái và streak cũ để xếp nhịp M4: ảnh (0s) → dòng trạng thái (0.15s) → streak + .success (0.35s).
            displayedStreakOverride = previousStreak
            displayedStatusOverride = previousStatus

            do {
                try withAnimation(Motion.reveal(reduceMotion: reduceMotion)) {
                    try store.checkIn(photo: photo, at: captureTime)
                }
                fadeOutHoldBorderOnSuccess()
            } catch {
                displayedStreakOverride = nil
                displayedStatusOverride = nil
                resetHoldBorderAfterCancel()
                errorMessage = "Không lưu được ảnh. Thử chụp lại nhé."
                return
            }

            try? await Task.sleep(for: Motion.statusDelay)
            withAnimation(Motion.reveal(reduceMotion: reduceMotion)) {
                displayedStatusOverride = nil
            }

            try? await Task.sleep(for: Motion.streakDelayFromStatus)
            let newStreak = store.streak(today: todayStart)
            let incremented = newStreak > previousStreak
            withAnimation(reduceMotion ? Motion.reducedReveal : Motion.streakIncrement) {
                displayedStreakOverride = nil
            } completion: {
                if wasFirstCheckIn {
                    Task {
                        // P1-3: chờ chuỗi animation xong + ~1.2s rồi mới xin quyền thông báo.
                        try? await Task.sleep(for: Motion.firstCheckInPromptDelay)
                        onFirstCheckIn()
                    }
                }
            }
            if incremented {
                flameBounceCount += 1
            }
            checkInSuccessCount += 1
        }
    }

    private func handleCheckOutCapture(_ photo: UIImage) {
        let now = clock.now(calendar: store.calendar)
        let dayKey = store.calendar.dayKey(for: now)
        // Tránh lỗi checkOutBeforeCheckIn nếu người dùng vừa có mặt chưa đầy 1 giây (nhất là trên simulator).
        let captureTime: Date = {
            if let existing = store.data.checkins[dayKey], now <= existing.time {
                return existing.time.addingTimeInterval(1)
            }
            return now
        }()

        Task {
            ThumbnailCache.shared.bumpRevision(dayKey: dayKey, kind: .checkOut)
            let cacheKey = ThumbnailCache.shared.key(dayKey: dayKey, kind: .checkOut, time: captureTime, size: .card)
            await ThumbnailCache.shared.prime(photo, key: cacheKey, size: .card)

            checkOutPhotoOnTop = true
            checkOutInFrontZIndex = true
            do {
                try withAnimation(Motion.reveal(reduceMotion: reduceMotion)) {
                    try store.checkOut(photo: photo, at: captureTime)
                }
                fadeOutHoldBorderOnSuccess()
                checkInSuccessCount += 1
            } catch {
                checkOutPhotoOnTop = false
                checkOutInFrontZIndex = false
                resetHoldBorderAfterCancel()
                errorMessage = "Không lưu được ảnh ra về. Thử chụp lại nhé."
                return
            }

            // Giữ ảnh ra về trên đỉnh 0.8s rồi chia bài lùi xuống sau ảnh vào; zIndex đổi ở đỉnh quỹ đạo (0.25s).
            try? await Task.sleep(for: Motion.checkOutPreviewHold)
            if reduceMotion {
                withAnimation(Motion.reducedCheckOutSwap) {
                    checkOutPhotoOnTop = false
                    checkOutInFrontZIndex = false
                }
            } else {
                checkOutPhotoOnTop = false
                checkOutDealTrigger += 1
                try? await Task.sleep(for: .seconds(Motion.checkOutDealOutDuration))
                checkOutInFrontZIndex = false
            }
        }
    }

    private func perform(_ action: TodayState.Action) {
        withAnimation(Motion.stateChange(reduceMotion: reduceMotion)) {
            switch action {
            case .markOff, .cancelOff:
                store.toggleOff(todayStart)
                if action == .markOff {
                    offBounceTrigger += 1
                }
            case .markOvertime, .cancelOvertime:
                store.toggleOvertime(todayStart)
            }
        }
        secondaryActionCount += 1
    }
}
