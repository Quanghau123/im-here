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
    private val bitmapCache = ConcurrentHashMap<String, Bitmap>()

    val isConfigured: Boolean get() = client.isConfigured

    var session by mutableStateOf(client.loadSession())
        private set
    var profile by mutableStateOf<SocialProfile?>(null)
        private set
    var friendships by mutableStateOf<List<FriendshipItem>>(emptyList())
        private set
    var moments by mutableStateOf<List<MomentItem>>(emptyList())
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
                .onSuccess { (prof, list, feed) ->
                    profile = prof
                    friendships = list
                    moments = feed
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
                    refreshAll()
                }
                .onFailure { errorMessage = it.message ?: "Đăng nhập thất bại." }
            authBusy = false
        }
    }

    fun signUp(email: String, password: String, username: String, displayName: String) {
        if (authBusy) return
        viewModelScope.launch {
            authBusy = true
            errorMessage = null
            runCatching { client.signUp(email, password, username, displayName) }
                .onSuccess {
                    session = it
                    refreshAll()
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
        moments = emptyList()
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
    fun autoShareCapture(file: File, isVideo: Boolean, kind: PhotoKind) {
        val current = session ?: return
        if (!isConfigured || !file.exists()) return
        val caption = if (kind == PhotoKind.checkOut) "Ra về rồi" else "Có mặt"
        viewModelScope.launch {
            runCatching { client.publishMoment(current, file, isVideo, caption) }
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

    fun clearMessages() {
        errorMessage = null
        infoMessage = null
    }
}
