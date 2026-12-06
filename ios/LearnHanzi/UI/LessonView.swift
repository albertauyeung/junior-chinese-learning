import SwiftUI

/// 上一堂：介紹新字 → 揀字遊戲 → 讀句子 → 攞貼紙
struct LessonView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    var onHome: () -> Void
    var demo: String? = nil          // 截圖用：直接跳去某一步

    @State private var lesson: Lesson?
    @State private var reward: Reward?

    var body: some View {
        VStack(spacing: 2 * u) {
            TopBar(onHome: {
                Sound.shared.tap()
                Sound.shared.stopSpeaking()
                onHome()
            }) {
                XPBar(fraction: reward != nil ? 1 : (lesson?.fraction ?? 0), height: 3 * u)
                    .frame(maxWidth: 80 * u)
            }
            ZStack {
                if let reward {
                    RewardView(reward: reward, onHome: onHome)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else if let lesson, let step = lesson.current {
                    stepView(step, lesson)
                        .id(lesson.i)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 3 * u)
        .padding(.top, 2 * u)
        .padding(.bottom, WorldBackground.ground * u)
        .onAppear(perform: start)
        .onDisappear { Sound.shared.stopSpeaking() }
    }

    @ViewBuilder
    private func stepView(_ step: Step, _ lesson: Lesson) -> some View {
        switch step {
        case .intro(let item):
            IntroStep(item: item) {
                store.update { Engine.learn(item, &$0) }
                next()
            }
        case .quiz(let item):
            QuizStep(item: item,
                     options: Engine.quizOptions(for: item, store.progress, store.curriculum, introduced: lesson.introduced),
                     onWrong: { retry(item) },
                     onRight: { firstTry in store.update { Engine.record(item.c, correct: firstTry, &$0) } },
                     onNext: next)
        case .picture(let item):
            // 揀唔到三幅唔同嘅圖就用返聽讀音揀字
            let pics = Engine.pictureOptions(for: item, store.progress, store.curriculum)
            QuizStep(item: item,
                     options: pics ?? Engine.quizOptions(for: item, store.progress, store.curriculum, introduced: lesson.introduced),
                     picture: pics != nil,
                     onWrong: { retry(item) },
                     onRight: { firstTry in store.update { Engine.record(item.c, correct: firstTry, &$0) } },
                     onNext: next)
        case .sentence(let s, let isNew):
            SentenceStep(sentence: s, isNew: isNew,
                         options: Engine.sentenceOptions(for: s, store.curriculum),
                         onRight: { store.update { Engine.readSentence(s, &$0) } },
                         onNext: next)
        }
    }

    private func start() {
        guard lesson == nil else { return }
        // 上次未上完就返咗主頁：由停低嗰步繼續，唔好跳去下一堂
        var l = (demo == nil ? store.unfinishedLesson() : nil) ?? store.buildLesson()
        // 截圖用嘅捷徑
        switch demo {
        case "quiz": l.i = l.steps.firstIndex { if case .quiz = $0 { return true } else { return false } } ?? 0
        case "picture": l.i = l.steps.firstIndex { if case .picture = $0 { return true } else { return false } } ?? 0
        case "sentence": l.i = l.steps.firstIndex { if case .sentence = $0 { return true } else { return false } } ?? 0
        case "reward": l.i = l.steps.count
        default: break
        }
        lesson = l
        if l.current == nil { finish(l) } else { store.saveLesson(l) }
    }

    private func next() {
        guard var l = lesson else { return }
        l.i += 1
        withAnimation(.spring(duration: 0.4)) { lesson = l }
        if l.current == nil { finish(l) } else { store.saveLesson(l) }
    }

    /// 答錯：遲啲再考多次（每個字最多加一次）
    private func retry(_ item: Item) {
        guard var l = lesson, !l.retried.contains(item.c) else { return }
        l.retried.insert(item.c)
        l.steps.append(.quiz(item))
        lesson = l
        store.saveLesson(l)
    }

    private func finish(_ l: Lesson) {
        let r = store.finish(l)
        withAnimation(.spring(duration: 0.5)) { reward = r }
    }
}

// MARK: 介紹新字

private struct IntroStep: View {
    @Environment(\.unit) private var u
    let item: Item
    var onNext: () -> Void
    @State private var shown = false
    @State private var pulse = false      // 撳一下個卡會郁一郁

    var body: some View {
        VStack(spacing: 2.6 * u) {
            Badge(text: item.isWord ? "新詞語！" : "新字！")
            Button {
                Sound.shared.speak(item.say)
                withAnimation(.spring(duration: 0.15)) { pulse = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    withAnimation(.spring(duration: 0.3, bounce: 0.6)) { pulse = false }
                }
            } label: {
                Panel(padding: 3) {
                    VStack(spacing: 0) {
                        Text(item.e).font(.system(size: 11 * u))
                        Text(item.c)
                            .font(.learn((item.isWord ? 20 : 28) * u))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                    .frame(minWidth: 44 * u)
                }
            }
            .buttonStyle(.plain)
            .scaleEffect(shown ? 1 : 0.6)
            .scaleEffect(pulse ? 1.05 : 1)
            .accessibilityLabel(item.c)

            Text("撳個字再聽多次 👆")
                .font(.block(3 * u))
                .foregroundStyle(.white)
                .hardShadow()

            Button {
                Sound.shared.tap()
                onNext()
            } label: { Text("識喇 →") }
                .buttonStyle(BlockButtonStyle(color: Palette.grass, size: 5))
        }
        .onAppear {
            withAnimation(.spring(duration: 0.5, bounce: 0.45)) { shown = true }
            Sound.shared.speak(item.say, after: 0.35)
        }
    }
}

// MARK: 揀字

/// 一個選項嘅狀態
enum ChoiceState { case idle, right, wrong }

struct ChoiceTile<Label: View>: View {
    @Environment(\.unit) private var u
    var state: ChoiceState
    var celebrate = true          // 啱嗰陣爆碎片（小測驗答錯之後顯示正確答案就唔爆）
    var action: () -> Void
    @ViewBuilder var label: Label
    @State private var shakes: CGFloat = 0

    var body: some View {
        Button(action: action) {
            label
                .frame(maxWidth: .infinity)
                .frame(height: 30 * u)
                .background(BlockFace(color: state == .right ? Palette.grassTop : state == .wrong ? Color(hex: 0xD98A80) : Palette.card,
                                      gui: state == .idle))
        }
        .buttonStyle(.plain)
        .modifier(Shake(animatableData: shakes))
        .opacity(state == .wrong ? 0.55 : 1)
        .scaleEffect(state == .right ? 1.06 : 1)
        .overlay { if state == .right && celebrate { Burst() } }
        .animation(.spring(duration: 0.3, bounce: 0.5), value: state)
        .onChange(of: state) { _, new in
            if new == .wrong { withAnimation(.linear(duration: 0.45)) { shakes += 1 } }
        }
        .disabled(state == .wrong)
    }
}

private struct QuizStep: View {
    @Environment(\.unit) private var u
    let item: Item
    let picture: Bool             // 睇字揀圖（唔讀出個字）
    var onWrong: () -> Void
    var onRight: (Bool) -> Void
    var onNext: () -> Void

    @State private var options: [Item]
    @State private var wrong: Set<String> = []
    @State private var done = false

    init(item: Item, options: [Item], picture: Bool = false, onWrong: @escaping () -> Void, onRight: @escaping (Bool) -> Void, onNext: @escaping () -> Void) {
        self.item = item
        self.picture = picture
        self.onWrong = onWrong
        self.onRight = onRight
        self.onNext = onNext
        _options = State(initialValue: options)
    }

    var body: some View {
        VStack(spacing: (picture ? 3 : 4) * u) {
            if picture {
                QuestionCard(item: item)
            } else {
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
            }
            HStack(spacing: 3 * u) {
                ForEach(options) { o in
                    ChoiceTile(state: done && o == item ? .right : wrong.contains(o.c) ? .wrong : .idle) {
                        pick(o)
                    } label: {
                        if picture {
                            Text(o.e).font(.system(size: 13 * u))
                        } else {
                            Text(o.c)
                                .font(.learn((o.isWord ? 11 : 18) * u))
                                .foregroundStyle(Palette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.4)
                                .padding(.horizontal, 1.5 * u)
                        }
                    }
                }
            }
            .frame(maxWidth: 110 * u)
        }
        .onAppear {
            // 睇字揀圖：淨係讀條問題，唔讀個字
            Sound.shared.speak(picture ? QuestionCard.prompt(item) : item.say, after: 0.35)
        }
    }

    private func pick(_ o: Item) {
        guard !done, !wrong.contains(o.c) else { return }
        if o == item {
            done = true
            Sound.shared.chime(true)
            // 睇字揀圖答啱先讀返個字出嚟，將字形同讀音連埋
            Sound.shared.speak((Engine.praise.randomElement() ?? "好叻呀！") + (picture ? item.say : ""), after: 0.2)
            onRight(wrong.isEmpty)
            DispatchQueue.main.asyncAfter(deadline: .now() + (picture ? 2.8 : 1.4), execute: onNext)
        } else {
            if wrong.isEmpty { onWrong() }
            wrong.insert(o.c)
            Sound.shared.chime(false)
            Sound.shared.speak("再試吓。" + item.say, after: 0.4)
        }
    }
}

/// 睇字揀圖嘅題目：一張大字卡 + 「係邊幅圖？」（上堂同小測驗共用）
struct QuestionCard: View {
    @Environment(\.unit) private var u
    let item: Item

    static func prompt(_ item: Item) -> String { "呢個\(item.isWord ? "詞語" : "字")係邊幅圖？" }

    var body: some View {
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
        .accessibilityLabel(Self.prompt(item))
    }
}

// MARK: 讀句子

private struct SentenceStep: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    let sentence: Sentence
    let isNew: Bool
    var onRight: () -> Void
    var onNext: () -> Void

    @State private var options: [Sentence]
    @State private var wrong: Set<String> = []
    @State private var done = false

    init(sentence: Sentence, isNew: Bool, options: [Sentence], onRight: @escaping () -> Void, onNext: @escaping () -> Void) {
        self.sentence = sentence
        self.isNew = isNew
        self.onRight = onRight
        self.onNext = onNext
        _options = State(initialValue: options)
    }

    var body: some View {
        VStack(spacing: 3 * u) {
            Badge(text: isNew ? "新句子！" : "讀句子")
            SentenceRow(text: sentence.t)

            HStack(spacing: 2 * u) {
                Button {
                    Sound.shared.speak(sentence.t)
                } label: { Text("🔊") }
                    .buttonStyle(BlockButtonStyle(color: Palette.water, size: 4.4))
                    .accessibilityLabel("讀出成句")
                Text("呢句講咩？")
                    .font(.block(4 * u))
                    .foregroundStyle(.white)
                    .hardShadow()
            }

            HStack(spacing: 3 * u) {
                ForEach(options) { o in
                    ChoiceTile(state: done && o == sentence ? .right : wrong.contains(o.t) ? .wrong : .idle) {
                        pick(o)
                    } label: {
                        Text(o.e).font(.system(size: 13 * u))
                    }
                }
            }
            .frame(maxWidth: 100 * u)
        }
        .onAppear {
            Sound.shared.speak(isNew ? "你識讀一句新句子喇！試吓讀出嚟。" : "試吓讀出呢句。", after: 0.35)
        }
    }

    private func pick(_ o: Sentence) {
        guard !done, !wrong.contains(o.t) else { return }
        if o == sentence {
            done = true
            Sound.shared.chime(true)
            onRight()
            Sound.shared.speak((Engine.praise.randomElement() ?? "好叻呀！") + sentence.t, after: 0.2)
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6, execute: onNext)
        } else {
            wrong.insert(o.t)
            Sound.shared.chime(false)
            Sound.shared.speak("再試吓。" + sentence.t, after: 0.4)
        }
    }
}

/// 一句句子，逐個字一格，每個字都撳得（聽單字）。闊度唔夠就自動用細一級。上堂同故事書共用。
struct SentenceRow: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    let text: String

    var body: some View {
        let chars = Array(text).map(String.init)
        ViewThatFits(in: .horizontal) {
            row(chars, tile: 13 * u)
            row(chars, tile: 10.5 * u)
            row(chars, tile: 8 * u)
            row(chars, tile: 6.4 * u)
            row(chars, tile: 5.2 * u)
        }
    }

    private func row(_ chars: [String], tile: CGFloat) -> some View {
        HStack(spacing: tile * 0.08) {
            ForEach(chars.indices, id: \.self) { i in
                let c = chars[i]
                if store.curriculum.byChar[c] != nil {
                    Button {
                        Sound.shared.speak(c)
                    } label: {
                        Text(c)
                            .font(.learn(tile * 0.77))
                            .foregroundStyle(Palette.ink)
                            .frame(width: tile, height: tile * 1.08)
                            .background(BlockFace(color: Palette.card, gui: true))
                    }
                    .buttonStyle(.plain)
                } else {
                    // 標點
                    Text(c)
                        .font(.learn(tile * 0.6))
                        .foregroundStyle(.white)
                        .hardShadow()
                        .frame(width: tile * 0.5)
                }
            }
        }
    }
}

// MARK: 攞貼紙

private struct RewardView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    let reward: Reward
    var onHome: () -> Void
    @State private var shown = false

    private var title: String {
        reward.levelUp ? "過咗第 \(reward.fromLevel + 1) 關！🏆" : reward.pageDone ? "貼滿成頁！🎉" : "好叻呀！🎉"
    }

    private var speech: String {
        let name = (reward.strips.first ?? reward.page).name
        if reward.levelUp { return "好叻呀！你過咗第\(reward.fromLevel + 1)關！\(name)嗰頁貼滿晒喇！" }
        if reward.pageDone { return "好叻呀！你貼滿咗\(reward.page.name)嗰頁！" }
        if reward.duplicate { return "好叻呀！你又得到一張貼紙！" }
        return "好叻呀！你得到一張新貼紙！仲差\(reward.left)張就貼滿\(reward.page.name)！"
    }

    var body: some View {
        let fresh = [reward.sticker] + reward.extra
        VStack(spacing: 2 * u) {
            ScrollView {
                VStack(spacing: 2 * u) {
                    TitleText(text: title, size: 6.5 * u)
                    Text(reward.sticker)
                        .font(.system(size: 15 * u))
                        .scaleEffect(shown ? 1 : 0.1)
                        .rotationEffect(.degrees(shown ? 0 : -40))
                    ForEach(reward.strips, id: \.self) { page in
                        StickerStrip(page: page, fresh: fresh, shown: shown)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 1 * u)
            }
            .scrollBounceBehavior(.basedOnSize)
            // 個掣唔跟住捲，幾時都撳到
            Button {
                Sound.shared.tap()
                onHome()
            } label: { Text("返主頁") }
                .buttonStyle(BlockButtonStyle(color: Palette.grass, size: 4.6))
                .padding(.bottom, 1 * u)
        }
        .overlay { Confetti() }
        .onAppear {
            withAnimation(.spring(duration: 0.7, bounce: 0.55).delay(0.15)) { shown = true }
            if reward.levelUp { Sound.shared.levelUp() } else { Sound.shared.chime(true) }
            Sound.shared.speak(speech, after: 0.5)
        }
    }
}

/// 上完堂顯示嗰頁貼紙：新貼紙一張張「啪」落去
private struct StickerStrip: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    let page: StickerPage
    let fresh: [String]
    let shown: Bool

    var body: some View {
        let got = page.s.count - Engine.missing(page, store.progress).count
        Panel(padding: 2) {
            VStack(spacing: 1.4 * u) {
                Text("\(page.name)　\(got) / \(page.s.count)")
                    .font(.block(2.8 * u))
                    .foregroundStyle(Palette.ink)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 7.5 * u), spacing: 1 * u)], spacing: 1 * u) {
                    ForEach(page.s, id: \.self) { s in
                        let i = fresh.firstIndex(of: s)
                        StickerSlot(emoji: s, count: store.progress.album[s] ?? 0, size: 7.5 * u)
                            .scaleEffect(i != nil && !shown ? 0.1 : 1)
                            .animation(.spring(duration: 0.45, bounce: 0.6).delay(0.5 + Double(min(i ?? 0, 14)) * 0.08), value: shown)
                    }
                }
            }
        }
        .frame(maxWidth: 92 * u)
    }
}
