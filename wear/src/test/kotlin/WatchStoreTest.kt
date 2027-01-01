// Порт ios/TimeServeWatchShared/Tests/main.swift: те же случаи.
import com.example.e_stand_assistant.wear.Command
import com.example.e_stand_assistant.wear.PhoneState
import com.example.e_stand_assistant.wear.WatchJson
import com.example.e_stand_assistant.wear.WatchStore
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.time.LocalDateTime
import java.time.ZoneId

class WatchStoreTest {
    @get:Rule
    val dir = TemporaryFolder()

    private var n = 0
    private fun file() = File(dir.root, "$n.json")
    private fun fresh(): WatchStore {
        n++
        return WatchStore(file())
    }

    private val now = LocalDateTime.of(2027, 1, 15, 12, 0).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
    private fun later(s: Long) = now + s * 1000
    private val today = WatchStore.day(now)

    @Test
    fun offlineStartSaveUndoAndRestart() {
        var s = fresh()
        assertFalse(s.view(now).synced)
        assertEquals(0, s.view(now).norm)
        val start = s.start(now)!!
        assertEquals(start.start, s.view(now).timer)
        assertNull("second start", s.start(later(1)))
        val save = s.save(85, today, start.start, later(5100))!!
        assertNull(s.view(later(5100)).timer)
        assertEquals(85, s.view(later(5100)).norm)
        val undo = s.undo(save.id, later(5101))!!
        assertNull("double undo", s.undo(save.id, later(5102)))
        assertEquals(start.start, s.view(later(5102)).timer)
        assertEquals(0, s.view(later(5102)).norm)

        // перезапуск с диска и монотонный at (даже если часы ушли назад)
        s = WatchStore(file())
        assertEquals(listOf(start, save, undo), s.outbox)
        assertEquals(undo.at + 1, s.reset(later(-1000))!!.at)
    }

    @Test
    fun ackRemovesWithoutDoubleCount() {
        val s = fresh()
        s.apply(PhoneState("2027-01", norm = 100, goal = 1800, studies = 2))
        val m = s.save(30, today, now = now)!!
        assertEquals(130, s.view(now).norm)
        assertEquals(2, s.view(now).studies)
        val acked = PhoneState("2027-01", norm = 130, goal = 1800, acked = listOf(m.id))
        s.apply(acked)
        s.apply(acked)
        assertTrue(s.outbox.isEmpty())
        assertEquals(130, s.view(now).norm)
        // отмена уже подтверждённой записи
        val u = s.undo(m.id, later(1))!!
        assertEquals(100, s.view(now).norm)
        s.apply(PhoneState("2027-01", norm = 100, acked = listOf(m.id, u.id)))
        assertTrue(s.outbox.isEmpty())
        assertEquals(100, s.view(now).norm)
    }

    @Test
    fun rejectedOnce() {
        val s = fresh()
        val r = s.save(10, today, now - 600_000, now)!!
        val no = PhoneState("2027-01", norm = 10, acked = listOf(r.id), rejected = listOf(r.id))
        s.apply(no)
        assertTrue(s.rejectedAlert)
        assertEquals(10, s.view(now).norm)
        assertTrue("alert survives restart", WatchStore(file()).rejectedAlert)
        s.clearRejectedAlert()
        s.apply(no)
        assertFalse("alert once", s.rejectedAlert)
        s.apply(PhoneState("2027-01", acked = listOf("x"), rejected = listOf("x")))
        assertFalse("foreign id", s.rejectedAlert)
    }

    @Test
    fun monthRollover() {
        val s = fresh()
        s.apply(PhoneState("2026-12", norm = 500, goal = 1800, studies = 3))
        assertEquals(0, s.view(now).norm)
        assertEquals(0, s.view(now).studies)
        assertEquals(1800, s.view(now).goal)
        s.save(20, "2026-12-31", now = now)
        s.save(15, today, now = now)
        assertEquals(15, s.view(now).norm)
    }

    @Test
    fun earlierTimerWins() {
        var s = fresh()
        s.apply(PhoneState("2027-01", timer = now - 5000))
        assertNull(s.start(now))
        assertEquals(now - 5000, s.view(now).timer)
        s = fresh()
        val mine = s.start(now)!!
        s.apply(PhoneState("2027-01", timer = now - 5000))
        assertEquals(now - 5000, s.view(now).timer)
        s.apply(PhoneState("2027-01", timer = now + 5000))
        assertEquals(mine.start, s.view(now).timer)
        s = fresh()
        s.save(5, today, now - 900_000, now)
        s.apply(PhoneState("2027-01", timer = now + 5000))
        assertEquals("later timer kept", now + 5000, s.view(now).timer)
    }

    @Test
    fun endedTimerDoesNotHideOther() {
        var s = fresh()
        s.apply(PhoneState("2027-01", timer = now - 900_000))
        s.reset(now)
        s.apply(PhoneState("2027-01", timer = now - 5000))
        assertEquals("ended reset", now - 5000, s.view(now).timer)
        s.save(5, today, now - 900_000, later(1))
        assertEquals("ended save", now - 5000, s.view(later(1)).timer)
        // свой запуск, ещё не дошедший до телефона, сливается с идущим там
        s = fresh()
        val merged = s.start(now)!!
        s.save(5, today, merged.start, later(300))
        s.apply(PhoneState("2027-01", timer = now - 5000))
        assertNull("merged timer stopped", s.view(later(300)).timer)
    }

    @Test
    fun parsingRangeAndRounding() {
        val partial = PhoneState.parse("""{"v":1,"month":"2027-01","goal":null,"timer":null,"new":1}""")!!
        assertNull(partial.goal)
        assertEquals(0, partial.norm)
        assertNull("junk", PhoneState.parse("{}"))
        assertNull(PhoneState.parse("not json"))
        val s = fresh()
        assertNull(s.save(0, today))
        assertNull(s.save(1440, today))
        assertEquals(listOf(0, 1, 1, 2, 1439), listOf(59.0, 60.0, 89.0, 90.0, 100_000.0).map(WatchStore::prefill))
        assertEquals("12:05", WatchStore.hm(725))
    }

    @Test
    fun jsonFieldNames() {
        val full = Command("i", Command.Op.save, 1798790000000, 1798785900000, "2027-01-01", 85, "t")
        assertEquals(
            """{"id":"i","op":"save","at":1798790000000,"start":1798785900000,"day":"2027-01-01","minutes":85,"target":"t"}""",
            full.json,
        )
        assertEquals(full, WatchJson.decodeFromString<Command>(full.json))
        val bare = Command("i", Command.Op.start, 5)
        assertEquals(setOf("id", "op", "at"), WatchJson.parseToJsonElement(bare.json).jsonObject.keys)
        assertEquals(bare, WatchJson.decodeFromString<Command>("""{"id":"i","op":"start","at":5,"start":null,"day":null}"""))

        val state = PhoneState("2027-01", 755, 1800, 2, 1798785900000, listOf("a"), listOf("b"))
        assertEquals(
            """{"month":"2027-01","norm":755,"goal":1800,"studies":2,"timer":1798785900000,"acked":["a"],"rejected":["b"]}""",
            WatchJson.encodeToString(state),
        )
        assertEquals(
            state,
            PhoneState.parse("""{"v":1,"month":"2027-01","norm":755,"goal":1800,"studies":2,"timer":1798785900000,"acked":["a"],"rejected":["b"]}"""),
        )
    }

    @Test
    fun unreadableFileIsMovedAside() {
        n++
        file().writeText("{broken")
        val s = WatchStore(file())
        assertTrue(s.outbox.isEmpty())
        assertEquals("{broken", File(file().path + ".bad").readText())
        assertNotNull(s.start(now))
        assertEquals(1, WatchStore(file()).outbox.size)
    }
}
