import XCTest
@testable import MagicBoardShared

final class CompactSymbolLayoutTests: XCTestCase {
    func testLocalizedPunctuationAndSecondaryGroups() {
        let primary = CompactSymbolLayout.rows(chinese: true, more: false)
        let more = CompactSymbolLayout.rows(chinese: true, more: true)
        XCTAssertEqual(primary[0], ["，", "。", "、", "？", "！", "：", "；"])
        XCTAssertTrue(primary[1].contains("《"))
        XCTAssertTrue(primary[2].contains("……"))
        XCTAssertTrue(Set(more.flatMap { $0 }).isSuperset(of: ["±", "¥", "→"]))
    }

    func testCompactRowsAndRemoteCoverage() {
        for chinese in [false, true] {
            for more in [false, true] {
                let rows = CompactSymbolLayout.rows(chinese: chinese, more: more)
                XCTAssertEqual(rows.count, 3)
                XCTAssertTrue(rows.prefix(2).allSatisfy { $0.count <= 8 })
                XCTAssertLessThanOrEqual(rows[2].count, 4)
            }
        }
        let ascii = [false, true].flatMap { CompactSymbolLayout.rows(chinese: false, more: $0).flatMap { $0 } }
        XCTAssertEqual(Set(ascii + ["(", ")", "@", "#", "&", "*", "%", "$", "^", "!"]),
                       Set("!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~".map(String.init)))
        XCTAssertTrue(ascii.allSatisfy { CompanionStroke.glyph($0) != nil })
    }
}
