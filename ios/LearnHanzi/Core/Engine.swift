import Foundation

/// 一堂入面嘅一步
enum Step: Equatable {
    case intro(Item)                          // 介紹新字
    case quiz(Item)                           // 聽讀音揀字
    case picture(Item)                        // 睇字揀圖（唔讀出嚟，要自己認）
    case sentence(Sentence, isNew: Bool)      // 讀句子揀圖
}

struct Lesson {
    var steps: [Step]
    var i = 0
    var retried: Set<String> = []
    var introduced: Set<String>
    var startLevel: Int
    var current: Step? { i < steps.count ? steps[i] : nil }
    var fraction: Double { steps.isEmpty ? 1 : Double(i) / Double(steps.count) }
}

/// 上到一半嘅一堂，儲喺部機度，下次開返可以繼續
struct SavedLesson: Codable {
    struct SavedStep: Codable {
        var kind: String          // intro / quiz / picture / sentence
        var id: String            // 字、詞語或者句子
        var isNew: Bool?
    }
    var steps: [SavedStep]
    var i: Int
    var retried: [String]
    var introduced: [String]
    var startLevel: Int
    var savedAt: Int

    /// 隔咗一日就唔繼續，重新砌過一堂（要溫嘅字已經唔同咗）
    static let maxAge = 24 * 60 * 60 * 1000

    init(_ l: Lesson, now: Int = Engine.nowMs()) {
        steps = l.steps.map { step in
            switch step {
            case .intro(let x): return SavedStep(kind: "intro", id: x.c, isNew: nil)
            case .quiz(let x): return SavedStep(kind: "quiz", id: x.c, isNew: nil)
            case .picture(let x): return SavedStep(kind: "picture", id: x.c, isNew: nil)
            case .sentence(let s, let isNew): return SavedStep(kind: "sentence", id: s.t, isNew: isNew)
            }
        }
        i = l.i
        retried = Array(l.retried)
        introduced = Array(l.introduced)
        startLevel = l.startLevel
        savedAt = now
    }

    /// 還原做一堂。字庫改咗、進度清咗或者換咗帳戶（啲字對唔返）就還原唔到，返回 nil。
    func restore(_ p: Progress, _ cur: Curriculum, now: Int = Engine.nowMs()) -> Lesson? {
        guard now - savedAt < Self.maxAge, i >= 0, i < steps.count else { return nil }
        var out: [Step] = []
        var upcoming = Set<String>()      // 由而家呢步起先會介紹嘅字
        for (n, s) in steps.enumerated() {
            switch s.kind {
            case "intro":
                guard let x = cur.byChar[s.id] else { return nil }
                if n >= i { upcoming.insert(x.c) }
                out.append(.intro(x))
            case "quiz", "picture":
                guard let x = cur.byChar[s.id] else { return nil }
                // 未做嘅題目，個字一定要學咗或者陣間會介紹
                if n >= i, p.cards[x.c] == nil, !upcoming.contains(x.c) { return nil }
                out.append(s.kind == "quiz" ? .quiz(x) : .picture(x))
            case "sentence":
                guard let x = cur.sentences.first(where: { $0.t == s.id }) else { return nil }
                if n >= i, !Engine.canRead(x.t, p, extra: upcoming) { return nil }
                out.append(.sentence(x, isNew: s.isNew ?? false))
            default:
                return nil
            }
        }
        return Lesson(steps: out, i: i, retried: Set(retried), introduced: Set(introduced), startLevel: startLevel)
    }
}

/// 小測驗嘅一條題目
struct TestQuestion: Equatable, Identifiable {
    enum Kind: String { case listen, picture }   // 聽讀音揀字／睇字揀圖
    let id: Int
    let item: Item
    let kind: Kind
    let options: [Item]
}

enum Medal: String, Equatable {
    case gold, silver, bronze
    var emoji: String {
        switch self {
        case .gold: return "🥇"
        case .silver: return "🥈"
        case .bronze: return "🥉"
        }
    }
}

/// 小測驗嘅結果同獎勵
struct TestResult: Equatable {
    var score: Int
    var total: Int
    var medal: Medal?
    var gems: Int             // 今次攞到幾多粒鑽石
    var newBest: Bool
    var stats: TestStats      // 加埋今次之後嘅累積
}

/// 上完一堂嘅獎勵
struct Reward: Equatable {
    var sticker: String
    var page: StickerPage         // 貼紙貼咗喺邊一頁
    var extra: [String]           // 過關嗰陣一次過貼滿嘅其他貼紙
    var fromLevel: Int
    var levelUp: Bool
    var pageDone: Bool
    var left: Int                 // 嗰頁仲差幾多張
    var strips: [StickerPage]     // 要顯示嘅頁
    var duplicate: Bool           // 全部貼滿之後再攞到嘅重複貼紙
}

/// 學習邏輯（間隔重溫、砌一堂、貼紙）。唔掂 UI，方便測試。
enum Engine {
    static let newPerSession = 3
    static let maxReviews = 6
    static let maxNewPerDay = 6                    // 一日最多學幾多個新字／詞語，之後嘅堂淨係溫書
    static let intervals = [0, 1, 2, 4, 7, 14]     // 日，box 0...5
    static let day = 24 * 60 * 60 * 1000
    static let praise = ["好叻呀！", "啱喇！", "好嘢！", "叻叻豬！", "答啱咗！"]

    static func nowMs() -> Int { Int(Date().timeIntervalSince1970 * 1000) }

    static func learned(_ p: Progress, _ cur: Curriculum) -> [Item] { cur.items.filter { p.cards[$0.c] != nil } }

    /// 而家喺邊一關：第一個未學嘅字所屬嘅關（全部學晒就係 levels.count）
    static func currentLevel(_ p: Progress, _ cur: Curriculum) -> Int {
        cur.items.first { p.cards[$0.c] == nil }?.lv ?? cur.levels.count
    }

    /// 學過嘅最遠一關
    static func reachedLevel(_ p: Progress, _ cur: Curriculum) -> Int {
        max(currentLevel(p, cur), learned(p, cur).map(\.lv).max() ?? 0)
    }

    static func canRead(_ t: String, _ p: Progress, extra: Set<String> = []) -> Bool {
        t.filter { !Curriculum.punctuation.contains($0) }.allSatisfy { p.cards[String($0)] != nil || extra.contains(String($0)) }
    }

    static func missing(_ page: StickerPage, _ p: Progress) -> [String] { page.s.filter { (p.album[$0] ?? 0) == 0 } }

    static func stickerCount(_ p: Progress) -> Int { p.album.values.reduce(0, +) }

    // MARK: 砌一堂

    static func buildLesson(_ p: Progress, _ cur: Curriculum, now: Int = nowMs()) -> Lesson {
        let due = Array(learned(p, cur)
            .filter { (p.cards[$0.c]?.due ?? 0) <= now }
            .sorted { (p.cards[$0.c]?.due ?? 0) < (p.cards[$1.c]?.due ?? 0) }
            .prefix(maxReviews))
        // 要溫嘅字多就少學啲新字；一日學夠 maxNewPerDay 個就淨係溫書（學太多會記唔住）
        let nNew = min(due.count >= maxReviews ? 1 : newPerSession, newLeftToday(p, now: now))
        var fresh: [Item] = []
        // 啲字學齊咗嘅詞語即刻教（每堂最多一個），唔使等成關啲字學晒：用返啱啱學嘅字，記得實啲
        let lvNow = currentLevel(p, cur)
        if nNew >= 2, let w = cur.items.first(where: { x in
            x.isWord && x.lv <= lvNow && p.cards[x.c] == nil && x.c.allSatisfy { p.cards[String($0)] != nil }
        }) {
            fresh.append(w)
        }
        // 其餘按次序揀；詞語要入面每個字都學過（或者今堂先學）先揀
        for x in cur.items {
            if fresh.count >= nNew { break }
            if p.cards[x.c] != nil || fresh.contains(x) { continue }
            if x.isWord && !x.c.allSatisfy({ ch in p.cards[String(ch)] != nil || fresh.contains { $0.c == String(ch) } }) { continue }
            fresh.append(x)
        }
        // 冇新字又冇要溫嘅字：溫最弱嗰幾個
        var review = due
        if fresh.isEmpty && due.isEmpty {
            review = Array(learned(p, cur).sorted { (p.cards[$0.c]?.box ?? 0) < (p.cards[$1.c]?.box ?? 0) }.prefix(5))
        }
        var steps: [Step] = fresh.map { .intro($0) }
        // 新字之間穿插溫書，新字考兩次
        steps += (review + fresh).shuffled().map { .quiz($0) }
        // 第二次唔讀出嚟：睇字揀圖，要自己認個字
        steps += fresh.shuffled().map { pictureOptions(for: $0, p, cur) != nil ? .picture($0) : .quiz($0) }
        // 最後讀一句：未讀過嘅優先（按次序），冇就溫讀得最少嗰幾句
        let extra = Set(fresh.map(\.c))
        let readable = cur.sentences.filter { canRead($0.t, p, extra: extra) }
        if !readable.isEmpty {
            let unseen = readable.filter { (p.read[$0.t] ?? 0) == 0 }
            if let first = unseen.first {
                steps.append(.sentence(first, isNew: true))
            } else {
                let least = readable.map { p.read[$0.t] ?? 0 }.min() ?? 0
                if let pick = readable.filter({ (p.read[$0.t] ?? 0) == least }).randomElement() {
                    steps.append(.sentence(pick, isNew: false))
                }
            }
        }
        return Lesson(steps: steps, introduced: extra, startLevel: currentLevel(p, cur))
    }

    /// 今日仲可以學幾多個新字／詞語（跳關加嘅唔計）
    static func newLeftToday(_ p: Progress, now: Int = nowMs()) -> Int {
        let today = startOfDay(now)
        return max(0, maxNewPerDay - p.cards.values.filter { ($0.added ?? 0) >= today }.count)
    }

    /// 樣子相似、容易撈亂嘅字
    static let lookalikes = ["人入八大天", "日目月白田口", "土上下", "木米果", "牛羊", "鳥馬", "左右石", "小少水",
                             "一二三", "十七", "哥歌", "姐妹媽奶好", "貓狗豬", "雲雪雨", "開關門", "飯飲食",
                             "紅綠紙", "書畫筆", "學字", "你佢", "冷熱"]

    /// 同呢個字／詞語容易撈亂嘅：字係樣子相似，詞語係有同一個字（小狗／小貓）
    static func confusable(_ a: Item, _ b: Item) -> Bool {
        if a.isWord { return a.c.contains { b.c.contains($0) } }
        return lookalikes.contains { $0.contains(a.c) && $0.contains(b.c) }
    }

    /// 揀字題嘅三個選項：字配字、詞語配詞語；干擾項優先用識咗嘅。
    /// 個字溫過之後，其中一個干擾項會揀容易撈亂嘅，等佢睇清楚啲。
    static func quizOptions(for item: Item, _ p: Progress, _ cur: Curriculum, introduced: Set<String>) -> [Item] {
        let same = cur.items.filter { $0.c != item.c && $0.isWord == item.isWord }
        var known = same.filter { p.cards[$0.c] != nil || introduced.contains($0.c) }.shuffled()
        if (p.cards[item.c]?.box ?? 0) >= 1, let i = known.firstIndex(where: { confusable(item, $0) }) {
            known.insert(known.remove(at: i), at: 0)
        }
        var pool = known
        if pool.count < 2 { pool += same.filter { !(p.cards[$0.c] != nil || introduced.contains($0.c)) }.shuffled() }
        return ([item] + pool.prefix(2)).shuffled()
    }

    /// 讀句子題嘅三幅圖
    /// 另外兩幅圖唔好同正確嗰句講同一樣嘢（「我有狗」同「我有黑狗」唔會一齊出），三幅圖都唔同。
    static func sentenceOptions(for s: Sentence, _ cur: Curriculum) -> [Sentence] {
        let key = Set(s.t).subtracting(commonChars)
        let others = cur.sentences.filter { $0.e != s.e }.shuffled()
        let clear = others.filter { key.isDisjoint(with: $0.t) }
        var picks: [Sentence] = []
        for x in clear + others where !picks.contains(where: { $0.e == x.e }) {
            picks.append(x)
            if picks.count == 2 { break }
        }
        return ([s] + picks).shuffled()
    }

    /// 好多句都有嘅字，唔當係「講同一樣嘢」
    static let commonChars: Set<Character> = ["我", "你", "佢", "有", "係", "愛", "好", "唔", "去", "小", "大", "色", "。", "！", "？", "，"]

    // MARK: 記錄

    static func learn(_ item: Item, _ p: inout Progress, now: Int = nowMs()) {
        if p.cards[item.c] == nil { p.cards[item.c] = Card(box: 0, due: now, added: now) }
    }

    static func record(_ c: String, correct: Bool, _ p: inout Progress, now: Int = nowMs(), calendar: Calendar = .current) {
        guard var card = p.cards[c] else { return }
        defer { p.cards[c] = card }
        // 同一堂已經答過就唔再升級，避免一堂內跳太多級
        if let last = card.lastSeen, last > 0, now - last < 60 * 60 * 1000, correct {
            card.right += 1
            card.lastSeen = now
            return
        }
        if correct {
            card.right += 1
            card.box = min(card.box + 1, intervals.count - 1)
        } else {
            card.wrong += 1
            card.box = max(0, card.box - 2)
        }
        // 到期時間設喺嗰日朝早，等佢第日一開就見到
        card.due = card.box == 0 ? now : startOfDay(now + intervals[card.box] * day, calendar)
        card.lastSeen = now
    }

    static func startOfDay(_ ms: Int, _ calendar: Calendar = .current) -> Int {
        let d = calendar.startOfDay(for: Date(timeIntervalSince1970: Double(ms) / 1000))
        return Int(d.timeIntervalSince1970 * 1000)
    }

    static func readSentence(_ s: Sentence, _ p: inout Progress) {
        p.read[s.t] = (p.read[s.t] ?? 0) + 1
    }

    // MARK: 貼紙

    /// 上完一堂：貼一張貼紙喺而家呢關嗰頁；嗰頁滿咗就去驚喜頁；過關就成頁貼滿。
    static func finishLesson(_ lesson: Lesson, _ p: inout Progress, _ cur: Curriculum) -> Reward {
        let from = lesson.startLevel, to = currentLevel(p, cur)
        let home: StickerPage? = from < cur.pages.count ? cur.pages[from] : nil
        let page: StickerPage
        if let home, !missing(home, p).isEmpty { page = home }
        else if !missing(cur.bonus, p).isEmpty { page = cur.bonus }
        else { page = home ?? cur.bonus }
        let gaps = missing(page, p)
        let sticker = (gaps.isEmpty ? page.s : gaps).randomElement() ?? "⭐"
        p.album[sticker] = (p.album[sticker] ?? 0) + 1
        var extra: [String] = []
        if to > from {
            for lv in from..<min(to, cur.pages.count) {
                for s in missing(cur.pages[lv], p) { p.album[s] = 1; extra.append(s) }
            }
        }
        p.sessions += 1
        let levelUp = to > from
        var strips = [page]
        if levelUp, let home, home != page { strips.insert(home, at: 0) }
        let left = missing(page, p).count
        let count = p.album[sticker] ?? 1
        return Reward(sticker: sticker, page: page, extra: extra, fromLevel: from, levelUp: levelUp,
                      pageDone: left == 0 && (!extra.isEmpty || count == 1), left: left, strips: strips, duplicate: count > 1)
    }

    // MARK: 小測驗

    static let testSize = 10
    static let testMinimum = 3        // 最少要學咗幾多個字先玩得

    /// 出 10 條題：由學過嘅字同詞語入面抽，唔熟、錯得多、耐冇見嘅會易啲抽中。
    /// 學咗嘅唔夠 10 個就會重複出。大約三分一係「睇字揀圖」，其餘係「聽讀音揀字」。
    static func buildTest(_ p: Progress, _ cur: Curriculum, now: Int = nowMs(), count: Int = testSize) -> [TestQuestion] {
        var candidates: [(item: Item, weight: Double)] = learned(p, cur).compactMap { item in
            guard let c = p.cards[item.c] else { return nil }
            let days = min(3, max(0, (now - c.seen) / day))
            return (item, Double(max(1, 6 - c.box) + min(c.wrong, 3) + days))
        }
        guard candidates.count >= testMinimum else { return [] }
        var picked: [Item] = []
        while picked.count < count, !candidates.isEmpty {
            let total = candidates.reduce(0) { $0 + $1.weight }
            var r = Double.random(in: 0..<total)
            var index = candidates.count - 1
            for (i, c) in candidates.enumerated() {
                r -= c.weight
                if r < 0 { index = i; break }
            }
            picked.append(candidates.remove(at: index).item)
        }
        let base = picked.shuffled()
        var n = 0
        while picked.count < count {
            picked.append(base[n % base.count])
            n += 1
        }
        return picked.shuffled().enumerated().map { i, item in
            if i % 3 == 2, let pics = pictureOptions(for: item, p, cur) {
                return TestQuestion(id: i, item: item, kind: .picture, options: pics)
            }
            return TestQuestion(id: i, item: item, kind: .listen, options: quizOptions(for: item, p, cur, introduced: []))
        }
    }

    /// 睇字揀圖嘅三個選項：三幅圖要唔同，干擾項優先用學過嘅字嘅圖
    static func pictureOptions(for item: Item, _ p: Progress, _ cur: Curriculum) -> [Item]? {
        let others = cur.items.filter { $0.c != item.c && $0.e != item.e }
        let pool = others.filter { p.cards[$0.c] != nil }.shuffled() + others.filter { p.cards[$0.c] == nil }.shuffled()
        var out: [Item] = []
        for x in pool where !out.contains(where: { $0.e == x.e }) {
            out.append(x)
            if out.count == 2 { break }
        }
        return out.count == 2 ? ([item] + out).shuffled() : nil
    }

    /// 小測驗答一條題。答啱唔會升級（玩幾多次都唔會令啲字「扮熟」）；
    /// 答錯就同上堂一樣跌兩級、即刻要溫，等佢喺之後嘅堂再出現。
    static func recordTest(_ c: String, correct: Bool, _ p: inout Progress, now: Int = nowMs()) {
        guard var card = p.cards[c] else { return }
        if correct {
            card.right += 1
        } else {
            card.wrong += 1
            card.box = max(0, card.box - 2)
            card.due = now
        }
        card.lastSeen = now
        p.cards[c] = card
    }

    /// 完成小測驗：每答啱一條一粒鑽石，滿分再多 5 粒；6 分銅牌、8 分銀牌、滿分金牌。
    static func finishTest(score: Int, total: Int, _ p: inout Progress) -> TestResult {
        var stats = p.test ?? TestStats()
        let medal: Medal? = total > 0 && score == total ? .gold
            : score * 10 >= total * 8 ? .silver
            : score * 10 >= total * 6 ? .bronze : nil
        let gems = score + (medal == .gold ? 5 : 0)
        let newBest = score > stats.best
        stats.taken += 1
        stats.gems += gems
        stats.best = max(stats.best, score)
        switch medal {
        case .gold: stats.gold += 1
        case .silver: stats.silver += 1
        case .bronze: stats.bronze += 1
        case nil: break
        }
        p.test = stats
        return TestResult(score: score, total: total, medal: medal, gems: gems, newBest: newBest, stats: stats)
    }

    // MARK: 遊戲同故事書

    /// 鑽石全部記喺小測驗嘅成績度（遊戲、故事書攞到嘅都加埋入去）
    static func addGems(_ n: Int, _ p: inout Progress) {
        guard n > 0 else { return }
        var stats = p.test ?? TestStats()
        stats.gems += n
        p.test = stats
    }

    static func gems(_ p: Progress) -> Int { p.test?.gems ?? 0 }

    static let whackRounds = 10

    /// 打地鼠：每答啱兩個（第一下就打中先計）一粒鑽石
    static func whackGems(score: Int) -> Int { (score + 1) / 2 }

    static let matchPairs = 6

    /// 配對遊戲用嘅字：學過嘅入面隨機揀，圖要個個唔同（唔係就分唔到邊張配邊張）
    static func matchItems(_ p: Progress, _ cur: Curriculum, count: Int = matchPairs) -> [Item] {
        var out: [Item] = []
        for x in learned(p, cur).shuffled() where !out.contains(where: { $0.e == x.e }) {
            out.append(x)
            if out.count == count { break }
        }
        return out
    }

    /// 配對：完成有 3 粒鑽石，揭錯唔多過 6 次再多 2 粒
    static func matchGems(misses: Int) -> Int { 3 + (misses <= 6 ? 2 : 0) }

    /// 學晒頭 lv 關就睇得嗰本書（入面嘅字全部學過）
    static func unlocked(_ story: Story, _ p: Progress, _ cur: Curriculum) -> Bool {
        currentLevel(p, cur) >= story.lv
    }

    /// 讀完一本書：第一次 5 粒鑽石，之後每次 1 粒
    @discardableResult
    static func finishStory(_ story: Story, _ p: inout Progress) -> Int {
        let before = p.books[story.id] ?? 0
        p.books[story.id] = before + 1
        let gems = before == 0 ? 5 : 1
        addGems(gems, &p)
        return gems
    }

    // MARK: 家長工具

    /// 跳關：之前嘅關未學嘅字當學過（中等程度，未來三個禮拜分批溫返），嗰啲關嘅貼紙頁貼滿。
    /// added = 0 等如「冇真正溫過」，同步嗰陣如果另一部機有真嘅紀錄，會用返真嗰個。
    @discardableResult
    static func skip(toLevel to: Int, _ p: inout Progress, _ cur: Curriculum, now: Int = nowMs()) -> Int {
        let todo = cur.items.filter { $0.lv < to && p.cards[$0.c] == nil }
        let d0 = startOfDay(now)
        for (i, x) in todo.enumerated() {
            p.cards[x.c] = Card(box: 3, due: d0 + (1 + i % 21) * day, added: 0)
        }
        for lv in 0..<min(to, cur.pages.count) {
            for s in missing(cur.pages[lv], p) { p.album[s] = 1 }
        }
        return todo.count
    }

    static func unlearnedCount(before to: Int, _ p: Progress, _ cur: Curriculum) -> Int {
        cur.items.filter { $0.lv < to && p.cards[$0.c] == nil }.count
    }

    /// 清除進度。resetAt 等其他裝置同雲端都跟住清，唔會俾舊進度夾返入嚟。
    static func reset(_ p: inout Progress, now: Int = nowMs()) {
        var fresh = Progress()
        fresh.resetAt = now
        fresh.theme = p.theme
        fresh.themeAt = p.themeAt
        p = fresh
    }
}
