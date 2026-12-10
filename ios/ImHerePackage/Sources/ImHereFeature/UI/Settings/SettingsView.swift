import SwiftUI

/// Màn Cài đặt: tiêu đề cố định cùng vị trí Lịch sử (P1-9), Form hệ thống trên nền bầu trời.
struct SettingsView: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky
    @Environment(\.todayStart) private var todayStart

    @AppStorage("skyMode") private var skyMode = Sky.Mode.auto

    var onEnableReminders: () -> Void = {}

    var body: some View {
        ZStack {
            SkyBackground()
            VStack(alignment: .leading, spacing: 0) {
                // P1-9: đặt tiêu đề ngoài Form cùng padding(.top, 12) & (.horizontal, 20) với Lịch sử.
                Text("Cài đặt")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(sky.ink)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 4)

                Form {
                    Section {
                        SkyPicker(mode: $skyMode)
                            .listRowBackground(sky.surface)
                    } header: {
                        Text("Bầu trời")
                    } footer: {
                        Text(skyFooter)
                    }

                    Section {
                        WeekdayPicker(workDays: store.data.workDays) { updated in
                            store.setWorkDays(updated)
                        }
                        .listRowBackground(sky.surface)
                    } header: {
                        Text("Ngày làm việc")
                    } footer: {
                        Text("Ngày nghỉ hay tăng ca bất chợt thì đánh dấu ngay ở màn Hôm nay.")
                    }

                    Section {
                        DatePicker("Vào làm lúc", selection: workStartBinding, displayedComponents: .hourAndMinute)
                            .listRowBackground(sky.surface)
                        Toggle("Nhắc nếu chưa có mặt", isOn: remindersBinding)
                            .listRowBackground(sky.surface)
                        DatePicker("Giờ tan làm", selection: workEndBinding, displayedComponents: .hourAndMinute)
                            .listRowBackground(sky.surface)
                        Toggle("Nhắc ra về", isOn: checkoutRemindersBinding)
                            .listRowBackground(sky.surface)
                    } header: {
                        Text("Giờ làm")
                    } footer: {
                        // P1-8: không gây áp lực mất streak.
                        Text("Tới giờ này mà chưa có mặt, app sẽ nhắc nhẹ một lần.")
                    }
                }
                .listSectionSpacing(.compact)
                .contentMargins(.top, 4, for: .scrollContent)
                .scrollContentBackground(.hidden)
                .foregroundStyle(sky.ink)
                .tint(sky.accent)
            }
        }
    }

    private var skyFooter: String {
        if skyMode == .auto {
            "Trời đổi màu theo giờ thật: sáng sớm, ban ngày, hoàng hôn, đêm."
        } else {
            "Giữ cố định màu \(skyMode.title.lowercased()) cả ngày."
        }
    }

    private var workStartBinding: Binding<Date> {
        Binding(
            get: {
                store.calendar.date(
                    bySettingHour: store.data.workStartHour,
                    minute: store.data.workStartMinute,
                    second: 0,
                    of: todayStart
                ) ?? todayStart
            },
            set: { newDate in
                let parts = store.calendar.dateComponents([.hour, .minute], from: newDate)
                store.setWorkStart(hour: parts.hour ?? 9, minute: parts.minute ?? 0)
            }
        )
    }

    private var workEndBinding: Binding<Date> {
        Binding(
            get: {
                store.calendar.date(
                    bySettingHour: store.data.workEndHour,
                    minute: store.data.workEndMinute,
                    second: 0,
                    of: todayStart
                ) ?? todayStart
            },
            set: { newDate in
                let parts = store.calendar.dateComponents([.hour, .minute], from: newDate)
                store.setWorkEnd(hour: parts.hour ?? 18, minute: parts.minute ?? 0)
            }
        )
    }

    private var remindersBinding: Binding<Bool> {
        Binding(
            get: { store.data.remindersOn },
            set: { isOn in
                store.setRemindersOn(isOn)
                if isOn {
                    onEnableReminders()
                }
            }
        )
    }

    private var checkoutRemindersBinding: Binding<Bool> {
        Binding(
            get: { store.data.checkoutRemindersOn },
            set: { isOn in
                store.setCheckoutRemindersOn(isOn)
                if isOn {
                    onEnableReminders()
                }
            }
        )
    }
}
