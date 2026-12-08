import XCTest
@testable import LearnHanzi

final class EngineTests: XCTestCase {
    let cur = Curriculum.shared
    let now = 1_800_000_000_000

    func testCurriculumLoads() {
        XCTAssertEqual(cur.levels.count, 11)
        XCTAssertEqual(cur.pages.count, 11)
        XCTAssertEqual(cur.sentences.count, 48)
        XCTAssertEqual(cur.items.first?.c, "人")
        // 詞語入面每個字都要喺之前出現過
        var seen = Set<String>()
        for item in cur.items {
            if item.isWord { for ch in item.c { XCTAssertTrue(seen.contains(String(ch)), "\(item.c) 用咗未教嘅字") } }
            else { seen.insert(item.c) }
        }
    }

    func testDecodesWebJSON() throws {
        // 網頁版存落 Firestore 嘅格式
        let json = #"{"cards":{"人":{"box":2,"due":1764600000000,"right":3,"wrong":1,"added":1764000000000,"lastSeen":1764500000000},"口":{"box":3,"due":1764700000000.0,"right":0,"wrong":0,"added":0}},"stickers":[],"album":{"🌻":1,"🌷":2},"albumV":2,"read":{"我愛媽媽。":2},"sessions":7,"theme":"block","themeAt":1764000000001}"#
        let p = try XCTUnwrap(Progress.decode(json))
        XCTAssertEqual(p.cards["人"]?.box, 2)
        XCTAssertEqual(p.cards["人"]?.lastSeen, 1_764_500_000_000)
        XCTAssertEqual(p.cards["口"]?.due, 1_764_700_000_000)
        XCTAssertEqual(p.cards["口"]?.added, 0)
        XCTAssertEqual(p.album["🌷"], 2)
        XCTAssertEqual(p.read["我愛媽媽。"], 2)
        XCTAssertEqual(p.sessions, 7)
        // 寫返出嚟再讀，要一樣；網頁版嘅外觀設定要原樣留低
        let again = try XCTUnwrap(Progress.decode(p.encoded()))
        XCTAssertEqual(again, p)
        XCTAssertEqual(again.theme, "block")
        XCTAssertFalse(p.encoded().contains("e+"), "時間要寫做整數，網頁版先讀得返")
    }

    func testMergeKeepsNewestCardAndUnion() {
        var a = Progress(), b = Progress()
        a.cards["人"] = Card(box: 4, due: 1, right: 4, lastSeen: 200)
        a.cards["手"] = Card(box: 1, due: 1, added: 50)
        a.album = ["🌷": 2, "🌻": 1]
        a.sessions = 1
        b.cards["人"] = Card(box: 2, due: 1, right: 2, lastSeen: 100)
        b.cards["口"] = Card(box: 1, due: 1, added: 100)
        b.album = ["🌷": 1]
        b.read = ["我愛媽媽。": 1]
        b.sessions = 3
        let m = Progress.merge(a, b)
        XCTAssertEqual(m.cards["人"]?.box, 4)
        XCTAssertNotNil(m.cards["口"])
        XCTAssertNotNil(m.cards["手"])
        XCTAssertEqual(m.album["🌷"], 2)
        XCTAssertEqual(m.album["🌻"], 1)
        XCTAssertEqual(m.read["我愛媽媽。"], 1)
        XCTAssertEqual(m.sessions, 3)
        XCTAssertEqual(Progress.merge(b, a), m, "邊部機先同步，結果都要一樣")
    }

    func testMergeResetWins() {
        var a = Progress(), b = Progress()
        a.cards["人"] = Card(box: 4, due: 1, lastSeen: 200)
        b.resetAt = 500
        XCTAssertTrue(Progress.merge(a, b).cards.isEmpty)
        XCTAssertTrue(Progress.merge(b, a).cards.isEmpty)
    }

    func testSkippedCardsLoseToRealOnes() {
        var a = Progress(), b = Progress()
        Engine.skip(toLevel: 1, &a, cur, now: now)
        b.cards["人"] = Card(box: 5, due: 1, right: 9, added: 10, lastSeen: 20)
        XCTAssertEqual(Progress.merge(a, b).cards["人"]?.box, 5)
        XCTAssertEqual(Progress.merge(b, a).cards["人"]?.box, 5)
    }

    func testFirstLessonTeachesThreeNewCharacters() {
        let lesson = Engine.buildLesson(Progress(), cur, now: now)
        let intros = lesson.steps.compactMap { step -> Item? in if case .intro(let i) = step { return i } else { return nil } }
        XCTAssertEqual(intros.map(\.c), Array(cur.items.prefix(3)).map(\.c))
        let quizzes = lesson.steps.filter { if case .quiz = $0 { return true } else { return false } }
        XCTAssertEqual(quizzes.count, 3)
        let pictures = lesson.steps.filter { if case .picture = $0 { return true } else { return false } }
        XCTAssertEqual(pictures.count, 3, "新字考兩次：一次聽讀音揀字，一次睇字揀圖")
        XCTAssertEqual(lesson.startLevel, 0)
    }

    func testWordsAreTaughtAsSoonAsTheirCharactersAreKnown() {
        var p = Progress()
        let old = now - 3 * Engine.day
        // 學咗「人」同「大」，但第 1 關仲有好多字未學：下一堂應該即刻教「大人」
        for c in ["人", "口", "手", "目", "日", "月", "山", "水", "火", "木", "大"] { p.cards[c] = Card(box: 3, due: now + Engine.day, added: old) }
        let intros = Engine.buildLesson(p, cur, now: now).steps.compactMap { step -> String? in if case .intro(let i) = step { return i.c } else { return nil } }
        XCTAssertEqual(intros.count, 3)
        XCTAssertEqual(intros.filter { $0.count > 1 }.count, 1, "每堂最多一個新詞語")
        XCTAssertTrue(["大人", "火山", "山水"].contains(intros[0]))
        XCTAssertTrue(intros.contains("小"), "其餘照次序學新字")
    }

    func testDailyLimitOnNewItems() {
        var p = Progress()
        for item in cur.items.prefix(Engine.maxNewPerDay - 1) { Engine.learn(item, &p, now: now); p.cards[item.c]?.due = now + Engine.day }
        XCTAssertEqual(Engine.newLeftToday(p, now: now), 1)
        var lesson = Engine.buildLesson(p, cur, now: now)
        XCTAssertEqual(lesson.introduced.count, 1, "今日淨係可以學多一個")
        Engine.learn(cur.items[Engine.maxNewPerDay - 1], &p, now: now)
        lesson = Engine.buildLesson(p, cur, now: now)
        XCTAssertTrue(lesson.introduced.isEmpty, "學夠就淨係溫書")
        XCTAssertFalse(lesson.steps.isEmpty)
        // 第二日又學得
        XCTAssertEqual(Engine.buildLesson(p, cur, now: now + 2 * Engine.day).introduced.count, 1, "有 6 個字到期要溫，學一個新字")
        // 跳關加嘅字唔計入今日
        var q = Progress()
        Engine.skip(toLevel: 3, &q, cur, now: now)
        XCTAssertEqual(Engine.newLeftToday(q, now: now), Engine.maxNewPerDay)
    }

    func testDistractorsAreConfusableOnceReviewed() {
        var p = Progress()
        for item in cur.items.prefix(24) { p.cards[item.c] = Card(box: 2, due: now, added: 1) }
        let sun = cur.byChar["日"]!
        for _ in 0..<20 {
            let options = Engine.quizOptions(for: sun, p, cur, introduced: [])
            XCTAssertEqual(Set(options).count, 3)
            XCTAssertTrue(options.contains { ["目", "月", "口"].contains($0.c) }, "溫書嗰陣要有個似樣嘅字")
        }
    }

    func testSentencePicturesAreNotAmbiguous() {
        let dog = cur.sentences.first { $0.t == "我有狗。" }!
        for _ in 0..<50 {
            let options = Engine.sentenceOptions(for: dog, cur)
            XCTAssertEqual(Set(options.map(\.e)).count, 3)
            XCTAssertFalse(options.contains { $0.t == "我有黑狗。" })
        }
    }

    func testEveryCharacterHasItsOwnPicture() {
        // 同一關入面，兩個字唔可以用同一幅圖（字同佢嘅疊字詞語除外）
        for level in cur.levels {
            let chars = level.items.filter { !$0.isWord }
            XCTAssertEqual(Set(chars.map(\.e)).count, chars.count, "\(level.name) 有字用咗同一幅圖")
        }
    }

    func testStoriesOnlyUseCharactersLearnedByThen() {
        let art = Art.shared
        XCTAssertEqual(Library.stories.count, 28)
        XCTAssertEqual(Set(Library.stories.map(\.id)).count, 28, "每本書嘅 id 要唔同")
        for story in Library.stories {
            let known = Set(cur.items.filter { $0.lv < story.lv && !$0.isWord }.map(\.c))
            XCTAssertFalse(story.pages.isEmpty)
            for text in [story.title] + story.pages.map(\.t) {
                for ch in text where !Curriculum.punctuation.contains(ch) {
                    XCTAssertTrue(known.contains(String(ch)), "《\(story.title)》「\(text)」用咗未學嘅字 \(ch)")
                }
            }
            for page in story.pages {
                XCTAssertNotNil(art.backgrounds[page.bg])
                for piece in page.s {
                    let rows = art.sprites[piece.n]
                    XCTAssertNotNil(rows, "冇 \(piece.n) 呢幅圖")
                    XCTAssertTrue(piece.x >= 0 && piece.x + (rows?.first?.count ?? 0) <= art.w && piece.b <= art.h, "\(piece.n) 出咗界")
                }
            }
        }
        XCTAssertNotNil(art.sprites["mole"])
    }

    func testStoriesUnlockByLevelAndGiveGems() {
        var p = Progress()
        let first = Library.stories[0]
        XCTAssertFalse(Engine.unlocked(first, p, cur))
        Engine.skip(toLevel: first.lv, &p, cur, now: now)
        XCTAssertTrue(Engine.unlocked(first, p, cur))
        XCTAssertFalse(Engine.unlocked(Library.stories[1], p, cur))
        XCTAssertEqual(Engine.finishStory(first, &p), 5, "第一次讀完 5 粒")
        XCTAssertEqual(Engine.finishStory(first, &p), 1)
        XCTAssertEqual(p.books[first.id], 2)
        XCTAssertEqual(Engine.gems(p), 6)
        // 同步：讀過嘅書攞多嗰邊，寫出嚟再讀要一樣
        var q = Progress()
        q.books[first.id] = 5
        XCTAssertEqual(Progress.merge(p, q).books[first.id], 5)
        XCTAssertEqual(Progress.decode(p.encoded()), p)
    }

    func testGameItemsAndGems() {
        var p = Progress()
        Engine.skip(toLevel: 4, &p, cur, now: now)
        let items = Engine.matchItems(p, cur)
        XCTAssertEqual(items.count, Engine.matchPairs)
        XCTAssertEqual(Set(items.map(\.e)).count, items.count, "配對嘅圖要個個唔同")
        XCTAssertEqual(Engine.matchGems(misses: 2), 5)
        XCTAssertEqual(Engine.matchGems(misses: 9), 3)
        XCTAssertEqual(Engine.whackGems(score: 10), 5)
        XCTAssertEqual(Engine.whackGems(score: 0), 0)
        Engine.addGems(4, &p)
        Engine.addGems(0, &p)
        XCTAssertEqual(p.test?.gems, 4)
        XCTAssertEqual(p.test?.taken, 0)
    }

    func testRecordMovesBoxesAndDueDates() {
        var p = Progress()
        let item = cur.items[0]
        Engine.learn(item, &p, now: now)
        Engine.record(item.c, correct: true, &p, now: now)
        XCTAssertEqual(p.cards[item.c]?.box, 1)
        XCTAssertGreaterThan(p.cards[item.c]?.due ?? 0, now)
        // 同一個鐘內再答啱唔再升級
        Engine.record(item.c, correct: true, &p, now: now + 60_000)
        XCTAssertEqual(p.cards[item.c]?.box, 1)
        XCTAssertEqual(p.cards[item.c]?.right, 2)
        // 答錯跌兩級，即刻要再溫
        Engine.record(item.c, correct: false, &p, now: now + 2 * 60 * 60 * 1000)
        XCTAssertEqual(p.cards[item.c]?.box, 0)
        XCTAssertEqual(p.cards[item.c]?.due, now + 2 * 60 * 60 * 1000)
    }

    func testSkipToLevelSevenStartsThere() {
        var p = Progress()
        p.cards["人"] = Card(box: 5, due: 1, right: 9, added: 5, lastSeen: 5)
        let n = Engine.skip(toLevel: 6, &p, cur, now: now)
        XCTAssertEqual(n, cur.items.filter { $0.lv < 6 }.count - 1)
        XCTAssertEqual(p.cards["人"]?.box, 5, "已有嘅進度唔會少")
        XCTAssertEqual(Engine.currentLevel(p, cur), 6)
        XCTAssertTrue((0..<6).allSatisfy { Engine.missing(cur.pages[$0], p).isEmpty })
        XCTAssertFalse(Engine.missing(cur.pages[6], p).isEmpty)
        let lesson = Engine.buildLesson(p, cur, now: now)
        let intros = lesson.steps.compactMap { step -> Item? in if case .intro(let i) = step { return i } else { return nil } }
        XCTAssertEqual(intros.count, 3)
        XCTAssertTrue(intros.allSatisfy { $0.lv == 6 })
    }

    func testFinishLessonAwardsStickerAndFillsPageOnLevelUp() {
        var p = Progress()
        var lesson = Engine.buildLesson(p, cur, now: now)
        let r1 = Engine.finishLesson(lesson, &p, cur)
        XCTAssertEqual(Engine.stickerCount(p), 1)
        XCTAssertFalse(r1.levelUp)
        XCTAssertEqual(p.sessions, 1)
        // 學晒第 1 關：成頁貼滿
        lesson = Engine.buildLesson(p, cur, now: now)
        for item in cur.items where item.lv == 0 { Engine.learn(item, &p, now: now) }
        let r2 = Engine.finishLesson(lesson, &p, cur)
        XCTAssertTrue(r2.levelUp)
        XCTAssertTrue(Engine.missing(cur.pages[0], p).isEmpty)
    }

    func testUnfinishedLessonResumesWhereItStopped() throws {
        var p = Progress()
        var lesson = Engine.buildLesson(p, cur, now: now)
        // 學咗頭兩個新字就返主頁
        for _ in 0..<2 {
            if case .intro(let item)? = lesson.current { Engine.learn(item, &p, now: now) }
            lesson.i += 1
        }
        let data = try JSONEncoder().encode(SavedLesson(lesson, now: now))
        let saved = try JSONDecoder().decode(SavedLesson.self, from: data)
        let back = try XCTUnwrap(saved.restore(p, cur, now: now + 60_000))
        XCTAssertEqual(back.i, 2)
        XCTAssertEqual(back.steps, lesson.steps)
        XCTAssertEqual(back.current, .intro(cur.items[2]), "繼續第三個新字，唔係跳去下一堂")
        // 隔咗一日、或者進度清咗，就重新砌過
        XCTAssertNil(saved.restore(p, cur, now: now + SavedLesson.maxAge + 1))
        lesson.i = 4
        XCTAssertNil(SavedLesson(lesson, now: now).restore(Progress(), cur, now: now))
    }

    func testTestHasTenQuestionsFromLearnedItems() {
        var p = Progress()
        Engine.skip(toLevel: 3, &p, cur, now: now)
        let known = Set(Engine.learned(p, cur).map(\.c))
        for _ in 0..<20 {
            let qs = Engine.buildTest(p, cur, now: now)
            XCTAssertEqual(qs.count, 10)
            XCTAssertEqual(Set(qs.map(\.item.c)).count, 10, "學咗夠多字就唔重複")
            for q in qs {
                XCTAssertTrue(known.contains(q.item.c), "淨係考學過嘅")
                XCTAssertEqual(q.options.count, 3)
                XCTAssertTrue(q.options.contains(q.item))
                if q.kind == .picture { XCTAssertEqual(Set(q.options.map(\.e)).count, 3, "三幅圖要唔同") }
                else { XCTAssertEqual(Set(q.options.map(\.c)).count, 3) }
            }
            XCTAssertTrue(qs.contains { $0.kind == .picture })
            XCTAssertTrue(qs.contains { $0.kind == .listen })
        }
    }

    func testTestWithFewItemsRepeatsAndNeedsThree() {
        var p = Progress()
        for item in cur.items.prefix(2) { Engine.learn(item, &p, now: now) }
        XCTAssertTrue(Engine.buildTest(p, cur, now: now).isEmpty)
        for item in cur.items.prefix(4) { Engine.learn(item, &p, now: now) }
        let qs = Engine.buildTest(p, cur, now: now)
        XCTAssertEqual(qs.count, 10)
        XCTAssertEqual(Set(qs.map(\.item.c)).count, 4)
    }

    func testTestAnswersOnlyDemote() {
        var p = Progress()
        p.cards["人"] = Card(box: 3, due: now + 5 * Engine.day, right: 2, lastSeen: 1)
        Engine.recordTest("人", correct: true, &p, now: now)
        XCTAssertEqual(p.cards["人"]?.box, 3, "答啱唔升級")
        XCTAssertEqual(p.cards["人"]?.due, now + 5 * Engine.day)
        XCTAssertEqual(p.cards["人"]?.right, 3)
        Engine.recordTest("人", correct: false, &p, now: now + 1)
        XCTAssertEqual(p.cards["人"]?.box, 1)
        XCTAssertEqual(p.cards["人"]?.due, now + 1, "答錯即刻要溫")
        XCTAssertEqual(p.cards["人"]?.wrong, 1)
    }

    func testTestRewards() {
        var p = Progress()
        let r1 = Engine.finishTest(score: 10, total: 10, &p)
        XCTAssertEqual(r1.medal, .gold)
        XCTAssertEqual(r1.gems, 15)
        XCTAssertTrue(r1.newBest)
        let r2 = Engine.finishTest(score: 8, total: 10, &p)
        XCTAssertEqual(r2.medal, .silver)
        XCTAssertEqual(r2.gems, 8)
        XCTAssertFalse(r2.newBest)
        XCTAssertEqual(Engine.finishTest(score: 6, total: 10, &p).medal, .bronze)
        XCTAssertNil(Engine.finishTest(score: 5, total: 10, &p).medal)
        XCTAssertEqual(p.test?.taken, 4)
        XCTAssertEqual(p.test?.gems, 15 + 8 + 6 + 5)
        XCTAssertEqual([p.test?.gold, p.test?.silver, p.test?.bronze], [1, 1, 1])
        XCTAssertEqual(p.test?.best, 10)
        // 存檔、同步都要保留
        XCTAssertEqual(Progress.decode(p.encoded())?.test, p.test)
        var other = Progress()
        _ = Engine.finishTest(score: 7, total: 10, &other)
        XCTAssertEqual(Progress.merge(other, p).test, p.test)
        XCTAssertEqual(Progress.merge(p, other).test, p.test)
        XCTAssertEqual(Progress.merge(Progress(), p).test, p.test)
    }

    func testResetKeepsThemeAndStampsTime() {
        var p = Progress()
        p.cards["人"] = Card(box: 1, due: 1)
        p.theme = "block"; p.themeAt = 9
        Engine.reset(&p, now: now)
        XCTAssertTrue(p.cards.isEmpty)
        XCTAssertEqual(p.resetAt, now)
        XCTAssertEqual(p.theme, "block")
    }
}
