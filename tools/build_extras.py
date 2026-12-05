"""Extra art for the richer town/farm: a cobblestone road autotile (pack cobble texture + the pack's
grassy path edges), pink blossom tree variants, and a lamp post placeholder (the pack has none)."""
import os, sys, colorsys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_common import *
from PIL import Image

TS = tileset()
def tile_idx(i):
    return TS.crop(((i % 64) * T, (i // 64) * T, (i % 64) * T + T, (i // 64) * T + T))

SAND = list(range(449, 457)) + list(range(513, 520)) + [0]

def cobble_sheet():
    cob = tile_idx(961).copy()     # interior cobble of the stone set, warmed to a beige stone
    cp0 = cob.load()
    for y in range(T):
        for x in range(T):
            r, g, b, a = cp0[x, y]
            if a:
                h, l, s_ = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
                rr, gg, bb = colorsys.hls_to_rgb(0.09, min(0.86, l * 1.22 + 0.12), 0.10)
                cp0[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), a)
    sand_full = tile_idx(SAND[0])
    sand_cols = set(p[:3] for p in pixels(sand_full) if p[3] > 0)
    out = Image.new("RGBA", (16 * T, T), (0, 0, 0, 0))
    for i, idx in enumerate(SAND):
        if idx == 0: continue
        src = tile_idx(idx); dst = src.copy()
        sp, cp, dp = src.load(), cob.load(), dst.load()
        for y in range(T):
            for x in range(T):
                r, g, b, a = sp[x, y]
                if a == 0: continue
                if any(abs(r - c[0]) + abs(g - c[1]) + abs(b - c[2]) < 30 for c in sand_cols):
                    dp[x, y] = cp[x, y]
                else:
                    h, l, s_ = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
                    if (h < 0.12 or h > 0.9) and s_ > 0.15:     # brown edge shading -> slate
                        dp[x, y] = (118, 108, 100, a) if l < 0.45 else (152, 142, 132, a)
        out.alpha_composite(dst, (i * T, 0))
    out.alpha_composite(cob, (15 * T, 0))   # slot 15 = full cobble
    save(out, "tools", "cobble_autotile.png")
    return out

def pinkify(path_in, path_out):
    im = Image.open(path_in).convert("RGBA"); px = im.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = px[x, y]
            if a == 0: continue
            h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            if 0.18 < h < 0.48 and s > 0.2:          # leaf greens -> blossom pinks
                nh = 0.93; nl = min(0.92, l * 1.25 + 0.08); ns = min(1.0, s * 0.75)
                rr, gg, bb = colorsys.hls_to_rgb(nh, nl, ns)
                px[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), a)
    im.save(path_out)

LAMP = [
"....oooo....",
"...oYYYYo...",
"..oYwYYwYo..",
".ooooooooo..",
"..oMmmmMo...",
"..oYYYYYo...",
"..oYwwwYo...",
"..oYYYYYo...",
"..oMmmmMo...",
"...ooooo....",
".....oMo....",
".....oMo....",
".....oMo....",
".....oMo....",
".....oMo....",
".....oMo....",
".....oMo....",
".....oMo....",
".....oMo....",
".....oMo....",
".....oMo....",
"....oMMMo...",
"...oMmmmMo..",
"...oooooooo.",
"..xxxxxxxx..",
]
PAL = {".": (0, 0, 0, 0), "o": hexc("#181425"), "M": hexc("#3a4466"), "m": hexc("#5a6988"), "Y": hexc("#feae34"), "w": hexc("#fee761"), "x": (0, 0, 0, 60)}

def lamp():
    h = len(LAMP); w = max(len(r) for r in LAMP)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0)); p = im.load()
    for y, row in enumerate(LAMP):
        for x, ch in enumerate(row): p[x, y] = PAL[ch]
    save(im, "assets", "placeholder", "lamp_post.png")

def animal_icons():
    """Animal product icons cut from the tileset; the 'large' ones get a small gold star."""
    star = [(2, 0), (1, 1), (2, 1), (3, 1), (2, 2)]
    for name, (tx, ty) in {"egg": (50, 11), "milk": (50, 10), "wool": (48, 10), "truffle": (48, 11)}.items():
        im = TS.crop((tx * T, ty * T, tx * T + T, ty * T + T))
        save(im, "assets", "generated", "icons", name + ".png")
        if name in ("egg", "milk"):
            big = im.copy(); px = big.load()
            for (x, y) in star: px[11 + x, 1 + y] = (254, 231, 97, 255)
            for (x, y) in ((11, 1), (15, 1), (12, 3), (14, 3)): px[x, y] = (24, 20, 37, 255) if px[x, y][3] == 0 else px[x, y]
            save(big, "assets", "generated", "icons", "large_" + name + ".png")

def weather_icons():
    """Small 16x16 HUD icons for each weather type, drawn in the game's warm palette."""
    from PIL import ImageDraw
    OUT = (24, 20, 37, 255)      # outline
    SUN = (254, 174, 52, 255); SUN_D = (228, 120, 38, 255)
    CLOUD = (236, 236, 236, 255); CLOUD_D = (192, 203, 220, 255)
    DROP = (90, 155, 220, 255)
    BOLT = (254, 231, 97, 255)
    def blank():
        return Image.new("RGBA", (16, 16), (0, 0, 0, 0))

    # sunny
    im = blank(); d = ImageDraw.Draw(im)
    for (x, y) in [(8, 1), (8, 15), (1, 8), (15, 8), (3, 3), (13, 3), (3, 13), (13, 13)]:
        d.point((x, y), SUN_D)
    d.ellipse((5, 5, 10, 10), fill=SUN, outline=SUN_D)
    save(im, "assets", "generated", "ui", "weather_sunny.png")

    # a reusable cloud
    def cloud(img, dr):
        dr.ellipse((2, 6, 8, 11), fill=CLOUD, outline=OUT)
        dr.ellipse((6, 4, 12, 10), fill=CLOUD, outline=OUT)
        dr.ellipse((9, 6, 14, 11), fill=CLOUD, outline=OUT)
        dr.rectangle((4, 9, 12, 11), fill=CLOUD_D)

    im = blank(); d = ImageDraw.Draw(im); cloud(im, d)
    save(im, "assets", "generated", "ui", "weather_cloudy.png")

    im = blank(); d = ImageDraw.Draw(im); cloud(im, d)
    for x in (4, 7, 10, 13):
        d.line((x, 12, x - 1, 15), fill=DROP)
    save(im, "assets", "generated", "ui", "weather_rainy.png")

    im = blank(); d = ImageDraw.Draw(im); cloud(im, d)
    d.polygon([(8, 11), (6, 15), (8, 14), (7, 16), (11, 12), (9, 13)], fill=BOLT, outline=OUT)
    save(im, "assets", "generated", "ui", "weather_storm.png")

def field_debris():
    """A weed tuft and a rock that appear on the farm field overnight (cleared with the hoe)."""
    from PIL import ImageDraw
    OUT = (24, 20, 37, 255)
    # weed
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    G1 = (62, 137, 72, 255); G2 = (99, 199, 77, 255); G3 = (38, 92, 66, 255)
    for (x0, y0, x1, y1, col) in [
        (6, 14, 4, 6, G1), (8, 15, 8, 5, G2), (9, 14, 12, 7, G1),
        (7, 14, 6, 9, G3), (10, 14, 11, 9, G3)]:
        d.line((x0, y0, x1, y1), fill=col)
    d.line((8, 15, 8, 5), fill=G2)
    for (x, y) in [(4, 6), (8, 5), (12, 7)]:
        d.point((x, y), G2)
    save(im, "assets", "generated", "props", "debris_weed.png")
    # stone
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    S1 = (120, 126, 140, 255); S2 = (154, 160, 173, 255); S3 = (90, 96, 110, 255)
    d.polygon([(3, 13), (4, 8), (7, 5), (11, 5), (13, 9), (13, 13)], fill=S1, outline=OUT)
    d.polygon([(5, 8), (7, 6), (10, 6), (9, 9)], fill=S2)
    d.line((11, 10, 12, 12), fill=S3)
    save(im, "assets", "generated", "props", "debris_stone.png")

def mill_sail_shadow():
    """Project each of the nine original sail silhouettes onto the mill yard."""
    source = Image.open(out("assets/sunnyside/elements/spr_deco_windmillshadow_strip9.png")).convert("RGBA")
    frame = source.width // 9
    width, height = 80, 32
    strip = Image.new("RGBA", (width * 9, height))
    for i in range(9):
        silhouette = source.crop((i * frame, 0, (i + 1) * frame, source.height))
        silhouette = silhouette.resize((width, height), Image.Resampling.NEAREST)
        silhouette.putalpha(silhouette.getchannel("A").point(lambda a: (a * 2) // 5))
        strip.paste(silhouette, (i * width, 0))
    save(strip, "assets", "generated", "props", "town_mill_sail_shadow.png")


if __name__ == "__main__":
    animal_icons()
    weather_icons()
    field_debris()
    cobble_sheet()
    E = ASSETS + "/Elements/Plants"
    pinkify(E + "/spr_deco_tree_01_strip4.png", out("assets", "generated", "props", "tree_blossom_01_strip4.png"))
    pinkify(E + "/spr_deco_tree_02_strip4.png", out("assets", "generated", "props", "tree_blossom_02_strip4.png"))
    lamp()
    mill_sail_shadow()
    print("extras built")
