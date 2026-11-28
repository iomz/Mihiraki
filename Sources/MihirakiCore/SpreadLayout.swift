/// Page-turning rules for single-page and two-page spread (見開き) reading.
///
/// A position is the index of the first page on screen. In spread mode the
/// position and the page after it are shown together, unless either is wide
/// (already a spread) or the position is the cover shown alone. Shifting
/// moves the position by one page, which changes how pages pair up.
public struct SpreadLayout: Sendable {
    public var pageCount: Int
    public var twoPage: Bool
    public var firstPageAlone: Bool

    public init(pageCount: Int, twoPage: Bool, firstPageAlone: Bool) {
        self.pageCount = pageCount
        self.twoPage = twoPage
        self.firstPageAlone = firstPageAlone
    }

    /// Page indices shown at `position`, in reading order.
    public func pages(at position: Int, isWide: (Int) -> Bool) -> [Int] {
        guard position >= 0, position < pageCount else { return [] }
        let next = position + 1
        let alone = !twoPage
            || (firstPageAlone && position == 0)
            || next >= pageCount
            || isWide(position)
            || isWide(next)
        return alone ? [position] : [position, next]
    }

    public func next(from position: Int, isWide: (Int) -> Bool) -> Int? {
        let target = position + max(1, pages(at: position, isWide: isWide).count)
        return target < pageCount ? target : nil
    }

    public func previous(from position: Int, isWide: (Int) -> Bool) -> Int? {
        guard position > 0 else { return nil }
        let pairStart = position - 2
        if pairStart >= 0, pages(at: pairStart, isWide: isWide).count == 2 { return pairStart }
        return position - 1
    }

    public func shiftedForward(from position: Int) -> Int? {
        position + 1 < pageCount ? position + 1 : nil
    }

    public func shiftedBackward(from position: Int) -> Int? {
        position > 0 ? position - 1 : nil
    }

    public func lastPosition(isWide: (Int) -> Bool) -> Int {
        guard pageCount > 0 else { return 0 }
        let pairStart = pageCount - 2
        if pairStart >= 0, pages(at: pairStart, isWide: isWide).count == 2 { return pairStart }
        return pageCount - 1
    }
}
