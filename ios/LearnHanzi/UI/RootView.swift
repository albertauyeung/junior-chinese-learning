import SwiftUI

enum Screen: String { case home, lesson, test, whack, match, stories, words, stickers, parent }

struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var cloud: Cloud
    @Environment(\.scenePhase) private var phase
    @State private var screen: Screen = AppConfig.demoScreen

    /// 登入咗先過到閘（示範模式除外）
    private var unlocked: Bool { AppConfig.demo != nil && AppConfig.demo != "gate" || cloud.account != nil }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                WorldBackground()
                Group {
                    if !unlocked {
                        GateView().transition(.opacity)
                    } else {
                        switch screen {
                        case .home: HomeView(go: go).transition(.opacity)
                        case .lesson: LessonView(onHome: home, demo: AppConfig.demo).transition(.opacity)
                        case .test: TestView(onHome: home, demo: AppConfig.demo).transition(.opacity)
                        case .whack: WhackView(onHome: home, demo: AppConfig.demo).transition(.opacity)
                        case .match: MatchView(onHome: home, demo: AppConfig.demo).transition(.opacity)
                        case .stories: StoriesView(onHome: home, demo: AppConfig.demo).transition(.opacity)
                        case .words: WordsView(onHome: home).transition(.opacity)
                        case .stickers: StickersView(onHome: home).transition(.opacity)
                        case .parent: ParentView(onHome: home).transition(.opacity)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .environment(\.unit, min(geo.size.width, geo.size.height) / 100 * (geo.size.width < geo.size.height ? 1.25 : 1))
        }
        .preferredColorScheme(.light)
        .onAppear {
            // 截圖用：打橫
            if AppConfig.landscape {
                let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
                scene?.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        // 登入咗、或者返嚟個 app：攞最新進度
        .onChange(of: cloud.account) { _, account in
            if account != nil { Task { await store.syncNow() } } else { screen = .home }
        }
        .onChange(of: phase) { _, new in
            if new == .active || new == .background { Task { await store.syncNow() } }
        }
    }

    private func go(_ s: Screen) {
        withAnimation(.easeInOut(duration: 0.2)) { screen = s }
    }

    private func home() {
        Sound.shared.tap()
        go(.home)
    }
}

/// 開 app 嘅參數。`-demo <畫面>` 係俾自動截圖用：唔使登入，用示範進度。
enum AppConfig {
    static let demo: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-demo"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }()

    static let landscape = ProcessInfo.processInfo.arguments.contains("-landscape")

    static var demoScreen: Screen {
        switch demo {
        case "intro", "quiz", "picture", "sentence", "reward": return .lesson
        case "testpic", "testresult": return .test
        case "story", "storyend": return .stories
        case let s?: return Screen(rawValue: s) ?? .home
        case nil: return .home
        }
    }

    /// 示範進度：學到第 3 關中間
    static func demoProgress(_ cur: Curriculum) -> Progress {
        var p = Progress()
        let now = Engine.nowMs()
        Engine.skip(toLevel: 2, &p, cur, now: now)
        for (i, item) in cur.items.filter({ $0.lv == 2 }).prefix(9).enumerated() {
            p.cards[item.c] = Card(box: i % 6, due: now + (i % 3 == 0 ? -1 : Engine.day), right: i, wrong: i % 2, added: now - 3 * Engine.day, lastSeen: now - 2 * 60 * 60 * 1000)
        }
        for s in cur.pages[2].s.prefix(7) { p.album[s] = 1 }
        for s in cur.sentences.prefix(3) { p.read[s.t] = 1 }
        p.sessions = 41
        var t = TestStats()
        t.taken = 6; t.gems = 47; t.gold = 1; t.silver = 3; t.bronze = 1; t.best = 10
        p.test = t
        return p
    }
}
