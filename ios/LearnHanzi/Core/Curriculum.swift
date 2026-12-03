import Foundation

/// 一個字或者詞語
struct Item: Hashable, Identifiable {
    let c: String      // 字／詞語
    let e: String      // 圖（emoji）
    let say: String    // 讀出嚟嘅句子，例如「人，大人嘅人」
    let lv: Int        // 第幾關（由 0 開始）
    var id: String { c }
    var isWord: Bool { c.count > 1 }
}

struct Sentence: Hashable, Identifiable {
    let t: String      // 句子
    let e: String      // 揀圖用嘅圖
    var id: String { t }
}

struct StickerPage: Hashable {
    let name: String
    let s: [String]
}

struct Level {
    let name: String
    let items: [Item]
}

/// 字庫：由 Resources/curriculum.json 讀入
struct Curriculum {
    let levels: [Level]
    let items: [Item]             // 全部字同詞語，按學習次序排
    let pages: [StickerPage]      // 貼紙簿：每關一頁
    let bonus: StickerPage        // 驚喜頁
    let sentences: [Sentence]
    let byChar: [String: Item]

    static let punctuation: Set<Character> = ["。", "！", "？", "，"]

    private struct Raw: Decodable {
        struct RawItem: Decodable { let c: String; let e: String; let say: String? }
        struct RawLevel: Decodable { let name: String; let chars: [RawItem]; let words: [RawItem] }
        struct RawPage: Decodable { let name: String; let s: [String] }
        struct RawSentence: Decodable { let t: String; let e: String }
        let levels: [RawLevel]
        let pages: [RawPage]
        let bonus: RawPage
        let sentences: [RawSentence]
    }

    init(data: Data) throws {
        let raw = try JSONDecoder().decode(Raw.self, from: data)
        var levels: [Level] = []
        for (lv, L) in raw.levels.enumerated() {
            let items = (L.chars + L.words).map { Item(c: $0.c, e: $0.e, say: $0.say ?? $0.c, lv: lv) }
            levels.append(Level(name: L.name, items: items))
        }
        self.levels = levels
        self.items = levels.flatMap { $0.items }
        self.pages = raw.pages.map { StickerPage(name: $0.name, s: $0.s) }
        self.bonus = StickerPage(name: raw.bonus.name, s: raw.bonus.s)
        self.sentences = raw.sentences.map { Sentence(t: $0.t, e: $0.e) }
        self.byChar = Dictionary(self.items.map { ($0.c, $0) }, uniquingKeysWith: { a, _ in a })
    }

    static let shared: Curriculum = {
        guard let url = Bundle.main.url(forResource: "curriculum", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let c = try? Curriculum(data: data) else {
            fatalError("curriculum.json 讀唔到")
        }
        return c
    }()
}
