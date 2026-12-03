import SwiftUI

/// 區段標題（「第 1 關：身體同大自然　3 / 32」）
struct SectionHead: View {
    @Environment(\.unit) private var u
    var title: String
    var detail: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.block(3.4 * u))
            Spacer()
            Text(detail).font(.block(2.6 * u)).opacity(0.9)
        }
        .foregroundStyle(.white)
        .hardShadow()
        .padding(.top, 2 * u)
    }
}

// MARK: 我識嘅字

struct WordsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    var onHome: () -> Void

    var body: some View {
        let cur = store.curriculum
        let top = min(store.reachedLevel, cur.levels.count - 1)
        let read = cur.sentences.filter { (store.progress.read[$0.t] ?? 0) > 0 }
        VStack(spacing: 1.5 * u) {
            TopBar(onHome: onHome) { TitleText(text: "我識嘅字", size: 5 * u) }
            if store.learned.isEmpty {
                Spacer()
                Panel { Text("未有字。撳「開始學字」學第一個字啦！").font(.block(3 * u)).foregroundStyle(Palette.ink) }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1.5 * u) {
                        ForEach(0...top, id: \.self) { lv in
                            let items = cur.levels[lv].items
                            let n = items.filter { store.progress.cards[$0.c] != nil }.count
                            SectionHead(title: "第 \(lv + 1) 關：\(cur.levels[lv].name)", detail: "\(n) / \(items.count)")
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 17 * u), spacing: 1.5 * u)], spacing: 1.5 * u) {
                                ForEach(items) { item in
                                    WordTile(item: item, card: store.progress.cards[item.c])
                                }
                            }
                        }
                        let left = cur.levels.count - top - 1
                        if left > 0 {
                            Text("仲有 \(left) 關等緊你！🚀")
                                .font(.block(3 * u)).foregroundStyle(.white).hardShadow()
                                .frame(maxWidth: .infinity).padding(.top, 2 * u)
                        }
                        if !read.isEmpty {
                            SectionHead(title: "我識讀嘅句子", detail: "\(read.count) / \(cur.sentences.count)")
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44 * u), spacing: 1.5 * u)], spacing: 1.5 * u) {
                                ForEach(read) { s in
                                    Button {
                                        Sound.shared.speak(s.t)
                                    } label: {
                                        HStack {
                                            Text(s.t).font(.learn(5 * u)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.5)
                                            Spacer(minLength: 1 * u)
                                            Text(s.e).font(.system(size: 5 * u))
                                        }
                                        .padding(2 * u)
                                        .background(BlockFace(color: Palette.card, gui: true))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.bottom, 2 * u)
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.horizontal, 3 * u)
        .padding(.top, 2 * u)
        .padding(.bottom, WorldBackground.ground * u)
    }
}

/// 一格字：學咗嘅有鑽石（越熟越多），未學嘅鎖住
private struct WordTile: View {
    @Environment(\.unit) private var u
    let item: Item
    let card: Card?
    @State private var bump = false

    var body: some View {
        if let card {
            Button {
                Sound.shared.speak(item.say)
                bump.toggle()
            } label: {
                VStack(spacing: 0.4 * u) {
                    HStack(spacing: 0.5 * u) {
                        ForEach(0..<(card.box >= 4 ? 3 : card.box >= 2 ? 2 : 1), id: \.self) { _ in Gem(size: 2.4 * u) }
                    }
                    .frame(height: 2.4 * u)
                    Text(item.c)
                        .font(.learn((item.isWord ? 5.6 : 8) * u))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                    Text(item.e).font(.system(size: 3.6 * u))
                }
                .padding(.vertical, 1.4 * u)
                .padding(.horizontal, 0.8 * u)
                .frame(maxWidth: .infinity)
                .frame(height: 20 * u)
                .background(BlockFace(color: Palette.card, gui: true))
            }
            .buttonStyle(.plain)
            .scaleEffect(bump ? 1.05 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.6), value: bump)
        } else {
            Text("?")
                .font(.block(7 * u))
                .foregroundStyle(.white.opacity(0.7))
                .hardShadow()
                .frame(maxWidth: .infinity)
                .frame(height: 20 * u)
                .background(BlockFace(color: Palette.stone))
                .accessibilityLabel("未學")
        }
    }
}

// MARK: 貼紙簿

/// 一格貼紙：未有就係剪影；有多過一張就顯示數量
struct StickerSlot: View {
    var emoji: String
    var count: Int
    var size: CGFloat

    var body: some View {
        ZStack {
            BlockFace(color: count > 0 ? Palette.card : Color(hex: 0x9A9A9A), gui: count > 0, border: 3)
            if count > 0 {
                Text(emoji).font(.system(size: size * 0.58))
            } else {
                // 剪影：將 emoji 乘做全黑
                Text(emoji).font(.system(size: size * 0.58)).colorMultiply(.black).opacity(0.28)
            }
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if count > 1 {
                Text("×\(count)")
                    .font(.block(size * 0.2))
                    .foregroundStyle(.white)
                    .padding(.horizontal, size * 0.06)
                    .background(Palette.outline)
                    .offset(x: 2, y: 2)
            }
        }
        .accessibilityLabel(count > 0 ? emoji : "未有")
    }
}

struct StickersView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    var onHome: () -> Void

    var body: some View {
        let cur = store.curriculum
        let p = store.progress
        // 顯示到而家呢一關嘅頁，之後嘅頁鎖住
        let top = min(store.reachedLevel, cur.pages.count - 1)
        let legacy = Dictionary(grouping: p.stickers, by: { $0 }).mapValues(\.count).sorted { $0.key < $1.key }
        VStack(spacing: 1.5 * u) {
            TopBar(onHome: onHome) { TitleText(text: "貼紙簿", size: 5 * u) }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1.5 * u) {
                        ForEach(0...max(top, 0), id: \.self) { lv in
                            page("第 \(lv + 1) 關 · \(cur.pages[lv].name)", cur.pages[lv], p).id(lv)
                        }
                        let left = cur.pages.count - 1 - top
                        if left > 0 {
                            Text("🔒 過關就有新一頁！仲有 \(left) 頁")
                                .font(.block(3 * u)).foregroundStyle(.white).hardShadow()
                                .frame(maxWidth: .infinity).padding(.vertical, 2 * u)
                        }
                        if cur.bonus.s.contains(where: { (p.album[$0] ?? 0) > 0 }) {
                            page("🎁 \(cur.bonus.name)", cur.bonus, p)
                        }
                        if !legacy.isEmpty {
                            SectionHead(title: "舊貼紙", detail: "")
                            grid { ForEach(legacy, id: \.key) { StickerSlot(emoji: $0.key, count: $0.value, size: 13 * u) } }
                        }
                    }
                    .padding(.bottom, 2 * u)
                }
                .scrollIndicators(.hidden)
                .onAppear { if top > 0 { proxy.scrollTo(top, anchor: .top) } }
            }
        }
        .padding(.horizontal, 3 * u)
        .padding(.top, 2 * u)
        .padding(.bottom, WorldBackground.ground * u)
    }

    @ViewBuilder
    private func page(_ title: String, _ page: StickerPage, _ p: Progress) -> some View {
        let got = page.s.count - Engine.missing(page, p).count
        VStack(alignment: .leading, spacing: 1.5 * u) {
            SectionHead(title: title, detail: got == page.s.count ? "貼滿咗！🎉" : "\(got) / \(page.s.count)")
            grid { ForEach(page.s, id: \.self) { StickerSlot(emoji: $0, count: p.album[$0] ?? 0, size: 13 * u) } }
        }
    }

    private func grid<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 13 * u), spacing: 1.5 * u)], alignment: .leading, spacing: 1.5 * u, content: content)
    }
}
