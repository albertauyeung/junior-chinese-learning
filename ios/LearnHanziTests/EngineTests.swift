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
        XCTAssertEqual(quizzes.count, 6, "新字考兩次")
        XCTAssertEqual(lesson.startLevel, 0)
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
