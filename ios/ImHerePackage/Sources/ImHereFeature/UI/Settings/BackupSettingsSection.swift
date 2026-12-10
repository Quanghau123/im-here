import SwiftUI
import UniformTypeIdentifiers

struct BackupSettingsSection: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky

    @State private var operation: Operation?
    @State private var exportDocument: BackupDocument?
    @State private var showsExporter = false
    @State private var showsImporter = false
    @State private var pendingRestore: PendingRestore?
    @State private var notice: Notice?

    private enum Operation {
        case creating, inspecting, restoring
    }

    private struct PendingRestore {
        let url: URL
        let summary: AttendanceBackupSummary
    }

    private enum Notice: Equatable {
        case invalidFile(AttendanceBackupError)
        case failed(title: String, error: AttendanceBackupError)
        case restored(Int)

        var title: String {
            switch self {
            case .invalidFile: "Tệp sao lưu không hợp lệ"
            case .failed(let title, _): title
            case .restored: "Đã khôi phục dữ liệu"
            }
        }

        var message: String {
            switch self {
            case .invalidFile(let error), .failed(_, let error): error.localizedDescription
            case .restored(let count): SettingsText.restoreSuccess(count: count)
            }
        }
    }

    private var isBusy: Bool {
        operation != nil || exportDocument != nil || showsImporter || pendingRestore != nil
    }

    var body: some View {
        Section {
            backupStatus
                .listRowBackground(sky.surface)
            backupButton
                .listRowBackground(sky.surface)
            restoreButton
                .listRowBackground(sky.surface)
        } header: {
            Text("Sao lưu & khôi phục")
                .textCase(nil)
                .foregroundStyle(sky.ink)
        } footer: {
            Text("Lưu tệp sao lưu ra iCloud Drive hoặc ứng dụng Tệp để gỡ app rồi cài lại vẫn còn đủ ảnh, video và chuỗi ngày. Khi khôi phục, toàn bộ dữ liệu hiện tại trên máy sẽ được thay bằng bản sao lưu.")
                .foregroundStyle(sky.inkSecondary)
        }
        .fileExporter(
            isPresented: $showsExporter,
            document: exportDocument,
            contentTypes: [.iminBackup],
            defaultFilename: exportDocument?.url.lastPathComponent,
            onCompletion: finishExport,
            onCancellation: removeExportFile
        )
        .fileImporter(isPresented: $showsImporter, allowedContentTypes: [.iminBackup], onCompletion: selectBackup)
        .alert(
            notice?.title ?? "",
            isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } }),
            presenting: notice
        ) { notice in
            switch notice {
            case .invalidFile:
                Button("Chọn tệp khác") { showsImporter = true }
                Button("Đóng", role: .cancel) {}
            case .failed:
                Button("Đóng", role: .cancel) {}
            case .restored:
                Button("Xong") {}
            }
        } message: { notice in
            Text(notice.message)
        }
        .sensoryFeedback(.success, trigger: store.lastBackupDate)
        .sensoryFeedback(trigger: notice) { _, notice in
            switch notice {
            case nil: nil
            case .restored: .success
            case .invalidFile, .failed: .error
            }
        }
    }

    private var backupStatus: some View {
        TimelineView(.periodic(from: store.lastBackupDate ?? .now, by: 60)) { context in
            let value = SettingsText.lastBackup(store.lastBackupDate, now: context.date, calendar: store.calendar)
            SettingsValueRow(title: "Lần sao lưu cuối", value: value)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Lần sao lưu cuối")
                .accessibilityValue(Text(value))
        }
    }

    private var backupButton: some View {
        let creating = operation == .creating
        return actionRow(
            creating ? "Đang tạo tệp sao lưu" : "Sao lưu dữ liệu",
            symbol: "arrow.up.doc",
            busy: creating,
            detail: creating ? "Ảnh và video nhiều có thể mất vài giây." : nil,
            hint: creating ? "Ảnh và video nhiều có thể mất vài giây."
                : "Tạo một tệp chứa toàn bộ ngày có mặt, cài đặt, ảnh và video để lưu hoặc chia sẻ."
        ) {
            operation = .creating
            AccessibilityNotification.Announcement("Đang tạo tệp sao lưu, có thể mất vài giây.").post()
            Task { await createBackup() }
        }
    }

    private var restoreButton: some View {
        let inspecting = operation == .inspecting
        let restoring = operation == .restoring
        let title = switch operation {
        case .inspecting: "Đang kiểm tra tệp"
        case .restoring: "Đang khôi phục dữ liệu"
        default: "Khôi phục từ tệp"
        }
        return actionRow(
            title,
            symbol: "arrow.down.doc",
            busy: inspecting || restoring,
            detail: restoring ? "Đang chép lại ảnh và video, đừng đóng ứng dụng." : nil,
            hint: inspecting || restoring ? "" : "Chọn tệp sao lưu để thay toàn bộ dữ liệu hiện tại."
        ) {
            showsImporter = true
        }
        .confirmationDialog(
            "Khôi phục bản sao lưu?",
            isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }),
            titleVisibility: .visible,
            presenting: pendingRestore
        ) { pending in
            Button("Khôi phục và thay dữ liệu", role: .destructive) {
                operation = .restoring
                AccessibilityNotification.Announcement("Đang khôi phục dữ liệu, đừng đóng ứng dụng.").post()
                Task { await restoreBackup(pending) }
            }
            Button("Huỷ", role: .cancel) {}
        } message: { pending in
            Text(SettingsText.restoreConfirmation(
                count: pending.summary.presentDayCount,
                firstDay: pending.summary.firstDay,
                lastDay: pending.summary.lastDay
            ))
        }
    }

    private func actionRow(
        _ title: String,
        symbol: String,
        busy: Bool,
        detail: String?,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(title)…")
                        .foregroundStyle(busy ? sky.ink : sky.accentText)
                        .contentTransition(.opacity)
                        .animation(.easeInOut(duration: 0.2), value: busy)
                    if let detail {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(sky.inkSecondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 12)
                Group {
                    if busy {
                        ProgressView()
                            .tint(sky.accentText)
                    } else {
                        Image(systemName: symbol)
                            .imageScale(.medium)
                            .foregroundStyle(sky.accentText)
                    }
                }
                .accessibilityHidden(true)
                .animation(.easeInOut(duration: 0.2), value: busy)
            }
            .contentShape(Rectangle())
        }
        .disabled(isBusy)
        .accessibilityLabel(Text(title))
        .accessibilityValue(busy ? "Đang xử lý" : "")
        .accessibilityHint(Text(hint))
    }

    private func createBackup() async {
        defer { operation = nil }
        do {
            let url = try await store.createBackup(recordingCompletion: false)
            exportDocument = BackupDocument(url: url)
            showsExporter = true
        } catch {
            notice = .failed(title: "Chưa sao lưu được", error: error as? AttendanceBackupError ?? .cannotCreate)
        }
    }

    private func finishExport(_ result: Result<URL, any Error>) {
        defer { removeExportFile() }
        switch result {
        case .success:
            store.recordBackupCompletion()
            AccessibilityNotification.Announcement("Đã lưu bản sao lưu.").post()
        case .failure:
            notice = .failed(title: "Chưa sao lưu được", error: .cannotCreate)
        }
    }

    private func removeExportFile() {
        guard let url = exportDocument?.url else { return }
        exportDocument = nil
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    private func selectBackup(_ result: Result<URL, any Error>) {
        switch result {
        case .success(let url):
            operation = .inspecting
            Task { await inspectBackup(at: url) }
        case .failure:
            showRestoreError(.cannotRead)
        }
    }

    private func inspectBackup(at url: URL) async {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess { url.stopAccessingSecurityScopedResource() }
            operation = nil
        }
        do {
            let summary = try await store.inspectBackup(at: url)
            pendingRestore = PendingRestore(url: url, summary: summary)
        } catch {
            showRestoreError(error as? AttendanceBackupError ?? .cannotRead)
        }
    }

    private func restoreBackup(_ pending: PendingRestore) async {
        let hasAccess = pending.url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess { pending.url.stopAccessingSecurityScopedResource() }
            operation = nil
        }
        do {
            try await store.restoreBackup(from: pending.url, matching: pending.summary)
            notice = .restored(pending.summary.presentDayCount)
        } catch {
            showRestoreError(error as? AttendanceBackupError ?? .cannotRestore)
        }
    }

    private func showRestoreError(_ error: AttendanceBackupError) {
        switch error {
        case .notIminBackup, .unsupportedVersion, .damagedBackup, .backupChanged:
            notice = .invalidFile(error)
        default:
            notice = .failed(title: "Chưa khôi phục được", error: error)
        }
    }
}

private struct BackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.iminBackup]

    let url: URL

    init(url: URL) {
        self.url = url
    }

    init(configuration: ReadConfiguration) throws {
        throw AttendanceBackupError.cannotRead
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let contents = try Data(contentsOf: url, options: .mappedIfSafe)
        let wrapper = FileWrapper(regularFileWithContents: contents)
        wrapper.preferredFilename = url.lastPathComponent
        return wrapper
    }
}
