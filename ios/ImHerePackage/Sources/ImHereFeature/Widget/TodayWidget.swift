import SwiftUI
import WidgetKit

/// Chỗ lưu dùng chung giữa app và widget (App Group).
public enum SharedStorage {
    public static let appGroupID = "group.io.github.duong6003.imhere"

    /// `nil` khi bản build không có App Group (ví dụ chạy test).
    static var dataURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appending(path: "ImHere", directoryHint: .isDirectory)
            .appending(path: "attendance.json", directoryHint: .notDirectory)
    }

    /// Widget chỉ đọc: thiếu hoặc hỏng file thì coi như chưa có dữ liệu (việc đổi tên file hỏng để app làm).
    static func loadData() -> AttendanceData {
        guard let url = dataURL,
              let raw = try? Data(contentsOf: url),
              let data = try? JSONDecoder().decode(AttendanceData.self, from: raw)
        else { return AttendanceData() }
        return data
    }
}

/// Nội dung widget cho một thời điểm — hàm thuần, dựa trên `TodayState` của màn Hôm nay.
struct WidgetSnapshot: Equatable, Sendable {
    let headline: String
    let detail: String
    let streak: Int
    /// Hôm nay đã có mặt (đã vào hoặc đã ra về).
    let isDoneToday: Bool
    /// Còn có thể chụp có mặt hôm nay: widget mời chạm để mở camera.
    let needsCheckIn: Bool
    /// Giờ vào khi đang làm (chưa ra về): vòng tròn màn hình khoá chạy từ đây tới `workEnd`.
    var workingSince: Date? = nil
    var workEnd: Date? = nil
    /// Dòng 2 của widget chữ nhật trên màn hình khoá (sau chuỗi ngày).
    var lockDetail: String? = nil

    static func make(data: AttendanceData, now: Date, calendar: Calendar) -> WidgetSnapshot {
        let state = TodayState.make(data: data, now: now, calendar: calendar)
        let streak = StreakRules.streak(data, today: now, calendar: calendar)
        let checkIn = data.checkins[calendar.dayKey(for: now)]
        switch state.kind {
        case .checkedOut:
            let arrival = checkIn.map { DayText.clock($0.time, calendar: calendar) } ?? ""
            let leave = checkIn?.checkOut.map { DayText.clock($0.time, calendar: calendar) } ?? ""
            let span = "\(arrival) → \(leave)"
            return WidgetSnapshot(headline: "Đã ra về", detail: span, streak: streak, isDoneToday: true, needsCheckIn: false, lockDetail: span)
        case .checkedIn:
            let workEnd = calendar.date(bySettingHour: data.workEndHour, minute: data.workEndMinute, second: 0, of: now)
            return WidgetSnapshot(
                headline: "Vào \(state.bigDisplay)", detail: state.status, streak: streak, isDoneToday: true, needsCheckIn: false,
                workingSince: checkIn?.time, workEnd: workEnd
            )
        case .off:
            return WidgetSnapshot(headline: "Hôm nay nghỉ", detail: "Streak vẫn giữ", streak: streak, isDoneToday: false, needsCheckIn: false)
        case .notWorkDay:
            return WidgetSnapshot(headline: "Ngày nghỉ", detail: "Hôm nay được nghỉ", streak: streak, isDoneToday: false, needsCheckIn: false)
        case .beforeStart, .late, .firstDay:
            return WidgetSnapshot(headline: "Chưa có mặt", detail: "Chạm để chụp", streak: streak, isDoneToday: false, needsCheckIn: true)
        }
    }

    static let preview = WidgetSnapshot(
        headline: "Vào 8:44", detail: "Sớm 16 phút", streak: 5, isDoneToday: true, needsCheckIn: false,
        workingSince: Calendar.current.date(bySettingHour: 8, minute: 44, second: 0, of: .now),
        workEnd: Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now)
    )
}

struct TodayWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct TodayTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayWidgetEntry {
        TodayWidgetEntry(date: .now, snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayWidgetEntry) -> Void) {
        let now = Date.now
        let snapshot = context.isPreview
            ? WidgetSnapshot.preview
            : WidgetSnapshot.make(data: SharedStorage.loadData(), now: now, calendar: .current)
        completion(TodayWidgetEntry(date: now, snapshot: snapshot))
    }

    /// Một mốc mỗi giờ trong 24 giờ: đủ để đổi khung trời và sang ngày mới; app gọi reload sau mỗi lần chụp.
    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayWidgetEntry>) -> Void) {
        let calendar = Calendar.current
        let data = SharedStorage.loadData()
        let now = Date.now
        let nextHour = calendar.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
        let dates = [now] + (0..<24).compactMap { calendar.date(byAdding: .hour, value: $0, to: nextHour) }
        let entries = dates.map {
            TodayWidgetEntry(date: $0, snapshot: WidgetSnapshot.make(data: data, now: $0, calendar: calendar))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayWidgetEntry

    private var snapshot: WidgetSnapshot { entry.snapshot }
    private var sky: Sky { Sky.forHour(Calendar.current.component(.hour, from: entry.date)) }

    var body: some View {
        content
            .widgetURL(TodayWidget.captureURL)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        default: small
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(sky.accent)
                Text("\(snapshot.streak)")
                    .font(.headline)
                    .fontWeight(.bold)
                    .fontDesign(.rounded)
                    .foregroundStyle(sky.ink)
                Spacer(minLength: 0)
                Image(systemName: sky.symbolName)
                    .foregroundStyle(sky.inkSecondary)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Chuỗi \(snapshot.streak) ngày")
            Spacer(minLength: 0)
            Text(snapshot.headline)
                .font(.title3)
                .fontWeight(.bold)
                .fontDesign(.rounded)
                .foregroundStyle(sky.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if snapshot.needsCheckIn {
                Label(snapshot.detail, systemImage: "camera.fill")
                    .font(.footnote)
                    .fontWeight(.semibold)
                    .fontDesign(.rounded)
                    .foregroundStyle(sky.accentText)
            } else {
                Text(snapshot.detail)
                    .font(.footnote)
                    .fontWeight(.medium)
                    .fontDesign(.rounded)
                    .foregroundStyle(sky.inkSecondary)
                    .lineLimit(2)
            }
        }
        .containerBackground(for: .widget) {
            let colors = Sky.colors(at: entry.date)
            LinearGradient(colors: [colors[1], colors[4], colors[7]], startPoint: .top, endPoint: .bottom)
        }
    }

    /// Vòng tròn: trống khi chưa có mặt, tự chạy từ giờ vào tới giờ tan, đầy khi đã ra về. Chuỗi ngày ở giữa.
    private var circular: some View {
        Group {
            if let start = snapshot.workingSince, let end = snapshot.workEnd, end > start {
                ProgressView(timerInterval: start...end, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    flame
                }
            } else {
                Gauge(value: snapshot.isDoneToday ? 1 : 0) {
                    EmptyView()
                } currentValueLabel: {
                    flame
                }
            }
        }
        .progressViewStyle(.circular)
        .gaugeStyle(.accessoryCircularCapacity)
        .tint(sky.accent)
        .widgetAccentable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(snapshot.headline). Chuỗi \(snapshot.streak) ngày")
        .containerBackground(for: .widget) {}
    }

    private var flame: some View {
        Image(systemName: "flame.fill").font(.system(size: 18, weight: .semibold))
    }

    /// Hai dòng nhỏ: chuỗi ngày; giờ vào và giờ tan (hoặc vào → ra, hoặc trạng thái hôm nay).
    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label("\(snapshot.streak) ngày", systemImage: "flame.fill")
                .font(.headline)
                .widgetAccentable()
            Text(rectangularTime)
                .font(.subheadline)
        }
        .fontDesign(.rounded)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .containerBackground(for: .widget) {}
    }

    private var rectangularTime: String {
        if let end = snapshot.workEnd { return "\(snapshot.headline) · tan \(DayText.clock(end, calendar: .current))" }
        return snapshot.lockDetail ?? snapshot.headline
    }

    /// Dòng chữ phía trên đồng hồ.
    private var inline: some View {
        Label("\(snapshot.streak) · \(snapshot.headline)", systemImage: "flame.fill")
    }
}

/// Widget "Hôm nay": màn hình chính (nhỏ) và màn hình khoá (tròn, chữ nhật). Chạm để mở camera.
public struct TodayWidget: Widget {
    public static let kind = "TodayWidget"
    /// App nhận link này trong `onOpenURL` để mở camera có mặt / ra về.
    public static let captureURL = URL(string: "imin://capture")

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: TodayTimelineProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Hôm nay")
        .description("Đã có mặt chưa và chuỗi ngày của bạn. Chạm để chụp.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
