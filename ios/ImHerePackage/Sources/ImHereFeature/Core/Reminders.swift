import Foundation
import UserNotifications
import os

/// Một lời nhắc đã lên kế hoạch (chưa gửi cho hệ thống).
public struct PlannedReminder: Equatable, Sendable {
    public let id: String
    public let fireDate: Date
    public let body: String

    public init(id: String, fireDate: Date, body: String) {
        self.id = id
        self.fireDate = fireDate
        self.body = body
    }
}

/// Lên kế hoạch nhắc nhở — hàm thuần, không đụng tới hệ thống.
public enum ReminderPlanner {
    /// Tiền tố id của mọi lời nhắc do app đặt.
    public static let idPrefix = "imhere.reminder."

    /// Các lời nhắc cho `days` ngày tính từ hôm nay:
    /// - Nhắc vào (nếu `remindersOn`): ngày phải có mặt, chưa check-in, giờ vào làm còn ở phía sau `now`.
    /// - Nhắc ra về (nếu `checkoutRemindersOn`): chỉ hôm nay, khi đã check-in mà chưa ra về và giờ tan làm còn ở phía sau `now`.
    /// Kết quả sắp xếp theo thời gian.
    public static func plan(
        _ data: AttendanceData,
        now: Date,
        calendar: Calendar,
        days: Int = 14
    ) -> [PlannedReminder] {
        guard days > 0 else { return [] }

        let todayStart = calendar.startOfDay(for: now)
        var reminders: [PlannedReminder] = []

        if data.remindersOn {
            let streak = StreakRules.streak(data, today: now, calendar: calendar)
            let body = streak > 0
                ? "Streak \(streak) ngày đang chờ bạn đó."
                : "Chưa thấy bạn đâu, giữ thẻ để có mặt nhé."

            for offset in 0..<days {
                guard let day = calendar.date(byAdding: .day, value: offset, to: todayStart) else { continue }
                let key = calendar.dayKey(for: day)
                guard StreakRules.isDue(data, day: day, calendar: calendar),
                      data.checkins[key] == nil,
                      let fireDate = calendar.date(
                        bySettingHour: data.workStartHour,
                        minute: data.workStartMinute,
                        second: 0,
                        of: day
                      ),
                      fireDate > now
                else { continue }
                reminders.append(PlannedReminder(id: idPrefix + key, fireDate: fireDate, body: body))
            }
        }

        if data.checkoutRemindersOn {
            let todayKey = calendar.dayKey(for: now)
            if let todayCheckIn = data.checkins[todayKey],
               todayCheckIn.checkOut == nil,
               let fireDate = calendar.date(
                bySettingHour: data.workEndHour,
                minute: data.workEndMinute,
                second: 0,
                of: todayStart
               ),
               fireDate > now
            {
                reminders.append(
                    PlannedReminder(
                        id: idPrefix + "out." + todayKey,
                        fireDate: fireDate,
                        body: "Tới giờ về rồi, giữ thẻ để ra về nhé."
                    )
                )
            }
        }

        return reminders.sorted { $0.fireDate < $1.fireDate }
    }
}

/// Đặt / xoá thông báo cục bộ theo kế hoạch của `ReminderPlanner`.
@MainActor
public final class ReminderService {
    private static let logger = Logger(subsystem: "io.github.duong6003.imhere", category: "ReminderService")

    private let center: UNUserNotificationCenter

    public init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    /// Xin quyền thông báo (alert + sound). Lỗi thì trả `false`.
    public func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            Self.logger.error("Không xin được quyền thông báo: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// Xoá mọi lời nhắc đang chờ của app rồi đặt lại theo dữ liệu hiện tại.
    /// Không xin quyền ở đây: chưa có quyền thì hệ thống tự bỏ qua.
    public func reschedule(
        for data: AttendanceData,
        now: Date = .now,
        calendar: Calendar = .current
    ) async {
        let pending = await center.pendingNotificationRequests()
        let stale = pending.map(\.identifier).filter { $0.hasPrefix(ReminderPlanner.idPrefix) }
        if !stale.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: stale)
        }

        for reminder in ReminderPlanner.plan(data, now: now, calendar: calendar) {
            let content = UNMutableNotificationContent()
            content.title = "I'm here"
            content.body = reminder.body
            content.sound = .default

            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let request = UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
            do {
                try await center.add(request)
            } catch {
                Self.logger.error("Không đặt được nhắc \(reminder.id, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
