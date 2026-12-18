// 复用随附的 Rime Emoji / CLDR 字典；输入法仍由 Rime 处理各拼写方案和分词。
public struct ChineseEmojiLexicon: Sendable {
    public struct Match: Equatable, Sendable {
        public let glyph: String
        public let word: String
        public let engineIndex: Int

        // Rime 若只选中了部分组合，保留它的正常提交，绝不吞掉剩余拼音。
        public func replacing(_ commit: String, stillComposing: Bool) -> String {
            !stillComposing && commit == word ? glyph : commit
        }
    }

    private let entries: [String: [String]]

    // Unicode Emoji 15.0 / emoji-test.txt, fully-qualified entries marked E15.0.
    // iOS 16.0–16.3 need the pre-15.0 subset; never remove a supported fallback.
    private static let emoji15Introduced: Set<String> = [
        "🫨", "🩷", "🩵", "🩶", "🫷", "🫷🏻", "🫷🏼",
        "🫷🏽", "🫷🏾", "🫷🏿", "🫸", "🫸🏻", "🫸🏼", "🫸🏽",
        "🫸🏾", "🫸🏿", "🫎", "🫏", "🪽", "🐦‍⬛", "🪿",
        "🪼", "🪻", "🫚", "🫛", "🪭", "🪮", "🪇",
        "🪈", "🪯", "🛜",
    ]

    public init(_ text: String, includesEmoji15: Bool = true) {
        var parsed: [String: [String]] = [:]
        for line in text.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline) {
            guard !line.hasPrefix("#") else { continue }
            let fields = line.split(separator: "\t")
            guard let word = fields.first, fields.count >= 2 else { continue }
            let glyphs = fields.dropFirst().map(String.init).filter {
                includesEmoji15 || !Self.emoji15Introduced.contains($0)
            }
            if !glyphs.isEmpty { parsed[String(word)] = glyphs }
        }
        entries = parsed
    }

    // 只查现有的横条范围，完整词精确命中；不搜索拼音片段或系统联系人。
    public func matching(_ engine: [String], limit: Int = 3) -> [Match] {
        guard limit > 0 else { return [] }
        var result: [Match] = []
        var seen: Set<String> = []
        for (index, word) in engine.prefix(CandidateChoice.stripEngineLimit).enumerated() {
            guard let glyphs = entries[word] else { continue }
            for glyph in glyphs where seen.insert(glyph).inserted {
                result.append(Match(glyph: glyph, word: word, engineIndex: index))
                if result.count == limit { return result }
            }
        }
        return result
    }
}
