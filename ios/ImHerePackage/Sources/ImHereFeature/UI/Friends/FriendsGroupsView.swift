import SwiftUI

struct CreateGroupSheet: View {
    @Environment(SupabaseFriendsService.self) private var social
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    let onCreated: (GroupRow) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Tên nhóm (VD: Team Dev, Công ty ABC)", text: $name)
                } footer: {
                    Text("Mọi người tham gia nhóm qua link hoặc mã mời sẽ thấy ảnh chấm công của nhau mà không cần kết bạn từng người.")
                }
            }
            .navigationTitle("Tạo nhóm mới")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tạo") {
                        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !clean.isEmpty else { return }
                        Task {
                            if let created = await social.createGroup(name: clean) {
                                onCreated(created)
                                dismiss()
                            }
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct JoinGroupSheet: View {
    @Environment(SupabaseFriendsService.self) private var social
    @Environment(\.dismiss) private var dismiss

    @State private var rawInput = ""
    let onJoined: (GroupRow) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Mã nhóm hoặc link imhere://join?code=...", text: $rawInput)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                } footer: {
                    Text("Dán link chia sẻ hoặc nhập mã nhóm do đồng nghiệp gửi.")
                }
            }
            .navigationTitle("Tham gia nhóm")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tham gia") {
                        Task {
                            if let joined = await social.joinGroup(rawInput: rawInput) {
                                onJoined(joined)
                                dismiss()
                            }
                        }
                    }
                    .disabled(FriendsStats.extractInviteCode(from: rawInput) == nil)
                }
            }
        }
    }
}

struct GroupDetailsSheet: View {
    @Environment(SupabaseFriendsService.self) private var social
    @Environment(\.dismiss) private var dismiss

    let group: GroupItem
    let onLeft: () -> Void

    @State private var copied = false

    private var shareLink: String {
        FriendsStats.buildGroupShareLink(inviteCode: group.inviteCode)
    }

    private var shareText: String {
        "Tham gia nhóm \"\(group.name)\" trên imin để xem ảnh chấm công cùng nhau:\n\(shareLink)\nHoặc nhập mã nhóm: \(group.inviteCode)"
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Link mời vào nhóm") {
                    LabeledContent("Mã mời", value: group.inviteCode)
                    Text(shareLink)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)

                    Button(copied ? "Đã sao chép link ✓" : "Sao chép link") {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = shareLink
                        #endif
                        copied = true
                    }

                    ShareLink(item: shareText) {
                        Label("Chia sẻ link nhóm", systemImage: "square.and.arrow.up")
                    }
                }

                Section("Thành viên (\(group.members.count))") {
                    ForEach(group.members) { member in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(member.id == social.session?.userId ? "\(member.displayName) (Bạn)" : member.displayName)
                                    .font(.headline)
                                Text("@\(member.username)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if member.id == group.createdBy {
                                Text("Trưởng nhóm")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section {
                    Button("Rời nhóm", role: .destructive) {
                        Task {
                            await social.leaveGroup(groupId: group.id)
                            onLeft()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(group.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}
