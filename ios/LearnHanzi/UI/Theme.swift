import SwiftUI

// MARK: 顏色

enum Palette {
    static let sky = Color(hex: 0x8EC9F5)
    static let skyTop = Color(hex: 0x6FB6F0)
    static let card = Color(hex: 0xC6C6C6)
    static let ink = Color(hex: 0x333333)
    static let muted = Color(hex: 0x4A4A4A)
    static let outline = Color(hex: 0x1B1B1B)
    static let grassTop = Color(hex: 0x79C05A)
    static let grass = Color(hex: 0x5D9B3A)
    static let dirt = Color(hex: 0x866043)
    static let stone = Color(hex: 0x8B8B8B)
    static let plank = Color(hex: 0xB8945F)
    static let leaf = Color(hex: 0x3F7D24)
    static let amethyst = Color(hex: 0x8A5CC4)
    static let gold = Color(hex: 0xF7D23E)
    static let xp = Color(hex: 0x80FF20)
    static let diamond = Color(hex: 0x4EE0DC)
    static let water = Color(hex: 0x3F76E4)
    static let red = Color(hex: 0xB33A2C)
    static let confetti: [Color] = [grassTop, dirt, diamond, gold, amethyst, card]
    static let burst: [Color] = [grassTop, grass, dirt, diamond, gold]
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: 尺寸同字體

/// 一個單位 = 螢幕短邊嘅 1%，等 iPhone 同 iPad 都按比例放大縮細
private struct UnitKey: EnvironmentKey { static let defaultValue: CGFloat = 8 }
extension EnvironmentValues {
    var unit: CGFloat {
        get { self[UnitKey.self] }
        set { self[UnitKey.self] = newValue }
    }
}

extension Font {
    /// 介面用：粗圓體
    static func block(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    /// 學字用：芫荽（手寫楷書風格，筆畫清楚）
    static func learn(_ size: CGFloat) -> Font { .custom("Iansui-Regular", fixedSize: size) }
}

extension View {
    /// 像素風硬陰影
    func hardShadow(_ offset: CGFloat = 2, opacity: Double = 0.45) -> some View {
        shadow(color: .black.opacity(opacity), radius: 0, x: offset, y: offset)
    }
}

// MARK: 方塊面

/// 一塊方塊嘅正面：黑邊、底色、像素雜點、立體邊
struct BlockFace: View {
    var color: Color
    var pressed = false
    var gui = false            // 淺灰介面板：左上白、右下深灰
    var border: CGFloat = 4

    var body: some View {
        Canvas(rendersAsynchronously: false) { ctx, size in
            let b = border
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.outline))
            let inner = CGRect(x: b, y: b, width: max(0, size.width - 2 * b), height: max(0, size.height - 2 * b))
            guard inner.width > 0, inner.height > 0 else { return }
            ctx.fill(Path(inner), with: .color(color))
            if !gui {
                // 像素雜點：固定嘅假隨機，唔會每次重畫都閃
                let px: CGFloat = 4
                let cols = Int(inner.width / px), rows = Int(inner.height / px)
                var dark = Path(), light = Path()
                for y in 0..<max(rows, 0) {
                    for x in 0..<max(cols, 0) {
                        let h = (x &* 73_856_093) ^ (y &* 19_349_663) ^ ((x &+ y) &* 83_492_791)
                        let v = abs(h % 100)
                        let r = CGRect(x: inner.minX + CGFloat(x) * px, y: inner.minY + CGFloat(y) * px, width: px, height: px)
                        if v < 16 { dark.addRect(r) } else if v > 90 { light.addRect(r) }
                    }
                }
                ctx.fill(dark, with: .color(.black.opacity(0.10)))
                ctx.fill(light, with: .color(.white.opacity(0.10)))
            }
            // 立體邊
            let hi: Color = gui ? .white : .white.opacity(pressed ? 0.25 : 0.4)
            let lo: Color = gui ? Color(hex: 0x555555) : .black.opacity(0.35)
            let t: CGFloat = 4
            let bottom: CGFloat = gui ? 4 : 6
            let top = CGRect(x: inner.minX, y: inner.minY, width: inner.width, height: pressed ? bottom : t)
            let left = CGRect(x: inner.minX, y: inner.minY, width: t, height: inner.height)
            let bot = CGRect(x: inner.minX, y: inner.maxY - (pressed ? t : bottom), width: inner.width, height: pressed ? t : bottom)
            let right = CGRect(x: inner.maxX - t, y: inner.minY, width: t, height: inner.height)
            ctx.fill(Path(top), with: .color(pressed ? lo : hi))
            ctx.fill(Path(left), with: .color(pressed ? lo : hi))
            ctx.fill(Path(bot), with: .color(pressed ? hi : lo))
            ctx.fill(Path(right), with: .color(pressed ? hi : lo))
        }
    }
}

/// 方塊掣：撳落去會凹入去
struct BlockButtonStyle: ButtonStyle {
    var color: Color = Palette.stone
    var size: CGFloat = 3.6           // 字體大細（單位）
    var wide = false                  // 撐滿闊度

    func makeBody(configuration: Configuration) -> some View {
        BlockButtonBody(configuration: configuration, color: color, size: size, wide: wide)
    }
}

private struct BlockButtonBody: View {
    @Environment(\.unit) private var u
    @Environment(\.isEnabled) private var enabled
    let configuration: ButtonStyleConfiguration
    let color: Color
    let size: CGFloat
    let wide: Bool

    var body: some View {
        configuration.label
            .font(.block(size * u))
            .foregroundStyle(.white)
            .hardShadow(max(2, u * 0.3))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, size * u * 0.9)
            .padding(.vertical, size * u * 0.55)
            .frame(maxWidth: wide ? .infinity : nil)
            .background(BlockFace(color: color, pressed: configuration.isPressed))
            .offset(y: configuration.isPressed ? 3 : 0)
            .opacity(enabled ? 1 : 0.5)
            .animation(.easeOut(duration: 0.06), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

/// 淺灰介面板（似遊戲入面嘅物品欄）
struct Panel<Content: View>: View {
    @Environment(\.unit) private var u
    var padding: CGFloat = 3
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding * u)
            .background(BlockFace(color: Palette.card, gui: true))
    }
}

/// 金色標籤（「新字！」）
struct Badge: View {
    @Environment(\.unit) private var u
    var text: String
    var color: Color = Palette.gold

    var body: some View {
        Text(text)
            .font(.block(3.2 * u))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 2.4 * u)
            .padding(.vertical, 1.0 * u)
            .background(BlockFace(color: color))
    }
}

/// 鑽石（熟練程度／貼紙數）
struct Gem: View {
    var size: CGFloat = 16
    private static let rows: [[UInt8]] = [
        [0, 0, 1, 1, 1, 1, 0, 0],
        [0, 1, 2, 2, 3, 3, 1, 0],
        [1, 2, 2, 3, 3, 3, 3, 1],
        [1, 3, 3, 3, 3, 3, 4, 1],
        [0, 1, 3, 3, 3, 4, 1, 0],
        [0, 0, 1, 3, 4, 1, 0, 0],
        [0, 0, 0, 1, 1, 0, 0, 0],
    ]
    private static let colors: [Color] = [.clear, Color(hex: 0x0B4F55), Color(hex: 0xD6FFFD), Color(hex: 0x4EE0DC), Color(hex: 0x22A9B0)]

    var body: some View {
        Canvas { ctx, sz in
            let px = sz.width / 8
            for (y, row) in Self.rows.enumerated() {
                for (x, v) in row.enumerated() where v > 0 {
                    ctx.fill(Path(CGRect(x: CGFloat(x) * px, y: CGFloat(y) * px, width: px + 0.5, height: px + 0.5)), with: .color(Self.colors[Int(v)]))
                }
            }
        }
        .frame(width: size, height: size * 7 / 8)
    }
}

/// 經驗值條
struct XPBar: View {
    var fraction: Double
    var height: CGFloat = 18

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().fill(Palette.outline)
                Rectangle().fill(Color(hex: 0x2B2B2B)).padding(3)
                Rectangle()
                    .fill(Palette.xp)
                    .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.45)).frame(height: max(2, height * 0.18)) }
                    .frame(width: max(0, (geo.size.width - 6) * min(1, max(0, fraction))))
                    .padding(3)
                    .animation(.spring(duration: 0.5), value: fraction)
                // 一格格
                HStack(spacing: 0) {
                    ForEach(0..<10, id: \.self) { i in
                        Rectangle().fill(.clear).frame(maxWidth: .infinity)
                        if i < 9 { Rectangle().fill(Palette.outline.opacity(0.55)).frame(width: 2) }
                    }
                }
                .padding(3)
            }
        }
        .frame(height: height)
    }
}

// MARK: 背景

/// 天空、像素雲、草地
struct WorldBackground: View {
    @Environment(\.unit) private var u
    /// 地面高度（單位）。有捲動內容嘅畫面底部要留返咁多位
    static let ground: CGFloat = 9

    var body: some View {
        GeometryReader { geo in
            let ground = Self.ground * u
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [Palette.skyTop, Palette.sky, Color(hex: 0xBFE3FA)], startPoint: .top, endPoint: .bottom)
                TimelineView(.animation(minimumInterval: 1.0 / 20)) { timeline in
                    Canvas { ctx, size in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        let px = max(8, size.width / 110)
                        // 太陽
                        let sun = CGRect(x: size.width - px * 9, y: px * 2.5, width: px * 6, height: px * 6)
                        ctx.fill(Path(sun.insetBy(dx: -px, dy: -px)), with: .color(Color(hex: 0xFFF3A8).opacity(0.5)))
                        ctx.fill(Path(sun), with: .color(Color(hex: 0xFFE45C)))
                        // 雲：慢慢飄，出咗界就由另一邊返嚟
                        let clouds: [(x: Double, y: Double, w: Int, speed: Double)] = [
                            (0.10, 0.13, 9, 6), (0.55, 0.20, 12, 4), (0.30, 0.31, 7, 8), (0.85, 0.37, 10, 5),
                        ]
                        for c in clouds {
                            let span = Double(size.width + px * 16)
                            let drift = (c.x * Double(size.width) + t * c.speed).truncatingRemainder(dividingBy: span)
                            let x = CGFloat(drift) - px * 14
                            let y = CGFloat(c.y) * size.height
                            var p = Path()
                            p.addRect(CGRect(x: x, y: y + px, width: px * CGFloat(c.w), height: px * 2))
                            p.addRect(CGRect(x: x + px * 2, y: y, width: px * CGFloat(c.w - 4), height: px))
                            p.addRect(CGRect(x: x + px, y: y + px * 3, width: px * CGFloat(c.w - 3), height: px))
                            ctx.fill(p, with: .color(.white.opacity(0.9)))
                        }
                    }
                }
                // 地面：草 + 泥
                VStack(spacing: 0) {
                    BlockFace(color: Palette.grassTop, border: 0).frame(height: ground * 0.32)
                    BlockFace(color: Palette.dirt, border: 0)
                }
                .frame(height: ground)
                .overlay(alignment: .top) { Rectangle().fill(Palette.outline).frame(height: 3) }
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: 特效

/// 答啱嗰陣由個掣爆出方塊碎片
struct Burst: View {
    var colors: [Color] = Palette.burst
    @State private var go = false
    @State private var seeds: [(angle: Double, dist: Double, size: CGFloat)] = (0..<18).map { _ in
        (Double.random(in: 0..<(2 * .pi)), Double.random(in: 60...190), CGFloat(Int.random(in: 2...5) * 4))
    }

    var body: some View {
        ZStack {
            ForEach(seeds.indices, id: \.self) { i in
                let s = seeds[i]
                Rectangle()
                    .fill(colors[i % colors.count])
                    .frame(width: s.size, height: s.size)
                    .offset(x: go ? CGFloat(cos(s.angle) * s.dist) : 0, y: go ? CGFloat(sin(s.angle) * s.dist) - 50 : 0)
                    .opacity(go ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .onAppear { withAnimation(.easeOut(duration: 0.9)) { go = true } }
    }
}

/// 上完堂由天跌落嚟嘅方塊
struct Confetti: View {
    private struct Piece { let x: Double; let delay: Double; let speed: Double; let size: CGFloat; let color: Color; let sway: Double }
    @State private var pieces: [Piece] = (0..<44).map { i in
        Piece(x: .random(in: 0...1), delay: .random(in: 0...0.9), speed: .random(in: 0.28...0.5),
              size: CGFloat(Int.random(in: 3...7) * 4), color: Palette.confetti[i % Palette.confetti.count], sway: .random(in: -30...30))
    }
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSince(start)
                for p in pieces {
                    let life = t - p.delay
                    guard life > 0 else { continue }
                    let y = CGFloat(life * p.speed) * size.height - 40
                    guard y < size.height + 40 else { continue }
                    let x = CGFloat(p.x) * size.width + CGFloat(sin(life * 3) * p.sway)
                    let r = CGRect(x: x, y: y, width: p.size, height: p.size)
                    ctx.fill(Path(r), with: .color(Palette.outline))
                    ctx.fill(Path(r.insetBy(dx: 2, dy: 2)), with: .color(p.color))
                }
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}

/// 答錯嗰陣左右搖
struct Shake: GeometryEffect {
    var amount: CGFloat = 10
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: amount * sin(animatableData * .pi * 6), y: 0))
    }
}

/// 頂部一行：返主頁掣 + 標題／進度
struct TopBar<Center: View>: View {
    @Environment(\.unit) private var u
    var onHome: () -> Void
    @ViewBuilder var center: Center

    var body: some View {
        HStack(spacing: 2 * u) {
            Button(action: onHome) { Text("🏠") }
                .buttonStyle(BlockButtonStyle(color: Palette.stone, size: 3.4))
                .accessibilityLabel("返主頁")
            center.frame(maxWidth: .infinity)
            // 同左邊個掣一樣闊，等中間嘅嘢真係喺正中
            Text("🏠").font(.block(3.4 * u)).padding(.horizontal, 3.4 * u * 0.9).hidden()
        }
    }
}

/// 白色大標題，黑色硬邊
struct TitleText: View {
    var text: String
    var size: CGFloat

    var body: some View {
        Text(text)
            .font(.block(size))
            .foregroundStyle(.white)
            .shadow(color: Palette.outline, radius: 0, x: size * 0.06, y: size * 0.06)
            .shadow(color: Palette.outline.opacity(0.35), radius: 0, x: size * 0.1, y: size * 0.1)
    }
}
