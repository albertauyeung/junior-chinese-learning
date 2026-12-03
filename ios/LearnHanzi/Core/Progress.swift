import Foundation

/// 一個字嘅溫習紀錄。時間全部係毫秒（同網頁版一樣，等雲端資料通用）。
struct Card: Codable, Equatable {
    var box: Int            // 0...5，越高隔越耐先溫
    var due: Int            // 幾時到期要溫
    var right: Int
    var wrong: Int
    var added: Int?         // 0 = 跳關加嘅，冇真正學過
    var lastSeen: Int?

    init(box: Int, due: Int, right: Int = 0, wrong: Int = 0, added: Int? = nil, lastSeen: Int? = nil) {
        self.box = box; self.due = due; self.right = right; self.wrong = wrong; self.added = added; self.lastSeen = lastSeen
    }

    enum CodingKeys: String, CodingKey { case box, due, right, wrong, added, lastSeen }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        box = c.number(.box) ?? 0
        due = c.number(.due) ?? 0
        right = c.number(.right) ?? 0
        wrong = c.number(.wrong) ?? 0
        added = c.number(.added)
        lastSeen = c.number(.lastSeen)
    }

    /// 最近一次掂過呢個字嘅時間，同步嗰陣用嚟決定用邊一邊
    var seen: Int { lastSeen ?? added ?? 0 }
}

/// 成個學習進度。格式同網頁版存喺 Firestore 嘅 JSON 一樣。
struct Progress: Codable, Equatable {
    var cards: [String: Card] = [:]
    var stickers: [String] = []          // 最早期版本嘅貼紙，照留
    var album: [String: Int] = [:]       // 貼紙 → 張數
    var albumV: Int = 2
    var read: [String: Int] = [:]        // 句子 → 讀過幾多次
    var sessions: Int = 0
    var resetAt: Int?                    // 上次清除進度嘅時間
    var theme: String?                   // 網頁版嘅外觀設定，app 唔用但要原樣留低
    var themeAt: Int?

    init() {}

    enum CodingKeys: String, CodingKey { case cards, stickers, album, albumV, read, sessions, resetAt, theme, themeAt }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cards = (try? c.decode([String: Card].self, forKey: .cards)) ?? [:]
        stickers = (try? c.decode([String].self, forKey: .stickers)) ?? []
        album = c.numberMap(.album)
        albumV = c.number(.albumV) ?? 2
        read = c.numberMap(.read)
        sessions = c.number(.sessions) ?? 0
        resetAt = c.number(.resetAt)
        theme = try? c.decode(String.self, forKey: .theme)
        themeAt = c.number(.themeAt)
    }

    static func decode(_ json: String?) -> Progress? {
        guard let json, let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Progress.self, from: data)
    }

    func encoded() -> String {
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        guard let data = try? enc.encode(self), let s = String(data: data, encoding: .utf8) else { return "{}" }
        return s
    }

    /// 兩邊進度夾埋：每個字攞最近溫過嗰邊，貼紙同句子攞多嗰邊。
    /// 清除過進度就以最新嗰次清除為準。
    static func merge(_ a: Progress, _ b: Progress?) -> Progress {
        guard let b else { return a }
        let ra = a.resetAt ?? 0, rb = b.resetAt ?? 0
        if ra != rb { return ra > rb ? a : b }
        var m = a
        m.cards = b.cards
        for (k, c) in a.cards {
            if let other = m.cards[k], c.seen < other.seen { continue }
            m.cards[k] = c
        }
        m.album = b.album
        for (k, n) in a.album { m.album[k] = max(n, m.album[k] ?? 0) }
        m.read = b.read
        for (k, n) in a.read { m.read[k] = max(n, m.read[k] ?? 0) }
        m.stickers = b.stickers.count > a.stickers.count ? b.stickers : a.stickers
        m.sessions = max(a.sessions, b.sessions)
        m.albumV = max(a.albumV, b.albumV)
        let t = (b.themeAt ?? 0) > (a.themeAt ?? 0) ? b : a
        m.theme = t.theme
        m.themeAt = t.themeAt
        return m
    }
}

private extension KeyedDecodingContainer {
    /// JavaScript 啲數字可能係整數或者小數，兩種都收
    func number(_ key: Key) -> Int? {
        if let i = try? decode(Int.self, forKey: key) { return i }
        if let d = try? decode(Double.self, forKey: key), d.isFinite { return Int(d.rounded()) }
        return nil
    }
    func numberMap(_ key: Key) -> [String: Int] {
        if let m = try? decode([String: Int].self, forKey: key) { return m }
        if let m = try? decode([String: Double].self, forKey: key) { return m.mapValues { Int($0.rounded()) } }
        return [:]
    }
}
