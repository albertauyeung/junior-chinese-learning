import SwiftUI

/// 遊戲玩完嘅結果：攞到幾多粒鑽石，再玩或者返主頁
struct GameResultView: View {
    @Environment(\.unit) private var u
    let title: String
    let detail: String
    let gems: Int
    let total: Int
    var onAgain: () -> Void
    var onHome: () -> Void
    @State private var shown = false

    var body: some View {
        VStack(spacing: 3 * u) {
            TitleText(text: title, size: 6.5 * u)
            Text(detail)
                .font(.block(4 * u))
                .foregroundStyle(.white)
                .hardShadow()
            HStack(spacing: 1.2 * u) {
                Gem(size: 7 * u)
                Text("+\(gems)")
                    .font(.block(8 * u))
                    .foregroundStyle(Palette.diamond)
                    .hardShadow()
            }
            .scaleEffect(shown ? 1 : 0.2)
            Panel(padding: 2) {
                HStack(spacing: 1 * u) {
                    Text("一共有").font(.block(3 * u)).foregroundStyle(Palette.ink)
                    Gem(size: 3.6 * u)
                    Text("\(total)").font(.block(3.6 * u)).foregroundStyle(Palette.ink)
                }
            }
            HStack(spacing: 2.4 * u) {
                Button {
                    Sound.shared.pop()
                    onAgain()
                } label: { Text("🔁 再玩一次") }
                    .buttonStyle(BlockButtonStyle(color: Color(hex: 0xD9A520), size: 4.4))
                Button {
                    Sound.shared.tap()
                    onHome()
                } label: { Text("返主頁") }
                    .buttonStyle(BlockButtonStyle(color: Palette.grass, size: 4.4))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { Confetti() }
        .onAppear {
            withAnimation(.spring(duration: 0.6, bounce: 0.55).delay(0.15)) { shown = true }
            Sound.shared.levelUp()
            Sound.shared.speak("好叻呀！得到\(gems)粒鑽石！", after: 0.6)
        }
    }
}

// MARK: 聽音打地鼠

/// 聽讀音，打舉住嗰個字嘅地鼠。10 個回合，地鼠隔一陣會走去第二個窿。
struct WhackView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    var onHome: () -> Void
    var demo: String? = nil

    private static let holeCount = 6
    private static let stay: UInt64 = 7_000_000_000      // 地鼠企幾耐先匿返（納秒）

    @State private var targets: [Item] = []
    @State private var round = 0
    @State private var options: [Item] = []
    @State private var holes: [Int: Item] = [:]          // 邊個窿有邊個字嘅地鼠
    @State private var pop = 0                           // 每次地鼠重新出嚟就加一
    @State private var missed = false                    // 今個回合打錯過
    @State private var wrong: Set<Int> = []
    @State private var hit: Int?
    @State private var score = 0
    @State private var gems: Int?
    @State private var game = 0

    private var target: Item? { round < targets.count ? targets[round] : nil }

    var body: some View {
        VStack(spacing: 1.6 * u) {
            TopBar(onHome: {
                Sound.shared.tap()
                Sound.shared.stopSpeaking()
                onHome()
            }) {
                XPBar(fraction: gems != nil ? 1 : Double(round) / Double(max(targets.count, 1)), height: 3 * u)
                    .frame(maxWidth: 80 * u)
            }
            if let gems {
                GameResultView(title: "打完喇！🔨", detail: "一下就打中 \(score) / \(targets.count) 隻",
                               gems: gems, total: Engine.gems(store.progress), onAgain: start, onHome: onHome)
                    .id(game)
            } else if let target {
                HStack(spacing: 2 * u) {
                    Button {
                        Sound.shared.speak(target.say)
                    } label: { Text("🔊") }
                        .buttonStyle(BlockButtonStyle(color: Palette.water, size: 5))
                        .accessibilityLabel("再聽")
                    Text("打邊隻地鼠？")
                        .font(.block(4.2 * u))
                        .foregroundStyle(.white)
                        .hardShadow()
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2 * u), count: 3), spacing: 2 * u) {
                    ForEach(0..<Self.holeCount, id: \.self) { i in
                        MoleHole(item: holes[i],
                                 state: hit == i ? .right : wrong.contains(i) ? .wrong : .idle) { tap(i) }
                    }
                }
                .frame(maxWidth: 96 * u)
                .frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 3 * u)
        .padding(.top, 2 * u)
        .padding(.bottom, WorldBackground.ground * u)
        .onAppear { if targets.isEmpty { start() } }
        .onDisappear { Sound.shared.stopSpeaking() }
        // 冇人打就匿返落去，再喺第二度出嚟
        .task(id: pop) {
            guard pop > 0 else { return }
            try? await Task.sleep(nanoseconds: Self.stay)
            guard !Task.isCancelled, hit == nil, gems == nil else { return }
            withAnimation(.easeIn(duration: 0.2)) { holes = [:] }
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled, hit == nil, gems == nil else { return }
            arrange(speak: false)
        }
    }

    private func start() {
        let items = store.buildTest().map(\.item)
        guard !items.isEmpty else { onHome(); return }
        game += 1
        targets = Array(items.prefix(Engine.whackRounds))
        score = 0
        gems = nil
        round = 0
        beginRound()
    }

    private func beginRound() {
        guard let target else { return }
        options = Engine.quizOptions(for: target, store.progress, store.curriculum, introduced: [])
        missed = false
        arrange(speak: true)
    }

    /// 三隻地鼠喺隨機三個窿出嚟
    private func arrange(speak: Bool) {
        guard let target else { return }
        hit = nil
        wrong = []
        let spots = Array(0..<Self.holeCount).shuffled().prefix(options.count)
        var next: [Int: Item] = [:]
        for (spot, item) in zip(spots, options.shuffled()) { next[spot] = item }
        withAnimation(.spring(duration: 0.35, bounce: 0.45)) { holes = next }
        pop += 1
        if speak { Sound.shared.speak(target.say, after: 0.3) }
    }

    private func tap(_ i: Int) {
        guard hit == nil, gems == nil, let target, let item = holes[i], !wrong.contains(i) else { return }
        if item == target {
            hit = i
            if !missed { score += 1 }
            let first = !missed
            store.update { Engine.recordTest(target.c, correct: first, &$0) }
            Sound.shared.chime(true)
            Sound.shared.speak(Engine.praise.randomElement() ?? "好叻呀！", after: 0.2)
            let r = round, g = game
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                guard r == round, g == game else { return }
                withAnimation(.easeIn(duration: 0.2)) { holes = [:] }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    guard r == round, g == game else { return }
                    if round + 1 < targets.count {
                        round += 1
                        beginRound()
                    } else {
                        finish()
                    }
                }
            }
        } else {
            wrong.insert(i)
            missed = true
            Sound.shared.chime(false)
            Sound.shared.speak("唔係呢隻。" + target.say, after: 0.4)
        }
    }

    private func finish() {
        let n = Engine.whackGems(score: score)
        store.update { Engine.addGems(n, &$0) }
        round = targets.count
        withAnimation(.spring(duration: 0.5)) { gems = n }
    }
}

/// 一個窿：地鼠舉住個字牌由下面彈出嚟
private struct MoleHole: View {
    @Environment(\.unit) private var u
    let item: Item?
    let state: ChoiceState
    var action: () -> Void
    @State private var shakes: CGFloat = 0
    @State private var shown: Item?          // 匿返落去嗰陣仲要畫住個字

    var body: some View {
        let up = item != nil
        Button(action: action) {
            ZStack(alignment: .bottom) {
                // 地鼠 + 字牌
                VStack(spacing: -1.5 * u) {
                    Text(shown?.c ?? "")
                        .font(.learn(((shown?.isWord ?? false) ? 6.4 : 10) * u))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .padding(.horizontal, 1 * u)
                        .frame(width: 22 * u, height: 14 * u)
                        .background(BlockFace(color: state == .right ? Palette.grassTop : state == .wrong ? Color(hex: 0xD98A80) : Palette.card,
                                              gui: state == .idle, border: 3))
                        .zIndex(1)
                    SpriteView(name: "mole").frame(width: 17 * u)
                }
                .offset(y: up ? -3 * u : 34 * u)
                .modifier(Shake(animatableData: shakes))
                // 個窿：前面嗰條泥邊遮住地鼠下半身
                Rectangle()
                    .fill(Color(hex: 0x3B2A1A))
                    .frame(height: 5 * u)
                    .overlay(alignment: .top) { Rectangle().fill(Palette.dirt).frame(height: 1.4 * u) }
                    .overlay(Rectangle().stroke(Palette.outline, lineWidth: 3))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 31 * u, alignment: .bottom)
            .clipped()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // 唔用 disabled：空窿撳落去冇反應就得，唔好變灰
        .allowsHitTesting(up)
        .overlay { if state == .right { Burst() } }
        .onAppear { shown = item }
        .onChange(of: item) { _, new in if let new { shown = new } }
        .onChange(of: state) { _, new in
            if new == .wrong { withAnimation(.linear(duration: 0.45)) { shakes += 1 } }
        }
        .accessibilityLabel(item?.c ?? "空窿")
    }
}

// MARK: 配對

/// 翻牌配對：六個字，每個字一張字牌、一張圖牌，揭兩張，配啱就留低。
struct MatchView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    var onHome: () -> Void
    var demo: String? = nil

    private struct Card: Identifiable, Equatable {
        let id: Int
        let item: Item
        let isChar: Bool
    }

    @State private var cards: [Card] = []
    @State private var faceUp: [Int] = []
    @State private var matched: Set<String> = []
    @State private var misses = 0
    @State private var busy = false
    @State private var gems: Int?
    @State private var game = 0

    var body: some View {
        VStack(spacing: 1.6 * u) {
            TopBar(onHome: {
                Sound.shared.tap()
                Sound.shared.stopSpeaking()
                onHome()
            }) {
                XPBar(fraction: gems != nil ? 1 : Double(matched.count) / Double(max(cards.count / 2, 1)), height: 3 * u)
                    .frame(maxWidth: 80 * u)
            }
            if let gems {
                GameResultView(title: "全部配啱！🃏", detail: misses == 0 ? "一次都冇揭錯！" : "揭錯咗 \(misses) 次",
                               gems: gems, total: Engine.gems(store.progress), onAgain: start, onHome: onHome)
                    .id(game)
            } else {
                Text("搵出個字同佢幅圖")
                    .font(.block(3.6 * u))
                    .foregroundStyle(.white)
                    .hardShadow()
                GeometryReader { geo in
                    // 打橫 4 × 3，打直 3 × 4
                    let cols = geo.size.width > geo.size.height ? 4 : 3
                    let rows = max(1, Int((Double(cards.count) / Double(cols)).rounded(.up)))
                    let gap = 1.6 * u
                    let h = min(34 * u, (geo.size.height - gap * CGFloat(rows - 1)) / CGFloat(rows))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: cols), spacing: gap) {
                        ForEach(cards) { card in
                            cardView(card, height: h)
                        }
                    }
                    .frame(maxWidth: 100 * u)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .padding(.horizontal, 3 * u)
        .padding(.top, 2 * u)
        .padding(.bottom, WorldBackground.ground * u)
        .onAppear { if cards.isEmpty { start() } }
        .onDisappear { Sound.shared.stopSpeaking() }
    }

    private func cardView(_ card: Card, height: CGFloat) -> some View {
        let done = matched.contains(card.item.c)
        let up = done || faceUp.contains(card.id)
        return Button {
            flip(card)
        } label: {
            ZStack {
                if up {
                    BlockFace(color: done ? Palette.grassTop : Palette.card, gui: !done)
                    if card.isChar {
                        Text(card.item.c)
                            .font(.learn(min(height * 0.5, (card.item.isWord ? 8 : 13) * u)))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                            .padding(.horizontal, 1 * u)
                    } else {
                        Text(card.item.e).font(.system(size: min(height * 0.5, 11 * u)))
                    }
                } else {
                    BlockFace(color: Palette.plank)
                    Text("?")
                        .font(.block(min(height * 0.4, 8 * u)))
                        .foregroundStyle(.white.opacity(0.85))
                        .hardShadow()
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
        }
        .buttonStyle(.plain)
        .scaleEffect(up && !done ? 1.04 : 1)
        .animation(.spring(duration: 0.25, bounce: 0.5), value: up)
        .accessibilityLabel(up ? (card.isChar ? card.item.c : card.item.e) : "未揭嘅牌")
    }

    private func start() {
        let items = Engine.matchItems(store.progress, store.curriculum)
        guard items.count >= 2 else { onHome(); return }
        game += 1
        var deck: [Card] = []
        for (n, item) in items.enumerated() {
            deck.append(Card(id: n * 2, item: item, isChar: true))
            deck.append(Card(id: n * 2 + 1, item: item, isChar: false))
        }
        cards = deck.shuffled()
        faceUp = demo == "match" ? Array(cards.prefix(2).map(\.id)) : []
        matched = []
        misses = 0
        busy = false
        gems = nil
    }

    private func flip(_ card: Card) {
        guard !busy, gems == nil, !matched.contains(card.item.c), !faceUp.contains(card.id) else { return }
        if faceUp.count >= 2 { faceUp = [] }
        faceUp.append(card.id)
        Sound.shared.tap()
        // 揭字牌就讀個字出嚟
        if card.isChar { Sound.shared.speak(card.item.c) }
        guard faceUp.count == 2, let first = cards.first(where: { $0.id == faceUp[0] }) else { return }
        let g = game
        if first.item == card.item {
            matched.insert(card.item.c)
            faceUp = []
            Sound.shared.chime(true)
            Sound.shared.speak(card.item.say, after: 0.3)
            if matched.count * 2 == cards.count {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    guard g == game else { return }
                    finish()
                }
            }
        } else {
            misses += 1
            busy = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                guard g == game else { return }
                faceUp = []
                busy = false
            }
        }
    }

    private func finish() {
        let n = Engine.matchGems(misses: misses)
        store.update { Engine.addGems(n, &$0) }
        withAnimation(.spring(duration: 0.5)) { gems = n }
    }
}
