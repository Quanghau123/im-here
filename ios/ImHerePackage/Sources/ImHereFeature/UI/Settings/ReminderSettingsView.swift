import SwiftUI

struct ReminderSettingsView: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky

    let onEnableReminders: () -> Void

    var body: some View {
        let start = DayText.clock(hour: store.data.workStartHour, minute: store.data.workStartMinute)
        let end = DayText.clock(hour: store.data.workEndHour, minute: store.data.workEndMinute)

        Form {
            Section {
                Toggle("Vào làm lúc \(start)", isOn: remindersBinding)
                    .listRowBackground(sky.surface)
                Toggle("Tan làm lúc \(end)", isOn: checkoutRemindersBinding)
                    .listRowBackground(sky.surface)
            } header: {
                Text("Đúng giờ")
                    .textCase(nil)
                    .foregroundStyle(sky.ink)
            }

            repeatSection
        }
        .listSectionSpacing(.compact)
        .contentMargins(.top, 4, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background { SkyBackground() }
        .foregroundStyle(sky.ink)
        .tint(sky.accent)
        .navigationTitle("Nhắc nhở")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
    }

    private var repeatSection: some View {
        Section {
            Toggle("Nhắc lại", isOn: repeatBinding)
                .listRowBackground(sky.surface)

            if store.data.reminderRepeats > 0 {
                Picker("Cách nhau", selection: repeatMinutesBinding) {
                    ForEach([5, 10, 15, 30], id: \.self) { Text("\($0) phút").tag($0) }
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Nhắc lại cách nhau")
                .listRowBackground(sky.surface)

                Stepper(
                    "Thêm \(repeatCountBinding.wrappedValue) lần",
                    value: repeatCountBinding,
                    in: 1...ReminderPlanner.maxRepeats
                )
                .accessibilityLabel("Số lần nhắc lại thêm")
                .accessibilityValue("\(repeatCountBinding.wrappedValue) lần")
                .listRowBackground(sky.surface)

                if #available(iOS 26.1, *) {
                    Toggle("Reo như báo thức", isOn: alarmBinding)
                        .listRowBackground(sky.surface)
                }
            }
        } header: {
            Text("Khi trễ")
                .textCase(nil)
                .foregroundStyle(sky.ink)
        } footer: {
            Text("Chỉ báo đúng giờ khi bạn chưa chụp mốc đó. Nhắc lại dừng ngay khi bạn đã chụp.")
                .foregroundStyle(sky.inkSecondary)
        }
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

    private var repeatBinding: Binding<Bool> {
        Binding(
            get: { store.data.reminderRepeats > 0 },
            set: { store.setReminderRepeats($0 ? 1 : 0) }
        )
    }

    private var repeatCountBinding: Binding<Int> {
        Binding(
            get: { min(store.data.reminderRepeats, ReminderPlanner.maxRepeats) },
            set: { store.setReminderRepeats($0) }
        )
    }

    private var repeatMinutesBinding: Binding<Int> {
        Binding(get: { store.data.reminderRepeatMinutes }, set: { store.setReminderRepeatMinutes($0) })
    }

    @available(iOS 26.1, *)
    private var alarmBinding: Binding<Bool> {
        Binding(
            get: { store.data.alarmRemindersOn },
            set: { isOn in
                guard isOn else { return store.setAlarmRemindersOn(false) }
                Task {
                    // Chỉ bật khi người dùng cho phép báo thức; từ chối thì công tắc giữ tắt.
                    if await ReminderAlarms.requestAuthorization() {
                        store.setAlarmRemindersOn(true)
                    }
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
