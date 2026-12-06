import Foundation
import SwiftUI

/// 成個 app 嘅狀態：學習進度、部機儲存、同雲端同步
@MainActor
final class Store: ObservableObject {
    @Published private(set) var progress: Progress
    @Published private(set) var syncing = false
    @Published private(set) var syncMessage: String?     // 同步出錯嘅訊息
    @Published private(set) var lastSync: Date?

    let curriculum: Curriculum
    let cloud: Cloud
    private let defaults: UserDefaults
    private var syncTask: Task<Void, Never>?
    private var again = false
    private var observers: [Any] = []

    private static let progressKey = "jcl-v1"
    private static let ownerKey = "jcl-uid"      // 部機啲進度上次同邊個帳戶同步過
    private static let lessonKey = "jcl-lesson"  // 上到一半嘅一堂（淨係儲喺部機）

    init(curriculum: Curriculum = .shared, cloud: Cloud, defaults: UserDefaults = .standard, demo: Progress? = nil) {
        self.curriculum = curriculum
        self.cloud = cloud
        self.defaults = defaults
        self.progress = demo ?? Progress.decode(defaults.string(forKey: Self.progressKey)) ?? Progress()
    }

    // MARK: 睇進度

    var learned: [Item] { Engine.learned(progress, curriculum) }
    var currentLevel: Int { Engine.currentLevel(progress, curriculum) }
    var reachedLevel: Int { Engine.reachedLevel(progress, curriculum) }
    var stickerCount: Int { Engine.stickerCount(progress) }

    /// 而家呢關學咗幾多成
    var levelFraction: Double {
        let lv = currentLevel
        guard lv < curriculum.levels.count else { return 1 }
        let items = curriculum.levels[lv].items
        guard !items.isEmpty else { return 1 }
        return Double(items.filter { progress.cards[$0.c] != nil }.count) / Double(items.count)
    }

    // MARK: 改進度（改完即刻儲，再排隊上傳）

    func update(_ change: (inout Progress) -> Void) {
        change(&progress)
        saveLocal()
        queueSync()
    }

    func buildLesson() -> Lesson { Engine.buildLesson(progress, curriculum) }
    func buildTest() -> [TestQuestion] { Engine.buildTest(progress, curriculum) }

    /// 上次未上完嘅一堂；冇或者已經唔啱用就返回 nil
    func unfinishedLesson() -> Lesson? {
        guard let data = defaults.data(forKey: Self.lessonKey),
              let saved = try? JSONDecoder().decode(SavedLesson.self, from: data) else { return nil }
        return saved.restore(progress, curriculum)
    }

    /// 記低上到邊（nil = 上完咗，清走）
    func saveLesson(_ lesson: Lesson?) {
        if let lesson, let data = try? JSONEncoder().encode(SavedLesson(lesson)) {
            defaults.set(data, forKey: Self.lessonKey)
        } else {
            defaults.removeObject(forKey: Self.lessonKey)
        }
    }

    func finish(_ lesson: Lesson) -> Reward {
        var reward: Reward?
        update { reward = Engine.finishLesson(lesson, &$0, curriculum) }
        saveLesson(nil)
        return reward ?? Reward(sticker: "⭐", page: curriculum.bonus, extra: [], fromLevel: 0, levelUp: false,
                                pageDone: false, left: 0, strips: [], duplicate: false)
    }

    private func saveLocal() {
        defaults.set(progress.encoded(), forKey: Self.progressKey)
    }

    // MARK: 同步

    /// 進度有變就等 3 秒先上傳，唔使答一題傳一次
    func queueSync() {
        guard cloud.account != nil else { return }
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    /// 攞雲端 → 同部機夾埋 → 有唔同先寫返上去
    func syncNow() async {
        guard let account = cloud.account else { return }
        if syncing { again = true; return }
        syncing = true
        defer {
            syncing = false
            if again { again = false; queueSync() }
        }
        do {
            let json = try await cloud.fetch(uid: account.uid)
            guard cloud.account == account else { return }
            let remote = Progress.decode(json)
            // 部機啲進度屬於另一個帳戶：唔好夾埋，直接換做呢個帳戶嘅
            let owner = defaults.string(forKey: Self.ownerKey)
            let merged: Progress
            if let owner, owner != account.uid { merged = remote ?? Progress() }
            else { merged = Progress.merge(progress, remote) }
            if merged != progress { progress = merged }
            saveLocal()
            defaults.set(account.uid, forKey: Self.ownerKey)
            if remote != merged { try await cloud.write(uid: account.uid, json: merged.encoded()) }
            lastSync = Date()
            syncMessage = nil
        } catch {
            syncMessage = "同步唔到，有網嗰陣會再試。（\(error.localizedDescription)）"
        }
    }

    func signOut() async {
        await syncNow()
        syncTask?.cancel()
        cloud.signOut()
    }
}
