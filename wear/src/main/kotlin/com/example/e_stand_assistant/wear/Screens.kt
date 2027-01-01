// Экраны по макету Wear OS (454 px = 227 dp); тексты и поведение как на Apple Watch.
package com.example.e_stand_assistant.wear

import android.view.HapticFeedbackConstants
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.wear.compose.foundation.rotary.RotaryScrollableDefaults
import androidx.wear.compose.foundation.rotary.rotaryScrollable
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.draw.clip
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.rotary.onRotaryScrollEvent
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.max
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import androidx.wear.compose.foundation.requestFocusOnHierarchyActive
import androidx.wear.compose.material3.AlertDialog
import androidx.wear.compose.material3.AlertDialogDefaults
import androidx.wear.compose.material3.AppScaffold
import androidx.wear.compose.material3.ColorScheme
import androidx.wear.compose.material3.EdgeButton
import androidx.wear.compose.material3.EdgeButtonSize
import androidx.wear.compose.material3.Icon
import androidx.wear.compose.material3.IconButtonDefaults
import androidx.wear.compose.material3.LinearProgressIndicator
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import androidx.wear.compose.material3.TimeTextDefaults
import kotlinx.coroutines.delay
import java.text.SimpleDateFormat
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Date
import java.util.Locale
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin

private const val SYNC_NOTE = "Откройте TimeServe на телефоне"
private val Track = Color(0xFF26323F)
private val Neighbour = Color(0xFF8E9199)
private val RU = Locale.forLanguageTag("ru-RU")

// SimpleDateFormat: java.time на части Android отдаёт для «LLLL» номер месяца.
private fun monthName(now: Long): String =
    SimpleDateFormat("LLLL", RU).format(Date(now)).replaceFirstChar { it.titlecase(RU) }

private fun LocalDate.ru(pattern: String): String = format(DateTimeFormatter.ofPattern(pattern, RU))

@Composable
fun TimeServeTheme(content: @Composable () -> Unit) {
    val colors = ColorScheme(
        primary = Color(0xFF9ECAFF),
        onPrimary = Color(0xFF003258),
        primaryContainer = Color(0xFF00497D),
        onPrimaryContainer = Color(0xFFD1E4FF),
        surfaceContainer = Color(0xFF1D2024),
        onSurface = Color(0xFFE2E2E9),
        onSurfaceVariant = Color(0xFFC3C6CF),
        error = Color(0xFFFFB4AB),
        background = Color.Black,
    )
    MaterialTheme(colorScheme = colors) {
        // Время строкой сверху, а не по дуге: дугу по краю занимает кольцо нормы.
        val time = TimeTextDefaults.rememberTimeSource(TimeTextDefaults.timeFormat())
        AppScaffold(timeText = {
            Box(Modifier.fillMaxWidth().padding(top = 11.dp), Alignment.Center) {
                Label(time.currentTime(), 14f, weight = FontWeight.Medium)
            }
        }) { content() }
    }
}

/** Текущее время; тикает, только пока экран виден. */
@Composable
fun rememberNow(period: Long, from: Long = 0): Long {
    val owner = LocalLifecycleOwner.current
    val now by produceState(System.currentTimeMillis(), owner, period) {
        owner.lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            while (true) {
                value = System.currentTimeMillis()
                delay(period - Math.floorMod(value - from, period))
            }
        }
    }
    return now
}

@Composable
private fun Label(
    text: String,
    size: Float,
    modifier: Modifier = Modifier,
    color: Color = MaterialTheme.colorScheme.onSurface,
    weight: FontWeight = FontWeight.Normal,
) {
    Text(
        text, modifier, color = color, fontSize = size.sp, lineHeight = (size * 1.2f).sp,
        fontWeight = weight, textAlign = TextAlign.Center, style = TextStyle(fontFeatureSettings = "tnum"),
    )
}

/** Крупное число в одну строку: при большом шрифте сжимается, а не переносится. */
@Composable
private fun Big(text: String, size: Float, modifier: Modifier = Modifier, color: Color = MaterialTheme.colorScheme.onSurface) {
    BasicText(
        text, modifier, maxLines = 1, softWrap = false,
        autoSize = TextAutoSize.StepBased(12.sp, size.sp, 1.sp),
        style = TextStyle(color = color, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center, fontFeatureSettings = "tnum"),
    )
}

/**
 * Экран целиком. Всё помещается без прокрутки; при крупном шрифте страница прокручивается.
 * content получает масштаб относительно макета.
 */
@Composable
private fun Screen(
    rotary: Modifier? = null,
    scroll: ScrollState = rememberScrollState(),
    top: Float = 32f,
    bottom: @Composable (k: Float) -> Unit = {},
    behind: @Composable (k: Float) -> Unit = {},
    content: @Composable ColumnScope.(k: Float) -> Unit,
) {
    // Получатель колёсика на экране один: свой у записи времени, иначе прокрутка страницы.
    val receiver = rotary ?: Modifier.requestFocusOnHierarchyActive()
        .rotaryScrollable(RotaryScrollableDefaults.behavior(scroll), remember { FocusRequester() })
    ScreenScaffold(scrollState = scroll, timeText = null) {
        BoxWithConstraints(receiver.fillMaxSize()) {
            val k = (maxWidth / 227.dp).coerceIn(0.79f, 1.1f)
            val height = maxHeight
            // Не заезжать под время, в том числе с крупным шрифтом.
            val topInset = with(LocalDensity.current) { max((top * k).dp, 10.dp + 17.sp.toDp()) }
            behind(k)
            Column(Modifier.fillMaxSize().verticalScroll(scroll)) {
                Column(
                    Modifier.fillMaxWidth().heightIn(min = height).padding(top = topInset),
                    Arrangement.SpaceBetween,
                    Alignment.CenterHorizontally,
                ) {
                    Spacer(Modifier)
                    Column(horizontalAlignment = Alignment.CenterHorizontally) { content(k) }
                    bottom(k)
                }
            }
        }
    }
}

@Composable
private fun Bottom(k: Float, text: String, enabled: Boolean = true, icon: Boolean = false, onClick: () -> Unit) {
    // На маленьком экране кнопка ниже, иначе всё не помещается.
    EdgeButton(onClick, buttonSize = if (k < 0.95f) EdgeButtonSize.ExtraSmall else EdgeButtonSize.Small, enabled = enabled) {
        // Кнопка по краю экрана не растёт: крупнее 1,1 слово обрезалось бы.
        val scale = LocalDensity.current.fontScale
        val color = if (enabled) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurfaceVariant
        // Штатные поля низкой кнопки уже слова: даём строке выйти за них, форма шире.
        Row(Modifier.wrapContentWidth(unbounded = true), verticalAlignment = Alignment.CenterVertically) {
            if (icon) Icon(PlayIcon, null, Modifier.padding(end = 5.dp).size(16.dp), tint = color)
            Text(
                text, fontSize = (15f * minOf(scale, 1.1f) / scale).sp, maxLines = 1, softWrap = false,
                fontWeight = FontWeight.SemiBold, color = color,
            )
        }
    }
}

@Composable
private fun Pill(
    text: String,
    width: Dp,
    color: Color = MaterialTheme.colorScheme.onPrimaryContainer,
    icon: ImageVector? = null,
    label: String = text,
    onClick: () -> Unit,
) {
    Row(
        // 180 dp: 48 не помещаются.
        Modifier.widthIn(min = width).heightIn(min = if (LocalConfiguration.current.screenHeightDp < 190) 44.dp else 48.dp)
            .clip(CircleShape)
            .background(MaterialTheme.colorScheme.surfaceContainer)
            .clickable(role = Role.Button, onClick = onClick)
            .clearAndSetSemantics {
                contentDescription = label
                role = Role.Button
                onClick { onClick(); true }
            }
            .padding(horizontal = 14.dp),
        Arrangement.Center,
        Alignment.CenterVertically,
    ) {
        if (icon != null) Icon(icon, null, Modifier.padding(end = 5.dp).size(15.dp), tint = color)
        Label(text, 15f, color = color, weight = FontWeight.SemiBold)
    }
}

/** Дуга по краю с разрывом снизу, как в макете. */
@Composable
private fun NormRing(progress: Float) {
    val accent = MaterialTheme.colorScheme.primary
    Canvas(Modifier.fillMaxSize()) {
        val stroke = 6.dp.toPx()
        val d = size.minDimension - stroke - 3.dp.toPx()
        val origin = Offset((size.width - d) / 2, (size.height - d) / 2)
        fun arc(color: Color, from: Float, sweep: Float) =
            drawArc(color, from, sweep, false, origin, Size(d, d), style = Stroke(stroke, cap = StrokeCap.Round))
        // Кольцо на 260°: 140° (слева внизу) -> 40° (справа внизу).
        val done = 260f * progress
        if (progress <= 0f) arc(Track, 140f, 260f)
        else {
            if (done < 252f) arc(Track, 140f + done + 7f, 260f - done - 7f)
            arc(accent, 140f, done)
        }
    }
}

@Composable
fun StartScreen(s: Snapshot, onStart: () -> Unit, onManual: () -> Unit, onMonth: () -> Unit) {
    val scroll = rememberScrollState()
    val hours = WatchStore.hm(s.norm)
    val month = monthName(System.currentTimeMillis()).lowercase(RU)
    val sub = s.goal?.let { "из ${WatchStore.hm(it)} · $month" } ?: month
    Screen(
        scroll = scroll,
        bottom = { Bottom(it, "Начать", icon = true, onClick = onStart) },
        // При прокрутке текст наезжал бы на кольцо.
        behind = { if (scroll.maxValue == 0) NormRing(s.progress) },
    ) { k ->
        Column(
            Modifier
                .clickable(onClickLabel = "Открыть месяц", role = Role.Button, onClick = onMonth)
                .clearAndSetSemantics {
                    contentDescription = "Месяц: $hours $sub"
                    role = Role.Button
                    onClick { onMonth(); true }
                }
                .width((170 * k).dp)
                .heightIn(min = 48.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Big(hours, (if (s.synced) 40 else 34) * k)
            if (s.synced) {
                Label(sub, 13f, color = MaterialTheme.colorScheme.onSurfaceVariant)
            } else {
                Label(SYNC_NOTE, 10f, Modifier.padding(horizontal = 8.dp), MaterialTheme.colorScheme.primary)
            }
        }
        Spacer(Modifier.height((if (s.synced) 6 * k else 1f).dp))
        Pill("Вручную", (110 * k).dp, icon = PencilIcon, label = "Записать вручную", onClick = onManual)
    }
}

@Composable
fun TimerScreen(start: Long, onRecord: () -> Unit, onReset: () -> Unit, now: Long = rememberNow(1000, start)) {
    var confirm by rememberSaveable { mutableStateOf(false) }
    val seconds = ((now - start) / 1000).coerceAtLeast(0)
    val date = WatchStore.date(start)
    val time = SimpleDateFormat("H:mm", RU).format(Date(start))
    val prefix = if (date == WatchStore.date(now)) "" else date.ru("d MMMM") + " "
    Screen(top = 28f, bottom = { Bottom(it, "Записать", onClick = onRecord) }) { k ->
        Big(
            String.format(Locale.ROOT, "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60),
            (if (k > 0.82f) 46 else 42) * k,
            Modifier.padding(horizontal = 12.dp),
            MaterialTheme.colorScheme.primary,
        )
        Label("Начат ${prefix}в $time", 14f, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Spacer(Modifier.height((if (k > 0.82f) 3 else 0).dp))
        Pill("Сбросить", (100 * k).dp, MaterialTheme.colorScheme.error) { confirm = true }
    }
    // Две кнопки в ряд: столбиком «Отмена» уезжала за край на 192 dp.
    AlertDialog(
        visible = confirm,
        onDismissRequest = { confirm = false },
        title = { Text("Сбросить таймер?") },
        text = { Text("Время пропадёт без записи.") },
        // Со штатными полями список на 192 dp чуть прокручивался.
        contentPadding = PaddingValues(start = 14.dp, end = 14.dp, top = 14.dp, bottom = 4.dp),
        confirmButton = {
            AlertDialogDefaults.ConfirmButton(
                { confirm = false; onReset() },
                colors = IconButtonDefaults.filledIconButtonColors(
                    containerColor = MaterialTheme.colorScheme.error,
                    contentColor = Color.Black,
                ),
            ) { DialogIcon(CheckIcon, "Сбросить") }
        },
        dismissButton = {
            AlertDialogDefaults.DismissButton({ confirm = false }) { DialogIcon(CloseIcon, "Отмена") }
        },
    )
}

@Composable
private fun DialogIcon(icon: ImageVector, label: String) = Icon(icon, label, Modifier.size(28.dp))

@Composable
fun RejectedDialog(visible: Boolean, onClose: () -> Unit) {
    AlertDialog(
        visible = visible,
        onDismissRequest = onClose,
        title = { Text("Этот таймер уже записан на телефоне", maxLines = 6) },
        confirmButton = { AlertDialogDefaults.ConfirmButton(onClose) { DialogIcon(CheckIcon, "ОК") } },
        dismissButton = {},
    )
}

private const val HOURS = 0
private const val MINUTES = 1

/** Значение через delta шагов: часы упираются в край, минуты идут по кругу и часы не меняют. */
private fun shifted(field: Int, from: Int, delta: Int): Int =
    if (field == HOURS) (from + delta).coerceIn(0, 23) else Math.floorMod(from + delta, 60)

/** Запись с таймера (start) или вручную (null). */
@Composable
fun EntryScreen(start: Long?, onSave: (minutes: Int, day: String, start: Long?) -> Unit) {
    // Заполняется один раз при открытии.
    val total = rememberSaveable {
        start?.let { WatchStore.prefill((System.currentTimeMillis() - it) / 1000.0) } ?: 0
    }
    var hours by rememberSaveable { mutableIntStateOf(total / 60) }
    var minutes by rememberSaveable { mutableIntStateOf(total % 60) }
    var active by rememberSaveable { mutableIntStateOf(MINUTES) }
    var back by rememberSaveable { mutableIntStateOf(0) }
    val opened = rememberSaveable { System.currentTimeMillis() }
    val today = WatchStore.date(opened)
    val date = if (start != null) WatchStore.date(start) else today.minusDays(back.toLong())
    val dayName = when (date) {
        LocalDate.now(ZoneId.systemDefault()) -> "Сегодня"
        LocalDate.now(ZoneId.systemDefault()).minusDays(1) -> "Вчера"
        else -> date.ru("EEEE").replaceFirstChar { it.titlecase(RU) }
    }

    val view = LocalView.current
    fun tick() = view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
    fun turn(field: Int, delta: Int) {
        val old = if (field == HOURS) hours else minutes
        val new = shifted(field, old, delta)
        if (new == old) return
        if (field == HOURS) hours = new else minutes = new
        tick()
    }

    // Колёсико и безель: один получатель на экран, меняет активное поле.
    var turned by remember { mutableFloatStateOf(0f) }
    val notch = with(LocalDensity.current) { 24.dp.toPx() }
    val rotary = Modifier
        .requestFocusOnHierarchyActive()
        .onRotaryScrollEvent {
            turned += it.verticalScrollPixels
            // Не больше шага за событие: щелчок безеля это одно крупное событие.
            if (kotlin.math.abs(turned) >= notch) {
                turn(active, if (turned > 0) 1 else -1)
                turned = 0f
            }
            true
        }
        .focusable()

    val scroll = rememberScrollState()
    Screen(
        rotary,
        scroll,
        top = if (start == null) 29f else 27f,
        bottom = {
            Bottom(it, "Сохранить", enabled = hours > 0 || minutes > 0) {
                onSave(hours * 60 + minutes, date.toString(), start)
            }
        },
        // Дуга справа: где активное значение. При прокрутке там полоса страницы.
        behind = {
            if (scroll.maxValue == 0) {
                ValueArc(if (active == HOURS) hours / 23f else minutes / 59f)
            }
        },
    ) { k ->
        if (start == null) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Arrow(false, "Предыдущий день", true) { back++ }
                Column(
                    Modifier.width((92 * k).dp).clearAndSetSemantics { contentDescription = "$dayName, ${date.ru("d MMMM")}" },
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Big(dayName, 16 * k)
                    Label(date.ru("d MMMM"), 12f, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Arrow(true, "Следующий день", back > 0) { back-- }
            }
        }
        Row(Modifier.padding(top = (if (start == null && k > 0.82f) 4 else 0).dp), verticalAlignment = Alignment.CenterVertically) {
            @Composable
            fun field(index: Int, name: String, unit: String, value: Int) = Wheel(
                name, unit, value, index, active == index, k, wheel = start != null,
                onSelect = { active = index },
                onTurn = { active = index; turn(index, it) },
            )
            field(HOURS, "Часы", "ч", hours)
            Label(
                ":", 30 * k, Modifier.width((22 * k).dp),
                MaterialTheme.colorScheme.onSurfaceVariant, FontWeight.Bold,
            )
            field(MINUTES, "Минуты", "мин", minutes)
        }
        if (start != null) {
            Label("$dayName, ${date.ru("d MMMM")}", 12f, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun Arrow(next: Boolean, label: String, enabled: Boolean, onClick: () -> Unit) {
    val color = if (enabled) MaterialTheme.colorScheme.onSurface else Color(0xFF4A4D55)
    Box(
        Modifier.size(48.dp).clickable(enabled = enabled, role = Role.Button, onClick = onClick)
            .clearAndSetSemantics {
                contentDescription = label
                role = Role.Button
                if (enabled) onClick { onClick(); true }
            },
        Alignment.Center,
    ) {
        Canvas(Modifier.size(20.dp)) {
            val (near, far) = if (next) 0.38f to 0.67f else 0.62f to 0.33f
            val p = Path().apply {
                moveTo(size.width * near, size.height * 0.2f)
                lineTo(size.width * far, size.height * 0.5f)
                lineTo(size.width * near, size.height * 0.8f)
            }
            drawPath(p, color, style = Stroke(2.5.dp.toPx(), cap = StrokeCap.Round))
        }
    }
}

/** Поле часов или минут: касание делает активным, перетаскивание меняет. */
@Composable
private fun Wheel(
    name: String,
    unit: String,
    value: Int,
    field: Int,
    active: Boolean,
    k: Float,
    wheel: Boolean,
    onSelect: () -> Unit,
    onTurn: (Int) -> Unit,
) {
    val max = if (field == HOURS) 23 else 59
    val turnNow by rememberUpdatedState(onTurn)
    val selectNow by rememberUpdatedState(onSelect)
    val color = if (active) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface
    Column(
        Modifier
            .widthIn(min = (64 * k).dp)
            .clickable(onClick = onSelect)
            .pointerInput(Unit) {
                var dragged = 0f
                detectVerticalDragGestures(
                    onDragStart = { dragged = 0f; selectNow() },
                ) { change, amount ->
                    change.consume()
                    dragged += amount
                    // Тянем вверх: приходит следующее, как у колеса.
                    val steps = (-dragged / 14.dp.toPx()).toInt()
                    if (steps != 0) {
                        dragged += steps * 14.dp.toPx()
                        turnNow(steps)
                    }
                }
            }
            .clearAndSetSemantics {
                contentDescription = name
                stateDescription = "$value"
                selected = active
                progressBarRangeInfo = ProgressBarRangeInfo(value.toFloat(), 0f..max.toFloat(), max - 1)
                setProgress { target ->
                    val delta = target.roundToInt() - value
                    if (delta != 0) turnNow(delta)
                    delta != 0
                }
                onClick { selectNow(); true }
            },
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        val muted = MaterialTheme.colorScheme.onSurfaceVariant
        @Composable
        fun neighbour(delta: Int) {
            // За краем без переноса соседа нет.
            val hidden = field == HOURS && value + delta !in 0..max
            Label(if (hidden) " " else "${shifted(field, value, delta)}", 18 * k, color = Neighbour)
        }
        if (wheel) {
            Label(unit, 13f, color = muted, weight = FontWeight.Medium)
            neighbour(-1)
        }
        Label("$value", (if (wheel) 40 else 38) * k, color = color, weight = FontWeight.Bold)
        if (wheel) neighbour(1) else Label(unit, 13f, color = muted)
    }
}

@Composable
private fun ValueArc(position: Float) {
    val accent = MaterialTheme.colorScheme.primary
    Canvas(Modifier.fillMaxSize()) {
        val stroke = 5.dp.toPx()
        val d = size.minDimension - stroke - 6.dp.toPx()
        val origin = Offset((size.width - d) / 2, (size.height - d) / 2)
        val style = Stroke(stroke, cap = StrokeCap.Round)
        drawArc(Track, -25f, 50f, false, origin, Size(d, d), style = style)
        drawArc(accent, -25f + 38f * position, 12f, false, origin, Size(d, d), style = style)
    }
}

@Composable
fun SavedScreen(s: Snapshot, minutes: Int, day: String, onDone: () -> Unit, onUndo: () -> Unit) {
    val scroll = rememberScrollState()
    val thisMonth = day.startsWith(s.month)
    val norm = "В норме ${WatchStore.hm(s.norm)}" + (s.goal?.let { " из ${WatchStore.hm(it)}" } ?: "")
    val past = runCatching { "За " + LocalDate.parse(day).ru("d MMMM") }.getOrNull()
    Screen(
        scroll = scroll,
        top = 28f,
        bottom = { Bottom(it, "Готово", onClick = onDone) },
        behind = { if (scroll.maxValue == 0 && thisMonth && s.goal != null) NormRing(s.progress) },
    ) { k ->
        // На самых маленьких не помещается; главное — «Записано».
        if (k > 0.82f) Check((30 * k).dp)
        Big("Записано ${WatchStore.hm(minutes)}", 21 * k, Modifier.padding(top = 2.dp, start = 16.dp, end = 16.dp))
        (if (thisMonth) norm else past)?.let {
            Label(it, 13f, Modifier.padding(horizontal = 20.dp), MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Pill("Отменить", (100 * k).dp, onClick = onUndo)
    }
}

/** Галочка в «печенье» из макета. */
@Composable
private fun Check(size: Dp) {
    val back = MaterialTheme.colorScheme.primaryContainer
    val mark = MaterialTheme.colorScheme.onPrimaryContainer
    Canvas(Modifier.size(size)) {
        val r = this.size.minDimension / 2
        val cookie = Path()
        for (i in 0..120) {
            val a = i * Math.PI / 60
            val d = r * (0.93f + 0.07f * cos(9 * a).toFloat())
            val x = r + d * cos(a).toFloat()
            val y = r + d * sin(a).toFloat()
            if (i == 0) cookie.moveTo(x, y) else cookie.lineTo(x, y)
        }
        drawPath(cookie, back)
        val tick = Path().apply {
            moveTo(r * 0.62f, r * 1.02f)
            lineTo(r * 0.9f, r * 1.28f)
            lineTo(r * 1.4f, r * 0.74f)
        }
        drawPath(tick, mark, style = Stroke(r * 0.17f, cap = StrokeCap.Round))
    }
}

@Composable
fun MonthScreen(s: Snapshot) {
    val hours = WatchStore.hm(s.norm)
    val scroll = rememberScrollState()
    Screen(
        scroll = scroll,
        top = 30f,
        bottom = { k -> Spacer(Modifier.height((24 * k).dp)) },
    ) { k ->
        Label(monthName(System.currentTimeMillis()), 15f, color = MaterialTheme.colorScheme.primary, weight = FontWeight.Medium)
        Column(
            Modifier.padding(horizontal = 16.dp).clearAndSetSemantics {
                contentDescription = hours + (s.goal?.let { " из ${WatchStore.hm(it)}" } ?: "")
            },
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Big(hours, 38 * k)
            s.goal?.let { Label("из ${WatchStore.hm(it)}", 14f, color = MaterialTheme.colorScheme.onSurfaceVariant) }
        }
        val goal = s.goal
        if (goal != null) {
            LinearProgressIndicator(
                progress = { s.progress },
                modifier = Modifier.padding(top = 4.dp).width((150 * k).dp)
                    .clearAndSetSemantics { contentDescription = "Норма месяца: ${(s.progress * 100).toInt()}%" },
                strokeWidth = 8.dp,
            )
        }
        Row(
            Modifier.padding(top = (8 * k).dp),
            Arrangement.spacedBy((5 * k).dp),
        ) {
            if (goal != null) Card(WatchStore.hm(maxOf(0, goal - s.norm)), "осталось", k)
            Card("${s.studies}", "изучения", k)
        }
        if (!s.synced) {
            Label(SYNC_NOTE, 11f, Modifier.padding(horizontal = 24.dp, vertical = 4.dp), MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun Card(value: String, title: String, k: Float) {
    Column(
        Modifier.widthIn(min = (75 * k).dp)
            .background(MaterialTheme.colorScheme.surfaceContainer, RoundedCornerShape((18 * k).dp))
            .padding(horizontal = 6.dp, vertical = (8 * k).dp)
            .clearAndSetSemantics { contentDescription = "$title: $value" },
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Label(value, 22 * k, weight = FontWeight.Bold)
        Label(title, 12f, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}
