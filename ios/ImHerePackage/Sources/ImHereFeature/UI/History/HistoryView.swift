import SwiftUI

/// Màn Lịch sử: 4 chỉ số thống kê và lưới ảnh selfie từng tháng (mới nhất trên cùng).
/// Chỉ đọc `todayStart` (không vẽ lại mỗi phút — P2-23).
struct HistoryView: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky
    @Environment(\.todayStart) private var todayStart
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Namespace private var detailNamespace
    @State private var selectedDay: DaySelection?

    private var months: [HistoryMonth] {
        HistoryPlan.months(data: store.data, today: todayStart, calendar: store.calendar)
    }

    private var hasAnyCheckIn: Bool { !store.data.checkins.isEmpty }
    private var streakValue: Int { store.streak(today: todayStart) }
    private var bestStreakValue: Int { store.bestStreak(today: todayStart) }

    private var streakText: String {
        hasAnyCheckIn ? "\(streakValue)" : "—"
    }

    private var averageArrivalMinutes: Int? {
        guard let avg = StreakRules.averageArrival(store.data, inMonthOf: todayStart, calendar: store.calendar) else {
            return nil
        }
        return avg.hour * 60 + avg.minute
    }

    private var averageArrivalText: String {
        guard let average = StreakRules.averageArrival(store.data, inMonthOf: todayStart, calendar: store.calendar) else {
            return "—"
        }
        return DayText.clock(hour: average.hour, minute: average.minute)
    }

    private var averageWorkedMinutes: Int? {
        StreakRules.averageWorkedMinutes(store.data, inMonthOf: todayStart, calendar: store.calendar)
    }

    private var averageWorkedText: String {
        guard let minutes = averageWorkedMinutes else { return "—" }
        return DayText.clock(hour: minutes / 60, minute: minutes % 60)
    }

    private var bestStreakText: String {
        bestStreakValue > 0 ? "\(bestStreakValue)" : "—"
    }

    var body: some View {
        ZStack {
            SkyBackground()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    Text("Lịch sử")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    statsSection
                    if months.isEmpty {
                        Text("Lần có mặt đầu tiên sẽ hiện ở đây.")
                            .font(.body)
                            .foregroundStyle(sky.inkSecondary)
                            .padding(.top, 24)
                    } else {
                        ForEach(months) { month in
                            MonthGrid(month: month, detailNamespace: detailNamespace) { selectedDay = $0 }
                        }
                    }
                }
                .foregroundStyle(sky.ink)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .dayDetailSheet($selectedDay, namespace: detailNamespace)
    }

    @ViewBuilder
    private var statsSection: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 14) {
                streakStat
                arrivalStat
                workedStat
                bestStat
            }
        } else {
            // 4 số: vừa 1 hàng thì xếp ngang, chật thì tự chuyển lưới 2×2.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .lastTextBaseline, spacing: 0) {
                    streakStat.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 10)
                    arrivalStat.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 10)
                    workedStat.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 10)
                    bestStat.fixedSize(horizontal: true, vertical: false)
                }
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 14) {
                    GridRow(alignment: .lastTextBaseline) {
                        streakStat.frame(maxWidth: .infinity, alignment: .leading)
                        arrivalStat.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    GridRow(alignment: .lastTextBaseline) {
                        workedStat.frame(maxWidth: .infinity, alignment: .leading)
                        bestStat.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private var streakStat: some View {
        stat(streakText, "ngày liên tiếp", numericValue: Double(streakValue), isPrimary: true)
    }

    private var arrivalStat: some View {
        stat(averageArrivalText, "đến trung bình", numericValue: Double(averageArrivalMinutes ?? 0))
    }

    private var workedStat: some View {
        stat(averageWorkedText, "giờ làm TB", numericValue: Double(averageWorkedMinutes ?? 0))
    }

    private var bestStat: some View {
        stat(bestStreakText, "kỷ lục", numericValue: Double(bestStreakValue))
    }

    private func stat(_ value: String, _ label: String, numericValue: Double, isPrimary: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(isPrimary ? .title : .title2, design: .rounded, weight: .semibold).monospacedDigit())
                .contentTransition(reduceMotion ? .opacity : .numericText(value: numericValue))
                .animation(Motion.numericSmooth, value: value)
            Text(label)
                .font(.footnote.weight(.medium))
                .foregroundStyle(sky.inkSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}
