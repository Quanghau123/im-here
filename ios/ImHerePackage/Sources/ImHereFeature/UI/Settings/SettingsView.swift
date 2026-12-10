import SwiftUI

/// Màn Cài đặt: tiêu đề cố định cùng vị trí Lịch sử (P1-9), Form hệ thống trên nền bầu trời.
struct SettingsView: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky
    @Environment(\.todayStart) private var todayStart
    @Environment(\.dynamicTypeSize) private var typeSize

    @AppStorage("skyMode") private var skyMode = Sky.Mode.auto
    @AppStorage(Companion.storageKey) private var companion = Companion.dom

    /// Mốc giữ ảnh đang chờ người dùng xác nhận xoá (khi mốc mới làm mất ảnh đang có).
    @State private var pendingRetention: PendingRetention?

    private struct PendingRetention {
        let days: Int
        let affectedDays: Int
    }

    private static let retentionOptions: [Int?] = [nil, 30, 60, 90, 180, 365]

    var onEnableReminders: () -> Void = {}

    var body: some View {
        ZStack {
            SkyBackground()
            VStack(alignment: .leading, spacing: 0) {
                // P1-9: đặt tiêu đề ngoài Form cùng padding(.top, 12) & (.horizontal, 20) với Lịch sử;
                // góc phải có pill trạng thái bầu trời cân đối 2 đầu (AX tự xếp dọc xuống dưới tiêu đề).
                headerRow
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
                        CompanionPicker(selection: $companion)
                            .listRowBackground(sky.surface)
                    } header: {
                        Text("Linh vật")
                    } footer: {
                        Text("Linh vật chỉ hiện ở vòng chờ vào làm, mép ảnh hôm nay và tem trọn tháng, không bao giờ che ảnh.")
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

                    Section {
                        Picker("Tự xoá ảnh cũ", selection: retentionBinding) {
                            ForEach(Self.retentionOptions, id: \.self) { days in
                                Text(Self.retentionTitle(days)).tag(days)
                            }
                        }
                        .listRowBackground(sky.surface)
                        Toggle("Lưu ảnh nhẹ", isOn: compactPhotosBinding)
                            .listRowBackground(sky.surface)
                    } header: {
                        Text("Ảnh")
                    } footer: {
                        Text("Xoá ảnh cũ chỉ xoá ảnh, giờ vào, giờ ra và chuỗi ngày vẫn giữ. Ảnh nhẹ lưu nhỏ hơn (800px) để tiết kiệm dung lượng, áp dụng cho ảnh chụp từ giờ.")
                    }
                }
                .listSectionSpacing(.compact)
                .contentMargins(.top, 4, for: .scrollContent)
                .scrollContentBackground(.hidden)
                .foregroundStyle(sky.ink)
                .tint(sky.accent)
            }
        }
        .confirmationDialog(
            pendingRetention.map { "Xoá ảnh của \($0.affectedDays) ngày cũ hơn \($0.days) ngày?" } ?? "",
            isPresented: pendingRetentionBinding,
            titleVisibility: .visible,
            presenting: pendingRetention
        ) { pending in
            Button("Xoá ảnh của \(pending.affectedDays) ngày", role: .destructive) {
                applyRetention(pending.days)
            }
            Button("Huỷ", role: .cancel) {}
        } message: { _ in
            Text("Ảnh đã xoá không lấy lại được. Giờ vào, giờ ra và chuỗi ngày vẫn giữ nguyên.")
        }
    }

    private static func retentionTitle(_ days: Int?) -> String {
        switch days {
        case nil: "Không bao giờ"
        case 365: "Sau 1 năm"
        case let days?: "Sau \(days) ngày"
        }
    }

    /// Mốc mới xoá mất ảnh đang có thì hỏi trước; không thì lưu luôn.
    private var retentionBinding: Binding<Int?> {
        Binding(
            get: { store.data.photoRetentionDays },
            set: { days in
                guard let days else {
                    store.setPhotoRetentionDays(nil)
                    return
                }
                let affected = store.daysWithExpiredPhotos(retentionDays: days, today: todayStart).count
                if affected > 0 {
                    pendingRetention = PendingRetention(days: days, affectedDays: affected)
                } else {
                    applyRetention(days)
                }
            }
        )
    }

    private var pendingRetentionBinding: Binding<Bool> {
        Binding(
            get: { pendingRetention != nil },
            set: { if !$0 { pendingRetention = nil } }
        )
    }

    private func applyRetention(_ days: Int) {
        store.setPhotoRetentionDays(days)
        ThumbnailCache.shared.forget(store.pruneExpiredPhotos(today: todayStart))
    }

    private var compactPhotosBinding: Binding<Bool> {
        Binding(
            get: { store.data.compactPhotos },
            set: { store.setCompactPhotos($0) }
        )
    }

    private var headerRow: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))

        return layout {
            Text("Cài đặt")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(sky.ink)

            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 8)
            }

            skyStatusPill
        }
    }

    private var skyStatusPill: some View {
        let statusText = Sky.settingsStatusText(sky: sky, mode: skyMode)
        return HStack(spacing: 6) {
            Image(systemName: sky.symbolName)
                .foregroundStyle(sky.isDark ? sky.accentText : sky.accent)
            Text(statusText)
                .foregroundStyle(sky.ink)
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
        }
        .font(.system(.footnote, design: .rounded, weight: .semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .glassPill()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bầu trời \(statusText)")
    }

    private var skyFooter: String {
        if skyMode == .auto {
            "Trời đổi màu và ánh sáng theo giờ thật; tự dừng chuyển động khi bật Giảm chuyển động hoặc Nguồn điện thấp."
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
