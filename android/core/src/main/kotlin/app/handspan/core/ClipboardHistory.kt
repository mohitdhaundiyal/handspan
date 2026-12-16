package app.handspan.core

import java.util.UUID

/**
 * Recent clipboard texts, newest first, kept in memory only. Immutable: every change
 * returns a new history, so it fits in a StateFlow.
 *
 * Copying a text that is already listed moves it to the top instead of adding a
 * duplicate. Pinned entries are never evicted or cleared; at most [limit] unpinned
 * entries are kept.
 */
data class ClipboardHistory(val entries: List<Entry> = emptyList(), val limit: Int = DEFAULT_LIMIT) {
    /** [source] is null for this device, else the paired device's name. */
    data class Entry(
        val id: String = UUID.randomUUID().toString(),
        val text: String,
        val source: String?,
        val time: Long,
        val pinned: Boolean = false,
    )

    fun add(text: String, source: String?, time: Long = System.currentTimeMillis()): ClipboardHistory {
        if (text.isEmpty()) return this
        val existing = entries.firstOrNull { it.text == text }
        val entry = existing?.copy(source = source, time = time)
            ?: Entry(text = text, source = source, time = time)
        return copy(entries = listOf(entry) + entries.filterNot { it.text == text }).trimmed()
    }

    fun togglePin(id: String): ClipboardHistory =
        copy(entries = entries.map { if (it.id == id) it.copy(pinned = !it.pinned) else it }).trimmed()

    fun remove(id: String): ClipboardHistory = copy(entries = entries.filterNot { it.id == id })

    /** Removes every unpinned entry. */
    fun clear(): ClipboardHistory = copy(entries = entries.filter { it.pinned })

    /**
     * Pinned entries first, then the rest; both newest first. Filters by a
     * case-insensitive substring when [query] is not blank.
     */
    fun visible(query: String = ""): List<Entry> {
        val q = query.trim()
        val matches = if (q.isEmpty()) entries else entries.filter { it.text.contains(q, ignoreCase = true) }
        val (pinned, rest) = matches.partition { it.pinned }
        return pinned + rest
    }

    private fun trimmed(): ClipboardHistory {
        var unpinned = 0
        return copy(entries = entries.filter { it.pinned || ++unpinned <= limit })
    }

    companion object {
        const val DEFAULT_LIMIT = 50
    }
}
