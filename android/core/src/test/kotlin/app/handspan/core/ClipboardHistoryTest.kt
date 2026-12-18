package app.handspan.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ClipboardHistoryTest {
    private fun ClipboardHistory.texts() = entries.map { it.text }

    @Test fun newestFirstAndIgnoresEmpty() {
        val h = ClipboardHistory().add("one", null).add("", null).add("two", "Mac")
        assertEquals(listOf("two", "one"), h.visible().map { it.text })
        assertEquals("Mac", h.entries[0].source)
    }

    @Test fun copyingAgainMovesToTopKeepingIdAndPin() {
        var h = ClipboardHistory().add("a", null).add("b", null)
        val a = h.entries[1]
        h = h.togglePin(a.id).add("a", "Mac")
        assertEquals(listOf("a", "b"), h.texts())
        assertEquals(a.id, h.entries[0].id)
        assertTrue(h.entries[0].pinned)
        assertEquals("Mac", h.entries[0].source)
    }

    @Test fun evictsOldestUnpinnedButKeepsPinned() {
        var h = ClipboardHistory(limit = 3).add("keep", null)
        h = h.togglePin(h.entries[0].id)
        for (i in 1..5) h = h.add("$i", null)
        assertEquals(listOf("5", "4", "3", "keep"), h.texts())
    }

    @Test fun unpinningOverTheLimitTrims() {
        var h = ClipboardHistory(limit = 1).add("old", null)
        h = h.togglePin(h.entries[0].id).add("new", null)
        h = h.togglePin(h.entries[1].id)
        assertEquals(listOf("new"), h.texts())
    }

    @Test fun clearKeepsPinnedAndRemoveDeletes() {
        var h = ClipboardHistory().add("pinned", null)
        h = h.togglePin(h.entries[0].id).add("x", null).add("y", null)
        h = h.remove(h.entries[0].id)
        assertEquals(listOf("x", "pinned"), h.texts())
        assertEquals(listOf("pinned"), h.clear().texts())
    }

    @Test fun visiblePutsPinnedFirstAndFilters() {
        var h = ClipboardHistory().add("Hello World", null)
        h = h.togglePin(h.entries[0].id).add("hello again", null).add("other", null)
        assertEquals(listOf("Hello World", "other", "hello again"), h.visible().map { it.text })
        assertEquals(listOf("Hello World", "hello again"), h.visible(" HELLO ").map { it.text })
    }
}
