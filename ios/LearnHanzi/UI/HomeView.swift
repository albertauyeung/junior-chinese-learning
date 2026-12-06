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
        let hint = resume ? "上次未上完，繼續啦！"
            : due > 0 ? "今日有 \(due) 個字要溫"
            : lv >= total ? "全部學晒，溫吓書啦！"
            : Engine.newLeftToday(store.progress) == 0 ? "今日學夠新字喇，溫吓書啦！"
            : "學新字啦！"

        VStack(spacing: 2.6 * u) {
            Spacer(minLength: 0)
            VStack(spacing: 1 * u) {
                TitleText(text: "學字樂園", size: 10 * u)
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
                }
            }
            .frame(maxWidth: 70 * u)

            VStack(spacing: 2.4 * u) {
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

                Button {
                    Sound.shared.pop()
                    go(.test)
                } label: {
                    HStack(spacing: 1.6 * u) {
                        Text("🏆 小測驗")
                        if learned.count < Engine.testMinimum {
                            Text("學多幾個字先玩得").font(.block(2.2 * u)).opacity(0.9)
                        } else {
                            HStack(spacing: 0.6 * u) {
                                Gem(size: 2.8 * u)
                                Text("\(store.progress.test?.gems ?? 0)").font(.block(2.8 * u))
                            }
                        }
                    }
                }
                .buttonStyle(BlockButtonStyle(color: Color(hex: 0xD9A520), size: 4.2, wide: true))
                .disabled(learned.count < Engine.testMinimum)

                HStack(spacing: 2.4 * u) {
                    Button {
                        Sound.shared.tap()
                        go(.words)
                    } label: {
                        VStack(spacing: 0.4 * u) {
                            Text("📖 我識嘅字")
                            Text(learned.isEmpty ? "未有" : "\(learned.count - words) 個字" + (words > 0 ? " · \(words) 個詞語" : ""))
                                .font(.block(2.2 * u))
                                .opacity(0.9)
                        }
                    }
                    .buttonStyle(BlockButtonStyle(color: Palette.plank, size: 3.8, wide: true))

                    Button {
                        Sound.shared.tap()
                        go(.stickers)
                    } label: {
                        VStack(spacing: 0.4 * u) {
                            Text("⭐ 貼紙簿")
                            Text("\(store.stickerCount) 張貼紙")
                                .font(.block(2.2 * u))
                                .opacity(0.9)
                        }
                    }
                    .buttonStyle(BlockButtonStyle(color: Palette.amethyst, size: 3.8, wide: true))
                }
            }
            .frame(maxWidth: 70 * u)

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
