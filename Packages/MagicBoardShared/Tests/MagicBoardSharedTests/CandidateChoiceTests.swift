import XCTest
@testable import MagicBoardShared

final class CandidateChoiceTests: XCTestCase {
    func testExpandedKeepsAllSourcesAndEnginePositionsAfterLearning() {
        let engine = (0..<512).map { "引擎\($0)" }
        let personal = (0..<89).map { "个人\($0)" }
        let all = CandidateChoice.ranked(
            input: "n", engine: engine, personal: personal, system: ["联系人", "个人0"],
            scores: ["引擎511": 3, "引擎16": 1, "个人88": 1]
        )
        XCTAssertEqual(all.count, 602)
        XCTAssertEqual(all.prefix(4).map(\.text), ["引擎511", "引擎16", "个人88", "引擎0"])
        XCTAssertEqual(all.first?.engineIndex, 511)
        XCTAssertEqual(all.first?.input, "n")
        XCTAssertTrue(all.filter { $0.text.hasPrefix("个人") }.allSatisfy { $0.engineIndex == nil })
        XCTAssertEqual(all.first(where: { $0.text == "引擎388" })?.engineIndex, 388)
        XCTAssertEqual(all.first(where: { $0.text == "联系人" })?.input, "n")
    }

    func testTiesAndDuplicatesKeepFirstSourceAndOriginalIndex() {
        let choices = CandidateChoice.ranked(
            input: "ni", engine: ["你", "", "你", "尼"], personal: ["你", "你好"],
            system: ["你好", "倪"], scores: [:]
        )
        XCTAssertEqual(choices.map(\.text), ["你", "尼", "你好", "倪"])
        XCTAssertEqual(choices.map(\.engineIndex), [0, 3, nil, nil])
        XCTAssertTrue(CandidateChoice.ranked(
            input: "", engine: [], personal: [], system: [], scores: [:]
        ).isEmpty)
    }
}
