import Foundation
import XCTest
@testable import MagicBoardShared

final class ChineseEmojiLexiconTests: XCTestCase {
    func testBundledUpstreamLexiconMatchesSimplifiedAndTraditionalCandidates() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Keyboard/RimeResources/opencc/magicboard_emoji.tsv")
        let lexicon = ChineseEmojiLexicon(try String(contentsOf: url, encoding: .utf8))
        for (word, glyph) in [
            ("笑哭", "😂"), ("对不起", "🙏🏻"), ("對不起", "🙏🏻"),
            ("眼泪", "😭"), ("眼淚", "😭"), ("疑惑", "😕"),
            ("咖啡", "☕"), ("爱心", "💗"), ("愛心", "💗"), ("生日", "🎂"),
            ("生日蛋糕", "🎂"), ("珍珠奶茶", "🧋"),
        ] {
            let matches = lexicon.matching(["不相干", word])
            XCTAssertEqual(matches.first?.glyph, glyph, word)
            XCTAssertEqual(matches.first?.engineIndex, 1, word)
        }
        XCTAssertTrue(lexicon.matching(["看见眼泪", "生"]).isEmpty)
    }

    func testMergedCandidatesPreserveEngineOrderAndIndices() {
        let lexicon = ChineseEmojiLexicon("笑哭\t😂\t😹\n眼泪\t😭\t😂\n")
        let engine = ["笑哭", "眼泪", "小哭"]
        let all = CandidateChoice.ranked(
            input: "xiaoku", engine: engine, personal: [], system: [], scores: [:],
            emoji: lexicon.matching(engine)
        )
        XCTAssertEqual(all.map(\.text), ["笑哭", "😂", "😹", "😭", "眼泪", "小哭"])
        XCTAssertEqual(all.compactMap(\.engineIndex), [0, 1, 2])
        XCTAssertEqual(all[1].emoji?.word, "笑哭")
        XCTAssertEqual(all[1].emoji?.engineIndex, 0)
        XCTAssertNil(all[1].engineIndex)
        XCTAssertEqual(all[3].emoji?.engineIndex, 1)
    }

    func testOlderSystemKeepsCompatibleFallbackAndOmitsUnsupportedVariants() {
        let text = "心动\t🩷\t❤️\n推手\t🫷🏿\n快乐\t😊"
        let engine = ["心动", "推手", "快乐"]
        let older = ChineseEmojiLexicon(text, includesEmoji15: false)
        XCTAssertEqual(older.matching(engine).map(\.glyph), ["❤️", "😊"])
        let current = ChineseEmojiLexicon(text)
        XCTAssertEqual(current.matching(engine, limit: 5).map(\.glyph), ["🩷", "❤️", "🫷🏿", "😊"])
    }

    func testPartialOrDifferentRimeCommitPassesThroughWithoutDataLoss() throws {
        let match = try XCTUnwrap(ChineseEmojiLexicon("对不起\t🙏🏻").matching(["对不起"]).first)
        XCTAssertEqual(match.replacing("对不起", stillComposing: false), "🙏🏻")
        XCTAssertEqual(match.replacing("对不起", stillComposing: true), "对不起")
        XCTAssertEqual(match.replacing("", stillComposing: true), "")
        XCTAssertEqual(match.replacing("真的对不起", stillComposing: false), "真的对不起")
    }
}
