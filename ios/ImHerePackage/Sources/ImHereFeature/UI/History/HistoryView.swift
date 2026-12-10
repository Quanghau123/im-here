import SwiftUI

/// Màn Lịch sử (Hướng B): tiêu đề + pill streak, thẻ tóm tắt nhịp tháng và thẻ từng tháng bo đồng tâm.
/// Chỉ đọc `todayStart` (không vẽ lại mỗi phút — P2-23).
struct HistoryView: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky
    @Environment(\.todayStart) private var todayStart
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Namespace private var detailNamespace
    @State private var selectedDay: DaySelection?
    #if DEBUG
    @State private var didAutoOpenDemoDetail = false
    #endif

    private var months: [HistoryMonth] {
        HistoryPlan.months(data: store.data, today: todayStart, calendar: store.calendar)
    }

    private var summary: HistorySummary {
        HistoryPlan.summary(data: store.data, today: todayStart, calendar: store.calendar)
    }

    private var streakValue: Int { store.streak(today: todayStart) }
    private var bestStreakValue: Int { store.bestStreak(today: todayStart) }

    var body: some View {
        ZStack {
            SkyBackground()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    headerRow
                        .padding(.horizontal, 4)

                    MonthSummaryCard(summary: summary)

                    if months.isEmpty {
                        Text("Lần có mặt đầu tiên sẽ hiện ở đây.")
                            .font(.body)
                            .foregroundStyle(sky.inkSecondary)
                            .padding(.horizontal, 4)
                            .padding(.top, 16)
                    } else {
                        ForEach(months) { month in
                            MonthGrid(month: month, detailNamespace: detailNamespace) { selectedDay = $0 }
                        }
                    }
                }
                .foregroundStyle(sky.ink)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .dayDetailSheet($selectedDay, namespace: detailNamespace)
        #if DEBUG
        .onChange(of: store.data) { _, _ in
            autoOpenDemoDetailIfNeeded()
        }
        .onAppear {
            autoOpenDemoDetailIfNeeded()
        }
        #endif
    }

    #if DEBUG
    private func autoOpenDemoDetailIfNeeded() {
        guard !didAutoOpenDemoDetail,
              UserDefaults.standard.bool(forKey: "demoDetail"),
              selectedDay == nil
        else { return }
        let latestVideoKey = store.data.checkins.keys
            .filter { store.hasVideo(for: $0) }
            .sorted(by: >)
            .first
        if let latestVideoKey {
            didAutoOpenDemoDetail = true
            selectedDay = DaySelection(dayKey: latestVideoKey)
        }
    }
    #endif

    private var headerRow: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))

        return layout {
            Text("Lịch sử")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(sky.ink)

            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 8)
            }

            streakPill
        }
    }

    private var streakPill: some View {
        HStack(spacing: 5) {
            Image(systemName: "flame.fill")
                .foregroundStyle(sky.accent.opacity(streakValue > 0 ? 1 : 0.45))
            Text(streakPillText)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(streakValue)))
                .monospacedDigit()
                .foregroundStyle(sky.ink)
        }
        .font(.system(.footnote, design: .rounded, weight: .semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .glassPill()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(streakPillAccessibilityLabel)
    }

    private var streakPillText: String {
        if streakValue > 0 && bestStreakValue > 0 {
            return "\(streakValue) ngày · Kỷ lục \(bestStreakValue)"
        }
        if bestStreakValue > 0 {
            return "Chưa có streak · Kỷ lục \(bestStreakValue)"
        }
        return "Chưa có streak"
    }

    private var streakPillAccessibilityLabel: String {
        if streakValue > 0 && bestStreakValue > 0 {
            return "Chuỗi \(streakValue) ngày liên tiếp, kỷ lục \(bestStreakValue) ngày"
        }
        if bestStreakValue > 0 {
            return "Chưa có streak, kỷ lục \(bestStreakValue) ngày"
        }
        return "Chưa có streak"
    }
}
