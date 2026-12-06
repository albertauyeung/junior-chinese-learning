import SwiftUI

/// 小測驗：由學過嘅字同詞語抽 10 條題，每條一次機會，做完攞鑽石同獎牌。可以玩完再玩。
struct TestView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    var onHome: () -> Void
    var demo: String? = nil          // 截圖用：直接跳去某個畫面

    @State private var questions: [TestQuestion] = []
    @State private var index = 0
    @State private var answers: [Bool] = []
    @State private var missed: [Item] = []
    @State private var result: TestResult?
    @State private var round = 0      // 再玩一次就加一，等畫面重新開始

    var body: some View {
        VStack(spacing: 1.6 * u) {
            TopBar(onHome: {
                Sound.shared.tap()
                Sound.shared.stopSpeaking()
                onHome()
            }) {
                ScoreRow(total: max(questions.count, Engine.testSize), answers: answers, current: result == nil ? index : nil)
            }
            ZStack {
                if let result {
                    TestResultView(result: result, missed: missed, onAgain: start, onHome: onHome)
                        .id("result-\(round)")
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else if index < questions.count {
                    TestQuestionView(question: questions[index], number: index + 1, total: questions.count, onAnswer: answer, onNext: next)
                        .id("q-\(round)-\(index)")
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 3 * u)
        .padding(.top, 2 * u)
        .padding(.bottom, WorldBackground.ground * u)
        .onAppear { if questions.isEmpty { start() } }
        .onDisappear { Sound.shared.stopSpeaking() }
    }

    private func start() {
        var qs = store.buildTest()
        var startAt = 0
        // 截圖用嘅捷徑
        if demo == "testpic" {
            startAt = qs.firstIndex { $0.kind == .picture } ?? 0
        }
        round += 1
        questions = qs
        answers = Array(repeating: true, count: startAt)
        missed = []
        withAnimation(.spring(duration: 0.4)) {
            result = nil
            index = startAt
        }
        if qs.isEmpty { onHome() }
        if demo == "testresult" {
            qs = Array(qs)
            answers = qs.indices.map { $0 != 3 && $0 != 7 }
            missed = [3, 7].compactMap { $0 < qs.count ? qs[$0].item : nil }
            index = qs.count
            finish()
        }
    }

    private func answer(_ correct: Bool) {
        guard index < questions.count, answers.count == index else { return }
        let item = questions[index].item
        answers.append(correct)
        if !correct, !missed.contains(item) { missed.append(item) }
        store.update { Engine.recordTest(item.c, correct: correct, &$0) }
    }

    private func next() {
        guard result == nil else { return }
        if index + 1 < questions.count {
            withAnimation(.spring(duration: 0.4)) { index += 1 }
        } else {
            finish()
        }
    }

    private func finish() {
        var r: TestResult?
        store.update { r = Engine.finishTest(score: answers.filter { $0 }.count, total: questions.count, &$0) }
        withAnimation(.spring(duration: 0.5)) { result = r }
    }
}

/// 頂部一排 10 格：答啱係鑽石，答錯係交叉，而家呢條有框
private struct ScoreRow: View {
    @Environment(\.unit) private var u
    let total: Int
    let answers: [Bool]
    let current: Int?

    var body: some View {
        HStack(spacing: 0.6 * u) {
            ForEach(0..<total, id: \.self) { i in
                ZStack {
                    BlockFace(color: i == current ? Palette.gold : Color(hex: 0x2B2B2B), border: 3)
                    if i < answers.count {
                        if answers[i] {
                            Gem(size: 2.6 * u)
                        } else {
                            Text("✕").font(.block(2.6 * u)).foregroundStyle(Color(hex: 0xFF8A80))
                        }
                    }
                }
                // 直向畫面窄，格仔要識縮
                .aspectRatio(1, contentMode: .fit)
                .frame(minWidth: 3 * u, maxWidth: 5.2 * u)
            }
        }
        .accessibilityLabel("第 \((current ?? total - 1) + 1) 條，共 \(total) 條")
    }
}

// MARK: 一條題

private struct TestQuestionView: View {
    @Environment(\.unit) private var u
    let question: TestQuestion
    let number: Int
    let total: Int
    var onAnswer: (Bool) -> Void
    var onNext: () -> Void

    @State private var picked: Item?

    private var item: Item { question.item }

    var body: some View {
        VStack(spacing: 3 * u) {
            Badge(text: "第 \(number) 題")
            if question.kind == .listen {
                HStack(spacing: 2 * u) {
                    Button {
                        Sound.shared.speak(item.say)
                    } label: { Text("🔊") }
                        .buttonStyle(BlockButtonStyle(color: Palette.water, size: 5))
                        .accessibilityLabel("再聽")
                    Text("邊個係呢個\(item.isWord ? "詞語" : "字")？")
                        .font(.block(4.2 * u))
                        .foregroundStyle(.white)
                        .hardShadow()
                }
            } else {
                // 睇字揀圖：唔讀出嚟，要自己認
                HStack(spacing: 2.4 * u) {
                    Text(item.c)
                        .font(.learn((item.isWord ? 11 : 15) * u))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.horizontal, 3 * u)
                        .frame(minWidth: 20 * u, minHeight: 20 * u)
                        .background(BlockFace(color: Palette.card, gui: true))
                    Text("係邊幅圖？")
                        .font(.block(4.2 * u))
                        .foregroundStyle(.white)
                        .hardShadow()
                }
            }
            HStack(spacing: 3 * u) {
                ForEach(question.options) { o in
                    ChoiceTile(state: state(o), celebrate: picked == item) {
                        pick(o)
                    } label: {
                        if question.kind == .listen {
                            Text(o.c)
                                .font(.learn((o.isWord ? 11 : 18) * u))
                                .foregroundStyle(Palette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.4)
                                .padding(.horizontal, 1.5 * u)
                        } else {
                            Text(o.e).font(.system(size: 13 * u))
                        }
                    }
                }
            }
            .frame(maxWidth: 110 * u)
        }
        .onAppear {
            if question.kind == .listen { Sound.shared.speak(item.say, after: 0.35) }
        }
    }

    /// 揀咗之後：啱嗰個變綠；揀錯嗰個變紅
    private func state(_ o: Item) -> ChoiceState {
        guard let picked else { return .idle }
        if o == item { return .right }
        return o == picked ? .wrong : .idle
    }

    private func pick(_ o: Item) {
        guard picked == nil else { return }
        picked = o
        let correct = o == item
        onAnswer(correct)
        Sound.shared.chime(correct)
        if correct {
            Sound.shared.speak(Engine.praise.randomElement() ?? "好叻呀！", after: 0.2)
        } else {
            // 答錯：讀一次正確答案，等佢記住
            Sound.shared.speak("係呢個。" + item.say, after: 0.4)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (correct ? 1.3 : 2.8), execute: onNext)
    }
}

// MARK: 結果同獎勵

private struct TestResultView: View {
    @Environment(\.unit) private var u
    let result: TestResult
    let missed: [Item]
    var onAgain: () -> Void
    var onHome: () -> Void

    @State private var shown = false
    @State private var counted = 0

    private var title: String {
        switch result.medal {
        case .gold: return "滿分！太叻喇！"
        case .silver: return "好叻呀！"
        case .bronze: return "做得好！"
        case nil: return "加油！再試多次！"
        }
    }

    private var speech: String {
        var s = "你答啱咗\(result.score)條！"
        switch result.medal {
        case .gold: s += "全部答啱，攞到金牌！"
        case .silver: s += "攞到銀牌！"
        case .bronze: s += "攞到銅牌！"
        case nil: s += "再玩一次，一定得！"
        }
        return s + "得到\(result.gems)粒鑽石！"
    }

    var body: some View {
        VStack(spacing: 2 * u) {
            ScrollView {
                VStack(spacing: 2 * u) {
                    TitleText(text: title, size: 6.5 * u)
                    HStack(spacing: 3 * u) {
                        Text(result.medal?.emoji ?? "💪")
                            .font(.system(size: 17 * u))
                            .scaleEffect(shown ? 1 : 0.1)
                            .rotationEffect(.degrees(shown ? 0 : -40))
                        VStack(alignment: .leading, spacing: 1 * u) {
                            Text("答啱 \(result.score) / \(result.total)")
                                .font(.block(5 * u))
                                .foregroundStyle(.white)
                                .hardShadow()
                            HStack(spacing: 1 * u) {
                                Gem(size: 4.4 * u)
                                Text("+\(counted)")
                                    .font(.block(5 * u))
                                    .foregroundStyle(Palette.diamond)
                                    .hardShadow()
                                    .contentTransition(.numericText())
                                if result.medal == .gold {
                                    Text("滿分多 5 粒！").font(.block(2.6 * u)).foregroundStyle(.white).hardShadow()
                                }
                            }
                            if result.newBest && result.stats.taken > 1 {
                                Badge(text: "新紀錄！")
                            }
                        }
                    }
                    // 獎品櫃：累積嘅獎牌同鑽石
                    Panel(padding: 2) {
                        HStack(spacing: 3 * u) {
                            trophy("🥇", result.stats.gold, new: result.medal == .gold)
                            trophy("🥈", result.stats.silver, new: result.medal == .silver)
                            trophy("🥉", result.stats.bronze, new: result.medal == .bronze)
                            HStack(spacing: 0.8 * u) {
                                Gem(size: 4 * u)
                                Text("\(result.stats.gems)").font(.block(3.6 * u)).foregroundStyle(Palette.ink)
                            }
                        }
                    }
                    if !missed.isEmpty {
                        // 答錯嘅字：撳一下再聽，之後上堂會再溫
                        Text("呢啲字再睇多次（撳一下聽讀音）")
                            .font(.block(2.8 * u))
                            .foregroundStyle(.white)
                            .hardShadow()
                        HStack(spacing: 1.5 * u) {
                            ForEach(missed.prefix(6)) { item in
                                Button {
                                    Sound.shared.speak(item.say)
                                } label: {
                                    VStack(spacing: 0) {
                                        Text(item.c)
                                            .font(.learn((item.isWord ? 5 : 7) * u))
                                            .foregroundStyle(Palette.ink)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.5)
                                        Text(item.e).font(.system(size: 3.4 * u))
                                    }
                                    .frame(width: 13 * u, height: 14 * u)
                                    .background(BlockFace(color: Palette.card, gui: true))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 1 * u)
            }
            .scrollBounceBehavior(.basedOnSize)
            // 兩個掣唔跟住捲，幾時都撳到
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
            .padding(.bottom, 1 * u)
        }
        .overlay { if result.medal != nil { Confetti() } }
        .onAppear {
            withAnimation(.spring(duration: 0.7, bounce: 0.55).delay(0.15)) { shown = true }
            withAnimation(.easeOut(duration: 0.9).delay(0.5)) { counted = result.gems }
            if result.medal == .gold { Sound.shared.levelUp() } else { Sound.shared.chime(result.medal != nil) }
            Sound.shared.speak(speech, after: 0.6)
        }
    }

    private func trophy(_ emoji: String, _ count: Int, new: Bool) -> some View {
        HStack(spacing: 0.6 * u) {
            Text(emoji).font(.system(size: 4.6 * u))
            Text("×\(count)").font(.block(3.6 * u)).foregroundStyle(Palette.ink)
        }
        .scaleEffect(new && shown ? 1.18 : 1)
        .animation(.spring(duration: 0.5, bounce: 0.6).delay(0.9), value: shown)
    }
}
