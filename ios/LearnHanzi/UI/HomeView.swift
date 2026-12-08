import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    var go: (Screen) -> Void

    @State private var bob = false
    @State private var holding = false
    @State private var showHint = false

    var body: some View {
        let lv = store.currentLevel
        let total = store.curriculum.levels.count
        let learned = store.learned
        let words = learned.filter(\.isWord).count
        let due = learned.filter { (store.progress.cards[$0.c]?.due ?? 0) <= Engine.nowMs() }.count
        let resume = store.unfinishedLesson() != nil
        let canPlay = learned.count >= Engine.testMinimum
        let open = Library.stories.filter { Engine.unlocked($0, store.progress, store.curriculum) }
        let books = open.count
        let newBooks = open.filter { (store.progress.books[$0.id] ?? 0) == 0 }.count
        let hint = resume ? "上次未上完，繼續啦！"
            : due > 0 ? "今日有 \(due) 個字要溫"
            : lv >= total ? "全部學晒，溫吓書啦！"
            : Engine.newLeftToday(store.progress) == 0 ? "今日學夠新字喇，溫吓書啦！"
            : "學新字啦！"

        VStack(spacing: 2.2 * u) {
            Spacer(minLength: 0)
            VStack(spacing: 1 * u) {
                TitleText(text: "學字樂園", size: 9 * u)
                Text("一齊嚟學中文字！")
                    .font(.block(3.4 * u))
                    .foregroundStyle(.white)
                    .hardShadow()
            }

            // 而家第幾關 + 經驗值
            Panel(padding: 2.2) {
                HStack(spacing: 2 * u) {
                    Text("\(min(lv + 1, total))")
                        .font(.block(5 * u))
                        .foregroundStyle(.white)
                        .hardShadow()
                        .frame(width: 8 * u, height: 8 * u)
                        .background(BlockFace(color: Palette.leaf))
                    VStack(alignment: .leading, spacing: 1 * u) {
                        Text(lv < total ? "第 \(lv + 1) 關 · \(store.curriculum.levels[lv].name)" : "全部過晒關 🏆")
                            .font(.block(3.2 * u))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        XPBar(fraction: store.levelFraction, height: 2.6 * u)
                    }
                    // 鑽石：小測驗、遊戲、故事書攞到嘅
                    VStack(spacing: 0.4 * u) {
                        Gem(size: 4 * u)
                        Text("\(Engine.gems(store.progress))")
                            .font(.block(2.8 * u))
                            .foregroundStyle(Palette.ink)
                    }
                    .frame(minWidth: 8 * u)
                    .accessibilityLabel("\(Engine.gems(store.progress)) 粒鑽石")
                }
            }
            .frame(maxWidth: 76 * u)

            VStack(spacing: 2 * u) {
                Button {
                    Sound.shared.pop()
                    go(.lesson)
                } label: {
                    VStack(spacing: 0.6 * u) {
                        Text(resume ? "▶ 繼續學字" : "▶ 開始學字")
                        if !learned.isEmpty || resume {
                            Text(hint)
                                .font(.block(2.4 * u))
                                .opacity(0.9)
                        }
                    }
                }
                .buttonStyle(BlockButtonStyle(color: Palette.grass, size: 6, wide: true))
                .offset(y: bob ? -0.8 * u : 0)

                // 遊戲：學咗幾個字先玩得
                HStack(spacing: 2 * u) {
                    tile("🏆", "小測驗", canPlay ? "10 條題" : "學多幾個字先", color: Color(hex: 0xD9A520), to: .test, enabled: canPlay)
                    tile("🔨", "打地鼠", canPlay ? "聽音打字" : nil, color: Color(hex: 0xC7772E), to: .whack, enabled: canPlay)
                    tile("🃏", "配對", canPlay ? "字配圖" : nil, color: Color(hex: 0x2E9C8F), to: .match, enabled: canPlay)
                }
                HStack(spacing: 2 * u) {
                    tile("📖", "我識嘅字", learned.isEmpty ? "未有" : "\(learned.count - words) 字 · \(words) 詞", color: Palette.plank, to: .words)
                    tile("📚", "故事書", books > 0 ? (newBooks > 0 ? "\(newBooks) 本新書！" : "\(books) 本") : "過第 \(Library.stories.first?.lv ?? 1) 關就有", color: Palette.water, to: .stories)
                    tile("⭐", "貼紙簿", "\(store.stickerCount) 張", color: Palette.amethyst, to: .stickers)
                }
            }
            .frame(maxWidth: 76 * u)

            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4 * u)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) { parentButton }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { bob = true }
        }
    }

    /// 主頁嘅一格入口：上面圖示，下面名同一行細字
    private func tile(_ icon: String, _ title: String, _ sub: String?, color: Color, to screen: Screen, enabled: Bool = true) -> some View {
        Button {
            Sound.shared.tap()
            go(screen)
        } label: {
            VStack(spacing: 0.3 * u) {
                Text(icon).font(.system(size: 4.6 * u))
                Text(title).lineLimit(1).minimumScaleFactor(0.6)
                Text(sub ?? " ")
                    .font(.block(2.1 * u))
                    .opacity(0.9)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .buttonStyle(BlockButtonStyle(color: color, size: 3.2, wide: true))
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
    }

    /// 家長設定：長按 1.5 秒先入到，小朋友唔會誤撳
    private var parentButton: some View {
        VStack(alignment: .trailing, spacing: 1 * u) {
            if showHint {
                Text("家長請長按 ⚙️")
                    .font(.block(2.4 * u))
                    .foregroundStyle(Palette.ink)
                    .padding(1.4 * u)
                    .background(BlockFace(color: Palette.card, gui: true))
                    .transition(.opacity)
            }
            Text("⚙️")
                .font(.system(size: 4.4 * u))
                .frame(width: 9 * u, height: 9 * u)
                .background(BlockFace(color: Palette.stone, pressed: holding))
                .overlay(alignment: .bottom) {
                    // 長按進度
                    Rectangle()
                        .fill(Palette.xp)
                        .frame(width: holding ? 9 * u - 8 : 0, height: 0.9 * u)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                        .animation(holding ? .linear(duration: 1.5) : .easeOut(duration: 0.15), value: holding)
                }
                .onLongPressGesture(minimumDuration: 1.5, maximumDistance: 60) {
                    holding = false
                    Sound.shared.pop()
                    go(.parent)
                } onPressingChanged: { pressing in
                    if !pressing && holding {
                        // 撳得太快：提示要長按
                        withAnimation { showHint = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { showHint = false } }
                    }
                    holding = pressing
                }
                .accessibilityLabel("家長設定（長按）")
        }
        .padding(3 * u)
    }
}
