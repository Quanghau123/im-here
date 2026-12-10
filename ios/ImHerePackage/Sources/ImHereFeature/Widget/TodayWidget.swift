import SwiftUI
import WidgetKit

/// Chỗ lưu dùng chung giữa app và widget (App Group).
public enum SharedStorage {
    public static let appGroupID = "group.io.github.duong6003.imhere"
    static let dismissedCareKey = "dismissedCareDayKeys"
    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroupID) }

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

/// Nội dung widget màn hình khoá cho một thời điểm.
struct WidgetSnapshot: Equatable, Sendable {
    let headline: String
    let streak: Int
    /// Hôm nay đã có mặt (đã vào hoặc đã ra về).
    let isDoneToday: Bool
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
            let arrival = checkIn?.arrivalTime.map { DayText.clock($0, calendar: calendar) } ?? ""
            let leave = checkIn?.checkOut.map { DayText.clock($0.time, calendar: calendar) } ?? ""
            let span = "\(arrival) → \(leave)"
            return WidgetSnapshot(headline: "Đã ra về", streak: streak, isDoneToday: true, lockDetail: span)
        case .checkedIn:
            let workEnd = calendar.date(bySettingHour: data.workEndHour, minute: data.workEndMinute, second: 0, of: now)
            return WidgetSnapshot(
                headline: "Vào \(state.bigDisplay)", streak: streak, isDoneToday: true,
                workingSince: checkIn?.arrivalTime, workEnd: workEnd
            )
        case .off:
            return WidgetSnapshot(headline: "Hôm nay nghỉ", streak: streak, isDoneToday: false)
        case .notWorkDay:
            return WidgetSnapshot(headline: "Ngày nghỉ", streak: streak, isDoneToday: false)
        case .beforeStart, .late, .firstDay:
            return WidgetSnapshot(headline: "Chưa có mặt", streak: streak, isDoneToday: false)
        }
    }

    static let preview = WidgetSnapshot(
        headline: "Vào 8:44", streak: 5, isDoneToday: true,
        workingSince: Calendar.current.date(bySettingHour: 8, minute: 44, second: 0, of: .now),
        workEnd: Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now)
    )
}

struct TodayWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let home: HomeWidgetContent
    var companion: Companion = .dom
    var skyMode: Sky.Mode = .auto
}

struct TodayTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayWidgetEntry {
        TodayWidgetEntry(
            date: .now, snapshot: .preview,
            home: HomeWidgetContent(headline: "Vào 8:44", detail: "Tan làm lúc 18:00", mood: .happy)
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayWidgetEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            let makeEntry = entryBuilder(data: SharedStorage.loadData(), calendar: .current)
            completion(makeEntry(.now))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayWidgetEntry>) -> Void) {
        let calendar = Calendar.current
        let data = SharedStorage.loadData()
        let dates = HomeWidgetContent.timelineDates(data: data, now: .now, calendar: calendar)
        let makeEntry = entryBuilder(data: data, calendar: calendar)
        completion(Timeline(entries: dates.map(makeEntry), policy: .atEnd))
    }

    private func entryBuilder(data: AttendanceData, calendar: Calendar) -> (Date) -> TodayWidgetEntry {
        let defaults = SharedStorage.defaults
        let companion = defaults?.string(forKey: Companion.storageKey).flatMap(Companion.init(rawValue:)) ?? .dom
        let skyMode = defaults?.string(forKey: "skyMode").flatMap(Sky.Mode.init(rawValue:)) ?? .auto
        let dismissed = CarePrompt.dismissedKeys(in: defaults?.string(forKey: SharedStorage.dismissedCareKey) ?? "")
        return { date in
            TodayWidgetEntry(
                date: date,
                snapshot: WidgetSnapshot.make(data: data, now: date, calendar: calendar),
                home: HomeWidgetContent.make(
                    data: data, now: date, calendar: calendar,
                    sky: Sky.current(mode: skyMode, at: date, calendar: calendar), dismissedKeys: dismissed
                ),
                companion: companion, skyMode: skyMode
            )
        }
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayWidgetEntry

    private var snapshot: WidgetSnapshot { entry.snapshot }
    private var sky: Sky { Sky.forHour(Calendar.current.component(.hour, from: entry.date)) }

    var body: some View {
        content
            .widgetURL(family == .systemSmall && entry.home.destination == .today ? TodayWidget.todayURL : TodayWidget.captureURL)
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
        let sky = Sky.current(mode: entry.skyMode, at: entry.date)
        let home = entry.home
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top, spacing: 4) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(sky.accent.opacity(snapshot.streak == 0 ? 0.45 : 1))
                Text("\(snapshot.streak)")
                    .font(.system(.headline, design: .rounded, weight: .bold).monospacedDigit())
                    .foregroundStyle(sky.ink)
                Spacer(minLength: 0)
                if entry.companion.isVisible {
                    CompanionView(sky: sky, mood: home.mood, size: 44, kind: entry.companion, isStatic: true)
                } else {
                    Image(systemName: home.isRestDay ? "moon.zzz.fill" : sky.symbolName)
                        .font(.system(size: 22))
                        .foregroundStyle(sky.inkSecondary)
                        .accessibilityHidden(true)
                }
            }
            Spacer(minLength: 4)
            Text(home.headline)
                .font(.title3)
                .fontWeight(.bold)
                .fontDesign(.rounded)
                .foregroundStyle(sky.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if home.destination != .today {
                Label(home.detail, systemImage: "camera.fill")
                    .font(.footnote)
                    .fontWeight(.semibold)
                    .fontDesign(.rounded)
                    .foregroundStyle(sky.accentText)
                    .lineLimit(2)
            } else {
                Text(home.detail)
                    .font(.footnote)
                    .fontWeight(.medium)
                    .fontDesign(.rounded)
                    .foregroundStyle(sky.inkSecondary)
                    .lineLimit(2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Chuỗi \(snapshot.streak) ngày. \(home.headline). \(home.detail)")
        .accessibilityHint(home.accessibilityHint)
        .containerBackground(for: .widget) {
            let colors = Sky.colors(mode: entry.skyMode, at: entry.date)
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
    public static let todayURL = URL(string: "imin://today")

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
