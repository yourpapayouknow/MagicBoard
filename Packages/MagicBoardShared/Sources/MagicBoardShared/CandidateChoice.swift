// 合并多来源中文候选，保留引擎的原始全局索引
public struct CandidateChoice: Equatable, Sendable {
    public let text: String
    public let input: String
    public let engineIndex: Int?
    public let emoji: ChineseEmojiLexicon.Match?

    public static let stripEngineLimit = 20
    public static let stripLimit = 40

    // 横条和面板共用学习排序。补充词仍紧跟首批引擎词，不被长尾淹没。
    public static func ranked(
        input: String,
        engine: [String],
        personal: [String],
        system: [String],
        scores: [String: Int],
        emoji: [ChineseEmojiLexicon.Match] = []
    ) -> [Self] {
        var seen = Set<String>()
        var choices: [Self] = []
        func append(_ text: String, engineIndex: Int? = nil) {
            guard !text.isEmpty, seen.insert(text).inserted else { return }
            choices.append(Self(text: text, input: input, engineIndex: engineIndex, emoji: nil))
        }
        for index in engine.indices.prefix(stripEngineLimit) {
            append(engine[index], engineIndex: index)
        }
        for text in personal.prefix(stripLimit) { append(text) }
        for text in system { append(text) }
        for index in engine.indices.dropFirst(stripEngineLimit) {
            append(engine[index], engineIndex: index)
        }
        for text in personal.dropFirst(stripLimit) { append(text) }
        // Swift 的稳定排序保证同分项保留原始顺序。
        if !scores.isEmpty {
            choices.sort { scores[$0.text, default: 0] > scores[$1.text, default: 0] }
        }
        // 只插入独立条目，不挪动原候选的相对顺序或改变它们的 Rime 索引。
        let extras = emoji.filter { seen.insert($0.glyph).inserted }.map {
            Self(text: $0.glyph, input: input, engineIndex: nil, emoji: $0)
        }
        choices.insert(contentsOf: extras, at: min(1, choices.count))
        return choices
    }
}
