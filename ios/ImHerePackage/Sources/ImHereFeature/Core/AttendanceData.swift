import Foundation

/// Khoá ngày dạng "yyyy-MM-dd" theo lịch của người dùng.
public typealias DayKey = String

/// Loại tư liệu của một ngày: vào làm hoặc ra về.
public enum PhotoKind: String, Equatable, Hashable, Sendable {
    case checkIn
    case checkOut

    public var other: PhotoKind {
        self == .checkIn ? .checkOut : .checkIn
    }
}

public struct CheckOut: Codable, Equatable, Sendable {
    public var time: Date
    /// Tên file ảnh ra về (không phải đường dẫn), ví dụ "2026-12-09-out.jpg"; `nil` nếu chỉ ghi giờ.
    public var photoFile: String?
    /// Tên file video ra về (không phải đường dẫn), ví dụ "2026-12-09-out.mp4"; `nil` nếu là ảnh tĩnh hoặc chỉ ghi giờ.
    public var videoFile: String?

    public init(time: Date, photoFile: String? = nil, videoFile: String? = nil) {
        self.time = time
        self.photoFile = photoFile
        self.videoFile = videoFile
    }

    private enum CodingKeys: String, CodingKey {
        case time, photoFile, videoFile
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        time = try container.decode(Date.self, forKey: .time)
        photoFile = try container.decodeIfPresent(String.self, forKey: .photoFile)
        videoFile = try container.decodeIfPresent(String.self, forKey: .videoFile)
    }
}

public enum HalfDayStatus: CaseIterable, Hashable, Sendable {
    case missingOut
    case missingIn
}

public struct CheckIn: Codable, Equatable, Sendable {
    /// `nil` với bản ghi cũ chỉ có mốc ra về.
    public var time: Date?
    /// Tên file ảnh (không phải đường dẫn), ví dụ "2026-12-09.jpg".
    public var photoFile: String
    /// Tên file video (không phải đường dẫn), ví dụ "2026-12-09.mp4"; `nil` nếu là ảnh tĩnh.
    public var videoFile: String?
    public var checkOut: CheckOut?

    public init(time: Date?, photoFile: String, videoFile: String? = nil, checkOut: CheckOut? = nil) {
        self.time = time
        self.photoFile = photoFile
        self.videoFile = videoFile
        self.checkOut = checkOut
    }

    var arrivalTime: Date? {
        // Bản ghi chỉ có mốc ra cũng có thể dùng tên ảnh vào rỗng và giờ giữ chỗ.
        if checkOut != nil, photoFile.isEmpty, videoFile == nil { return nil }
        return time
    }

    var halfDayStatus: HalfDayStatus? {
        if arrivalTime == nil, checkOut != nil { return .missingIn }
        return checkOut?.photoFile == nil ? .missingOut : nil
    }

    private enum CodingKeys: String, CodingKey {
        case time, photoFile, videoFile, checkOut
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        checkOut = try container.decodeIfPresent(CheckOut.self, forKey: .checkOut)
        if checkOut == nil {
            time = try container.decode(Date.self, forKey: .time)
            photoFile = try container.decode(String.self, forKey: .photoFile)
        } else {
            time = try container.decodeIfPresent(Date.self, forKey: .time)
            photoFile = try container.decodeIfPresent(String.self, forKey: .photoFile) ?? ""
        }
        videoFile = try container.decodeIfPresent(String.self, forKey: .videoFile)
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
    /// Số lần nhắc lại cho mỗi mốc vào làm hoặc tan làm (0 = tắt).
    public var reminderRepeats = 1
    public var reminderRepeatMinutes = 10
    /// Dùng báo thức hệ thống (AlarmKit) cho các lần nhắc lại.
    public var alarmRemindersOn = false
    /// Tự xoá file ảnh/video của ngày cũ hơn số ngày này; `nil` = giữ mãi. Giờ vào/ra vẫn được giữ.
    public var photoRetentionDays: Int?
    /// Lưu ảnh và video mới ở cỡ nhỏ để tiết kiệm dung lượng.
    public var compactPhotos = false

    public init() {}
}

// Giải mã chịu lỗi: thiếu trường (file từ phiên bản cũ hơn) thì dùng giá trị mặc định
// thay vì coi cả file là hỏng.
extension AttendanceData {
    private enum CodingKeys: String, CodingKey {
        case checkins, workDays, offDays, overtimeDays, workStartHour, workStartMinute, remindersOn
        case workEndHour, workEndMinute, checkoutRemindersOn, photoRetentionDays, compactPhotos
        case reminderRepeats, reminderRepeatMinutes, alarmRemindersOn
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
        photoRetentionDays = try container.decodeIfPresent(Int.self, forKey: .photoRetentionDays)
        compactPhotos = try container.decodeIfPresent(Bool.self, forKey: .compactPhotos) ?? compactPhotos
        reminderRepeats = try container.decodeIfPresent(Int.self, forKey: .reminderRepeats) ?? reminderRepeats
        reminderRepeatMinutes = try container.decodeIfPresent(Int.self, forKey: .reminderRepeatMinutes) ?? reminderRepeatMinutes
        alarmRemindersOn = try container.decodeIfPresent(Bool.self, forKey: .alarmRemindersOn) ?? alarmRemindersOn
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
