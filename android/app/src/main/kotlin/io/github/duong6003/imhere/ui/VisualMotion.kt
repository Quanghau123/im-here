package io.github.duong6003.imhere.ui

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.database.ContentObserver
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.MotionDurationScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner

internal data class VisualMotion(val reduced: Boolean, val ambientPaused: Boolean)

internal fun visualMotion(durationScale: Float, powerSave: Boolean, active: Boolean): VisualMotion =
    VisualMotion(durationScale == 0f, durationScale == 0f || powerSave || !active)

internal val LocalReduceMotion = staticCompositionLocalOf { false }
internal val LocalAmbientPaused = staticCompositionLocalOf { true }

internal fun Context.animationScale(): Float =
    Settings.Global.getFloat(contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)

internal class AppMotionScale(initial: Float) : MotionDurationScale {
    var systemScale by mutableStateOf(initial)

    // At zero, the app supplies its own reduced-motion fades and timed progress.
    override val scaleFactor get() = systemScale.takeIf { it > 0f } ?: 1f
}

@Composable
internal fun rememberVisualMotion(appScale: AppMotionScale? = null): VisualMotion {
    if (LocalInspectionMode.current) return VisualMotion(reduced = true, ambientPaused = true)

    val context = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val state by lifecycle.currentStateFlow.collectAsState()
    var durationScale by remember(context) { mutableStateOf(context.animationScale()) }
    val power = remember(context) { context.getSystemService(PowerManager::class.java) }
    var powerSave by remember(power) { mutableStateOf(power.isPowerSaveMode) }

    DisposableEffect(context, power, appScale) {
        fun updateScale() {
            durationScale = context.animationScale()
            appScale?.systemScale = durationScale
        }
        val resolver = context.contentResolver
        val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
            override fun onChange(selfChange: Boolean) {
                updateScale()
            }
        }
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                powerSave = power.isPowerSaveMode
            }
        }
        resolver.registerContentObserver(
            Settings.Global.getUriFor(Settings.Global.ANIMATOR_DURATION_SCALE), false, observer,
        )
        ContextCompat.registerReceiver(
            context, receiver, IntentFilter(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
        updateScale()
        powerSave = power.isPowerSaveMode

        onDispose {
            resolver.unregisterContentObserver(observer)
            context.unregisterReceiver(receiver)
        }
    }

    return visualMotion(durationScale, powerSave, state == Lifecycle.State.RESUMED)
}

@Composable
fun rememberVisualMotionPaused(): Boolean = rememberVisualMotion().ambientPaused
