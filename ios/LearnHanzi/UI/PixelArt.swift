import SwiftUI

/// 畫像素圖（方塊風格嘅插畫）
enum Pixel {
    /// 喺 (x, y) 畫一幅圖，每粒像素 px 闊。加少少重疊，放大之後唔會見到罅。
    static func draw(_ rows: [[Character]], flip: Bool, x: CGFloat, y: CGFloat, px: CGFloat, in ctx: inout GraphicsContext) {
        let palette = Art.shared.palette
        for (j, row) in rows.enumerated() {
            let n = row.count
            for i in 0..<n {
                guard let hex = palette[row[flip ? n - 1 - i : i]] else { continue }
                let r = CGRect(x: x + CGFloat(i) * px, y: y + CGFloat(j) * px, width: px + 0.5, height: px + 0.5)
                ctx.fill(Path(r), with: .color(Color(hex: hex)))
            }
        }
    }

    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
        func part(_ v: UInt32, _ shift: UInt32) -> Double { Double((v >> shift) & 0xFF) / 255 }
        return Color(red: part(a, 16) + (part(b, 16) - part(a, 16)) * t,
                     green: part(a, 8) + (part(b, 8) - part(a, 8)) * t,
                     blue: part(a, 0) + (part(b, 0) - part(a, 0)) * t)
    }
}

/// 一幅像素圖（例如地鼠），跟住俾佢嘅闊度放大
struct SpriteView: View {
    let name: String
    var flip = false

    var body: some View {
        let rows = Art.shared.sprites[name] ?? []
        let w = max(rows.first?.count ?? 1, 1), h = max(rows.count, 1)
        Canvas { ctx, size in
            Pixel.draw(rows, flip: flip, x: 0, y: 0, px: size.width / CGFloat(w), in: &ctx)
        }
        .aspectRatio(CGFloat(w) / CGFloat(h), contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// 故事書一頁嘅插畫：背景（天空同地面／屋企入面）加幾幅像素圖
struct SceneView: View {
    let page: StoryPage

    var body: some View {
        let art = Art.shared
        Canvas { ctx, size in
            let px = size.width / CGFloat(art.w)
            let bg = art.backgrounds[page.bg] ?? art.backgrounds["day"] ?? []
            if bg.count == 4 {
                for y in 0..<art.h {
                    let color: Color
                    if y < art.ground {
                        color = Pixel.mix(bg[0], bg[1], Double(y) / Double(max(art.ground - 1, 1)))
                    } else {
                        color = Color(hex: y < art.ground + 2 ? bg[2] : bg[3])
                    }
                    ctx.fill(Path(CGRect(x: 0, y: CGFloat(y) * px, width: size.width, height: px + 0.5)), with: .color(color))
                }
            }
            for piece in page.s {
                guard let rows = art.sprites[piece.n] else { continue }
                Pixel.draw(rows, flip: piece.f != 0, x: CGFloat(piece.x) * px, y: CGFloat(piece.b - rows.count) * px, px: px, in: &ctx)
            }
        }
        .aspectRatio(CGFloat(art.w) / CGFloat(art.h), contentMode: .fit)
        .clipped()
        .accessibilityHidden(true)
    }
}
