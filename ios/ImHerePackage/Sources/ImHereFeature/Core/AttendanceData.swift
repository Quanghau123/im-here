import Foundation

/// Khoá ngày dạng "yyyy-MM-dd" theo lịch của người dùng.
public typealias DayKey = String

public struct CheckOut: Codable, Equatable, Sendable {
    public var time: Date
    /// Tên file ảnh ra về (không phải đường dẫn), ví dụ "2026-12-09-out.jpg"; `nil` nếu chỉ ghi giờ.
    public var photoFile: String?

    public init(time: Date, photoFile: String? = nil) {
        self.time = time
        self.photoFile = photoFile
    }
}

public struct CheckIn: Codable, Equatable, Sendable {
    public var time: Date
    /// Tên file ảnh (không phải đường dẫn), ví dụ "2026-12-09.jpg".
    public var photoFile: String
    public var checkOut: CheckOut?

    public init(time: Date, photoFile: String, checkOut: CheckOut? = nil) {
        self.time = time
        self.photoFile = photoFile
        self.checkOut = checkOut
    }
}

public struct AttendanceData: Codable, Equatable, Sendable {
    public var checkins: [DayKey: CheckIn] = [:]
    /// `Calendar` weekday: 1 = CN, 2 = T2 … 7 = T7.
    public var workDays: Set<Int> = [2, 3, 4, 5, 6]
    public var offDays: Set<DayKey> = []
    public var overtimeDays: Set<DayKey> = []
    public var workStartHour = 9
    public var workStartMinute = 0
    public var remindersOn = true
    public var workEndHour = 18
    public var workEndMinute = 0
    public var checkoutRemindersOn = false

    public init() {}
}

// Giải mã chịu lỗi: thiếu trường (file từ phiên bản cũ hơn) thì dùng giá trị mặc định
// thay vì coi cả file là hỏng.
extension AttendanceData {
    private enum CodingKeys: String, CodingKey {
        case checkins, workDays, offDays, overtimeDays, workStartHour, workStartMinute, remindersOn
        case workEndHour, workEndMinute, checkoutRemindersOn
    }

    public init(from decoder: Decoder) throws {
        self.init()
        let container = try decoder.container(keyedBy: CodingKeys.self)
        checkins = try container.decodeIfPresent([DayKey: CheckIn].self, forKey: .checkins) ?? checkins
        workDays = try container.decodeIfPresent(Set<Int>.self, forKey: .workDays) ?? workDays
        offDays = try container.decodeIfPresent(Set<DayKey>.self, forKey: .offDays) ?? offDays
        overtimeDays = try container.decodeIfPresent(Set<DayKey>.self, forKey: .overtimeDays) ?? overtimeDays
        workStartHour = try container.decodeIfPresent(Int.self, forKey: .workStartHour) ?? workStartHour
        workStartMinute = try container.decodeIfPresent(Int.self, forKey: .workStartMinute) ?? workStartMinute
        remindersOn = try container.decodeIfPresent(Bool.self, forKey: .remindersOn) ?? remindersOn
        workEndHour = try container.decodeIfPresent(Int.self, forKey: .workEndHour) ?? workEndHour
        workEndMinute = try container.decodeIfPresent(Int.self, forKey: .workEndMinute) ?? workEndMinute
        checkoutRemindersOn = try container.decodeIfPresent(Bool.self, forKey: .checkoutRemindersOn) ?? checkoutRemindersOn
    }
}

extension Calendar {
    /// "yyyy-MM-dd" theo year/month/day của chính calendar này (kể cả timeZone của nó).
    public func dayKey(for date: Date) -> DayKey {
        let parts = dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// 00:00 của ngày trong khoá, theo calendar này. `nil` nếu khoá sai định dạng hoặc ngày không tồn tại.
    public func date(for key: DayKey) -> Date? {
        let pieces = key.split(separator: "-", omittingEmptySubsequences: false)
        guard pieces.count == 3,
              let year = Int(pieces[0]),
              let month = Int(pieces[1]),
              let day = Int(pieces[2])
        else { return nil }
        guard let date = self.date(from: DateComponents(year: year, month: month, day: day)) else {
            return nil
        }
        // `date(from:)` dễ dãi (tháng 13 → năm sau); khoá không khớp ngược lại thì loại.
        return dayKey(for: date) == key ? date : nil
    }
}
