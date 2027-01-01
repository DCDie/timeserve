// Порт ios/TimeServeWatchShared/WatchStore.swift. Контракт с телефоном: docs/APPLE_WATCH.md.
// Без импортов Android: логика проверяется на JVM.
package com.example.e_stand_assistant.wear

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File
import java.io.FileOutputStream
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale
import java.util.UUID
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

val WatchJson = Json {
    ignoreUnknownKeys = true
    explicitNulls = false
    coerceInputValues = true
}

@Serializable
data class Command(
    val id: String,
    val op: Op,
    val at: Long,
    val start: Long? = null,
    val day: String? = null,
    val minutes: Int? = null,
    val target: String? = null,
) {
    // Имена уходят в JSON как есть.
    @Suppress("EnumEntryName")
    enum class Op { start, reset, save, undo }

    val json: String get() = WatchJson.encodeToString(this)
}

/** Без month это не состояние; остальное может отсутствовать. */
@Serializable
data class PhoneState(
    val month: String,
    val norm: Int = 0,
    val goal: Int? = null,
    val studies: Int = 0,
    val timer: Long? = null,
    val acked: List<String> = emptyList(),
    val rejected: List<String> = emptyList(),
) {
    companion object {
        fun parse(json: String?): PhoneState? =
            json?.let { runCatching { WatchJson.decodeFromString<PhoneState>(it) }.getOrNull() }
    }
}

/** То, что рисуют часы: состояние телефона плюс неподтверждённые команды. */
data class Snapshot(
    val timer: Long?,
    val month: String,
    val norm: Int,
    val goal: Int?,
    val studies: Int,
    val synced: Boolean,
) {
    val progress: Float get() = goal?.let { min(1f, norm.toFloat() / it) } ?: 0f
}

/** Один на процесс: им пользуются экран, служба приёма и плитка, поэтому всё под замком. */
class WatchStore(private val file: File) {
    @Serializable
    private data class Saved(
        val state: PhoneState? = null,
        val outbox: List<Command> = emptyList(),
        val saves: List<Command> = emptyList(), // свои записи: нужны для отмены и отказов
        val lastAt: Long = 0,
        val rejectedAlert: Boolean = false,
    )

    private var data = Saved()

    init {
        if (file.exists()) {
            try {
                data = WatchJson.decodeFromString<Saved>(file.readText())
            } catch (_: Exception) {
                // Не затирать очередь, которую не смогли прочитать.
                file.renameTo(File(file.path + ".bad"))
            }
        }
    }

    val outbox: List<Command> @Synchronized get() = data.outbox
    val rejectedAlert: Boolean @Synchronized get() = data.rejectedAlert

    private fun persist() {
        // Ошибка диска не должна ронять приложение: команда всё равно уйдёт из памяти.
        runCatching {
            val tmp = File(file.path + ".tmp")
            FileOutputStream(tmp).use {
                it.write(WatchJson.encodeToString(data).toByteArray())
                it.fd.sync()
            }
            Files.move(tmp.toPath(), file.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING)
        }
    }

    @Synchronized
    fun view(now: Long = System.currentTimeMillis()): Snapshot {
        val month = day(now).take(7)
        val state = data.state
        // Состояние за другой месяц: новый считается с нуля.
        val current = state?.month == month
        var timer = state?.timer
        var norm = if (current) state.norm else 0
        val seen = HashSet<String>()
        val ended = HashSet<Long>()
        val started = HashSet<Long>() // запуски с часов, которых телефон ещё не видел
        for (c in data.outbox) {
            if (!seen.add(c.id)) continue
            when (c.op) {
                Command.Op.start -> c.start?.let { s ->
                    if (s !in ended) {
                        started.add(s)
                        timer = min(timer ?: s, s)
                    }
                }
                Command.Op.reset, Command.Op.save -> {
                    c.start?.let { s ->
                        ended.add(s)
                        // Чужой таймер значит, что s уже закончился. Кроме запуска, ещё не
                        // дошедшего до телефона: там он сольётся с идущим.
                        val t = timer
                        if (t != null && (t == s || s in started && t <= c.at)) timer = null
                    }
                    if (c.op == Command.Op.save && c.day?.startsWith(month) == true) norm += c.minutes ?: 0
                }
                Command.Op.undo -> data.saves.firstOrNull { it.id == c.target }?.let { save ->
                    if (save.day?.startsWith(month) == true) norm = max(0, norm - (save.minutes ?: 0))
                    if (timer == null) timer = save.start
                }
            }
        }
        return Snapshot(
            timer = timer,
            month = month,
            norm = norm,
            goal = state?.goal?.takeIf { it > 0 },
            studies = if (current) state.studies else 0,
            synced = state != null,
        )
    }

    @Synchronized
    fun start(now: Long = System.currentTimeMillis()): Command? =
        if (view(now).timer == null) add(Command.Op.start, now) else null

    @Synchronized
    fun reset(now: Long = System.currentTimeMillis()): Command? =
        view(now).timer?.let { add(Command.Op.reset, now, start = it) }

    /** start есть только у записи с таймера. */
    @Synchronized
    fun save(minutes: Int, day: String, start: Long? = null, now: Long = System.currentTimeMillis()): Command? =
        if (minutes in 1..1439) add(Command.Op.save, now, start, day, minutes) else null

    @Synchronized
    fun undo(target: String, now: Long = System.currentTimeMillis()): Command? {
        if (data.saves.none { it.id == target } ||
            data.outbox.any { it.op == Command.Op.undo && it.target == target }
        ) return null
        return add(Command.Op.undo, now, target = target)
    }

    // Команда ложится на диск раньше, чем уйдёт в Data Layer.
    private fun add(
        op: Command.Op,
        now: Long,
        start: Long? = null,
        day: String? = null,
        minutes: Int? = null,
        target: String? = null,
    ): Command {
        val at = max(now, data.lastAt + 1)
        val c = Command(
            UUID.randomUUID().toString(), op, at,
            if (op == Command.Op.start) at else start, day, minutes, target,
        )
        data = data.copy(
            lastAt = at,
            outbox = data.outbox + c,
            saves = if (op == Command.Op.save) (data.saves + c).takeLast(50) else data.saves,
        )
        persist()
        return c
    }

    @Synchronized
    fun apply(state: PhoneState) {
        val done = (state.acked + state.rejected).toSet()
        val lost = state.rejected.toSet()
        val refused = data.saves.any { it.id in lost }
        data = data.copy(
            state = state,
            outbox = data.outbox.filterNot { it.id in done },
            rejectedAlert = data.rejectedAlert || refused,
            saves = data.saves.filterNot { it.id in lost }, // чтобы сказать один раз
        )
        persist()
    }

    @Synchronized
    fun clearRejectedAlert() {
        data = data.copy(rejectedAlert = false)
        persist()
    }

    companion object {
        private fun local(ms: Long) = Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault())
        fun date(ms: Long): LocalDate = local(ms).toLocalDate()
        fun day(ms: Long): String = date(ms).toString()

        /** Округление как на телефоне. */
        fun prefill(seconds: Double): Int = if (seconds < 60) 0 else min(1439, (seconds / 60).roundToInt())

        fun hm(minutes: Int): String = String.format(Locale.ROOT, "%d:%02d", minutes / 60, minutes % 60)
    }
}
