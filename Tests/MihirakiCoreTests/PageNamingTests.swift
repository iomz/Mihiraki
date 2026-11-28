import Testing
@testable import MihirakiCore

struct PageNamingTests {
    @Test func filtersNonPages() {
        #expect(PageNaming.isPage("vol1/001.JPG"))
        #expect(PageNaming.isPage("p.webp"))
        #expect(!PageNaming.isPage("__MACOSX/vol1/._001.jpg"))
        #expect(!PageNaming.isPage("vol1/._001.jpg"))
        #expect(!PageNaming.isPage(".hidden/001.jpg"))
        #expect(!PageNaming.isPage("readme.txt"))
        #expect(!PageNaming.isPage("Thumbs.db"))
    }

    @Test func naturalOrder() {
        let names = ["10.jpg", "2.jpg", "1.jpg", "a/3.jpg"]
        #expect(names.sorted(by: PageNaming.precedes) == ["1.jpg", "2.jpg", "10.jpg", "a/3.jpg"])
    }

    @Test func decodesShiftJISNames() {
        // "表紙.jpg" in Shift_JIS.
        let sjis: [UInt8] = [0x95, 0x5C, 0x8E, 0x86, 0x2E, 0x6A, 0x70, 0x67]
        #expect(PageNaming.decodeName(sjis) == "表紙.jpg")
        #expect(PageNaming.decodeName(Array("表紙.jpg".utf8)) == "表紙.jpg")
    }
}
