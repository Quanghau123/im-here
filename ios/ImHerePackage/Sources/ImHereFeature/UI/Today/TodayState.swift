import Foundation

/// Trạng thái màn Hôm nay — hàm thuần theo DESIGN.md mục 4, 9, 10.
struct TodayState: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// Chưa có mặt, chưa tới giờ vào (hoặc vừa đúng giờ).
        case beforeStart
        /// Chưa có mặt, đã qua giờ vào.
        case late
        /// Đã vào, chưa ra về.
        case checkedIn
        /// Đã ra về.
        case checkedOut
        /// Đã đánh dấu nghỉ.
        case off
        /// Không phải ngày làm, chưa đánh dấu tăng ca.
        case notWorkDay
        /// Chưa từng có mặt lần nào, hôm nay là ngày phải làm.
        case firstDay
    }

    /// Chế độ hiển thị giờ lớn (mục 9): chỉ animate khi chế độ này đổi, không animate mỗi phút.
    enum DisplayMode: Equatable, Sendable {
        case clock
        case arrival
        case worked
    }

    /// Hành động phụ dưới cùng màn.
    enum Action: Equatable, Sendable {
        case markOff, cancelOff, markOvertime, cancelOvertime

        var title: String {
            switch self {
            case .markOff: "Hôm nay nghỉ"
            case .cancelOff: "Huỷ ngày nghỉ"
            case .markOvertime: "Hôm nay tăng ca"
            case .cancelOvertime: "Huỷ tăng ca"
            }
        }
    }

    let kind: Kind
    let status: String
    let bigDisplay: String
    let displayMode: DisplayMode
    let action: Action?
    /// Đã tới (giờ tan làm − 60 phút) chưa: dùng để hiện nhãn "Giữ để ra về" và bỏ qua hộp thoại xác nhận ra sớm.
    let isNearWorkEnd: Bool

    /// Thẻ hôm nay nhận giữ để có mặt.
    var canHoldToCheckIn: Bool {
        switch kind {
        case .beforeStart, .late, .notWorkDay, .firstDay: true
        case .checkedIn, .checkedOut, .off: false
        }
    }

    /// Thẻ hôm nay nhận giữ để ra về.
    var canHoldToCheckOut: Bool { kind == .checkedIn }

    /// Thẻ hôm nay có nhận thao tác giữ 1 giây không.
    var canHold: Bool { canHoldToCheckIn || canHoldToCheckOut }

    /// Giữ tương thích với test cũ: có mặt được khi chưa nghỉ và chưa xong ngày.
    var canCheckIn: Bool { canHoldToCheckIn }

    static func make(
        data: AttendanceData, now: Date, calendar: Calendar, requiresCheckOutPhoto: Bool = false
    ) -> TodayState {
        let key = calendar.dayKey(for: now)
        let nowParts = calendar.dateComponents([.hour, .minute], from: now)
        let nowMinutes = (nowParts.hour ?? 0) * 60 + (nowParts.minute ?? 0)
        let workEndMinutes = data.workEndHour * 60 + data.workEndMinute
        let isNearWorkEnd = nowMinutes >= (workEndMinutes - 60)

        if let checkIn = data.checkins[key] {
            if checkIn.halfDayStatus == .missingIn {
                return TodayState(
                    kind: .checkedOut,
                    status: "Thiếu giờ vào",
                    bigDisplay: "—",
                    displayMode: .worked,
                    action: nil,
                    isNearWorkEnd: isNearWorkEnd
                )
            }
            // Widget khoá vẫn đọc bản ghi cũ chỉ có giờ ra theo cách cũ.
            if (!requiresCheckOutPhoto || checkIn.checkOut?.photoFile != nil),
               let worked = StreakRules.workedMinutes(checkIn) {
                let workedClock = DayText.clock(hour: worked / 60, minute: worked % 60)
                return TodayState(
                    kind: .checkedOut,
                    status: "Trọn vẹn một ngày",
                    bigDisplay: workedClock,
                    displayMode: .worked,
                    action: nil,
                    isNearWorkEnd: isNearWorkEnd
                )
            }

            let minutes = checkIn.arrivalTime.map { StreakRules.minutesFromStart($0, data: data, calendar: calendar) }
            let arrivalClock = checkIn.arrivalTime.map { DayText.clock($0, calendar: calendar) } ?? "—"
            return TodayState(
                kind: .checkedIn,
                status: minutes.map(checkedInStatus) ?? "Đã có mặt",
                bigDisplay: arrivalClock,
                displayMode: .arrival,
                action: nil,
                isNearWorkEnd: isNearWorkEnd
            )
        }

        let currentClock = DayText.clock(now, calendar: calendar)

        if data.offDays.contains(key) {
            return TodayState(
                kind: .off,
                status: "Nghỉ ngơi đi, streak vẫn giữ",
                bigDisplay: currentClock,
                displayMode: .clock,
                action: .cancelOff,
                isNearWorkEnd: isNearWorkEnd
            )
        }

        let isWorkDay = data.workDays.contains(calendar.component(.weekday, from: now))
        let isOvertime = data.overtimeDays.contains(key)
        guard isWorkDay || isOvertime else {
            return TodayState(
                kind: .notWorkDay,
                status: "Hôm nay được nghỉ",
                bigDisplay: currentClock,
                displayMode: .clock,
                action: .markOvertime,
                isNearWorkEnd: isNearWorkEnd
            )
        }

        // Tăng ca vào ngày không phải ngày làm thì hành động là huỷ tăng ca; còn lại là xin nghỉ.
        let action: Action = isOvertime && !isWorkDay ? .cancelOvertime : .markOff

        if data.checkins.isEmpty {
            // P1-10: ẩn "Hôm nay nghỉ" cho tới lần có mặt đầu tiên.
            let firstDayAction: Action? = isOvertime && !isWorkDay ? .cancelOvertime : nil
            return TodayState(
                kind: .firstDay,
                status: "Ngày đầu tiên. Giữ thẻ để bắt đầu",
                bigDisplay: currentClock,
                displayMode: .clock,
                action: firstDayAction,
                isNearWorkEnd: isNearWorkEnd
            )
        }

        let minutes = StreakRules.minutesFromStart(now, data: data, calendar: calendar)
        if minutes < 0 {
            return TodayState(
                kind: .beforeStart,
                status: "Còn \(DayText.duration(minutes: minutes)) tới giờ làm",
                bigDisplay: currentClock,
                displayMode: .clock,
                action: action,
                isNearWorkEnd: isNearWorkEnd
            )
        }
        if minutes == 0 {
            return TodayState(
                kind: .beforeStart,
                status: "Tới giờ làm rồi",
                bigDisplay: currentClock,
                displayMode: .clock,
                action: action,
                isNearWorkEnd: isNearWorkEnd
            )
        }
        // Muộn lâu thì không đếm giờ nữa: đếm "14 giờ 31 phút" nghe như trách.
        let status = minutes <= 60
            ? "Muộn \(DayText.duration(minutes: minutes)), vẫn kịp mà"
            : "Chưa có mặt hôm nay, giữ thẻ là xong"
        return TodayState(
            kind: .late,
            status: status,
            bigDisplay: currentClock,
            displayMode: .clock,
            action: action,
            isNearWorkEnd: isNearWorkEnd
        )
    }

    func rhythmStatus(data: AttendanceData, now: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        if kind == .late, minutes >= data.workEndHour * 60 + data.workEndMinute {
            return "Đã qua giờ làm, vẫn kịp trước nửa đêm"
        }
        return status
    }

    /// Câu trạng thái giọng mềm sau khi đã có mặt (mục 9 / Hướng B): đi muộn vẫn được khen.
    private static func checkedInStatus(_ minutesFromStart: Int) -> String {
        if minutesFromStart > 0 { return "Có mặt là được rồi" }
        return "Có mặt \(arrival(minutesFromStart))"
    }

    /// "sớm 48 phút" / "muộn 12 phút" / "đúng giờ" — dùng cho Lịch sử / xem lớn.
    static func arrival(_ minutesFromStart: Int) -> String {
        if minutesFromStart == 0 { return "đúng giờ" }
        let amount = DayText.duration(minutes: minutesFromStart)
        return minutesFromStart < 0 ? "sớm \(amount)" : "muộn \(amount)"
    }
}
