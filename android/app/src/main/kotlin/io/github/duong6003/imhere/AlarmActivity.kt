package io.github.duong6003.imhere

import android.app.KeyguardManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import io.github.duong6003.imhere.ui.Companion
import io.github.duong6003.imhere.ui.CompanionMood
import io.github.duong6003.imhere.ui.CompanionView
import io.github.duong6003.imhere.ui.GlassAction
import io.github.duong6003.imhere.ui.Sky
import io.github.duong6003.imhere.ui.SkyBackground
import io.github.duong6003.imhere.ui.SkyText
import io.github.duong6003.imhere.ui.SkyTheme
import kotlinx.coroutines.delay

class AlarmActivity : ComponentActivity() {
    private var unlocking by mutableStateOf(false)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val app = application as ImHereApplication
        val tag = intent.getStringExtra(ReminderScheduler.EXTRA_TAG)
        val title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE)
        val body = intent.getStringExtra(ReminderScheduler.EXTRA_BODY)
        if (tag == null || title == null || body == null) {
            finish()
            return
        }
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
        }
        enableEdgeToEdge()
        val visual = VisualPreferences.load(app.visualPreferences)
        val sky = Sky.resolve(visual.sky)
        fun stop() {
            app.reminders.dismiss(tag)
            finish()
        }
        fun openCamera() {
            startActivity(AppDestination.Capture.intent(this))
            finish()
        }
        fun unlockForCamera() {
            app.reminders.dismiss(tag)
            val keyguard = getSystemService(KeyguardManager::class.java)
            if (!keyguard.isKeyguardLocked) {
                openCamera()
                return
            }
            unlocking = true
            keyguard.requestDismissKeyguard(this, object : KeyguardManager.KeyguardDismissCallback() {
                override fun onDismissSucceeded() = openCamera()
                override fun onDismissCancelled() = finish()
                override fun onDismissError() = finish()
            })
        }
        setContent {
            BackHandler(onBack = ::stop)
            LaunchedEffect(tag, unlocking) {
                if (!unlocking) {
                    // Full-screen launch can race notification publication.
                    delay(300)
                    while (app.reminders.isRinging(tag)) delay(500)
                    finish()
                }
            }
            SkyTheme(sky.sky) {
                Box(Modifier.fillMaxSize()) {
                    SkyBackground(sky, Modifier.matchParentSize(), paused = true)
                    Column(Modifier.fillMaxSize().safeDrawingPadding()
                        .padding(start = 24.dp, end = 24.dp, bottom = 32.dp)) {
                        Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                if (visual.companion != Companion.Off) {
                                    CompanionView(sky.sky, CompanionMood.Waiting, Modifier.padding(bottom = 16.dp),
                                        kind = visual.companion, size = 72.dp, isStatic = true)
                                }
                                Text(title, style = SkyText.title, textAlign = TextAlign.Center)
                                Text(body, Modifier.padding(top = 6.dp), color = sky.sky.inkSecondary,
                                    style = SkyText.subheadline, textAlign = TextAlign.Center)
                            }
                        }
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            GlassAction("Mở camera", ::unlockForCamera,
                                Modifier.fillMaxWidth().heightIn(min = 56.dp), primary = true, enabled = !unlocking)
                            GlassAction("Tắt", ::stop, Modifier.fillMaxWidth().heightIn(min = 52.dp))
                        }
                    }
                }
            }
        }
    }
}
