import SwiftUI

/// Số liệu tính toán thuần cho thẻ nhịp ngày (`WorkdayRhythmCard`) — dễ kiểm thử và tái dùng cho VoiceOver.
struct WorkdayRhythmMetrics: Equatable, Sendable {
    let ringProgress: Double
    let axisProgress: Double
    let elapsedMinutes: Int
    let weekWorkedMinutes: Int
    let leadingAxisLabel: String
    let centerAxisLabel: String
    let trailingAxisLabel: String
    let showsJourney: Bool

    static func make(
        data: AttendanceData,
        state: TodayState,
        todayCheckIn: CheckIn?,
        now: Date,
        calendar: Calendar
    ) -> WorkdayRhythmMetrics {
        let startMinutes = data.workStartHour * 60 + data.workStartMinute
        let endMinutes = data.workEndHour * 60 + data.workEndMinute
        let scheduledMinutes = max(1, endMinutes - startMinutes)

        let nowParts = calendar.dateComponents([.hour, .minute], from: now)
        let nowMinutes = (nowParts.hour ?? 0) * 60 + (nowParts.minute ?? 0)

        let rawAxis = Double(nowMinutes - startMinutes) / Double(scheduledMinutes)
        let clampedAxis = min(1, max(0, rawAxis))

        let weekMinutes = StreakRules.weekWorkedMinutes(data, weekOf: now, now: now, calendar: calendar)
        let centerLabel = "Tuần \(DayText.shortDuration(minutes: weekMinutes))"

        let startClock = DayText.clock(hour: data.workStartHour, minute: data.workStartMinute)
        let endClock = DayText.clock(hour: data.workEndHour, minute: data.workEndMinute)

        switch state.kind {
        case .off, .notWorkDay:
            return WorkdayRhythmMetrics(
                ringProgress: 0,
                axisProgress: 0,
                elapsedMinutes: 0,
                weekWorkedMinutes: weekMinutes,
                leadingAxisLabel: "Vào \(startClock)",
                centerAxisLabel: centerLabel,
                trailingAxisLabel: "Tan \(endClock)",
                showsJourney: false
            )

        case .checkedIn:
            let elapsed = todayCheckIn?.arrivalTime.map { max(0, Int(now.timeIntervalSince($0) / 60)) } ?? 0
            let ring = min(1, max(0, Double(elapsed) / Double(scheduledMinutes)))
            let inClock = todayCheckIn?.arrivalTime.map { DayText.clock($0, calendar: calendar) } ?? startClock
            return WorkdayRhythmMetrics(
                ringProgress: ring,
                axisProgress: clampedAxis,
                elapsedMinutes: elapsed,
                weekWorkedMinutes: weekMinutes,
                leadingAxisLabel: "Vào \(inClock)",
                centerAxisLabel: centerLabel,
                trailingAxisLabel: "Tan \(endClock)",
                showsJourney: true
            )

        case .checkedOut:
            let worked = todayCheckIn.flatMap(StreakRules.workedMinutes) ?? 0
            let inClock = todayCheckIn?.arrivalTime.map { DayText.clock($0, calendar: calendar) } ?? "—"
            let outClock = todayCheckIn?.checkOut.map { DayText.clock($0.time, calendar: calendar) } ?? endClock
            return WorkdayRhythmMetrics(
                ringProgress: 1,
                axisProgress: 1,
                elapsedMinutes: worked,
                weekWorkedMinutes: weekMinutes,
                leadingAxisLabel: "Vào \(inClock)",
                centerAxisLabel: centerLabel,
                trailingAxisLabel: "Ra \(outClock)",
                showsJourney: true
            )

        case .beforeStart, .late, .firstDay:
            return WorkdayRhythmMetrics(
                ringProgress: 0,
                axisProgress: clampedAxis,
                elapsedMinutes: 0,
                weekWorkedMinutes: weekMinutes,
                leadingAxisLabel: "Vào \(startClock)",
                centerAxisLabel: centerLabel,
                trailingAxisLabel: "Tan \(endClock)",
                showsJourney: true
            )
        }
    }

    func accessibilityLabel(state: TodayState, statusText: String) -> String {
        let softStatus = Self.lowercaseFirst(statusText)
        let weekText = "tuần này \(DayText.duration(minutes: weekWorkedMinutes))"

        switch state.kind {
        case .off, .notWorkDay:
            return "\(state.bigDisplay), \(softStatus)"
        case .checkedIn:
            return "\(state.bigDisplay), \(softStatus), đã làm \(DayText.duration(minutes: elapsedMinutes)), \(weekText)"
        case .checkedOut:
            let inPart = Self.lowercaseFirst(leadingAxisLabel)
            let outPart = Self.lowercaseFirst(trailingAxisLabel)
            return "\(state.bigDisplay), \(softStatus), \(inPart), \(outPart), \(weekText)"
        case .beforeStart, .late, .firstDay:
            let inPart = Self.lowercaseFirst(leadingAxisLabel)
            let endPart = Self.lowercaseFirst(trailingAxisLabel)
            return "\(state.bigDisplay), \(softStatus), \(inPart), \(endPart), \(weekText)"
        }
    }

    private static func lowercaseFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        let lowered = String(first).lowercased(with: Locale(identifier: "vi_VN"))
        return lowered + text.dropFirst()
    }
}

/// Thẻ kính nhịp ngày (Hướng B): gom trạng thái, giờ chủ đạo, vòng tiến độ và trục hành trình vào 1 khối duy nhất.
struct WorkdayRhythmCard: View {
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Companion.storageKey) private var companion = Companion.dom
    @Environment(\.dynamicTypeSize) private var typeSize

    let state: TodayState
    let statusText: String
    let metrics: WorkdayRhythmMetrics

    @ScaledMetric(relativeTo: .largeTitle) private var bigTimeSize: CGFloat = 50
    @ScaledMetric(relativeTo: .body) private var ringDiameter: CGFloat = 68
    @ScaledMetric(relativeTo: .footnote) private var ringValueSize: CGFloat = 14
    @ScaledMetric(relativeTo: .caption2) private var ringCaptionSize: CGFloat = 11

    @State private var haloExpanded = false

    private var clampedRingSize: CGFloat { min(ringDiameter, 92) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            topSection
            if metrics.showsJourney {
                journeySection
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: Metrics.rhythmCardCorner)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metrics.accessibilityLabel(state: state, statusText: statusText))
    }

    private var topSection: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))

        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(statusText)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(sky.inkSecondary)
                    .contentTransition(.opacity)
                    .fixedSize(horizontal: false, vertical: true)
                Text(state.bigDisplay)
                    .font(.system(size: min(bigTimeSize, 76), weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .tracking(-1.5)
                    .foregroundStyle(sky.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(reduceMotion ? .opacity : .numericText())
                    .animation(reduceMotion ? Motion.reducedReveal : Motion.numericSmooth, value: state.displayMode)
            }

            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 8)
            }

            progressRing
        }
    }

    @ViewBuilder
    private var progressRing: some View {
        let size = clampedRingSize
        let strokeWidth: CGFloat = (state.kind == .checkedIn || state.kind == .checkedOut) ? 6 : 5
        ZStack {
            switch state.kind {
            case .off, .notWorkDay:
                Circle()
                    .stroke(sky.track, lineWidth: strokeWidth)
                    .padding(strokeWidth / 2)
                Image(systemName: "moon.zzz.fill")
                    .font(.title3)
                    .foregroundStyle(sky.inkSecondary)

            case .beforeStart, .late, .firstDay:
                // Chưa vào: Đốm ngồi chờ (ban đêm ngủ) trên vầng sáng thở nhẹ bên trong vòng 68pt.
                Circle()
                    .stroke(sky.track, lineWidth: strokeWidth)
                    .padding(strokeWidth / 2)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [sky.waitingHalo.opacity(0.18), sky.waitingHalo.opacity(0)],
                            center: .center,
                            startRadius: 2,
                            endRadius: size * 0.42
                        )
                    )
                    .scaleEffect(reduceMotion ? 1.0 : (haloExpanded ? 1.08 : 0.92))
                    .opacity(reduceMotion ? 0.85 : (haloExpanded ? 1.0 : 0.72))
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(Motion.waitingHaloPulse) {
                            haloExpanded = true
                        }
                    }
                    .onChange(of: reduceMotion) { _, reduced in
                        if reduced {
                            haloExpanded = false
                        } else {
                            withAnimation(Motion.waitingHaloPulse) {
                                haloExpanded = true
                            }
                        }
                    }
                if companion.isVisible {
                    CompanionView(
                        sky: sky,
                        mood: CompanionMood.forWaiting(sky: sky),
                        size: min(size * 0.64, 44)
                    )
                    .offset(y: 1)
                }

            case .checkedIn:
                Circle()
                    .stroke(sky.track, lineWidth: strokeWidth)
                    .padding(strokeWidth / 2)
                Circle()
                    .trim(from: 0, to: metrics.ringProgress)
                    .stroke(sky.accent, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(strokeWidth / 2)
                    .animation(reduceMotion ? nil : Motion.numericSmooth, value: metrics.ringProgress)
                VStack(spacing: 1) {
                    Text(DayText.clock(hour: metrics.elapsedMinutes / 60, minute: metrics.elapsedMinutes % 60))
                        .font(.system(size: min(ringValueSize, 20), weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(sky.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("đã làm")
                        .font(.system(size: min(ringCaptionSize, 14), weight: .medium))
                        .foregroundStyle(sky.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(10)

            case .checkedOut:
                Circle()
                    .fill(sky.accentRingFill)
                    .padding(strokeWidth / 2)
                Circle()
                    .stroke(sky.accent, lineWidth: strokeWidth)
                    .padding(strokeWidth / 2)
                Image(systemName: "checkmark")
                    .font(.system(size: min(ringValueSize * 1.5, 28), weight: .bold))
                    .foregroundStyle(sky.accentText)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var journeySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            journeyBar
            journeyLabels
        }
    }

    private var journeyBar: some View {
        let trackHeight: CGFloat = 7
        let dotSize: CGFloat = 13
        let dotRadius = dotSize / 2
        let isCompleted = state.kind == .checkedOut
        let isActive = state.kind == .checkedIn

        return GeometryReader { geo in
            let width = max(dotSize, geo.size.width)
            let dotCenterX = dotRadius + CGFloat(metrics.axisProgress) * (width - dotSize)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(sky.track)
                    .frame(height: trackHeight)

                if isCompleted {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [sky.accentLight, sky.accent],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: trackHeight)
                } else if isActive {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [sky.accentLight, sky.accent],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(trackHeight, dotCenterX), height: trackHeight)
                }

                if !isCompleted {
                    Circle()
                        .fill(isActive ? sky.accent : sky.ink)
                        .overlay {
                            Circle()
                                .strokeBorder(sky.dotBorder, lineWidth: 2.5)
                        }
                        .frame(width: dotSize, height: dotSize)
                        .shadow(color: Sky.shadow.opacity(0.22), radius: 3, y: 1)
                        .offset(x: dotCenterX - dotRadius)
                }
            }
            .frame(maxHeight: .infinity, alignment: .center)
        }
        .frame(height: dotSize)
    }

    private var journeyLabels: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))

        return layout {
            Text(metrics.leadingAxisLabel)
                .foregroundStyle(sky.inkSecondary)
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 4)
            }
            Text(metrics.centerAxisLabel)
                .fontWeight(.semibold)
                .foregroundStyle(sky.ink)
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 4)
            }
            Text(metrics.trailingAxisLabel)
                .foregroundStyle(sky.inkSecondary)
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
        }
        .font(.caption.weight(.medium).monospacedDigit())
    }
}
