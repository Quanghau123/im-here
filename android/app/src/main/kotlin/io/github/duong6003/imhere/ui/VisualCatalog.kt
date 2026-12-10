package io.github.duong6003.imhere.ui

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import com.kyant.backdrop.Backdrop
import com.kyant.backdrop.backdrops.layerBackdrop
import com.kyant.backdrop.backdrops.rememberLayerBackdrop

/** Declared only in the debug manifest and opened directly from adb. */
class VisualCatalogActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val startingMode = Sky.Mode.entries.firstOrNull {
            it.name.equals(intent.getStringExtra("sky"), ignoreCase = true)
        } ?: Sky.Mode.Dawn
        setContent {
            VisualCatalog(
                initialMode = startingMode,
                initiallyStatic = intent.getBooleanExtra("static", false),
                onSky = { sky ->
                    val controller = WindowCompat.getInsetsController(window, window.decorView)
                    controller.isAppearanceLightStatusBars = !sky.isDark
                    controller.isAppearanceLightNavigationBars = !sky.isDark
                },
            )
        }
    }
}

@Composable
fun VisualCatalog(
    initialMode: Sky.Mode = Sky.Mode.Dawn,
    initiallyStatic: Boolean = false,
    onSky: (Sky) -> Unit = {},
) {
    var mode by rememberSaveable { mutableStateOf(initialMode) }
    var isStatic by rememberSaveable { mutableStateOf(initiallyStatic) }
    val pausedBySystem = rememberVisualMotionPaused()
    val paused = isStatic || pausedBySystem
    val snapshot = rememberSky(mode)
    val sky = snapshot.sky
    val backdrop = rememberLayerBackdrop()
    SideEffect { onSky(sky) }

    SkyTheme(sky) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
            SkyBackground(
                mode = mode,
                modifier = Modifier.matchParentSize().layerBackdrop(backdrop),
                streak = 7,
                showsCelestialShowcase = true,
                paused = paused,
            )
            Column(
                modifier = Modifier
                    .safeDrawingPadding()
                    .widthIn(max = 600.dp)
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 24.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(18.dp),
            ) {
                Text("Bộ mẫu giao diện", Modifier.semantics { heading() }, style = SkyText.largeTitle)
                SkySamples(mode, onSelect = { mode = it })
                GlassSamples(backdrop, snapshot)
                CompanionSamples(sky, paused)
                Row(
                    Modifier.fillMaxWidth().heightIn(min = 48.dp).toggleable(
                        value = paused,
                        enabled = !pausedBySystem,
                        role = Role.Switch,
                        onValueChange = { isStatic = it },
                    ),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Text("Giữ khung tĩnh", Modifier.weight(1f), style = SkyText.subheadline)
                    Switch(checked = paused, enabled = !pausedBySystem, onCheckedChange = null)
                }
            }
        }
    }
}

@Composable
private fun SkySamples(mode: Sky.Mode, onSelect: (Sky.Mode) -> Unit) {
    val sky = LocalSky.current
    Column(Modifier.selectableGroup(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text("Bầu trời", Modifier.weight(1f).semantics { heading() }, style = SkyText.title2)
            Text(
                text = Sky.Mode.Auto.title,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .selectable(
                        selected = mode == Sky.Mode.Auto, role = Role.RadioButton,
                        onClick = { onSelect(Sky.Mode.Auto) },
                    )
                    .background(if (mode == Sky.Mode.Auto) sky.ink else sky.surface)
                    .heightIn(min = 48.dp)
                    .padding(horizontal = 14.dp, vertical = 14.dp),
                color = if (mode == Sky.Mode.Auto) sky.inkInverse else sky.ink,
                style = SkyText.footnote,
            )
        }
        for (pair in Sky.Mode.entries.filter { it.fixed != null }.chunked(2)) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                for (option in pair) {
                    SkySample(option, mode == option, Modifier.weight(1f), onSelect)
                }
            }
        }
    }
}

@Composable
private fun SkySample(mode: Sky.Mode, selected: Boolean, modifier: Modifier, onSelect: (Sky.Mode) -> Unit) {
    val shape = RoundedCornerShape(12.dp)
    val snapshot = rememberSky(mode)
    val sky = snapshot.sky
    Box(
        modifier
            .clip(shape)
            .selectable(selected, role = Role.RadioButton, onClick = { onSelect(mode) })
            .border(if (selected) 2.dp else 1.dp, if (selected) sky.accent else Sky.previewInnerBorder, shape),
        contentAlignment = Alignment.BottomStart,
    ) {
        SkyBackground(snapshot, Modifier.matchParentSize(), showsCelestialShowcase = true, paused = true)
        Column(Modifier.fillMaxWidth()) {
            Box(Modifier.fillMaxWidth().aspectRatio(4f))
            Text(
                mode.title,
                Modifier.fillMaxWidth().background(sky.surface).padding(horizontal = 12.dp, vertical = 6.dp),
                color = sky.ink,
                style = SkyText.footnote,
            )
        }
    }
}

@Composable
private fun GlassSamples(backdrop: Backdrop, snapshot: SkySnapshot) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("Kính", Modifier.semantics { heading() }, style = SkyText.title2)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Column(
                Modifier.weight(1f).glassCard(backdrop, 26.dp).padding(horizontal = 16.dp, vertical = 12.dp),
            ) {
                Text("Thẻ kính", style = SkyText.roundedSubheadline)
                Text(snapshot.sky.greeting, color = snapshot.sky.inkSecondary, style = SkyText.footnote)
            }
            Box(
                Modifier.align(Alignment.CenterVertically)
                    .glassPill(backdrop)
                    .padding(horizontal = 14.dp, vertical = 10.dp),
            ) {
                Text("Viên kính", color = snapshot.sky.accentText, style = SkyText.footnote)
            }
        }
    }
}

@Composable
private fun CompanionSamples(sky: Sky, paused: Boolean) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("Linh vật", Modifier.semantics { heading() }, style = SkyText.title2)
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text("Biểu cảm", Modifier.weight(1.25f), color = sky.inkSecondary, style = SkyText.footnote)
            for (label in listOf("Chờ", "Vui", "Cười", "Ngủ")) {
                Text(label, Modifier.weight(1f), color = sky.inkSecondary, textAlign = TextAlign.Center, style = SkyText.footnote)
            }
        }
        HorizontalDivider(color = sky.ink.copy(alpha = 0.14f))
        for (kind in Companion.entries.filter { it != Companion.Off }) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text(kind.title, Modifier.weight(1.25f), style = SkyText.roundedSubheadline)
                for (mood in CompanionMood.entries) {
                    Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                        CompanionView(sky, mood, kind = kind, size = 52.dp, isStatic = paused)
                    }
                }
            }
        }
    }
}

@Preview(name = "Sáng sớm", widthDp = 393, heightDp = 852, showBackground = true)
@Composable
private fun VisualCatalogPreview() {
    VisualCatalog(initiallyStatic = true)
}

@Preview(name = "Đêm", widthDp = 393, heightDp = 852, showBackground = true)
@Composable
private fun VisualCatalogNightPreview() {
    VisualCatalog(Sky.Mode.Night, initiallyStatic = true)
}
