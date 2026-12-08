import SwiftUI

/// 故事書：書架 → 揀一本 → 逐頁讀。每本書只用學過嘅字，過關就多一本。
struct StoriesView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    var onHome: () -> Void
    var demo: String? = nil          // 截圖用：直接打開第一本

    @State private var open: Story?

    var body: some View {
        ZStack {
            if let story = open {
                StoryReader(story: story, startAtEnd: demo == "storyend") {
                    Sound.shared.tap()
                    Sound.shared.stopSpeaking()
                    withAnimation(.easeInOut(duration: 0.2)) { open = nil }
                }
                .id(story.id)
                .transition(.opacity)
            } else {
                shelf.transition(.opacity)
            }
        }
        .padding(.horizontal, 3 * u)
        .padding(.top, 2 * u)
        .padding(.bottom, WorldBackground.ground * u)
        .onAppear {
            if demo == "story" || demo == "storyend" { open = Library.stories.first }
        }
        .onDisappear { Sound.shared.stopSpeaking() }
    }

    private var levels: [Int] { Array(Set(Library.stories.map(\.lv))).sorted() }

    private var shelf: some View {
        VStack(spacing: 1.5 * u) {
            TopBar(onHome: onHome) { TitleText(text: "故事書", size: 5 * u) }
            ScrollView {
                // 一關一層書架
                LazyVStack(alignment: .leading, spacing: 1.5 * u) {
                    ForEach(levels, id: \.self) { lv in
                        let books = Library.stories.filter { $0.lv == lv }
                        let read = books.filter { (store.progress.books[$0.id] ?? 0) > 0 }.count
                        SectionHead(title: "過咗第 \(lv) 關嘅書",
                                    detail: store.currentLevel >= lv ? "讀咗 \(read) / \(books.count)" : "🔒")
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 34 * u), spacing: 2.4 * u)], spacing: 2.4 * u) {
                            ForEach(books) { story in
                                BookCover(story: story,
                                          unlocked: Engine.unlocked(story, store.progress, store.curriculum),
                                          times: store.progress.books[story.id] ?? 0) {
                                    Sound.shared.pop()
                                    withAnimation(.easeInOut(duration: 0.2)) { open = story }
                                }
                            }
                        }
                    }
                }
                .padding(.bottom, 2 * u)
            }
            .scrollIndicators(.hidden)
        }
    }
}

/// 書架上嘅一本書：封面係第一頁嘅插畫；未解鎖就鎖住
private struct BookCover: View {
    @Environment(\.unit) private var u
    let story: Story
    let unlocked: Bool
    let times: Int
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1.2 * u) {
                ZStack {
                    if let cover = story.pages.last {
                        SceneView(page: cover)
                            .saturation(unlocked ? 1 : 0)
                            .opacity(unlocked ? 1 : 0.35)
                    }
                    if !unlocked {
                        Text("🔒").font(.system(size: 9 * u))
                    }
                }
                .overlay(Rectangle().stroke(Palette.outline, lineWidth: 3))
                if unlocked {
                    Text(story.title)
                        .font(.learn(5.2 * u))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(times > 0 ? "✅ 讀過 \(times) 次" : "新書！")
                        .font(.block(2.2 * u))
                        .foregroundStyle(times > 0 ? Palette.muted : Palette.red)
                } else {
                    Text("第 \(story.lv) 關")
                        .font(.block(3.4 * u))
                        .foregroundStyle(Palette.muted)
                    Text("過咗關就睇得")
                        .font(.block(2.2 * u))
                        .foregroundStyle(Palette.muted)
                }
            }
            .padding(1.6 * u)
            .background(BlockFace(color: unlocked ? Palette.card : Palette.stone, gui: unlocked))
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityLabel(unlocked ? story.title : "未解鎖嘅書")
    }
}

/// 逐頁讀：上面插畫，下面句子（每個字都撳得），🔊 讀成句
private struct StoryReader: View {
    @EnvironmentObject private var store: Store
    @Environment(\.unit) private var u
    let story: Story
    var startAtEnd = false
    var onClose: () -> Void

    @State private var index = 0
    @State private var gems: Int?          // 讀完先有：今次攞到幾多粒鑽石

    var body: some View {
        VStack(spacing: 1.6 * u) {
            TopBar(onHome: onClose) {
                VStack(spacing: 0.8 * u) {
                    Text(story.title)
                        .font(.learn(4.6 * u))
                        .foregroundStyle(.white)
                        .hardShadow()
                        .lineLimit(1)
                    HStack(spacing: 1 * u) {
                        ForEach(story.pages.indices, id: \.self) { i in
                            Rectangle()
                                .fill(i <= index ? Palette.gold : Color.black.opacity(0.35))
                                .frame(width: 3 * u, height: 1.2 * u)
                        }
                    }
                }
            }
            if let gems {
                ending(gems)
            } else {
                page(story.pages[min(index, story.pages.count - 1)])
            }
        }
        .onAppear {
            if startAtEnd {
                index = story.pages.count - 1
                finish()
            }
        }
    }

    private func page(_ p: StoryPage) -> some View {
        VStack(spacing: 2 * u) {
            SceneView(page: p)
                .overlay(Rectangle().stroke(Palette.outline, lineWidth: 4))
                .frame(maxWidth: 92 * u, maxHeight: .infinity)
                .id(index)
                .transition(.opacity)
            SentenceRow(text: p.t)
            HStack(spacing: 3 * u) {
                Button {
                    Sound.shared.tap()
                    Sound.shared.stopSpeaking()
                    withAnimation(.easeInOut(duration: 0.25)) { index -= 1 }
                } label: { Text("◀") }
                    .buttonStyle(BlockButtonStyle(color: Palette.stone, size: 4.6))
                    .opacity(index > 0 ? 1 : 0.3)
                    .disabled(index == 0)
                    .accessibilityLabel("上一頁")
                Button {
                    Sound.shared.speak(p.t)
                } label: { Text("🔊 讀俾我聽") }
                    .buttonStyle(BlockButtonStyle(color: Palette.water, size: 4))
                Button {
                    Sound.shared.stopSpeaking()
                    if index + 1 < story.pages.count {
                        Sound.shared.tap()
                        withAnimation(.easeInOut(duration: 0.25)) { index += 1 }
                    } else {
                        finish()
                    }
                } label: { Text(index + 1 < story.pages.count ? "▶" : "讀完 ✓") }
                    .buttonStyle(BlockButtonStyle(color: Palette.grass, size: 4.6))
                    .accessibilityLabel(index + 1 < story.pages.count ? "下一頁" : "讀完")
            }
            .padding(.bottom, 1 * u)
        }
    }

    private func ending(_ gems: Int) -> some View {
        VStack(spacing: 2.4 * u) {
            Spacer(minLength: 0)
            TitleText(text: "讀完喇！🎉", size: 6.5 * u)
            if let last = story.pages.last {
                SceneView(page: last)
                    .overlay(Rectangle().stroke(Palette.outline, lineWidth: 4))
                    .frame(maxWidth: 60 * u)
            }
            HStack(spacing: 1 * u) {
                Gem(size: 4.4 * u)
                Text("+\(gems)")
                    .font(.block(5 * u))
                    .foregroundStyle(Palette.diamond)
                    .hardShadow()
            }
            HStack(spacing: 2.4 * u) {
                Button {
                    Sound.shared.pop()
                    withAnimation(.easeInOut(duration: 0.25)) {
                        index = 0
                        self.gems = nil
                    }
                } label: { Text("🔁 再讀一次") }
                    .buttonStyle(BlockButtonStyle(color: Color(hex: 0xD9A520), size: 4.2))
                Button(action: onClose) { Text("返書架") }
                    .buttonStyle(BlockButtonStyle(color: Palette.grass, size: 4.2))
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { Confetti() }
    }

    private func finish() {
        var got = 0
        store.update { got = Engine.finishStory(story, &$0) }
        Sound.shared.levelUp()
        Sound.shared.speak("好叻呀！你讀完成本書喇！", after: 0.6)
        withAnimation(.spring(duration: 0.5)) { gems = got }
    }
}
