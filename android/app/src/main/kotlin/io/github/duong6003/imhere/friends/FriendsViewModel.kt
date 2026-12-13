package io.github.duong6003.imhere.friends

import android.app.Application
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import io.github.duong6003.imhere.core.PhotoKind
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.net.URL
import java.util.concurrent.ConcurrentHashMap

internal class FriendsViewModel(application: Application) : AndroidViewModel(application) {
    private val client = SupabaseClient(application)
    private val prefs = application.getSharedPreferences("friends_workspace", 0)
    private val bitmapCache = ConcurrentHashMap<String, Bitmap>()

    val isConfigured: Boolean get() = client.isConfigured

    var activeWorkspaceGroupId by mutableStateOf(prefs.getString("active_group_id", null))
        private set

    var session by mutableStateOf(client.loadSession())
        private set
    var profile by mutableStateOf<SocialProfile?>(null)
        private set
    var friendships by mutableStateOf<List<FriendshipItem>>(emptyList())
        private set
    var groups by mutableStateOf<List<GroupItem>>(emptyList())
        private set
    var moments by mutableStateOf<List<MomentItem>>(emptyList())
        private set
    var pendingInviteCode by mutableStateOf<String?>(null)
        private set
    var openFriendsTabEvent by mutableStateOf(0)
        private set
    var directoryProfiles by mutableStateOf<List<SocialProfile>>(emptyList())
        private set
    var loading by mutableStateOf(false)
        private set
    var authBusy by mutableStateOf(false)
        private set
    var errorMessage by mutableStateOf<String?>(null)
        private set
    var infoMessage by mutableStateOf<String?>(null)
        private set

    val friends: List<FriendshipItem>
        get() = friendships.filter { it.status == "accepted" }

    val incomingRequests: List<FriendshipItem>
        get() = friendships.filter { it.status == "pending" && it.addresseeId == session?.userId }

    val outgoingRequests: List<FriendshipItem>
        get() = friendships.filter { it.status == "pending" && it.requesterId == session?.userId }

    val approvedGroups: List<GroupItem>
        get() = groups.filter { it.myStatus == "approved" }

    val activeCompanyGroup: GroupItem?
        get() = approvedGroups.firstOrNull { it.id == activeWorkspaceGroupId }

    fun selectWorkspaceGroup(groupId: String?) {
        activeWorkspaceGroupId = groupId
        if (groupId == null) {
            prefs.edit().remove("active_group_id").apply()
        } else {
            prefs.edit().putString("active_group_id", groupId).apply()
        }
    }

    init {
        if (isConfigured && session != null) {
            refreshAll()
        }
    }

    fun refreshAll() {
        val current = session ?: return
        if (!isConfigured) return
        viewModelScope.launch {
            loading = true
            runCatching { client.fetchDashboard(current) }
                .onSuccess { data ->
                    profile = data.profile
                    friendships = data.friendships
                    groups = data.groups
                    moments = data.moments
                    if (activeWorkspaceGroupId != null && data.groups.none { it.id == activeWorkspaceGroupId && it.myStatus == "approved" }) {
                        selectWorkspaceGroup(null)
                    }
                }
                .onFailure { err ->
                    errorMessage = err.message ?: "Không tải được dữ liệu bạn bè."
                }
            loading = false
        }
    }

    fun signIn(email: String, password: String) {
        if (authBusy) return
        viewModelScope.launch {
            authBusy = true
            errorMessage = null
            runCatching { client.signIn(email, password) }
                .onSuccess {
                    session = it
                    val pending = pendingInviteCode
                    if (pending != null) {
                        pendingInviteCode = null
                        joinGroup(pending)
                    } else {
                        refreshAll()
                    }
                }
                .onFailure { errorMessage = it.message ?: "Đăng nhập thất bại." }
            authBusy = false
        }
    }

    fun signUp(email: String, password: String, displayName: String) {
        if (authBusy) return
        viewModelScope.launch {
            authBusy = true
            errorMessage = null
            runCatching { client.signUp(email, password, displayName) }
                .onSuccess {
                    session = it
                    val pending = pendingInviteCode
                    if (pending != null) {
                        pendingInviteCode = null
                        joinGroup(pending)
                    } else {
                        refreshAll()
                    }
                }
                .onFailure { errorMessage = it.message ?: "Đăng ký thất bại." }
            authBusy = false
        }
    }

    fun signOut() {
        client.signOut()
        session = null
        profile = null
        friendships = emptyList()
        groups = emptyList()
        moments = emptyList()
    }

    fun loadDirectoryProfiles() {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.fetchAllProfiles(current) }
                .onSuccess { directoryProfiles = it }
        }
    }

    fun sendFriendRequestToUser(userId: String) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.sendFriendRequestByUserId(current, userId) }
                .onSuccess {
                    infoMessage = "Đã gửi lời mời kết bạn."
                    refreshAll()
                }
                .onFailure { errorMessage = it.message ?: "Không gửi được lời mời." }
        }
    }

    fun updateProfile(displayName: String, avatarJpegBytes: ByteArray?, onDone: () -> Unit = {}) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.updateProfile(current, displayName, avatarJpegBytes) }
                .onSuccess {
                    infoMessage = "Đã cập nhật hồ sơ."
                    refreshAll()
                    onDone()
                }
                .onFailure { errorMessage = it.message ?: "Không cập nhật được hồ sơ." }
        }
    }

    fun changePassword(newPassword: String, onDone: () -> Unit = {}) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.changePassword(current, newPassword) }
                .onSuccess {
                    infoMessage = "Đã đổi mật khẩu thành công."
                    onDone()
                }
                .onFailure { errorMessage = it.message ?: "Không đổi được mật khẩu." }
        }
    }

    fun sendFriendRequest(username: String) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.sendFriendRequest(current, username) }
                .onSuccess {
                    infoMessage = "Đã gửi lời mời kết bạn."
                    refreshAll()
                }
                .onFailure { errorMessage = it.message ?: "Không gửi được lời mời." }
        }
    }

    fun acceptRequest(id: String) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.acceptFriendRequest(current, id) }
                .onSuccess { refreshAll() }
                .onFailure { errorMessage = it.message }
        }
    }

    fun removeFriendship(id: String) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.removeFriendship(current, id) }
                .onSuccess { refreshAll() }
                .onFailure { errorMessage = it.message }
        }
    }

    fun createGroup(
        name: String,
        workStartHour: Int = 9,
        workStartMinute: Int = 0,
        workEndHour: Int = 18,
        workEndMinute: Int = 0,
        onCreated: (GroupRow) -> Unit = {},
    ) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching {
                client.createGroup(current, name, workStartHour, workStartMinute, workEndHour, workEndMinute)
            }
                .onSuccess { created ->
                    infoMessage = "Đã tạo nhóm \"${created.name}\" (Mã: ${created.inviteCode})."
                    refreshAll()
                    onCreated(created)
                }
                .onFailure { errorMessage = it.message ?: "Không tạo được nhóm." }
        }
    }

    fun updateGroupSchedule(
        groupId: String,
        workStartHour: Int,
        workStartMinute: Int,
        workEndHour: Int,
        workEndMinute: Int,
    ) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching {
                client.updateGroupSchedule(current, groupId, workStartHour, workStartMinute, workEndHour, workEndMinute)
            }
                .onSuccess {
                    infoMessage = "Đã cập nhật giờ làm việc công ty."
                    refreshAll()
                }
                .onFailure { errorMessage = it.message ?: "Không cập nhật được giờ nhóm." }
        }
    }

    fun joinGroup(rawInput: String, onJoined: (GroupRow) -> Unit = {}) {
        val current = session
        if (current == null) {
            pendingInviteCode = rawInput
            infoMessage = "Đăng nhập hoặc đăng ký để tự động tham gia nhóm."
            return
        }
        viewModelScope.launch {
            runCatching { client.joinGroupByCode(current, rawInput) }
                .onSuccess { joined ->
                    infoMessage = "Đã gửi yêu cầu tham gia nhóm \"${joined.name}\". Chờ trưởng/phó nhóm duyệt."
                    refreshAll()
                    onJoined(joined)
                }
                .onFailure { errorMessage = it.message ?: "Không tham gia được nhóm." }
        }
    }

    fun approveGroupMember(groupId: String, memberUserId: String) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.approveGroupMember(current, groupId, memberUserId) }
                .onSuccess { refreshAll() }
                .onFailure { errorMessage = it.message ?: "Không duyệt được thành viên." }
        }
    }

    fun removeGroupMember(groupId: String, memberUserId: String) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.removeGroupMember(current, groupId, memberUserId) }
                .onSuccess { refreshAll() }
                .onFailure { errorMessage = it.message ?: "Không thể xoá/từ chối thành viên." }
        }
    }

    fun setGroupMemberRole(groupId: String, memberUserId: String, role: String) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.setGroupMemberRole(current, groupId, memberUserId, role) }
                .onSuccess { refreshAll() }
                .onFailure { errorMessage = it.message ?: "Không đổi được quyền thành viên." }
        }
    }

    fun leaveGroup(groupId: String) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.leaveGroup(current, groupId) }
                .onSuccess {
                    infoMessage = "Đã rời nhóm."
                    refreshAll()
                }
                .onFailure { errorMessage = it.message ?: "Không rời được nhóm." }
        }
    }

    fun toggleReaction(momentId: String, emoji: String) {
        val current = session ?: return
        viewModelScope.launch {
            runCatching { client.upsertReaction(current, momentId, emoji) }
                .onSuccess { refreshAll() }
                .onFailure { errorMessage = it.message }
        }
    }

    /**
     * Automatically shares check-in / check-out photo or video from Today screen to all friends.
     */
    fun autoShareCapture(file: File, isVideo: Boolean, kind: PhotoKind, note: String = "") {
        val current = session ?: return
        if (!isConfigured || !file.exists()) return
        val caption = note.trim().take(500).ifEmpty {
            if (kind == PhotoKind.checkOut) "Ra về rồi" else "Có mặt"
        }
        val targetGroupId = activeCompanyGroup?.id
        viewModelScope.launch {
            runCatching { client.publishMoment(current, file, isVideo, caption, groupId = targetGroupId) }
                .onSuccess { refreshAll() }
        }
    }

    suspend fun loadBitmap(url: String): Bitmap? {
        bitmapCache[url]?.let { return it }
        return withContext(Dispatchers.IO) {
            runCatching {
                URL(url).openStream().use { BitmapFactory.decodeStream(it) }
            }.getOrNull()?.also { bmp ->
                bitmapCache[url] = bmp
            }
        }
    }

    fun handleInviteDeepLink(code: String) {
        openFriendsTabEvent += 1
        joinGroup(code)
    }

    fun clearMessages() {
        errorMessage = null
        infoMessage = null
    }
}
