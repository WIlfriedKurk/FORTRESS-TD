"""Generates every pixel-art PNG used by the game into assets/sprites.

Run:  uv run --no-project --with pillow python -I tools/gen_art.py <project_dir>
Sprites are saved at native resolution (the game scales them x4 with nearest filtering);
UI textures are saved pre-scaled x3 so 9-slice borders stay pixel-crisp.
"""
import os
import random
import sys

from PIL import Image

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites")


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def clamp(v):
    return max(0, min(255, int(v)))


def sh(c, f):
    return (clamp(c[0] * f), clamp(c[1] * f), clamp(c[2] * f), c[3])


def vary(c, rnd, amt):
    d = rnd.randint(-amt, amt)
    return (clamp(c[0] + d), clamp(c[1] + d), clamp(c[2] + d), c[3])


OUTLINE = hexc("#1a1020")
CLEAR = (0, 0, 0, 0)

P = {
    "k": "#1a1020", "s": "#f2c79a", "S": "#c98f6a", "h": "#6b3e1f", "w": "#f4f0e6",
    "g": "#9aa0a8", "G": "#5c626e", "l": "#d4dae0", "b": "#8a5a32", "B": "#5a3820",
    "r": "#c8402e", "R": "#7a2420", "n": "#4f9a3a", "N": "#2f6a2a", "u": "#3f6ac8", "U": "#263f80",
    "p": "#7a4ac4", "P": "#4a2a80", "y": "#f0c040", "Y": "#b07a20", "c": "#7fe0f0", "C": "#3a9ab0",
    "o": "#e8802a", "t": "#d8b878", "f": "#8a8f99", "F": "#5a5f69", "m": "#7ac24a", "M": "#4a8a2a",
    "q": "#5a8a3a", "Q": "#3a5a26", "z": "#c89a70", "Z": "#8a6040", "x": "#6ad04a",
    "a": "#b07a42", "A": "#7a4e26", "d": "#c04040", "i": "#e05050",
}


def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def put(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c)


def rect(img, x, y, w, h, c):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            put(img, xx, yy, c)


def outline(img, color=OUTLINE):
    """Adds a 1px dark outline around opaque pixels (pads the canvas if needed)."""
    bbox = img.getbbox()
    if bbox and (bbox[0] == 0 or bbox[1] == 0 or bbox[2] == img.width or bbox[3] == img.height):
        padded = new(img.width + 2, img.height + 2)
        padded.paste(img, (1, 1))
        img = padded
    src = img.load()
    res = img.copy()
    dst = res.load()
    for y in range(img.height):
        for x in range(img.width):
            if src[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < img.width and 0 <= ny < img.height and src[nx, ny][3] != 0 and src[nx, ny] != color:
                    dst[x, y] = color
                    break
    return res


def shade_pass(img):
    """Light from the top-left: lit top/left edges, shadowed bottom/right edges, soft inner shading."""
    src = img.load()
    res = img.copy()
    dst = res.load()
    w, h = img.size

    def clear(x, y):
        return not (0 <= x < w and 0 <= y < h) or src[x, y][3] == 0

    for y in range(h):
        for x in range(w):
            c = src[x, y]
            if c[3] == 0 or c[:3] == OUTLINE[:3]:
                continue
            f = 1.0
            if clear(x, y - 1):
                f *= 1.18
            elif clear(x, y - 2):
                f *= 1.07
            if clear(x - 1, y):
                f *= 1.08
            if clear(x, y + 1):
                f *= 0.78
            elif clear(x, y + 2):
                f *= 0.9
            if clear(x + 1, y):
                f *= 0.86
            dst[x, y] = sh(c, f)
    return res


def selout(img):
    """Selective outline: dark-tinted outline from the neighbouring colour, black under the sprite."""
    bbox = img.getbbox()
    if bbox and (bbox[0] == 0 or bbox[1] == 0 or bbox[2] == img.width or bbox[3] == img.height):
        padded = new(img.width + 2, img.height + 2)
        padded.paste(img, (1, 1))
        img = padded
    src = img.load()
    res = img.copy()
    dst = res.load()
    for y in range(img.height):
        for x in range(img.width):
            if src[x, y][3] != 0:
                continue
            for dx, dy in ((0, -1), (1, 0), (-1, 0), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < img.width and 0 <= ny < img.height and src[nx, ny][3] != 0:
                    n = src[nx, ny]
                    if dy == -1 or n[:3] == OUTLINE[:3]:
                        dst[x, y] = OUTLINE  # under the sprite: solid black, grounds it
                    else:
                        dst[x, y] = (clamp(n[0] * 0.28 + 8), clamp(n[1] * 0.24 + 4), clamp(n[2] * 0.3 + 10), 255)
                    break
    return res


def from_ascii(name, rows, pal=None, do_outline=True, shade=True):
    pal_all = dict(P)
    if pal:
        pal_all.update(pal)
    w = max(len(r) for r in rows)
    for i, r in enumerate(rows):
        if len(r) != w:
            print("WARN %s row %d width %d != %d" % (name, i, len(r), w))
    img = new(w, len(rows))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch == ".":
                continue
            img.putpixel((x, y), hexc(pal_all[ch]))
    if not do_outline:
        return img
    if shade:
        return selout(shade_pass(img))
    return outline(img)


def breathe(rows):
    """Second idle/walk frame: the body sinks 1px (drops the row above the feet)."""
    filled = [i for i, r in enumerate(rows) if r.strip(".")]
    last = filled[-1]
    w = len(rows[0])
    return ["." * w] + rows[0:last - 2] + rows[last - 1:]


def save(img, rel, scale=1):
    path = os.path.join(OUT, rel + ".png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if scale != 1:
        img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    img.save(path)


# =====================================================================================
# Characters
# =====================================================================================
UNITS = {
    "paysan": [
        "................",
        "......tttt......",
        "....tttttttt....",
        "...tttttttttt...",
        ".....ssssss.....",
        ".....skssks.....",
        ".....ssssss.....",
        "......sSSs...l.l",
        "....bbbbbbbb.lll",
        "...sbbbbbbbbs.b.",
        "...sbbbBBbbbs.b.",
        "....bbbbbbbb..b.",
        "....BBBBBBBB..b.",
        ".....bb..bb...b.",
        ".....BB..BB.....",
        "................",
    ],
    "chevalier": [
        ".......rr.......",
        "......rr........",
        ".....llllll.....",
        "....llllllll....",
        "....lGGGGGGl....",
        "....lgkggkgl....",
        "....llllllll....",
        ".....gggggg....l",
        ".UUU.guuuug..l..",
        ".UyU.guuuug.sl..",
        ".UyU.guyyug.yY..",
        ".UUU.guuuug.s...",
        "..U..GGGGGG.....",
        ".....gg..gg.....",
        ".....GG..GG.....",
        "................",
    ],
    "archer": [
        "................",
        "......nnnn......",
        ".....nnnnnn.....",
        "....nnNNNNnn....",
        "....nNssssNn....",
        "....nskssksn....",
        "....nNssssNn..b.",
        ".....nnnnnn..b.w",
        "....nnnnnnnn.b.w",
        "...snnnnnnnnsb.w",
        "....nnBBnnnn.b.w",
        "....BBBBBBBB.b.w",
        ".....nn..nn..b..",
        ".....BB..BB.....",
        "....BBB..BBB....",
        "................",
    ],
    "mage": [
        ".......p......c.",
        "......ppp....ccc",
        "......ppp.....c.",
        ".....ppppp....b.",
        "...ppppypppp..b.",
        ".....ssssss...b.",
        ".....skssks...b.",
        ".....wwwwww...b.",
        "....ppwwwwpp..b.",
        "...sppppppppssb.",
        "....ppppyppp..b.",
        "....pppppppp..b.",
        "...pppppppppp.b.",
        "...PPPPPPPPPP.b.",
        ".....BB..BB.....",
        "................",
    ],
    "heros": [
        ".....y.yy.y...l.",
        ".....yyyyyy...l.",
        ".....ssssss...l.",
        ".....skssks...l.",
        ".....ssssss...l.",
        "......sSSs....l.",
        "...RRyyyyyyRR.l.",
        "..RRyyYyyYyyRRl.",
        "..RRyyyyyyyyRsl.",
        "..RRyyyYYyyyRYYY",
        "..RRyyyyyyyyR.B.",
        "..RRYYYYYYYYR...",
        "..RR.yy..yy.RR..",
        ".....YY..YY.....",
        "....YYY..YYY....",
        "................",
    ],
}

ENEMIES = {
    "gobelin": [
        "................",
        "................",
        "................",
        "..m..mmmmmm..m..",
        "..mm.mmmmmm.mm..",
        "...mmmrmmrmmm...",
        "....mmmmmmmm....",
        ".....mwmmwm.....",
        "......mmmm......",
        "....BBBBBBBB.l..",
        "...mBBBBBBBBml..",
        "....BBbbbbBB.b..",
        "....bbbbbbbb....",
        ".....mm..mm.....",
        ".....MM..MM.....",
        "................",
    ],
    "loup": [
        "................",
        "................",
        "................",
        "................",
        "..f.f...........",
        "..fff...........",
        ".frff.........ff",
        "kfffffffffffff..",
        "..wffffffffffff.",
        "...FffffffffffF.",
        "...ff.FF..ff.FF.",
        "...F..F...F..F..",
        "................",
        "................",
        "................",
        "................",
    ],
    "orc": [
        "................",
        ".....qqqqqq.....",
        "....qqqqqqqq....",
        "....qrqqqqrq.l..",
        "....qqqqqqqq.ll.",
        "....qwqqqqwq.lb.",
        ".....qqqqqq...b.",
        "..qqRRRRRRRRqqb.",
        ".qqqRRRRRRRRqqb.",
        ".qq.RRGGGGRR.qb.",
        ".qq.RRRRRRRR..b.",
        "....BBBBBBBB....",
        "....QQQ..QQQ....",
        "....QQQ..QQQ....",
        "...BBBB..BBBB...",
        "................",
    ],
    "ogre": [
        "........................",
        "........zzzzzzzz........",
        ".......zzzzzzzzzz.......",
        "......zzzzzzzzzzzz......",
        "......zzkzzzzzzkzz......",
        "......zzzzzZZzzzzz......",
        "......zzwzzzzzzwzz..BB..",
        ".......zzzzzzzzzz..BBBB.",
        "....zzzzzzzzzzzzzz.BBBB.",
        "...zzzzBBBBBBBBzzzzBBB..",
        "..zzzzBBBBBBBBBBzzzzB...",
        "..zzz.BBBBBBBBBB.zzzB...",
        "..zzz.BBBBBBBBBB..zzB...",
        "..zz..bbbbbbbbbb...zz...",
        "......bbbbbbbbbb........",
        "......BBBBBBBBBB........",
        "......zzzz..zzzz........",
        "......zzzz..zzzz........",
        "......ZZZZ..ZZZZ........",
        ".....BBBBB..BBBBB.......",
        "........................",
    ],
}

# =====================================================================================
# Items
# =====================================================================================
SWORD = [
    "................",
    ".............aa.",
    "............aaa.",
    "...........aaA..",
    "..........aaA...",
    ".........aaA....",
    "........aaA.....",
    ".......aaA......",
    "....y.aaA.......",
    ".....yyA........",
    ".....Byy........",
    "....B...y.......",
    "...B............",
    "..y.............",
    "................",
    "................",
]
BOOTS = [
    "................",
    "................",
    "................",
    "..aaa....aaa....",
    "..aAa....aAa....",
    "..aaa....aaa....",
    "..aaa....aaa....",
    "..aaa....aaa....",
    "..aaaa...aaaa...",
    "..aaaaa..aaaaa..",
    "..AAAAA..AAAAA..",
    "................",
]
STAFF = [
    "................",
    "...........xx...",
    "..........xxxx..",
    "..........xxxx..",
    "...........xa...",
    "..........aa....",
    ".........aa.....",
    "........aa......",
    ".......aa.......",
    "......aa........",
    ".....aa.........",
    "....aa..........",
    "...aa...........",
    "..aA............",
    "................",
]
BARRICADE = [
    "................",
    "................",
    "..a...a...a...a.",
    "..a...a...a...a.",
    ".aAa.aAa.aAa.aAa",
    ".aAa.aAa.aAa.aAa",
    "AAAAAAAAAAAAAAAA",
    ".aAa.aAa.aAa.aAa",
    ".aAa.aAa.aAa.aAa",
    "AAAAAAAAAAAAAAAA",
    ".aAa.aAa.aAa.aAa",
    ".aAa.aAa.aAa.aAa",
    "................",
]
TOWER = [
    "................",
    "...aa..aa..aa...",
    "...aaaaaaaaaa...",
    "...AAAAAAAAAA...",
    "....aaaaaaaa....",
    "....aAaaaaAa....",
    "....aaakkaaa....",
    "....aaakkaaa....",
    "....aAaaaaAa....",
    "....aaaaaaaa....",
    "....aaaBBaaa....",
    "....aaaBBaaa....",
    "...AAAAAAAAAA...",
    "................",
]
TOTEM = [
    "................",
    ".......x........",
    "......xxx.......",
    ".....xxwxx......",
    "....xxxxxxx.....",
    ".....xxxxx......",
    "......xxx.......",
    ".......x........",
    ".......b........",
    "......aba.......",
    ".......b........",
    ".......b........",
    ".......b........",
    ".....AAAAA......",
    "....aaaaaaa.....",
    "................",
]
PICKAXE = [
    "................",
    "................",
    ".....aaaaa......",
    "...aaAAAAAaa....",
    "..aA...b...Aa...",
    "..a....b....a...",
    ".......b........",
    ".......b........",
    ".......b........",
    ".......b........",
    ".......B........",
    ".......B........",
    ".......B........",
    "................",
]
AXE = [
    "................",
    "................",
    "........aaa.....",
    ".......aaaaa....",
    "......baaaaaa...",
    "......baaaaAa...",
    "......b.aaAA....",
    "......b...A.....",
    "......b.........",
    "......b.........",
    "......B.........",
    "......B.........",
    "......B.........",
    "................",
]
ROCK = [
    "................",
    "................",
    "................",
    "................",
    "................",
    ".....gggg.......",
    "...gggglggg.....",
    "..gggllgggGg....",
    "..ggggggggGGg...",
    ".gggGgggggGGgg..",
    ".GggGGgggGGGgG..",
    "..GGGGGGGGGGGG..",
    "................",
]
INGOT = [
    "................",
    "................",
    "................",
    "................",
    "................",
    "................",
    "....llllllll....",
    "...lgggggggGl...",
    "..lggggggggGGl..",
    ".GGGGGGGGGGGGGG.",
    ".GGGGGGGGGGGGGG.",
    "................",
]
GEM = [
    "................",
    "................",
    "................",
    "......cccc......",
    ".....cwcccc.....",
    "....cwccccCC....",
    "....cccccCCC....",
    ".....cccCCC.....",
    "......ccCC......",
    ".......cC.......",
    "................",
]
LOG = [
    "................",
    "................",
    "................",
    "................",
    "................",
    "..aaaaaaaaaxxx..",
    ".aAaaaAaaaxyyyx.",
    ".aaaAaaaAaxyxyx.",
    ".aAaaaAaaaxyyyx.",
    "..AAAAAAAAAxxx..",
    "................",
]
COIN = [
    "................",
    "................",
    "................",
    "................",
    ".....yyyyyy.....",
    "....yyYYYYyy....",
    "....yYyyyyYy....",
    "....yYyYYyYy....",
    "....yYyYYyYy....",
    "....yYyyyyYy....",
    "....yyYYYYyy....",
    ".....yyyyyy.....",
    "................",
]
SOUL = [
    "................",
    "................",
    ".......p........",
    "......pp........",
    "......ppp.......",
    ".....ppwpp......",
    "....ppwwwpp.....",
    "....pwwwwwp.....",
    "....pwkwkwp.....",
    "....ppwwwpp.....",
    ".....ppppp......",
    "......p.p.......",
    "................",
]
HOURGLASS = [
    "................",
    "................",
    "....BBBBBBBB....",
    ".....wttttw.....",
    "......wttw......",
    ".......tt.......",
    "......w..w......",
    ".....w.tt.w.....",
    ".....wttttw.....",
    "....BBBBBBBB....",
    "................",
]
SPEAKER = [
    "................",
    "................",
    "......y.........",
    ".....yy...y.....",
    "..yyyyy....y....",
    "..yyyyy..y.y....",
    "..yyyyy..y.y....",
    "..yyyyy....y....",
    ".....yy...y.....",
    "......y.........",
    "................",
]
ARROW = [
    "...l....",
    "..lll...",
    "...b....",
    "...b....",
    "...b....",
    "...b....",
    "..w.w...",
    "..w.w...",
]
ORB = [
    "........",
    "..cccc..",
    ".cwwccc.",
    ".cwcccc.",
    ".cccccC.",
    ".ccccCC.",
    "..cCCC..",
    "........",
]

STAT_ICONS = [
    ("stat_hp", [".rrr.rrr.", "rrwrrrrrr", "rrrrrrrrr", ".rrrrrrr.", "..rrrrr..", "...rrr...", "....r...."], {"r": "#e04848"}),
    ("stat_atk", ["........l", ".......ll", "......ll.", ".....ll..", "y...ll...", ".y.ll....", "..yl.....",
                  ".B.y.....", "B........"], {}),
    ("stat_spd", [".....xx..", "....xx...", "...xx....", "..xxxxx..", "....xx...", "...xx....", "..xx.....",
                  ".x......."], {"x": "#a0e040"}),
    ("stat_mag", ["....c....", "....c....", "...ccc...", "ccccccccc", ".ccccccc.", "..ccccc..", "..cc.cc..",
                  ".cc...cc."], {"c": "#b48cff"}),
    ("lock", ["..ggggg..", ".gg...gg.", ".g.....g.", "yyyyyyyyy", "yYYYYYYYy", "yYYYkYYYy", "yYYYkYYYy",
              "yYYYYYYYy", "yyyyyyyyy"], {}),
    ("check", [".......n", "......nn", "n....nn.", "nn..nn..", ".nnnn...", "..nn...."], {"n": "#6ad04a"}),
]


def canopy(rnd, rx, ry):
    """A leafy blob used to dress the talent tree."""
    img = new(2 * rx + 2, 2 * ry + 2)
    cx, cy = rx, ry
    light, mid, dark = hexc("#7cc45a"), hexc("#4c9a3c"), hexc("#357a2e")
    for y in range(img.height):
        for x in range(img.width):
            dx, dy = (x - cx) / rx, (y - cy) / ry
            d = dx * dx + dy * dy
            if d <= 1.0 + rnd.uniform(-0.12, 0.05):
                s = dx + dy
                c = light if s < -0.7 else (dark if s > 0.5 else mid)
                if rnd.random() < 0.1:
                    c = dark if c != dark else mid
                put(img, x, y, c)
    return outline(img)


TIER = {
    1: {"a": "#b07a42", "A": "#6e4422"},
    2: {"a": "#aaa69e", "A": "#66625c"},
    3: {"a": "#c8d6e0", "A": "#5e7888"},
}
BOOT_TIER = {
    1: {"a": "#9a6038", "A": "#5e3820"},
    2: {"a": "#8e8a84", "A": "#56524c"},
    3: {"a": "#aebccc", "A": "#4e6676"},
}
ORB_TIER = {1: "#6ad04a", 2: "#e8a040", 3: "#7fe0f0"}


SPECIALS = {
    "chaman": ([
        "..o.o.......w...",
        "...ooo.....www..",
        "...mmmm....wkw..",
        ".m.mmmmm.m..b...",
        ".mmmrmrmmm..b...",
        "...mmmmm....b...",
        "....mwm.....b...",
        "...pppppp..mb...",
        "..ppppppppmmb...",
        "..pppcpppp..b...",
        "..pppppppp..b...",
        "..pPPPPPPp..b...",
        "...pppppp...b...",
        "....mm.mm...b...",
        "....MM.MM.......",
        "................",
    ], {}),
    "bombardier": ([
        "..........yo....",
        ".........B......",
        "......FFFFF.....",
        ".....FFGFFFF....",
        ".....FGFFFFF....",
        ".....FFFFFFF....",
        "..m.mmFFFFFmm.m.",
        "..mmmrmmmmrmmm..",
        "...mmmmmmmmmm...",
        ".....mwwwwm.....",
        "...mBBBBBBBBm...",
        "....BBbbbbBB....",
        "....bbbbbbbb....",
        ".....mm..mm.....",
        ".....MM..MM.....",
        "................",
    ], {}),
    "bouclier": ([
        "................",
        ".....qqqqqq.....",
        "....qqqqqqqq....",
        "....qrqqqqrq....",
        "....qqqqqqqq....",
        "....qwqqqqwq....",
        ".UUUUUUU.qqq....",
        ".UgggggU.RRRqq..",
        ".UgyyygU.RRRRqq.",
        ".UgyUygU.RRRRqq.",
        ".UgyyygU.RRRR...",
        ".UgggggU.BBBB...",
        "..UUUUU..QQQ....",
        "...UUU...QQQ....",
        ".........BBBB...",
        "................",
    ], {}),
    "archer_gob": ([
        "................",
        "................",
        ".....BBBBBB.....",
        "..m.BBBBBBBB.m..",
        "..mmBmmmmmmBmm..",
        "...mmmrmmrmmm...",
        "....mmmmmmmm.b..",
        ".....mwmmwm.b.w.",
        "......mmmm..b.w.",
        "....hhhhhhhhb.w.",
        "...mhhhhhhhhmbw.",
        "....hhBbbBhh.b..",
        "....hhhhhhhh.b..",
        ".....mm..mm.....",
        ".....MM..MM.....",
        "................",
    ], {}),
}

BOSSES = {
    "roi_gobelin": ([
        "........................",
        ".........y.yy.y.........",
        ".........yyyyyy.........",
        ".........YcYYcY.........",
        "....mm..mmmmmmmm..mm....",
        ".....mmmmmmmmmmmmmm.....",
        "......mmmrrmmmrrmm......",
        "......mmmmmmmmmmmm......",
        ".......mmwmwwmwmm.......",
        "........mmmmmmmm....y...",
        ".....RRRRRRRRRRRRRR.yyy.",
        "....RRRryyyyyyyyrRRR.y..",
        "....RRrryyyYYyyyrrRRmb..",
        "...RRRrryyyyyyyyrrRRRb..",
        "...RRRrrrrrrrrrrrrRRRb..",
        "...RRRrrrrYYYYrrrrRRRb..",
        "...RRRrrrrrrrrrrrrRRRb..",
        "....RRRrrrrrrrrrrRRR.b..",
        ".......mmmm..mmmm.......",
        ".......mmmm..mmmm.......",
        ".......MMMM..MMMM.......",
        "......BBBBB..BBBBB......",
        "........................",
    ], {}),
    "alpha_loup": ([
        "........................",
        "........................",
        "...F..F.................",
        "...FF.FF................",
        "...FFFFFF...............",
        "..FFcFFFFF..............",
        ".FFFFFFFFFF.........FFF.",
        "kFFFFFFFFFFFFFFFFFFFFF..",
        ".wwFFFFFFFFFFFFFFFFFFF..",
        "..wFFFfffFFFFFFFFFFFF...",
        "....FFfffffFFFFFFFFFF...",
        "....FFffffFFFFFFFFFFF...",
        "....FFF.FFF....FFF.FFF..",
        "....FF..FF.....FF..FF...",
        "....F...F......F...F....",
        "...FF..FF.....FF..FF....",
        "........................",
    ], {"F": "#4a4658", "f": "#8a86a0", "c": "#f05050"}),
    "chef_orc": ([
        "........................",
        "...w..............w.....",
        "...ww............ww.....",
        "....wwGGGGGGGGGGww......",
        ".....GGGGGGGGGGGG.......",
        ".....GqqqqqqqqqqG..l....",
        ".....qqrrqqqqrrqq..ll...",
        ".....qqqqqqqqqqqq.lll...",
        ".....qwqqqqqqqqwq.llb...",
        "......qqqqqqqqqq...b....",
        "...qqRRRRRRRRRRRRqq.b...",
        "..qqqRRGGRRRRGGRRqqqb...",
        "..qqqRRRRRRRRRRRRqqqb...",
        "..qq.RRRyyyyyyRRR.qqb...",
        "..qq.RRRRRRRRRRRR.qqb...",
        ".....BBBBBBBBBBBB...b...",
        ".....QQQQQ..QQQQQ.......",
        ".....QQQQQ..QQQQQ.......",
        ".....QQQQQ..QQQQQ.......",
        "....BBBBBB..BBBBBB......",
        "........................",
    ], {}),
}


def titan_rows():
    rows = list(ENEMIES["ogre"])
    rows[1] = "........GGGGGGGG........"
    rows[2] = ".......GggggggggG......."
    rows[3] = "......GgzzzzzzzzgG......"
    return [r.replace("k", "i") for r in rows]


def gen_characters():
    for name, rows in UNITS.items():
        save(from_ascii(name, rows), "units/" + name)
        save(from_ascii(name, breathe(rows)), "units/%s_1" % name)
    all_enemies = {k: (v, {}) for k, v in ENEMIES.items()}
    all_enemies.update(SPECIALS)
    all_enemies.update(BOSSES)
    all_enemies["titan"] = (titan_rows(), {"B": "#4e5664", "b": "#8a929e", "z": "#a8785a", "Z": "#6e4a34",
                                           "i": "#ff3a2a", "G": "#5e6676", "g": "#9aa2ae"})
    for name, (rows, pal) in all_enemies.items():
        save(from_ascii(name, rows, pal), "enemies/" + name)
        save(from_ascii(name, breathe(rows), pal), "enemies/%s_1" % name)


def gen_items():
    for t in (1, 2, 3):
        save(from_ascii("epee", SWORD, TIER[t]), "items/epee_%d" % t)
        save(from_ascii("bottes", BOOTS, BOOT_TIER[t]), "items/bottes_%d" % t)
        pal = dict(TIER[t])
        pal["a"] = ["#8a5a32", "#7a6a5a", "#4e5a66"][t - 1]
        pal["A"] = ["#5a3820", "#4e4238", "#2e3640"][t - 1]
        pal["x"] = ORB_TIER[t]
        save(from_ascii("baton", STAFF, pal), "items/baton_%d" % t)
        save(from_ascii("barricade", BARRICADE, TIER[t]), "structures/barricade_%d" % t)
        save(from_ascii("tour", TOWER, TIER[t]), "structures/tour_%d" % t)
        save(from_ascii("soin", TOTEM, TIER[t]), "structures/soin_%d" % t)
    iron = {"a": "#c8d6e0", "A": "#5e7888"}
    steel = {"a": "#9ad8f0", "A": "#3a7aa0"}
    save(from_ascii("pioche_2", PICKAXE, iron), "items/pioche_2")
    save(from_ascii("pioche_3", PICKAXE, steel), "items/pioche_3")
    save(from_ascii("hache_2", AXE, iron), "items/hache_2")
    save(from_ascii("hache_3", AXE, steel), "items/hache_3")

    save(from_ascii("pierre", ROCK, {"g": "#9a968e", "G": "#64605a", "l": "#c8c4bc"}), "res/pierre")
    save(from_ascii("fer", INGOT, {"g": "#8fa6b4", "G": "#4e6674", "l": "#d0e0ea"}), "res/fer")
    save(from_ascii("diamant", GEM, {}), "res/diamant")
    save(from_ascii("chene", LOG, {"a": "#8a5a32", "A": "#5e3a1e", "x": "#6e4626", "y": "#d8a868"}), "res/chene")
    save(from_ascii("bouleau", LOG, {"a": "#ece4d0", "A": "#4a4440", "x": "#a08a6a", "y": "#f0dcb0"}), "res/bouleau")
    save(from_ascii("multicolore", LOG, {"a": "#d070c8", "A": "#5a8ae0", "x": "#7a3a90", "y": "#f0c060"}),
         "res/multicolore")
    save(from_ascii("coin", COIN, {}), "icons/coin")
    save(from_ascii("soul", SOUL, {"p": "#a68cff", "w": "#e6dcff"}), "icons/soul")
    save(from_ascii("hourglass", HOURGLASS, {"w": "#cfe8f0"}), "icons/hourglass")
    save(from_ascii("speaker", SPEAKER, {}), "icons/speaker")
    # Muted speaker: same icon with a red slash across it.
    off = from_ascii("speaker_off", SPEAKER, {}, do_outline=False)
    for i in range(12):
        for t in (0, 1):
            put(off, 13 - i + t, i, hexc("#e03a2a"))
    save(outline(off), "icons/speaker_off")
    save(from_ascii("pearl", ["." * 16, "." * 16, "." * 16, "......bbbb......", ".....bahabb.....", "....baahaabb....",
                              "....baaaaabc....", "....baaaaabc....", ".....bbbbbc.....", "......cccc......", "." * 16],
                    {"a": "#f4eef4", "b": "#d8c8e0", "c": "#a890b8", "h": "#ffffff"}), "icons/pearl")
    gear = ["................", ".......gg.......", "...g..gggg..g...", "...ggggggggggg..", "....ggg...ggg...",
            "..gggg.....gggg.", "..ggg.......ggg.", "..gggg.....gggg.", "....ggg...ggg...", "...ggggggggggg..",
            "...g..gggg..g...", ".......gg.......", "................"]
    save(from_ascii("gear", gear, {"g": "#c8ccd4"}), "icons/gear")
    for name, rows, pal in STAT_ICONS:
        save(from_ascii(name, rows, pal), "icons/" + name)
    save(canopy(random.Random(21), 14, 10), "icons/leaves")
    save(canopy(random.Random(22), 11, 8), "icons/leaves_small")
    body = "..B" + "b" * 10 + "B.."
    band = ".." + "Y" * 12 + ".."
    chest = ["." * 16, "." * 16, "...B" + "B" * 8 + "B...", body, body, band,
             "..B" + "bbbb" + "yy" + "bbbb" + "B..", "..B" + "bbbb" + "YY" + "bbbb" + "B..", body, body, band, "." * 16]
    save(from_ascii("chest", chest, {}), "icons/chest")
    save(from_ascii("arrow", ARROW, {}), "fx/arrow")
    save(from_ascii("orb", ORB, {}), "fx/orb")
    save(from_ascii("fireball", ORB, {"c": "#f08030", "w": "#fff0a0", "C": "#c03a20"}), "fx/fireball")
    # Element badges.
    for name, (c1, c2) in {"feu": ("#e0503a", "#f8c040"), "vent": ("#4aa0e0", "#e8f4ff"),
                           "bois": ("#4caf50", "#b8f08a")}.items():
        img = new(7, 7)
        for y in range(7):
            for x in range(7):
                if abs(x - 3) + abs(y - 3) <= 3:
                    img.putpixel((x, y), hexc(c1))
        img.putpixel((3, 2), hexc(c2))
        img.putpixel((2, 3), hexc(c2))
        img.putpixel((3, 3), hexc(c2))
        save(outline(img), "icons/elem_" + name)


# =====================================================================================
# Town pieces
# =====================================================================================
def bricks(img, x0, y0, w, h, base, mortar, rnd, bh=3, bw=6):
    for y in range(h):
        row = y // bh
        for x in range(w):
            if y % bh == bh - 1 or (x + (row % 2) * (bw // 2)) % bw == bw - 1:
                c = mortar
            else:
                c = vary(base, rnd, 8)
            put(img, x0 + x, y0 + y, c)


def tiles(img, x0, y0, w, h, base, rnd):
    for y in range(h):
        for x in range(w):
            r = y // 2
            c = base
            if y % 2 == 1:
                c = sh(base, 0.78)
            elif (x + (r % 2) * 2) % 4 == 0:
                c = sh(base, 0.9)
            if y == 0:
                c = sh(base, 1.18)
            put(img, x0 + x, y0 + y, vary(c, rnd, 4))


def planks_v(img, x0, y0, w, h, base, rnd):
    for y in range(h):
        for x in range(w):
            c = sh(base, 0.72) if x % 4 == 3 else vary(base, rnd, 6)
            put(img, x0 + x, y0 + y, c)


def timber(img, x0, y0, w, h, rnd):
    plaster = hexc("#e6d8b8")
    beam = hexc("#5a3820")
    for y in range(h):
        for x in range(w):
            c = vary(plaster, rnd, 6)
            if y == 0 or y == h - 1 or x == 0 or x == w - 1 or x % 7 == 0 or y == h // 2:
                c = beam
            put(img, x0 + x, y0 + y, c)


def window(img, x, y, lit=True):
    rect(img, x, y, 4, 4, hexc("#3a2414"))
    rect(img, x + 1, y + 1, 2, 2, hexc("#f4d070") if lit else hexc("#3a4a5a"))


def door(img, x, y, w=4, h=6):
    rect(img, x, y, w, h, hexc("#4a2c14"))
    for yy in range(y + 1, y + h):
        put(img, x + w // 2, yy, hexc("#3a2010"))
    put(img, x, y, CLEAR if False else hexc("#3a2010"))
    put(img, x + w - 1, y + h // 2, hexc("#f0c040"))


ROOFS = ["#b84a36", "#a8583a", "#7a4a8a", "#4a5a8a", "#8a3a3a", "#5a7a3a"]


def house(rnd, w, roof_col, stone=False):
    rh = max(6, w // 2 - 2)
    wh = max(8, int(w * 0.45))
    oy = 4
    img = new(w, oy + rh + wh)
    cx = rnd.randint(2, w - 6)
    bricks(img, cx, 1, 3, oy + 2, hexc("#8e8a84"), hexc("#5e5a56"), rnd, 2, 3)
    tiles(img, 0, oy, w, rh, hexc(roof_col), rnd)
    wy = oy + rh
    if stone:
        bricks(img, 1, wy, w - 2, wh, hexc("#a8a298"), hexc("#6e6a64"), rnd)
    else:
        timber(img, 1, wy, w - 2, wh, rnd)
    door(img, w // 2 - 2, wy + wh - 6)
    window(img, 3, wy + 2, rnd.random() < 0.7)
    if w > 14:
        window(img, w - 7, wy + 2, rnd.random() < 0.7)
    return outline(img)


def tree(rnd, r=6):
    img = new(2 * r + 3, 2 * r + 7)
    cx, cy = r + 1, r + 1
    rect(img, cx - 1, cy + r - 2, 3, 6, hexc("#5a3820"))
    light, mid, dark = hexc("#7cc45a"), hexc("#4c9a3c"), hexc("#357a2e")
    for y in range(img.height):
        for x in range(img.width):
            dx, dy = x - cx, y - cy
            if dx * dx + dy * dy <= r * r + rnd.randint(-2, 2):
                s = dx + dy
                c = light if s < -r * 0.6 else (dark if s > r * 0.5 else mid)
                if rnd.random() < 0.08:
                    c = dark
                put(img, x, y, c)
    return outline(img)


def pine(rnd, h=18):
    w = h * 2 // 3 + 1
    img = new(w, h + 3)
    cx = w // 2
    rect(img, cx - 1, h - 2, 2, 5, hexc("#5a3820"))
    cols = [hexc("#2e6e3c"), hexc("#3f8a4a"), hexc("#56a060")]
    tiers = 3
    for t in range(tiers):
        top = t * (h // 4)
        bottom = top + h // 2
        for y in range(top, min(bottom, h - 1)):
            half = int((y - top + 1) * (w / 2) / (bottom - top))
            for x in range(cx - half, cx + half + 1):
                c = cols[1]
                if x < cx - half + 2:
                    c = cols[2]
                elif x > cx + half - 2:
                    c = cols[0]
                put(img, x, y, vary(c, rnd, 5))
    return outline(img)


def bush(rnd):
    img = new(9, 6)
    for y in range(6):
        for x in range(9):
            if ((x - 4) / 4.5) ** 2 + ((y - 3.5) / 3) ** 2 <= 1:
                put(img, x, y, vary(hexc("#4c9a3c") if y > 2 else hexc("#6cb850"), rnd, 8))
    if rnd.random() < 0.5:
        put(img, 3, 2, hexc("#e05050"))
        put(img, 6, 3, hexc("#f0e070"))
    return outline(img)


def mine_building(rnd):
    img = new(76, 50)
    pts = [(0, 50), (6, 30), (16, 14), (30, 4), (46, 2), (60, 10), (70, 24), (76, 50)]
    # Scanline fill of the hill polygon.
    for y in range(50):
        xs = []
        for i in range(len(pts)):
            (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % len(pts)]
            if (y1 <= y < y2) or (y2 <= y < y1):
                xs.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
        xs.sort()
        for j in range(0, len(xs) - 1, 2):
            for x in range(int(xs[j]), int(xs[j + 1]) + 1):
                base = hexc("#8e8478") if (x + y) % 9 else hexc("#7a7064")
                if x + y < 40:
                    base = hexc("#a49a8c")
                put(img, x, y, vary(base, rnd, 10))
    for _ in range(18):
        rx, ry = rnd.randint(8, 66), rnd.randint(10, 46)
        if img.getpixel((rx, ry))[3]:
            rect(img, rx, ry, 3, 2, hexc("#5e564c"))
    for x in range(14, 62):  # grass tufts on the slope tops
        for y in range(50):
            if img.getpixel((x, y))[3]:
                if rnd.random() < 0.5:
                    put(img, x, y, hexc("#5e9a4a"))
                break
    rect(img, 24, 20, 28, 4, hexc("#7a4e26"))
    rect(img, 26, 24, 4, 26, hexc("#7a4e26"))
    rect(img, 46, 24, 4, 26, hexc("#7a4e26"))
    for y in range(24, 50):
        for x in range(30, 46):
            put(img, x, y, sh(hexc("#3a2a2a"), 0.5 + 0.5 * (y - 24) / 26 * 0.3))
    for x in range(24, 52):
        put(img, x, 20, hexc("#9a6a3a"))
    rect(img, 31, 46, 14, 1, hexc("#5a5a60"))
    rect(img, 31, 48, 14, 1, hexc("#5a5a60"))
    rect(img, 22, 26, 2, 3, hexc("#f4d070"))  # lantern
    put(img, 22, 25, hexc("#3a2414"))
    # Mine cart full of ore.
    rect(img, 54, 40, 12, 6, hexc("#6e6a64"))
    rect(img, 54, 40, 12, 1, hexc("#9a968e"))
    for i, c in enumerate(["#9a968e", "#5f7d8c", "#7fe0f0", "#9a968e", "#5f7d8c"]):
        rect(img, 55 + i * 2, 38 - (i % 2), 2, 2, hexc(c))
    rect(img, 55, 46, 3, 3, hexc("#2a2a2a"))
    rect(img, 62, 46, 3, 3, hexc("#2a2a2a"))
    return outline(img)


def townhall_building(rnd):
    img = new(64, 62)
    bricks(img, 6, 42, 52, 20, hexc("#a8a298"), hexc("#6e6a64"), rnd)
    timber(img, 4, 26, 56, 16, rnd)
    tiles(img, 2, 10, 60, 16, hexc("#b84a36"), rnd)
    # Tower with pointed roof and clock.
    timber(img, 26, 12, 12, 16, rnd)
    for y in range(0, 12):
        half = y // 2 + 1
        for x in range(32 - half, 32 + half):
            put(img, x, y, vary(hexc("#c05a40") if x < 32 else hexc("#9a3a2a"), rnd, 4))
    for y in range(15, 22):
        for x in range(29, 36):
            if (x - 32) ** 2 + (y - 18) ** 2 <= 10:
                put(img, x, y, hexc("#f4ecd8"))
    put(img, 32, 16, OUTLINE)
    put(img, 32, 17, OUTLINE)
    put(img, 33, 18, OUTLINE)
    # Door and windows.
    rect(img, 27, 50, 10, 12, hexc("#4a2c14"))
    rect(img, 28, 49, 8, 1, hexc("#4a2c14"))
    for yy in range(50, 62):
        put(img, 32, yy, hexc("#3a2010"))
    put(img, 30, 56, hexc("#f0c040"))
    put(img, 34, 56, hexc("#f0c040"))
    for x in (10, 18, 42, 50):
        window(img, x, 30)
        window(img, x, 47)
    for x in (22, 39):
        rect(img, x, 44, 3, 10, hexc("#c8402e"))
        rect(img, x, 47, 3, 1, hexc("#f0c040"))
    return outline(img)


def sawmill_building(rnd):
    img = new(76, 50)
    tiles(img, 4, 6, 52, 14, hexc("#8a5a32"), rnd)
    planks_v(img, 6, 20, 48, 28, hexc("#a8763e"), rnd)
    rect(img, 22, 30, 14, 18, hexc("#2e2014"))
    for y in range(32, 46):  # saw blade inside the doorway
        for x in range(23, 36):
            d = (x - 29) ** 2 + (y - 39) ** 2
            if d <= 30:
                put(img, x, y, hexc("#b8c0c8") if d > 4 else hexc("#5e6670"))
    window(img, 10, 26)
    window(img, 42, 26)
    # Water wheel.
    cx, cy, r = 62, 32, 12
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r, cx + r + 1):
            d = (x - cx) ** 2 + (y - cy) ** 2
            if r * r - 2 * r <= d <= r * r + 1:
                put(img, x, y, hexc("#7a4e26"))
            elif d < r * r and (x == cx or y == cy or x - cx == y - cy or x - cx == cy - y):
                put(img, x, y, hexc("#9a6a3a"))
    rect(img, cx - 2, cy - 2, 4, 4, hexc("#5a3820"))
    for x in range(48, 76):
        for y in range(44, 50):
            put(img, x, y, vary(hexc("#4a90d0") if (x + y) % 5 else hexc("#9ad0f0"), rnd, 6))
    for i, (lx, ly) in enumerate([(0, 42), (6, 42), (3, 37)]):
        for y in range(5):
            for x in range(5):
                if (x - 2) ** 2 + (y - 2) ** 2 <= 5:
                    put(img, lx + x, ly + y, hexc("#d8a868") if (x - 2) ** 2 + (y - 2) ** 2 > 1 else hexc("#8a5a32"))
    return outline(img)


def forge_building(rnd):
    img = new(64, 48)
    bricks(img, 36, 0, 8, 14, hexc("#8e8a84"), hexc("#5e5a56"), rnd, 3, 4)
    rect(img, 36, 0, 8, 1, hexc("#2a2a2a"))
    tiles(img, 2, 8, 48, 13, hexc("#4e4e60"), rnd)
    bricks(img, 4, 21, 44, 26, hexc("#9a9288"), hexc("#625c56"), rnd)
    for y in range(30, 47):  # furnace
        for x in range(10, 25):
            if y > 33 or (x - 17) ** 2 + (y - 33) ** 2 <= 49:
                t = (y - 30) / 17
                put(img, x, y, hexc("#f4d35e") if abs(x - 17) < 3 and y > 38 else (hexc("#e8702a") if t > 0.3 else hexc("#b83a1a")))
    window(img, 32, 27)
    door(img, 36, 38, 6, 9)
    # Anvil.
    rect(img, 52, 38, 11, 3, hexc("#4a4a52"))
    rect(img, 55, 41, 5, 3, hexc("#3a3a42"))
    rect(img, 53, 44, 9, 2, hexc("#3a3a42"))
    rect(img, 50, 38, 3, 2, hexc("#4a4a52"))
    return outline(img)


def gate_building(rnd):
    img = new(84, 56)
    for tx in (0, 62):
        bricks(img, tx, 14, 22, 42, hexc("#a8a298"), hexc("#6e6a64"), rnd)
        for y in range(0, 16):
            half = int(y * 0.75) + 1
            for x in range(tx + 11 - half, tx + 11 + half):
                put(img, x, y, vary(hexc("#5a6a9a") if x < tx + 11 else hexc("#3e4a74"), rnd, 4))
        rect(img, tx + 10, 24, 2, 6, OUTLINE)
        rect(img, tx + 10, 38, 2, 6, OUTLINE)
    bricks(img, 22, 20, 40, 36, hexc("#9a948a"), hexc("#625e58"), rnd)
    for x in range(22, 62, 6):
        rect(img, x, 16, 4, 4, hexc("#9a948a"))
    for y in range(32, 56):
        for x in range(32, 52):
            if y > 40 or (x - 42) ** 2 + (y - 40) ** 2 <= 100:
                c = hexc("#1a1214")
                if (x - 32) % 3 == 0 or (y - 32) % 3 == 0:
                    c = hexc("#4a4a50")
                put(img, x, y, c)
    for x in (27, 54):
        rect(img, x, 24, 3, 12, hexc("#c8402e"))
        rect(img, x, 27, 3, 1, hexc("#f0c040"))
    return outline(img)


def villager(rnd, shirt, hair, frame):
    rows = [
        "..hhhh..",
        "..ssss..",
        "..sksk..",
        "...ss...",
        ".dddddd.",
        "sdddddds",
        ".dddddd.",
        ".BBBBBB.",
    ]
    legs = [["..B..B..", "..B..B..", ".BB..BB."], ["..B.B...", ".B...B..", "BB...BB."]][frame]
    return from_ascii("villager", rows + legs, {"d": shirt, "h": hair})


FLAG = [
    ["rrrrrrr...", "rrryrrrrr.", "rryyyrrrrr", "rrryrrrrr.", "rrrrrrr..."],
    ["rrrrrrrrr.", "rrryrrrrrr", "rryyyrrrr.", "rrryrrrr..", "rrrrrrrrr."],
]


def grass(img, rnd, x0=0, y0=0, w=None, h=None):
    w = w or img.width
    h = h or img.height
    greens = [hexc("#6aa84f"), hexc("#62a048"), hexc("#72b056")]
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            put(img, x, y, rnd.choice(greens))
    for _ in range(w * h // 40):
        x, y = rnd.randint(x0, x0 + w - 1), rnd.randint(y0, y0 + h - 2)
        put(img, x, y, hexc("#4e8a3a"))
        put(img, x, y + 1, hexc("#4e8a3a"))
    for _ in range(w * h // 400):
        x, y = rnd.randint(x0, x0 + w - 1), rnd.randint(y0, y0 + h - 1)
        put(img, x, y, hexc(rnd.choice(["#f4f0e6", "#f0e070", "#e07090", "#90b0f0"])))


def ground_shadow(img, x, y, w, h, f=0.7):
    """Darkens an ellipse on the ground under an object whose sprite box is (x, y, w, h)."""
    cx, cy = x + w / 2.0 + 2, y + h - 1.5
    rx, ry = w * 0.48, max(2.0, h * 0.13)
    for yy in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for xx in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if 0 <= xx < img.width and 0 <= yy < img.height:
                if ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1.0:
                    img.putpixel((xx, yy), sh(img.getpixel((xx, yy)), f))


def cobble(img, rnd, x0, y0, w, h):
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            c = hexc("#b8a888")
            if (x // 3 + y // 2) % 2 == 0 and (x % 3 == 0 or y % 2 == 0):
                c = hexc("#9a8a6e")
            put(img, x, y, vary(c, rnd, 6))


def town_background():
    rnd = random.Random(7)
    W, H = 320, 143
    img = new(W, H)
    grass(img, rnd)
    # Streets (cobblestones).
    cobble(img, rnd, 30, 58, 270, 8)          # main street
    cobble(img, rnd, 150, 66, 12, 34)         # down to the plaza and the gate road
    cobble(img, rnd, 140, 66, 32, 26)         # plaza
    cobble(img, rnd, 60, 100, 200, 7)         # lower street
    cobble(img, rnd, 68, 107, 10, 20)         # to the forge door
    cobble(img, rnd, 244, 107, 10, 30)        # to the gate
    cobble(img, rnd, 156, 50, 10, 8)          # town hall steps
    cobble(img, rnd, 52, 52, 10, 6)           # mine path
    cobble(img, rnd, 258, 54, 10, 4)          # sawmill path
    # Town wall along the bottom.
    bricks(img, 0, 128, W, 15, hexc("#a8a298"), hexc("#6e6a64"), rnd)
    for x in range(0, W, 8):
        rect(img, x, 125, 5, 3, hexc("#a8a298"))
    rect(img, 0, 128, W, 1, hexc("#c8c2b8"))
    objs = []
    # Well in the plaza.
    well = new(12, 12)
    for y in range(12):
        for x in range(12):
            d = (x - 5.5) ** 2 + (y - 7) ** 2
            if d <= 22:
                put(well, x, y, hexc("#9a968e") if d > 8 else hexc("#2a4a7a"))
    rect(well, 1, 0, 1, 7, hexc("#5a3820"))
    rect(well, 10, 0, 1, 7, hexc("#5a3820"))
    rect(well, 0, 0, 12, 2, hexc("#8a3a2a"))
    objs.append((outline(well), 150, 72))
    # Market stalls.
    for (sx, sy, col) in [(114, 84, "#c8402e"), (178, 84, "#3f6ac8")]:
        st = new(16, 12)
        for x in range(16):
            for y in range(5):
                put(st, x, y, hexc(col) if (x // 3) % 2 == 0 else hexc("#f4f0e6"))
        rect(st, 1, 5, 1, 7, hexc("#5a3820"))
        rect(st, 14, 5, 1, 7, hexc("#5a3820"))
        rect(st, 0, 8, 16, 3, hexc("#8a5a32"))
        for i, c in enumerate(["#e05050", "#f0c040", "#6ad04a", "#e8802a"]):
            put(st, 3 + i * 3, 7, hexc(c))
        objs.append((outline(st), sx, sy))
    # Houses.
    for (x, y, w, stone) in [(98, 4, 22, False), (100, 30, 20, True), (196, 2, 24, False), (198, 30, 22, False),
                             (2, 64, 26, False), (8, 96, 22, True), (114, 104, 20, False), (178, 106, 20, True),
                             (134, 108, 18, False), (290, 66, 24, False), (284, 96, 26, True), (200, 104, 0, False)]:
        if w == 0:
            continue
        objs.append((house(rnd, w, rnd.choice(ROOFS), stone), x, y))
    # Trees and bushes.
    for (x, y) in [(2, 0), (300, 2), (304, 28), (0, 34), (118, 66), (186, 60), (96, 84), (204, 82),
                   (36, 88), (270, 86), (308, 112), (92, 110), (224, 110)]:
        objs.append((tree(rnd, rnd.randint(5, 7)), x, y))
    for (x, y) in [(60, 70), (126, 50), (194, 50), (30, 120), (104, 120), (170, 122), (290, 122), (216, 70)]:
        objs.append((bush(rnd), x, y))
    objs.sort(key=lambda o: o[2] + o[0].height)
    for (o, x, y) in objs:
        ground_shadow(img, x, y, o.width, o.height)
        o = shade_pass(o)
        img.paste(o, (x, y), o)
    return img


def combat_background():
    rnd = random.Random(11)
    W, H = 320, 164
    img = new(W, H)
    grass(img, rnd)
    # Road from the gate, with ruts and pebbles.
    for y in range(62, H):
        t = (y - 62) / (H - 62)
        left = int(130 - 32 * t)
        right = int(190 + 32 * t)
        for x in range(left, right):
            c = hexc("#c8a878")
            if x in (left, right - 1):
                c = hexc("#a88a5a")
            put(img, x, y, vary(c, rnd, 7))
        if rnd.random() < 0.6:
            put(img, rnd.randint(left + 2, right - 3), y, hexc("#8a7a5a"))
    # Forest on both sides.
    objs = []
    for _ in range(70):
        side = rnd.random() < 0.5
        x = rnd.randint(-6, 80) if side else rnd.randint(228, 314)
        y = rnd.randint(56, H - 10)
        if 96 < x < 222:
            continue
        objs.append((pine(rnd, rnd.randint(16, 24)), x, y))
    for _ in range(14):
        x = rnd.choice([rnd.randint(86, 112), rnd.randint(206, 230)])
        objs.append((bush(rnd), x, rnd.randint(70, H - 8)))
    objs.sort(key=lambda o: o[2] + o[0].height)
    for (o, x, y) in objs:
        ground_shadow(img, x, y, o.width, o.height)
        o = shade_pass(o)
        img.paste(o, (x, y), o)
    for y in range(62, 70):
        for x in range(52, 268):
            if x < 128 or x > 192:
                put(img, x, y, sh(img.getpixel((x, y)), 0.62 + 0.045 * (y - 62)))
    # Wall walkway (seen from above), front face, crenels, towers and gate.
    for y in range(0, 50):
        for x in range(66, 254):
            c = hexc("#b4ada0")
            if (x - 66) % 10 == 0 or y % 7 == 6:
                c = hexc("#948d80")
            put(img, x, y, vary(c, rnd, 5))
    bricks(img, 66, 50, 188, 12, hexc("#8e887c"), hexc("#5e5a52"), rnd)
    for x in range(66, 254, 10):
        rect(img, x, 46, 6, 5, hexc("#c4bdb0"))
        rect(img, x, 50, 6, 1, hexc("#6e6a62"))
    for cx in (66, 254):
        for y in range(0, 64):
            for x in range(cx - 14, cx + 14):
                d = (x - cx) ** 2 + (y - 34) ** 2
                if d <= 196 and y < 50:
                    put(img, x, y, vary(hexc("#c4bdb0") if d > 120 else hexc("#a8a194"), rnd, 4))
                elif 50 <= y < 64 and abs(x - cx) < 14:
                    put(img, x, y, vary(hexc("#8e887c") if (y % 3) else hexc("#5e5a52"), rnd, 5))
    for y in range(50, 62):  # gate
        for x in range(150, 170):
            c = hexc("#6e4c28") if (x - 150) % 4 else hexc("#4a3018")
            if y in (53, 58):
                c = hexc("#4a4a52")
            put(img, x, y, c)
    for x in (148, 170):
        rect(img, x, 48, 2, 14, hexc("#5e5a52"))
    for tx in (90, 120, 200, 230):  # torches on the wall face
        rect(img, tx, 54, 1, 4, hexc("#5a3820"))
        put(img, tx, 53, hexc("#f4d35e"))
        put(img, tx, 52, hexc("#e8702a"))
    return img


def title_background():
    rnd = random.Random(3)
    W, H = 320, 180
    img = new(W, H)
    top, bottom = hexc("#2a2a5a"), hexc("#e8906a")
    for y in range(110):
        t = y / 110
        for x in range(W):
            tt = t + (0.04 if (x + y) % 2 else -0.04)
            tt = max(0, min(1, tt))
            c = tuple(int(top[i] + (bottom[i] - top[i]) * tt) for i in range(3)) + (255,)
            put(img, x, y, c)
    for _ in range(60):
        put(img, rnd.randint(0, W - 1), rnd.randint(0, 50), hexc("#f4f0e6"))
    for y in range(70, 92):
        for x in range(230, 262):
            if (x - 246) ** 2 + (y - 92) ** 2 <= 220:
                put(img, x, y, hexc("#f8d080"))
    for layer, (col, base, amp) in enumerate([("#5a4a7a", 92, 26), ("#3e3a5e", 104, 18)]):
        for x in range(W):
            hgt = base - int(amp * abs(((x * (0.021 + layer * 0.013)) % 2) - 1)) - rnd.randint(0, 1)
            for y in range(hgt, H):
                put(img, x, y, hexc(col))
    for y in range(112, H):
        for x in range(W):
            put(img, x, y, vary(hexc("#3e6a3a") if y < 130 else hexc("#2e5a30"), rnd, 5))
    # Castle on the hill.
    hill = hexc("#355e34")
    for x in range(60, 260):
        hgt = 112 - int(16 * (1 - ((x - 160) / 100) ** 2))
        for y in range(hgt, 113):
            put(img, x, y, hill)
    castle = new(140, 70)
    bricks(castle, 10, 30, 120, 40, hexc("#6e6a7a"), hexc("#4a4656"), rnd)
    for x in range(10, 130, 8):
        rect(castle, x, 26, 5, 4, hexc("#6e6a7a"))
    for (tx, tw, th) in [(0, 18, 50), (122, 18, 50), (56, 28, 66)]:
        bricks(castle, tx, 70 - th, tw, th, hexc("#7a7688"), hexc("#4a4656"), rnd)
        for y in range(12):
            half = int((y + 1) * tw / 24) + 1
            for x in range(tx + tw // 2 - half, tx + tw // 2 + half):
                put(castle, x, 70 - th - 12 + y, hexc("#8a3a3a") if x < tx + tw // 2 else hexc("#6a2a2a"))
        for wy in range(70 - th + 6, 64, 10):
            rect(castle, tx + tw // 2 - 1, wy, 2, 3, hexc("#f4d070"))
    for y in range(52, 70):
        for x in range(62, 78):
            if y > 58 or (x - 70) ** 2 + (y - 58) ** 2 <= 64:
                put(castle, x, y, hexc("#1a1214"))
    rect(castle, 69, 0, 1, 6, hexc("#3a2414"))
    rect(castle, 70, 0, 6, 4, hexc("#c8402e"))
    castle = outline(castle)
    img.paste(castle, (90, 44), castle)
    for _ in range(30):
        x = rnd.choice([rnd.randint(-4, 70), rnd.randint(250, 316)])
        p = pine(rnd, rnd.randint(18, 30))
        img.paste(p, (x, rnd.randint(118, 160)), p)
    return img


def tile_texture(kind):
    rnd = random.Random(hash(kind) % 1000)
    img = new(32, 32)
    if kind == "cave":
        for y in range(32):
            for x in range(32):
                put(img, x, y, vary(hexc("#3a3234") if (x * 7 + y * 3) % 11 else hexc("#2e282a"), rnd, 6))
        for _ in range(6):
            x, y = rnd.randint(0, 30), rnd.randint(0, 30)
            rect(img, x, y, 2, 1, hexc("#4a4244"))
    elif kind == "planks":
        for y in range(32):
            for x in range(32):
                row = y // 6
                seam = y % 6 == 5 or (x + row * 11) % 16 == 15
                put(img, x, y, hexc("#2e1c10") if seam else vary(hexc("#4a3020") if row % 2 else hexc("#52351f"), rnd, 4))
    else:
        bricks(img, 0, 0, 32, 32, hexc("#45424a"), hexc("#2e2c32"), rnd, 8, 16)
    return img


# =====================================================================================
# Wood UI
# =====================================================================================
def wood_panel(dark=False):
    rnd = random.Random(5 if dark else 4)
    img = new(16, 16)
    a, b, seam = ("#4e3220", "#46301e", "#2a1a0e") if dark else ("#8a5a32", "#7e5230", "#4a2c16")
    for y in range(16):
        for x in range(16):
            row = (y - 2) // 4
            c = hexc(a) if row % 2 == 0 else hexc(b)
            if (y - 2) % 4 == 3:
                c = hexc(seam)
            put(img, x, y, vary(c, rnd, 4))
    for i in range(16):
        for (x, y) in ((i, 0), (i, 15), (0, i), (15, i)):
            put(img, x, y, OUTLINE)
        for (x, y) in ((i, 1), (1, i)):
            put(img, x, y, sh(hexc(a), 1.25))
        for (x, y) in ((i, 14), (14, i)):
            put(img, x, y, hexc(seam))
    for (x, y) in ((3, 3), (12, 3), (3, 12), (12, 12)):
        put(img, x, y, hexc("#c8c8d0"))
    return img


def wood_button(state, gold=False):
    img = new(16, 12)
    if gold:
        body, hi, lo = {"normal": ("#e8b030", "#f8e08a", "#a06a10"), "hover": ("#f4c440", "#fff0a8", "#b07a20"),
                        "pressed": ("#c8901e", "#a06a10", "#f0c860"), "disabled": ("#8a7a5a", "#a89a7a", "#5a4a3a")}[state]
    else:
        body, hi, lo = {"normal": ("#9a6a3a", "#c08a50", "#5e3a1e"), "hover": ("#b07a46", "#d8a060", "#6e4426"),
                        "pressed": ("#7a5230", "#5e3a1e", "#a87a48"), "disabled": ("#5e5048", "#74665c", "#3e342e")}[state]
    for y in range(12):
        for x in range(16):
            c = hexc(body)
            if y == 1:
                c = hexc(hi)
            elif y >= 10:
                c = hexc(lo)
            elif (x + y * 5) % 9 == 0:
                c = sh(hexc(body), 0.9)
            put(img, x, y, c)
    for i in range(16):
        put(img, i, 0, OUTLINE)
        put(img, i, 11, OUTLINE)
    for i in range(12):
        put(img, 0, i, OUTLINE)
        put(img, 15, i, OUTLINE)
    return img


def slot():
    img = new(12, 12)
    for y in range(12):
        for x in range(12):
            c = hexc("#2a1a10")
            if x == 1 or y == 1:
                c = hexc("#1a1008")
            if x == 10 or y == 10:
                c = hexc("#6e4a2a")
            put(img, x, y, c)
    for i in range(12):
        put(img, i, 0, OUTLINE)
        put(img, i, 11, OUTLINE)
        put(img, 0, i, OUTLINE)
        put(img, 11, i, OUTLINE)
    return img


def sign():
    img = new(20, 10)
    for y in range(10):
        for x in range(20):
            c = hexc("#a8763e") if y < 5 else hexc("#9a6a36")
            if y == 1:
                c = hexc("#c89058")
            if y == 8:
                c = hexc("#6e4426")
            put(img, x, y, c)
    for i in range(20):
        put(img, i, 0, OUTLINE)
        put(img, i, 9, OUTLINE)
    for i in range(10):
        put(img, 0, i, OUTLINE)
        put(img, 19, i, OUTLINE)
    put(img, 2, 4, hexc("#c8c8d0"))
    put(img, 17, 4, hexc("#c8c8d0"))
    return img


def main():
    gen_characters()
    gen_items()
    rnd = random.Random(1)
    save(shade_pass(mine_building(rnd)), "town/mine")
    save(shade_pass(townhall_building(rnd)), "town/hotel")
    save(shade_pass(sawmill_building(rnd)), "town/scierie")
    save(shade_pass(forge_building(rnd)), "town/forge")
    save(shade_pass(gate_building(rnd)), "town/porte")
    shirts = ["#c8402e", "#3f6ac8", "#4f9a3a", "#8a5a32", "#7a4ac4"]
    hairs = ["#6b3e1f", "#2a1a10", "#d8b050", "#8a3a1a", "#5a5a5a"]
    for i in range(5):
        for f in range(2):
            save(villager(rnd, shirts[i], hairs[i], f), "town/villager_%d_%d" % (i, f))
    for f in range(2):
        save(from_ascii("flag", FLAG[f], {}), "town/flag_%d" % f)
    save(town_background(), "bg/town")
    save(combat_background(), "bg/combat")
    save(title_background(), "bg/title")
    for kind in ("cave", "planks", "stone"):
        save(tile_texture(kind), "bg/tile_" + kind, 4)
    save(wood_panel(False), "ui/panel_wood", 3)
    save(wood_panel(True), "ui/panel_dark", 3)
    for state in ("normal", "hover", "pressed", "disabled"):
        save(wood_button(state, False), "ui/btn_wood_" + state, 3)
        save(wood_button(state, True), "ui/btn_gold_" + state, 3)
    save(slot(), "ui/slot", 3)
    save(sign(), "ui/sign", 3)
    print("art generated in", OUT)


if __name__ == "__main__":
    main()
