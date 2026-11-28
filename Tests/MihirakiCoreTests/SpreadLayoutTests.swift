import Testing
@testable import MihirakiCore

struct SpreadLayoutTests {
    let narrow: (Int) -> Bool = { _ in false }

    @Test func coverAloneThenPairs() {
        let layout = SpreadLayout(pageCount: 6, twoPage: true, firstPageAlone: true)
        #expect(layout.pages(at: 0, isWide: narrow) == [0])
        #expect(layout.pages(at: 1, isWide: narrow) == [1, 2])
        #expect(layout.next(from: 0, isWide: narrow) == 1)
        #expect(layout.next(from: 1, isWide: narrow) == 3)
        #expect(layout.next(from: 3, isWide: narrow) == 5)
        #expect(layout.pages(at: 5, isWide: narrow) == [5])
        #expect(layout.next(from: 5, isWide: narrow) == nil)
    }

    @Test func previousRetracesPairs() {
        let layout = SpreadLayout(pageCount: 6, twoPage: true, firstPageAlone: true)
        #expect(layout.previous(from: 5, isWide: narrow) == 3)
        #expect(layout.previous(from: 3, isWide: narrow) == 1)
        #expect(layout.previous(from: 1, isWide: narrow) == 0)
        #expect(layout.previous(from: 0, isWide: narrow) == nil)
    }

    @Test func coverPairedWhenNotAlone() {
        let layout = SpreadLayout(pageCount: 4, twoPage: true, firstPageAlone: false)
        #expect(layout.pages(at: 0, isWide: narrow) == [0, 1])
        #expect(layout.next(from: 0, isWide: narrow) == 2)
        #expect(layout.lastPosition(isWide: narrow) == 2)
    }

    @Test func widePagesStandAlone() {
        let wide: (Int) -> Bool = { $0 == 3 }
        let layout = SpreadLayout(pageCount: 7, twoPage: true, firstPageAlone: true)
        #expect(layout.pages(at: 1, isWide: wide) == [1, 2])
        #expect(layout.pages(at: 3, isWide: wide) == [3])
        #expect(layout.next(from: 1, isWide: wide) == 3)
        #expect(layout.next(from: 3, isWide: wide) == 4)
        #expect(layout.previous(from: 4, isWide: wide) == 3)
        #expect(layout.previous(from: 3, isWide: wide) == 1)
        // Page 2 would pair with the wide page 3, so it is shown alone.
        #expect(layout.pages(at: 2, isWide: wide) == [2])
    }

    @Test func shiftChangesPairing() {
        let layout = SpreadLayout(pageCount: 6, twoPage: true, firstPageAlone: true)
        let shifted = layout.shiftedForward(from: 1)
        #expect(shifted == 2)
        #expect(layout.pages(at: 2, isWide: narrow) == [2, 3])
        #expect(layout.next(from: 2, isWide: narrow) == 4)
        #expect(layout.shiftedBackward(from: 2) == 1)
        #expect(layout.shiftedBackward(from: 0) == nil)
        #expect(layout.shiftedForward(from: 5) == nil)
    }

    @Test func singlePageMode() {
        let layout = SpreadLayout(pageCount: 3, twoPage: false, firstPageAlone: true)
        #expect(layout.pages(at: 1, isWide: narrow) == [1])
        #expect(layout.next(from: 1, isWide: narrow) == 2)
        #expect(layout.previous(from: 2, isWide: narrow) == 1)
        #expect(layout.lastPosition(isWide: narrow) == 2)
    }

    @Test func lastPositionShowsFinalPair() {
        let layout = SpreadLayout(pageCount: 5, twoPage: true, firstPageAlone: true)
        #expect(layout.lastPosition(isWide: narrow) == 3)
        let six = SpreadLayout(pageCount: 6, twoPage: true, firstPageAlone: true)
        // 0 | 1-2 | 3-4 | 5: the last page is alone, but 4-5 still pairs.
        #expect(six.lastPosition(isWide: narrow) == 4)
    }
}
