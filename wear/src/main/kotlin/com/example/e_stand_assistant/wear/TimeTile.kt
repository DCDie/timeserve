// Плитка по макету WoTile: таймер или норма, касание открывает приложение.
package com.example.e_stand_assistant.wear

import android.content.Context
import androidx.concurrent.futures.CallbackToFutureAdapter
import androidx.wear.protolayout.ActionBuilders
import androidx.wear.protolayout.DeviceParametersBuilders.DeviceParameters
import androidx.wear.protolayout.DimensionBuilders.dp
import androidx.wear.protolayout.DimensionBuilders.expand
import androidx.wear.protolayout.LayoutElementBuilders
import androidx.wear.protolayout.ModifiersBuilders.Clickable
import androidx.wear.protolayout.ResourceBuilders.Resources
import androidx.wear.protolayout.TimelineBuilders.Timeline
import androidx.wear.protolayout.material3.ColorScheme
import androidx.wear.protolayout.material3.MaterialScope
import androidx.wear.protolayout.material3.ProgressIndicatorColors
import androidx.wear.protolayout.material3.Typography
import androidx.wear.protolayout.material3.buttonGroup
import androidx.wear.protolayout.material3.circularProgressIndicator
import androidx.wear.protolayout.material3.materialScope
import androidx.wear.protolayout.material3.primaryLayout
import androidx.wear.protolayout.material3.text
import androidx.wear.protolayout.material3.textDataCard
import androidx.wear.protolayout.material3.textEdgeButton
import androidx.wear.protolayout.material3.CardDefaults.filledTonalCardColors
import androidx.wear.protolayout.material3.CardDefaults.filledVariantCardColors
import androidx.wear.protolayout.types.argb
import androidx.wear.protolayout.types.layoutString
import androidx.wear.tiles.RequestBuilders
import androidx.wear.tiles.TileBuilders.Tile
import androidx.wear.tiles.TileService
import com.google.common.util.concurrent.ListenableFuture
import java.time.LocalDate
import java.time.ZoneId

private const val RESOURCES = "1"

class TimeTile : TileService() {
    override fun onTileRequest(request: RequestBuilders.TileRequest): ListenableFuture<Tile> {
        val now = System.currentTimeMillis()
        val s = Watch.store(this).view(now)
        val midnight = LocalDate.now().plusDays(1).atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val tile = Tile.Builder()
            .setResourcesVersion(RESOURCES)
            // С таймером раз в минуту, без него в полночь: меняется месяц.
            .setFreshnessIntervalMillis(if (s.timer != null) 60_000 else midnight - now)
            .setTileTimeline(Timeline.fromLayoutElement(tileLayout(this, request.deviceConfiguration, s, now)))
            .build()
        return CallbackToFutureAdapter.getFuture { it.set(tile) }
    }

    override fun onTileResourcesRequest(request: RequestBuilders.ResourcesRequest): ListenableFuture<Resources> =
        CallbackToFutureAdapter.getFuture { it.set(Resources.Builder().setVersion(RESOURCES).build()) }
}

private fun Context.open(record: Boolean): Clickable {
    val activity = ActionBuilders.AndroidActivity.Builder()
        .setPackageName(packageName)
        .setClassName(MainActivity::class.java.name)
    if (record) {
        activity.addKeyToExtraMapping(EXTRA_RECORD, ActionBuilders.AndroidBooleanExtra.Builder().setValue(true).build())
    }
    return Clickable.Builder()
        .setId(if (record) "record" else "open")
        .setOnClick(ActionBuilders.LaunchAction.Builder().setAndroidActivity(activity.build()).build())
        .build()
}

fun tileLayout(context: Context, device: DeviceParameters, s: Snapshot, now: Long): LayoutElementBuilders.LayoutElement =
    materialScope(
        context,
        device,
        allowDynamicTheme = false,
        defaultColorScheme = ColorScheme(
            primary = 0xFF9ECAFF.toInt().argb,
            onPrimary = 0xFF003258.toInt().argb,
            primaryContainer = 0xFF00497D.toInt().argb,
            onPrimaryContainer = 0xFFD1E4FF.toInt().argb,
            surfaceContainer = 0xFF1D2024.toInt().argb,
            onSurface = 0xFFE2E2E9.toInt().argb,
            onSurfaceVariant = 0xFFC3C6CF.toInt().argb,
        ),
    ) {
        val timer = s.timer
        val open = context.open(false)
        primaryLayout(
            titleSlot = { text("TimeServe".layoutString) },
            mainSlot = {
                buttonGroup {
                    buttonGroupItem {
                        if (timer != null) {
                            val minutes = ((now - timer) / 60_000).toInt().coerceAtLeast(0)
                            card(open, WatchStore.hm(minutes), "таймер\nидёт", true)
                        } else {
                            val sub = when {
                                !s.synced -> "нет связи"
                                else -> s.goal?.let { "из ${WatchStore.hm(it)}" } ?: "за месяц"
                            }
                            card(open, WatchStore.hm(s.norm), sub, false)
                        }
                    }
                    if (s.goal != null) buttonGroupItem { ring(open, s.progress) }
                }
            },
            bottomSlot = {
                textEdgeButton(onClick = context.open(timer != null)) {
                    text((if (timer != null) "Записать" else "Открыть").layoutString)
                }
            },
        )
    }

private fun MaterialScope.card(onClick: Clickable, value: String, sub: String, highlighted: Boolean) =
    textDataCard(
        onClick = onClick,
        title = { text(value.layoutString, typography = Typography.TITLE_LARGE, scalable = false) },
        content = { text(sub.layoutString, typography = Typography.BODY_EXTRA_SMALL, maxLines = 2, scalable = false) },
        width = expand(),
        height = expand(),
        colors = if (highlighted) filledVariantCardColors() else filledTonalCardColors(),
    )

private fun MaterialScope.ring(onClick: Clickable, progress: Float): LayoutElementBuilders.LayoutElement {
    // Внутри карточки на 192 dp около 52 dp: кольцо 56 обрезалось по бокам.
    val width = deviceConfiguration.screenWidthDp
    val side = dp(if (width < 190) 44f else if (width < 225) 48f else 56f)
    return textDataCard(
        onClick = onClick,
        title = {
            LayoutElementBuilders.Box.Builder()
                .setWidth(side)
                .setHeight(side)
                .addContent(circularProgressIndicator(
                    staticProgress = progress,
                    strokeWidth = 5f,
                    size = side,
                    colors = ProgressIndicatorColors(0xFF9ECAFF.toInt().argb, 0xFF26323F.toInt().argb),
                ))
                .addContent(text("${(progress * 100).toInt()}%".layoutString, typography = Typography.LABEL_MEDIUM, scalable = false))
                .build()
        },
        width = expand(),
        height = expand(),
        colors = filledTonalCardColors(),
    )
}
