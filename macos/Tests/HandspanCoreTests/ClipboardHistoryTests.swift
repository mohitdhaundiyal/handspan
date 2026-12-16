import Foundation
import Testing
@testable import HandspanCore

@Suite struct ClipboardHistoryTests {
    @Test func newestFirstAndIgnoresEmpty() {
        var h = ClipboardHistory()
        h.add("one", source: nil)
        h.add("", source: nil)
        h.add("two", source: "Pixel")
        #expect(h.visible().map(\.text) == ["two", "one"])
        #expect(h.visible()[0].source == "Pixel")
    }

    @Test func copyingAgainMovesToTopKeepingIdAndPin() {
        var h = ClipboardHistory()
        h.add("a", source: nil)
        h.add("b", source: nil)
        let a = h.entries[1]
        h.togglePin(a.id)
        h.add("a", source: "Pixel")
        #expect(h.entries.map(\.text) == ["a", "b"])
        #expect(h.entries[0].id == a.id)
        #expect(h.entries[0].pinned)
        #expect(h.entries[0].source == "Pixel")
    }

    @Test func evictsOldestUnpinnedButKeepsPinned() {
        var h = ClipboardHistory(limit: 3)
        h.add("keep", source: nil)
        h.togglePin(h.entries[0].id)
        for i in 1...5 { h.add("\(i)", source: nil) }
        #expect(h.entries.map(\.text) == ["5", "4", "3", "keep"])
    }

    @Test func unpinningOverTheLimitTrims() {
        var h = ClipboardHistory(limit: 1)
        h.add("old", source: nil)
        h.togglePin(h.entries[0].id)
        h.add("new", source: nil)
        h.togglePin(h.entries[1].id)
        #expect(h.entries.map(\.text) == ["new"])
    }

    @Test func clearKeepsPinnedAndRemoveDeletes() {
        var h = ClipboardHistory()
        h.add("pinned", source: nil)
        h.togglePin(h.entries[0].id)
        h.add("x", source: nil)
        h.add("y", source: nil)
        h.remove(h.entries[0].id)
        #expect(h.entries.map(\.text) == ["x", "pinned"])
        h.clear()
        #expect(h.entries.map(\.text) == ["pinned"])
    }

    @Test func visiblePutsPinnedFirstAndFilters() {
        var h = ClipboardHistory()
        h.add("Hello World", source: nil)
        h.togglePin(h.entries[0].id)
        h.add("hello again", source: nil)
        h.add("other", source: nil)
        #expect(h.visible().map(\.text) == ["Hello World", "other", "hello again"])
        #expect(h.visible(matching: " HELLO ").map(\.text) == ["Hello World", "hello again"])
    }
}
