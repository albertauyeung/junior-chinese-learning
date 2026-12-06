#!/usr/bin/env python3
"""故事書嘅像素插畫同故事內容。

行 `python3 ios/tools/make_art.py` 會寫出：
  LearnHanzi/Resources/art.json      調色盤同所有像素圖
  LearnHanzi/Resources/stories.json  每本故事書嘅句子同每頁嘅場景
加 `--preview <資料夾>` 會另外畫 PNG 出嚟睇（要 Pillow）。
故事入面每個字都要喺解鎖嗰關之前學過，唔啱會即刻報錯。
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.join(HERE, "..", "LearnHanzi", "Resources")
W, H, GROUND = 64, 40, 31          # 場景大細（像素）同地面開始嗰行

PALETTE = {
    "k": "2B2B2B", "w": "FFFFFF", "s": "F2C9A0", "S": "D9A67A", "h": "6B4423", "H": "2E2622",
    "y": "F7D23E", "o": "E8892B", "r": "D9453A", "p": "F08FB0", "P": "8A5CC4", "b": "3F76E4",
    "B": "8EC9F5", "g": "5D9B3A", "G": "79C05A", "d": "3F7D24", "n": "866043", "N": "B8945F",
    "e": "8B8B8B", "E": "C6C6C6", "c": "F5E6C8", "t": "4EE0DC", "m": "8F2D25", "a": "555555",
    "Y": "FFF1A8", "R": "F7A8A0",
}

S = {}


def put(name, rows):
    w = max(len(r) for r in rows)
    S[name] = [r.ljust(w, ".") for r in rows]


def person(name, hair, shirt, pants, style="short", kid=False, dress=False):
    """方塊人：style = short / long / tail（孖辮）/ baby"""
    T, L = shirt, pants
    rows = [
        "..hhhhhh..",
        ".hhhhhhhh.",
        ".hhsssshh." if style != "baby" else ".hsssssss.",
        ".ssssssss.",
        ".skssssks.",
        ".ssssssss.",
        ".sssmmsss.",
        "..ssssss..",
        "TTTTTTTTTT",
        "TTTTTTTTTT",
        "sTTTTTTTTs",
        "sTTTTTTTTs",
        ".TTTTTTTT.",
        ".LLLLLLLL.",
        ".LLL..LLL.",
        ".LLL..LLL.",
        ".LLL..LLL.",
        ".kkk..kkk.",
    ]
    if dress:
        rows[13] = "TTTTTTTTTT"
        rows[14] = "TTTTTTTTTT"
        rows[15] = "..ss..ss.."
        rows[16] = "..ss..ss.."
        rows[17] = ".kkk..kkk."
    if style == "long":
        for i in range(2, 10):
            rows[i] = "h" + rows[i][1:9] + "h"
    if style == "tail":
        for i in (3, 4, 5):
            rows[i] = "h" + rows[i][1:9] + "h"
        rows[2] = "h" + rows[2][1:9] + "h"
    if kid:
        del rows[15]
        del rows[11]
        del rows[9]
    rows = [r.replace("T", shirt).replace("L", pants).replace("h", hair) for r in rows]
    put(name, rows)


def quad(name, body, belly=None, ear="up", tail="down", horn=False, snout=None, spots=None, mane=None):
    """四腳動物（向右）：身 12 闊，頭喺右邊"""
    b = body
    sn = snout or body
    rows = [
        "..........b..b..",
        "..........bbbb..",
        "..........bkbbnn",
        ".bbbbbbbbbbbbbnk",
        ".bbbbbbbbbbbbbnn",
        ".bbbbbbbbbbbb...",
        ".bbbbbbbbbbbb...",
        ".bbbbbbbbbbbb...",
        ".bb.bb...bb.bb..",
        ".bb.bb...bb.bb..",
        ".kk.kk...kk.kk..",
    ]
    rows = [r.replace("b", "#").replace("n", "@") for r in rows]
    if ear == "flop":
        rows[0] = "................"
        rows[1] = ".........F####F."
        rows[2] = ".........F#k##@@"
    if ear == "round":
        rows[0] = ".........##..##."
    if horn:
        rows[0] = "..........c..c.."
    if tail == "up":
        rows[1] = "#" + rows[1][1:]
        rows[2] = "#" + rows[2][1:]
        rows[3] = "#" + rows[3][1:]
    elif tail == "down":
        rows[3] = "#" + rows[3][1:]
        rows[4] = "#" + rows[4][1:]
    elif tail == "curl":
        rows[2] = "p" + rows[2][1:]
        rows[3] = "p" + rows[3][1:]
    rows = [list(r) for r in rows]
    if spots:
        for (x, y) in [(3, 4), (4, 4), (3, 5), (7, 6), (8, 6), (8, 5), (11, 1)]:
            if rows[y][x] == "#":
                rows[y][x] = spots
    if belly:
        for x in range(2, 12):
            if rows[7][x] == "#":
                rows[7][x] = belly
    if mane:
        for (x, y) in [(9, 1), (9, 2), (9, 3), (8, 3)]:
            rows[y][x] = mane
    rows = ["".join(r).replace("#", b).replace("@", sn).replace("F", "n" if b != "n" else "h") for r in rows]
    put(name, rows)


# ---- 人
person("girl", "h", "p", "p", style="tail", kid=True, dress=True)      # 主角：妹妹／我
person("mom", "H", "P", "b", style="long")
person("dad", "H", "b", "a")
person("bro", "h", "g", "b", kid=True)                                 # 哥哥
person("sis", "H", "y", "y", style="long", kid=True, dress=True)       # 姐姐
person("baby", "h", "o", "b", style="baby", kid=True)                  # 弟弟
person("girlnew", "h", "r", "r", style="tail", kid=True, dress=True)   # 着新衫

# ---- 動物
quad("dog", "N", belly="c", ear="flop", tail="up", snout="c")
quad("cat", "o", belly="c", ear="up", tail="up", snout="c", spots="y")
quad("cow", "N", ear="up", horn=True, tail="down", snout="p", spots="n")
quad("pig", "p", ear="up", tail="curl", snout="R")

put("bird", [
    "....bbb...",
    "...bbkbyy.",
    "bb.bbbb...",
    "bbbbbbb...",
    ".bbbBBb...",
    "..bbbb....",
    "...o.o....",
])
put("rabbit", [
    "..w..w....",
    "..w..w....",
    "..p..p....",
    ".wwwwww...",
    ".wkwwkw...",
    ".wwppww...",
    ".wwwwwwww.",
    "wwwwwwwwwE",
    "wwwwwwwwwE",
    ".EE....EE.",
])
put("mole", [
    "...nnnnnnnn...",
    "..nnnnnnnnnn..",
    ".nnnnnnnnnnnn.",
    ".nnwknnnnwknn.",
    ".nnkknnnnkknn.",
    ".nnnnnppnnnnn.",
    ".nnnncppcnnnn.",
    ".nnnnccccnnnn.",
    ".nnnnnwwnnnnn.",
    "ppnnnnnnnnnnpp",
    "ppnnnnnnnnnnpp",
    ".nnnnnnnnnnnn.",
])

# ---- 大自然
put("sun", [
    "...y....y....y..",
    "....y...y...y...",
    "......yyyyy.....",
    ".....yyyyyyy....",
    "....yyyyyyyyy...",
    "yyy.yyyYYYyyy.yy",
    "....yyyYYYyyy...",
    "....yyyyyyyyy...",
    ".....yyyyyyy....",
    "......yyyyy.....",
    "....y...y...y...",
    "...y....y....y..",
])
put("moon", [
    "...YYYY...",
    "..YYYYYY..",
    ".YYYY.....",
    "YYYY......",
    "YYYY......",
    "YYYY......",
    ".YYYY.....",
    "..YYYYYY..",
    "...YYYY...",
])
put("star", [
    "..Y..",
    ".YYY.",
    "YYYYY",
    ".YYY.",
    "..Y..",
])
put("cloud", [
    "....wwww......",
    "..wwwwwwww....",
    ".wwwwwwwwwwww.",
    "wwwwwwwwwwwwww",
    ".wwwwwwwwwwww.",
])
put("raincloud", [
    "....eeee......",
    "..eeeeeeee....",
    ".eeeeeeeeeeee.",
    "eeeeeeeeeeeeee",
    ".eeeeeeeeeeee.",
    "..............",
    ".b...b...b....",
    ".b...b...b..b.",
    "...b...b....b.",
    "...b...b...b..",
    ".b...b.....b..",
    ".b...b...b....",
])
put("wind", [
    "..wwwwww....",
    "........w...",
    "wwwwwwww....",
    "............",
    "...wwwwwww..",
    "..........w.",
    ".wwwwwwwww..",
])
put("mountain", [
    "..................ww....................",
    ".................wwww...................",
    "................wwwwww..................",
    "...............eewwwwee.................",
    "..............eeeeeeeeee................",
    ".............eeeeeeeeeeee...............",
    "............eeeeeeeeeeeeee....gg........",
    "...........eeeeeeeeeeeeeeee..gggg.......",
    "..........eeeeeeeeeeeeeeeeeegggggg......",
    ".........eeeeeeeeeeeeeeeeeegggggggg.....",
    "........eeeeeeeeeeeeeeeeeegggggggggg....",
    ".......eeeeeeeeeeeeeeeeeegggggggggggg...",
    "......eeeeeeeeeeeeeeeeeegggggggggggggg..",
    ".....eeeeeeeeeeeeeeeeeeggggggggggggggggg",
    "....eeeeeeeeeeeeeeeeeegggggggggggggggggg",
    "...eeeeeeeeeeeeeeeeeeggggggggggggggggggg",
])
put("tree", [
    "....dddd....",
    "..dddddddd..",
    ".ddGdddddGd.",
    "dddddddddddd",
    "ddddGddddddd",
    "dddddddGdddd",
    ".dddddddddd.",
    "..dddddddd..",
    ".....nn.....",
    ".....nn.....",
    ".....nn.....",
    ".....nn.....",
    ".....nn.....",
])
for name, c in (("flower", "r"), ("flowery", "y"), ("flowerw", "w")):
    put(name, [
        ".%.%.".replace("%", c),
        "%%y%%".replace("%", c),
        ".%%%.".replace("%", c),
        "..d..",
        ".dd..",
        "..dd.",
        "..d..",
    ])
put("grass", [
    "d...d..d",
    "d.d.d.dd",
    "ddddddd.",
])
put("rock", [
    "...eeeee....",
    "..eeEEeeee..",
    ".eeEEeeeeee.",
    "eeeeeeeeaeee",
    "eeeeeeeaaeee",
    "eeeeeeeeeeee",
])
put("heart", [
    ".rr.rr.",
    "rrrrrrr",
    "rrrrrrr",
    ".rrrrr.",
    "..rrr..",
    "...r...",
])
put("note", [
    "..kkkk",
    "..k..k",
    "..k..k",
    "kkk.kk",
    "kk..kk",
])
put("haha", [
    "y...y...y",
    ".y..y..y.",
    ".........",
    "yyy...yyy",
])

# ---- 屋同嘢
put("house", [
    ".........rr...........",
    "........rrrr....nn....",
    ".......rrrrrr...nn....",
    "......rrrrrrrr..nn....",
    ".....rrrrrrrrrrrnn....",
    "....rrrrrrrrrrrrrr....",
    "...rrrrrrrrrrrrrrrr...",
    "..rrrrrrrrrrrrrrrrrr..",
    ".rrrrrrrrrrrrrrrrrrrr.",
    "rrrrrrrrrrrrrrrrrrrrrr",
    "..cccccccccccccccccc..",
    "..ccBBBBccccccnnnncc..",
    "..ccBBBBccccccnnnncc..",
    "..ccBBBBccccccnnnncc..",
    "..ccccccccccccnnyncc..",
    "..ccccccccccccnnnncc..",
    "..ccccccccccccnnnncc..",
])
put("school", [
    "............r.............",
    "............rrr...........",
    "............k.............",
    "............k.............",
    "....eeeeeeeeeeeeeeeeee....",
    "...eeeeeeeeeeeeeeeeeeee...",
    "..cccccccccccccccccccccc..",
    "..cBBBccBBBccccBBBccBBBc..",
    "..cBBBccBBBccccBBBccBBBc..",
    "..cccccccccccccccccccccc..",
    "..cBBBccBBBcnnnBBBccBBBc..",
    "..cBBBccBBBcnnnBBBccBBBc..",
    "..ccccccccccnnyccccccccc..",
    "..ccccccccccnnnccccccccc..",
])
put("door", [
    "nnnnnnnn",
    "nNNNNNNn",
    "nNNNNNNn",
    "nNNNNNNn",
    "nNNNNNNn",
    "nNNNNNyn",
    "nNNNNNNn",
    "nNNNNNNn",
    "nNNNNNNn",
    "nNNNNNNn",
    "nNNNNNNn",
    "nNNNNNNn",
])
put("table", [
    "NNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN",
    "nnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn",
    "..nn..............................nn..",
    "..nn..............................nn..",
    "..nn..............................nn..",
    "..nn..............................nn..",
    "..nn..............................nn..",
])
put("rice", [
    "..wwww..",
    ".wwwwww.",
    "bbbbbbbb",
    ".bwwbbb.",
    "..bbbb..",
])
put("noodle", [
    ".y.yy.y.",
    ".yyyyyy.",
    "rrrrrrrr",
    ".rrrrrr.",
    "..rrrr..",
])
put("veg", [
    ".G.GG.G.",
    "GGGGGGGG",
    "GdGGdGGG",
    ".GGwwGG.",
    "..wwww..",
])
put("meat", [
    "..mmmm..",
    ".mrrrrm.",
    "mrrwrrrm",
    "mrrrrrrm",
    ".mmmmmm.",
])
put("egg", [
    "..ww..",
    ".wwww.",
    "wwwwww",
    "wwwwww",
    ".wwww.",
])
put("milk", [
    "EEEEE",
    "EwwwE",
    "EwwwE",
    "EwwwE",
    "EwwwE",
    "EEEEE",
])
put("tea", [
    ".E..E...",
    "..E..E..",
    "........",
    "wwwwww..",
    "wnnnnwww",
    "wnnnnw.w",
    "wwwwwwww",
    ".wwww...",
])
put("ball", [
    "..rrrr..",
    ".rrwwrr.",
    "rrwwrrrr",
    "rrrrrrbb",
    "rrrrrbbb",
    "rrrrbbbb",
    ".rrbbbb.",
    "..bbbb..",
])
put("book", [
    "bbbbbbbbbb",
    "bwwwwwwwwb",
    "bwkkwwkkwb",
    "bwwwwwwwwb",
    "bwkkwwkkwb",
    "bwwwwwwwwb",
    "bbbbbbbbbb",
])
put("easel", [
    "nnnnnnnnnnnn",
    "nwwwwwwwwwwn",
    "nwwyywwwBBwn",
    "nwyyyywwwwwn",
    "nwwyywwrwwwn",
    "nwwwwwrrrwwn",
    "nwGGGGGGGGwn",
    "nwwwwwwwwwwn",
    "nnnnnnnnnnnn",
    "..n......n..",
    "..n......n..",
    ".n........n.",
    ".n........n.",
])
put("car", [
    ".....rrrrrrrrr......",
    "....rrBBBrBBBrr.....",
    "...rrrBBBrBBBrrr....",
    ".rrrrrrrrrrrrrrrrrr.",
    "rrrrrrrrrrrrrrrrrryy",
    "rrrrrrrrrrrrrrrrrrrr",
    "..kkkk........kkkk..",
    "..kEEk........kEEk..",
    "...kk..........kk...",
])
put("lantern", [
    "...y...",
    "..yyy..",
    ".rrrrr.",
    "rryryrr",
    "rryryrr",
    "rryryrr",
    ".rrrrr.",
    "..yyy..",
    "..y.y..",
    "..y.y..",
])
put("shoes", [
    "rr......rr....",
    "rrr.....rrr...",
    "rrrrrr..rrrrrr",
    "wwwwww..wwwwww",
])

# ------------------------------------------------------------------ 故事
# 每頁：t = 句子；bg = day / night / room / rain；s = [圖, x, 腳底 y（省略 = 企喺地面）, 反轉]
G0 = GROUND + 2


def sp(name, x, bottom=None, flip=0):
    return [name, x, G0 if bottom is None else bottom, flip]


STORIES = [
    {"id": "home", "lv": 3, "title": "我愛我家", "pages": [
        {"t": "我係妹妹。", "bg": "day", "s": [sp("sun", 46, 14), sp("cloud", 6, 9), sp("tree", 6), sp("girl", 28), sp("flower", 44), sp("flowery", 51)]},
        {"t": "我有爸爸媽媽。", "bg": "day", "s": [sp("house", 2), sp("dad", 28), sp("mom", 40), sp("girl", 52), sp("cloud", 44, 8)]},
        {"t": "我有哥哥。", "bg": "day", "s": [sp("tree", 48), sp("bro", 20), sp("girl", 34), sp("ball", 8), sp("cloud", 10, 9)]},
        {"t": "我家有花。", "bg": "day", "s": [sp("house", 20), sp("flower", 4), sp("flowery", 10), sp("flowerw", 16), sp("flower", 46), sp("flowery", 52), sp("flowerw", 58), sp("sun", 2, 13)]},
        {"t": "我愛我家。", "bg": "day", "s": [sp("house", 21), sp("dad", 1), sp("mom", 11), sp("bro", 43), sp("girl", 54), sp("heart", 29, 9)]},
    ]},
    {"id": "dog", "lv": 4, "title": "我有小狗", "pages": [
        {"t": "我有小狗。", "bg": "day", "s": [sp("sun", 46, 14), sp("girl", 16), sp("dog", 32), sp("grass", 54)]},
        {"t": "小狗有大耳。", "bg": "day", "s": [sp("tree", 2), sp("dog", 24), sp("grass", 46), sp("cloud", 40, 9)]},
        {"t": "小狗愛我。", "bg": "day", "s": [sp("girl", 22), sp("dog", 36, None, 1), sp("heart", 31, 10), sp("flower", 6), sp("flowery", 56)]},
        {"t": "貓唔愛小狗。", "bg": "day", "s": [sp("cat", 8, None, 1), sp("dog", 38), sp("tree", 26), sp("cloud", 4, 8)]},
        {"t": "我愛小狗，我愛貓。", "bg": "day", "s": [sp("cat", 4), sp("girl", 27), sp("dog", 42, None, 1), sp("heart", 20, 10), sp("heart", 40, 10)]},
    ]},
    {"id": "flowers", "lv": 5, "title": "紅花黃花", "pages": [
        {"t": "我家有紅花。", "bg": "day", "s": [sp("house", 2), sp("flower", 30), sp("flower", 38), sp("flower", 46), sp("girl", 53)]},
        {"t": "我家有黃花。", "bg": "day", "s": [sp("house", 40), sp("flowery", 6), sp("flowery", 14), sp("flowery", 22), sp("girl", 29), sp("sun", 2, 13)]},
        {"t": "白兔愛紅花。", "bg": "day", "s": [sp("rabbit", 18), sp("flower", 34), sp("flower", 41), sp("tree", 50), sp("cloud", 6, 8)]},
        {"t": "黃牛唔愛花。", "bg": "day", "s": [sp("mountain", 24, 31), sp("cow", 6, None, 1), sp("grass", 26), sp("flower", 40), sp("flowery", 47), sp("flower", 54)]},
        {"t": "我愛花。", "bg": "day", "s": [sp("flower", 6), sp("flowery", 13), sp("flowerw", 20), sp("girl", 27), sp("flower", 40), sp("flowery", 47), sp("flowerw", 54), sp("heart", 28, 11)]},
    ]},
    {"id": "sky", "lv": 6, "title": "星星", "pages": [
        {"t": "天有白雲。", "bg": "day", "s": [sp("cloud", 4, 9), sp("cloud", 26, 15), sp("cloud", 46, 8), sp("girl", 27), sp("tree", 50)]},
        {"t": "風大，雨大。", "bg": "rain", "s": [sp("raincloud", 6, 14), sp("raincloud", 34, 16), sp("wind", 20, 26), sp("tree", 48), sp("house", 2)]},
        {"t": "雨小，有日光。", "bg": "day", "s": [sp("sun", 24, 14), sp("house", 2), sp("girl", 34), sp("flower", 48), sp("flowery", 55)]},
        {"t": "月光光，星星光。", "bg": "night", "s": [sp("moon", 44, 13), sp("star", 6, 8), sp("star", 20, 14), sp("star", 32, 6), sp("star", 58, 20), sp("house", 4), sp("girl", 36)]},
        {"t": "我愛星星。", "bg": "night", "s": [sp("star", 8, 10), sp("star", 22, 6), sp("star", 40, 12), sp("star", 54, 7), sp("star", 30, 18), sp("girl", 20), sp("dog", 34), sp("heart", 30, 16)]},
    ]},
    {"id": "hill", "lv": 7, "title": "上山", "pages": [
        {"t": "我去上山。", "bg": "day", "s": [sp("mountain", 20, 31), sp("girl", 6), sp("sun", 2, 13)]},
        {"t": "山上有花草。", "bg": "day", "s": [sp("mountain", 2, 31), sp("flower", 40), sp("grass", 46), sp("flowery", 56), sp("girl", 28)]},
        {"t": "山上有大石。", "bg": "day", "s": [sp("rock", 30), sp("girl", 14), sp("tree", 50), sp("cloud", 8, 9)]},
        {"t": "天下雨，我下山。", "bg": "rain", "s": [sp("mountain", 22, 31), sp("raincloud", 2, 14), sp("raincloud", 30, 13), sp("girl", 8, None, 1)]},
        {"t": "我入家門，我開心。", "bg": "room", "s": [sp("door", 6), sp("girl", 22), sp("mom", 38), sp("heart", 31, 10)]},
    ]},
    {"id": "dinner", "lv": 8, "title": "大家有飯", "pages": [
        {"t": "媽媽有白菜。", "bg": "room", "s": [sp("table", 22), sp("mom", 6), sp("veg", 30, G0 - 7)]},
        {"t": "爸爸有牛肉。", "bg": "room", "s": [sp("table", 4), sp("dad", 48), sp("meat", 28, G0 - 7), sp("veg", 10, G0 - 7)]},
        {"t": "哥哥有雞蛋。", "bg": "room", "s": [sp("table", 22), sp("bro", 6), sp("egg", 30, G0 - 7), sp("egg", 40, G0 - 7)]},
        {"t": "我有牛奶。", "bg": "room", "s": [sp("table", 4), sp("girl", 48), sp("milk", 30, G0 - 7)]},
        {"t": "大家有白飯。", "bg": "room", "s": [sp("table", 13), sp("dad", 1), sp("girl", 53), sp("rice", 17, G0 - 7), sp("rice", 28, G0 - 7), sp("rice", 39, G0 - 7), sp("veg", 28, G0 - 14)]},
    ]},
    {"id": "play", "lv": 9, "title": "大家玩", "pages": [
        {"t": "我出去玩。", "bg": "day", "s": [sp("house", 2), sp("girl", 32), sp("ball", 46), sp("sun", 46, 13)]},
        {"t": "哥哥唱歌。", "bg": "day", "s": [sp("bro", 26), sp("note", 38, 14), sp("note", 16, 10), sp("tree", 50)]},
        {"t": "姐姐聽歌。", "bg": "day", "s": [sp("sis", 20), sp("bird", 40, 18), sp("note", 34, 12), sp("tree", 2)]},
        {"t": "弟弟食麵。", "bg": "room", "s": [sp("table", 20), sp("baby", 6), sp("noodle", 28, G0 - 7)]},
        {"t": "大家大笑。", "bg": "day", "s": [sp("bro", 6), sp("sis", 20), sp("girl", 34), sp("baby", 48), sp("haha", 26, 12)]},
    ]},
    {"id": "school", "lv": 10, "title": "我去上學", "pages": [
        {"t": "我去上學。", "bg": "day", "s": [sp("school", 30), sp("girl", 10), sp("sun", 2, 13)]},
        {"t": "我坐車去學校。", "bg": "day", "s": [sp("car", 6), sp("school", 36), sp("cloud", 8, 9)]},
        {"t": "學校有書。", "bg": "room", "s": [sp("table", 13), sp("book", 18, G0 - 7), sp("book", 34, G0 - 7), sp("girl", 53)]},
        {"t": "我愛畫畫。", "bg": "room", "s": [sp("easel", 30), sp("girl", 14)]},
        {"t": "我玩球，我開心。", "bg": "day", "s": [sp("school", 38), sp("girl", 4), sp("ball", 17), sp("bro", 27)]},
    ]},
    {"id": "newyear", "lv": 11, "title": "新年好", "pages": [
        {"t": "新年好！", "bg": "day", "s": [sp("house", 21), sp("lantern", 16, 16), sp("lantern", 46, 16), sp("girlnew", 4), sp("flower", 54)]},
        {"t": "我有新衣，新鞋。", "bg": "room", "s": [sp("girlnew", 14), sp("shoes", 34), sp("lantern", 50, 16)]},
        {"t": "爸爸媽媽好開心。", "bg": "room", "s": [sp("dad", 14), sp("mom", 28), sp("heart", 22, 9), sp("lantern", 4, 16), sp("lantern", 52, 16)]},
        {"t": "我食好多肉。", "bg": "room", "s": [sp("table", 20), sp("girlnew", 6), sp("meat", 26, G0 - 7), sp("meat", 38, G0 - 7), sp("meat", 32, G0 - 12)]},
        {"t": "晚上有月光，我好愛我家。", "bg": "night", "s": [sp("moon", 46, 12), sp("star", 8, 8), sp("star", 24, 12), sp("house", 21), sp("girlnew", 6), sp("lantern", 50, 28)]},
    ]},
]

BG = {  # 天空上／下、地面面／底
    "day": ["6FB6F0", "B5DCF7", "79C05A", "5D9B3A"],
    "rain": ["7F8FA3", "AEBBC9", "6FAE55", "55893A"],
    "night": ["1B2550", "3A4A86", "3F7D24", "2F5E1B"],
    "room": ["F5E6C8", "EBD7AE", "B8945F", "866043"],
}


def check():
    cur = json.load(open(os.path.join(RES, "curriculum.json"), encoding="utf-8"))
    known = set()
    by_level = []
    for L in cur["levels"]:
        known |= {x["c"] for x in L["chars"]}
        by_level.append(set(known))
    errors = []
    for st in STORIES:
        ok = by_level[st["lv"] - 1]
        for text in [st["title"]] + [p["t"] for p in st["pages"]]:
            bad = [ch for ch in text if ch not in ok and ch not in "。！？，"]
            assert not bad, f"《{st['title']}》「{text}」用咗未學嘅字：{bad}"
        for p in st["pages"]:
            for (name, x, bottom, flip) in p["s"]:
                assert name in S, name
                h, w = len(S[name]), len(S[name][0])
                if not (0 <= x and x + w <= W and bottom - h >= 0 and bottom <= H):
                    errors.append((st["id"], p["t"], name, x, bottom, w, h))
    assert not errors, errors
    for name, rows in S.items():
        for r in rows:
            for ch in r:
                assert ch == "." or ch in PALETTE, (name, ch)


def render(page, scale):
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (W * scale, H * scale))
    d = ImageDraw.Draw(im)
    top, low, g1, g2 = [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in BG[page["bg"]]]
    for y in range(H):
        if y < GROUND:
            t = y / (GROUND - 1)
            col = tuple(round(top[i] + (low[i] - top[i]) * t) for i in range(3))
        else:
            col = g1 if y < GROUND + 2 else g2
        d.rectangle([0, y * scale, W * scale, (y + 1) * scale - 1], fill=col)
    for (name, x, bottom, flip) in page["s"]:
        rows = S[name]
        for j, r in enumerate(rows):
            r = r[::-1] if flip else r
            for i, ch in enumerate(r):
                if ch != ".":
                    px, py = (x + i) * scale, (bottom - len(rows) + j) * scale
                    d.rectangle([px, py, px + scale - 1, py + scale - 1], fill="#" + PALETTE[ch])
    return im


def main():
    check()
    if "--preview" in sys.argv:
        from PIL import Image
        out = sys.argv[sys.argv.index("--preview") + 1]
        os.makedirs(out, exist_ok=True)
        sc = 6
        for st in STORIES:
            sheet = Image.new("RGB", ((W * sc + 6) * len(st["pages"]), H * sc), "white")
            for n, p in enumerate(st["pages"]):
                sheet.paste(render(p, sc), (n * (W * sc + 6), 0))
            sheet.save(os.path.join(out, f"{st['lv']:02d}-{st['id']}.png"))
    json.dump({"w": W, "h": H, "ground": GROUND, "palette": PALETTE, "backgrounds": BG, "sprites": S},
              open(os.path.join(RES, "art.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    for st in STORIES:
        for p in st["pages"]:
            p["s"] = [{"n": n, "x": x, "b": b, "f": f} for (n, x, b, f) in p["s"]]
    json.dump(STORIES, open(os.path.join(RES, "stories.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print(len(S), "sprites,", len(STORIES), "stories")


if __name__ == "__main__":
    main()
