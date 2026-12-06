import Foundation

/// 場景入面嘅一幅像素圖：n = 圖名，x = 左邊位置，b = 腳底嗰行，f = 1 就左右反轉
struct ScenePiece: Hashable, Decodable {
    let n: String
    let x: Int
    let b: Int
    let f: Int
}

/// 故事書嘅一頁：一句句子 + 一幅場景
struct StoryPage: Hashable, Decodable {
    let t: String
    let bg: String            // day / night / room / rain
    let s: [ScenePiece]
}

/// 一本故事書。lv = 要學晒頭幾多關先睇得（入面嘅字全部喺嗰啲關學過）
struct Story: Hashable, Identifiable, Decodable {
    let id: String
    let lv: Int
    let title: String
    let pages: [StoryPage]
}

/// 像素插畫：調色盤同所有圖，由 Resources/art.json 讀入（用 tools/make_art.py 生成）
struct Art {
    let w: Int                // 場景大細（像素）
    let h: Int
    let ground: Int           // 地面開始嗰行
    let palette: [Character: UInt32]
    let backgrounds: [String: [UInt32]]
    let sprites: [String: [[Character]]]

    private struct Raw: Decodable {
        let w: Int
        let h: Int
        let ground: Int
        let palette: [String: String]
        let backgrounds: [String: [String]]
        let sprites: [String: [String]]
    }

    init(data: Data) throws {
        let raw = try JSONDecoder().decode(Raw.self, from: data)
        w = raw.w
        h = raw.h
        ground = raw.ground
        var pal: [Character: UInt32] = [:]
        for (k, v) in raw.palette {
            if let ch = k.first, let hex = UInt32(v, radix: 16) { pal[ch] = hex }
        }
        palette = pal
        backgrounds = raw.backgrounds.mapValues { $0.compactMap { UInt32($0, radix: 16) } }
        sprites = raw.sprites.mapValues { $0.map(Array.init) }
    }

    static let shared: Art = {
        guard let url = Bundle.main.url(forResource: "art", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let art = try? Art(data: data) else {
            fatalError("art.json 讀唔到")
        }
        return art
    }()
}

/// 故事書：由 Resources/stories.json 讀入
enum Library {
    static let stories: [Story] = {
        guard let url = Bundle.main.url(forResource: "stories", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Story].self, from: data) else {
            fatalError("stories.json 讀唔到")
        }
        return list.sorted { $0.lv < $1.lv }
    }()
}
