"""Copies the Sunnyside art the game uses, cuts furniture/props out of the tileset, renders the houses lifted from the
example room, assembles the 9-slice UI boxes and draws the few placeholder images the pack does not contain."""
import sys, os, json, shutil, pickle
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_common import *
from gm_parse import load_yy
import town_frontages
from PIL import Image, ImageDraw

TS = tileset()

# ---------------------------------------------------------------- copies of original files
def copy_originals():
    shutil.copy(ASSETS + "/Tileset/spr_tileset_sunnysideworld_16px.png", out("assets", "sunnyside", "tileset", "spr_tileset_sunnysideworld_16px.png"))
    shutil.copy(ASSETS + "/Tileset/spr_tileset_sunnysideworld_forest_32px.png", out("assets", "sunnyside", "tileset", "spr_tileset_sunnysideworld_forest_32px.png"))
    n = 0
    for f in sorted(os.listdir(ASSETS + "/Elements/Crops")):
        if f.endswith(".png") and not f.startswith("."):
            shutil.copy(ASSETS + "/Elements/Crops/" + f, out("assets", "sunnyside", "crops", f)); n += 1
    for f in sorted(os.listdir(ASSETS + "/UI")):
        if f.endswith(".png") and not f.startswith(".") and "-1" not in f:
            shutil.copy(ASSETS + "/UI/" + f, out("assets", "sunnyside", "ui", f.replace(" ", "_"))); n += 1
    for sub in ("Animals", "Plants", "Other", "VFX/Fire", "VFX/Glint", "VFX/Chimney Smoke"):
        d = ASSETS + "/Elements/" + sub
        for f in sorted(os.listdir(d)):
            if f.endswith(".png") and not f.startswith("."):
                shutil.copy(d + "/" + f, out("assets", "sunnyside", "elements", f)); n += 1
    # single-frame decoration sprites only exist inside the GameMaker project
    for d in sorted(os.listdir(GM + "/sprites")):
        if not d.startswith("spr_deco_"): continue
        s = load_yy(os.path.join(GM, "sprites", d, d + ".yy"))
        if len(s["frames"]) != 1: continue
        src = os.path.join(GM, "sprites", d, s["frames"][0]["name"] + ".png")
        if os.path.exists(src):
            shutil.copy(src, out("assets", "sunnyside", "deco", d.replace("spr_deco_", "").replace("chinmney", "chimney").replace("buckect", "bucket") + ".png")); n += 1
    return n

# ---------------------------------------------------------------- cutting objects out of the tileset
_alpha = None
def component(seed_px, shadow_pad=(2, 1, 2, 4)):
    """Cut one object out of the tileset: the connected group of solid pixels containing seed_px, plus the soft
    shadow pixels right around it. Returns (image, bbox)."""
    global _alpha
    if _alpha is None: _alpha = TS.getchannel("A").load()
    W, H = TS.size
    SOLID = 200
    sx, sy = seed_px
    if _alpha[sx, sy] < SOLID:
        found = None
        for r in range(1, 9):
            for dy in range(-r, r + 1):
                for dx in range(-r, r + 1):
                    x, y = sx + dx, sy + dy
                    if 0 <= x < W and 0 <= y < H and _alpha[x, y] >= SOLID: found = (x, y); break
                if found: break
            if found: break
        if not found: raise ValueError(f"nothing near {seed_px}")
        sx, sy = found
    seen = {(sx, sy)}; stack = [(sx, sy)]
    x0 = x1 = sx; y0 = y1 = sy
    while stack:
        x, y = stack.pop()
        x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                nx, ny = x + dx, y + dy
                if (nx, ny) not in seen and 0 <= nx < W and 0 <= ny < H and _alpha[nx, ny] >= SOLID:
                    seen.add((nx, ny)); stack.append((nx, ny))
    # grow the box a little and keep soft (shadow) pixels inside it that touch this object
    bx0, by0, bx1, by1 = max(0, x0 - shadow_pad[0]), max(0, y0 - shadow_pad[1]), min(W - 1, x1 + shadow_pad[2]), min(H - 1, y1 + shadow_pad[3])
    soft = set(); frontier = list(seen)
    while frontier:
        x, y = frontier.pop()
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                nx, ny = x + dx, y + dy
                if bx0 <= nx <= bx1 and by0 <= ny <= by1 and (nx, ny) not in seen and (nx, ny) not in soft and 0 < _alpha[nx, ny] < SOLID:
                    soft.add((nx, ny)); frontier.append((nx, ny))
    allpx = seen | soft
    x0 = min(p[0] for p in allpx); x1 = max(p[0] for p in allpx); y0 = min(p[1] for p in allpx); y1 = max(p[1] for p in allpx)
    im = Image.new("RGBA", (x1 - x0 + 1, y1 - y0 + 1), (0, 0, 0, 0))
    src = TS.load(); dst = im.load()
    for (x, y) in allpx: dst[x - x0, y - y0] = src[x, y]
    return im, (x0, y0, x1 + 1, y1 + 1)

def rect_tiles(x0, y0, x1, y1):
    im = trim(TS.crop((x0 * T, y0 * T, (x1 + 1) * T, (y1 + 1) * T)))
    return im, (x0 * T, y0 * T, (x1 + 1) * T, (y1 + 1) * T)

# name: seed as (tile_x, tile_y) or (tile_x, tile_y, px_dx, px_dy)
PROPS = {
    "bed": (39, 33, 39, 34, "rect"), "bookshelf": (42, 33, 42, 34, "rect"), "shelf_open": (43, 33, 43, 34, "rect"), "drawers": (44, 33, 44, 34, "rect"), "bookshelf_b": (45, 33, 45, 34, "rect"), "cabinet": (46, 33, 46, 34, "rect"),
    "dresser": (47, 33, 47, 34, "rect"), "table_cloth": (48, 33, 48, 34, "rect"), "bench_small": (49, 34), "stool": (50, 34),
    "vase_blue": (46, 32), "vase_orange": (47, 32), "vase_tall": (48, 32), "pot_grey": (49, 32, 0, 4), "pot_blue": (50, 32, 0, 4),
    "pot_sunflower": (51, 32), "pot_sunflower_blue": (52, 32), "pot_daisies": (53, 32), "daisies": (54, 32),
    "mug_a": (51, 33), "herb": (52, 33), "picture_a": (53, 33), "picture_b": (54, 33), "mug_b": (51, 34), "candle": (52, 34), "mirror": (53, 34), "bucket_blue": (54, 34),
    "table_tall": (39, 36), "rug_big": (41, 36), "rug_medium": (44, 36), "rug_small": (47, 36), "table_big": (50, 36),
    "counter_a": (46, 12, 46, 13, "rect"), "counter_b": (47, 12, 47, 13, "rect"), "counter_top": (45, 12, 45, 12, "rect"),
    "crate_tall": (568, 144, 584, 180, "px"), "crate_pair": (600, 152, 616, 180, "px"), "crates_wide": (39, 9, 40, 10, "rect"), "ladder": (42, 11, 42, 13, "rect"),
    "sword_ground": (36, 16), "barrel_small": (37, 16), "barrel_water": (38, 16), "barrel": (39, 16), "barrel_open": (40, 16), "barrel_swords": (41, 16),
    "trough": (37, 17), "anvil": (37, 18), "forge": (39, 18), "forge_b": (42, 18),
    "well": (37, 20), "bucket": (39, 20), "well_covered": (40, 20), "campfire": (37, 21, 4, 0), "statue": (44, 18, 45, 21, "rect"), "pedestal": (46, 19, 47, 21, "rect"),
    "stump": (32, 5), "rock_big": (31, 4), "bush_round": (50, 1, 0, 6), "bush_berry_red": (50, 3, 0, 8), "bush_berry_orange": (50, 5, 0, 8), "bush_small": (51, 4), "pine_small": (52, 4, 0, 8),
    "sign_post": (43, 10), "sign_board": (45, 10, 46, 10, "rect"), "berry_bush_small": (48, 2), "mushroom_pair": (49, 7),
    "flower_blue": (34, 1), "flower_red": (34, 2), "flower_white": (35, 3), "flower_blue_small": (32, 1), "flower_red_small": (32, 2), "flower_white_small": (32, 3),
}

def cut_props():
    info = {}
    for name, seed in PROPS.items():
        tx, ty = seed[0], seed[1]; dx = seed[2] if len(seed) > 2 else 0; dy = seed[3] if len(seed) > 2 else 0
        try:
            if len(seed) == 5 and seed[4] == "rect": im, box = rect_tiles(seed[0], seed[1], seed[2], seed[3])
            elif len(seed) == 5 and seed[4] == "px": im, box = trim(TS.crop(seed[:4])), seed[:4]
            else: im, box = component((tx * T + 8 + dx, ty * T + 8 + dy))
        except ValueError as e:
            print("MISSING", name, e); continue
        save(im, "assets", "generated", "props", name + ".png")
        info[name] = {"size": list(im.size), "tileset_box": list(box)}
    return info

# ---------------------------------------------------------------- houses lifted from the example room
ROOM = None
def room():
    global ROOM
    if ROOM is None: ROOM = pickle.load(open(os.path.join(CACHE, "room1.pkl"), "rb"))["layers"]
    return ROOM

def gm_tile(val):
    idx = val & 0x7FFFF
    if val == -2147483648 or idx == 0: return None
    im = TS.crop(((idx % 64) * T, (idx // 64) * T, (idx % 64) * T + T, (idx // 64) * T + T))
    if val & (1 << 28): im = im.transpose(Image.FLIP_LEFT_RIGHT)
    if val & (1 << 29): im = im.transpose(Image.FLIP_TOP_BOTTOM)
    if val & (1 << 30): im = im.transpose(Image.ROTATE_270)
    return im

# name: bbox (x0,y0,x1,y1 inclusive) in the example room, decoration cells to keep ("all" or list), door cell (room coords) or None
HOUSES = {
    "house_blue_big":  dict(box=(39, 24, 45, 29), deco=[(43, 25), (41, 28), (43, 28), (41, 29), (42, 29), (43, 29)], door=(42, 29)),
    "house_orange":    dict(box=(54, 24, 59, 28), deco=[(55, 26), (57, 26), (57, 27), (55, 28)], door=(55, 28)),
    "house_purple":    dict(box=(13, 26, 18, 31), deco="all", door=(16, 31)),
    "house_green_a":   dict(box=(21, 25, 24, 28), deco=[(23, 28)], door=(23, 28)),
    "house_red_small": dict(box=(30, 26, 33, 29), deco=[], door=(32, 29)),
    "house_green_b":   dict(box=(50, 25, 53, 28), deco=[(51, 28)], door=(51, 28)),
    "house_barn":      dict(box=(55, 31, 60, 34), deco=[(59, 32), (56, 34), (57, 34)], door=None),
    "house_blue_tower": dict(box=(43, 1, 46, 5), deco=[(44, 3), (45, 3), (45, 4), (44, 5)], door=(44, 5)),
    "house_blue_gable": dict(box=(54, 0, 58, 3), deco=[(55, 0), (56, 0), (57, 0), (55, 1), (56, 1), (57, 1)], door=(56, 3), door_overlay=(36, 27)),
    "house_blue_flat": dict(box=(51, 6, 55, 9), deco=[(54, 7)], door=(53, 9)),
    "house_green_flat": dict(box=(53, 12, 56, 15), deco=[(55, 15)], door=(55, 15)),
    "house_red":       dict(box=(32, 19, 36, 23), deco="all", door=(33, 23)),
}
STAMPS = {  # Multi-tile scenery assembled from the indicated Room1 layers.
    "stall_white": dict(box=(33, 28, 36, 30), layers=["decoration_03"]),
    "stall_red":   dict(box=(48, 28, 50, 29), layers=["decoration_03"]),
    # The masonry covers the backs of the roof and doorway in the seaside mill.
    "town_stone_mill": dict(box=(72, 1, 75, 12),
                            layers=["decoration_02", "decoration_03", "walls", "building"]),
}

def render_cells(box, layer_names, keep=None):
    x0, y0, x1, y1 = box
    im = Image.new("RGBA", ((x1 - x0 + 1) * T, (y1 - y0 + 1) * T), (0, 0, 0, 0))
    for n in layer_names:
        L = room()[n]
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if keep is not None and n.startswith("decoration") and keep != "all" and (x, y) not in keep: continue
                t = gm_tile(L["data"][y * 86 + x])
                if t is not None: im.alpha_composite(t, ((x - x0) * T, (y - y0) * T))
    return im

def finish_mill_base(tower):
    """Complete the exposed windmill entrance, which sits behind trees in Room1."""
    # Keep the native shaft, timber posts and collar. Extend them down to two
    # courses of foundation stone, then set the arched doors into that wall.
    tower = tower.copy()
    draw = ImageDraw.Draw(tower)
    mortar, shade, stone, light = "#576078", "#66728e", "#74849e", "#8696b0"
    pale, deep = "#b6c1d4", "#3a4460"
    wood_edge, wood_dark, wood, oak = "#5a3737", "#733e39", "#b27760", "#c58a63"
    draw.rectangle((0, 168, 63, 191), fill=(0, 0, 0, 0))
    draw.rectangle((10, 168, 53, 184), fill=stone)
    for x in (10, 49):
        draw.rectangle((x, 168, x + 4, 182), fill=wood_edge)
        draw.rectangle((x + 1, 168, x + 3, 181), fill=wood)
        draw.line((x + 1, 168, x + 1, 176), fill=oak)
    # Offsetting the joints lets the two stepped stone courses read at game scale.
    for x0, y0, x1, y1, joints in (
        (8, 178, 55, 183, (16, 29, 42, 51)),
        (7, 184, 56, 188, (13, 24, 38, 48)),
    ):
        draw.rectangle((x0, y0, x1, y1), fill=mortar)
        draw.rectangle((x0 + 1, y0, x1 - 1, y1 - 1), fill=stone)
        draw.line((x0 + 1, y0, x1 - 2, y0), fill=light)
        draw.line((x1 - 3, y0 + 1, x1 - 3, y1 - 1), fill=shade)
        for x in joints:
            draw.line((x, y0 + 1, x, y1 - 1), fill=shade)
            draw.point((x + 1, y0), fill=mortar)
            draw.line((x + 2, y0 + 1, x + 4, y0 + 1), fill=light)
    draw.line((9, 189, 54, 189), fill=deep)
    draw.line((12, 190, 51, 190), fill=mortar)
    draw.line((16, 171, 21, 171), fill=light)
    draw.line((16, 172, 19, 172), fill=shade)

    # Stepped archivolt and voussoirs in the same gray-blue values as the shaft.
    cx = 36
    for y, half in enumerate((4, 7, 9, 10, 11, 12, 13, 13, 14), 160):
        draw.line((cx - half, y, cx + half, y), fill=mortar)
        draw.line((cx - half + 1, y, cx + half - 1, y), fill=light)
    draw.rectangle((22, 169, 50, 187), fill=mortar)
    draw.rectangle((23, 169, 49, 186), fill=light)
    for y, left, right in ((161, 33, 39), (163, 29, 42), (165, 26, 46), (168, 23, 48)):
        draw.line((left, y, left + 1, y + 1), fill=mortar)
        draw.line((right, y, right - 1, y + 1), fill=mortar)
    draw.line((34, 160, 38, 160), fill=pale)
    draw.line((35, 161, 37, 161), fill=pale)
    for y in (171, 177, 183):
        draw.line((22, y, 26, y), fill=mortar)
        draw.line((46, y, 50, y), fill=mortar)
        draw.line((23, y + 1, 25, y + 1), fill=pale)
    # Recessed double door. Clip each plank to the opening's arched silhouette.
    for y in range(163, 188):
        half = (3, 5, 7, 8, 9)[min(y - 163, 4)]
        draw.line((cx - half, y, cx + half, y), fill=wood_edge)
        if y >= 165:
            for x in range(cx - half + 1, cx + half):
                face = wood if x < cx else "#ae694e"
                if x == cx or (x - cx) % 5 == 0: face = wood_dark
                elif (x - cx) % 5 == 1: face = oak if x < cx else wood
                draw.point((x, y), fill=face)
    for x in (28, 37):
        for y in (174, 183):
            draw.rectangle((x, y, x + 6, y + 1), fill=wood_dark)
            draw.line((x, y, x + 4, y), fill=wood)
    draw.rectangle((38, 178, 39, 180), fill=wood_edge)
    draw.point((38, 178), fill="#d1b392")
    # The sill is the lowest point and projects slightly over the foundation.
    draw.rectangle((24, 187, 48, 188), fill=light)
    draw.line((25, 187, 43, 187), fill=pale)
    draw.rectangle((23, 189, 49, 190), fill=shade)
    draw.line((24, 189, 46, 189), fill=light)
    draw.line((24, 191, 48, 191), fill=mortar)
    return tower

def build_houses():
    info = {}
    for name, h in HOUSES.items():
        im = render_cells(h["box"], ["building", "walls", "decoration_02", "decoration_03"], keep=h["deco"])
        if "door_overlay" in h:
            tx, ty = h["door_overlay"]
            dx, dy = h["door"]
            im.alpha_composite(gm_tile(ty * 64 + tx), ((dx - h["box"][0]) * T, (dy - h["box"][1]) * T))
        bb = im.getbbox()
        # keep whole tiles: only trim fully empty rows at the bottom
        rows = im.size[1] // T
        while rows > 1 and im.crop((0, (rows - 1) * T, im.size[0], rows * T)).getbbox() is None: rows -= 1
        im = im.crop((0, 0, im.size[0], rows * T))
        save(im, "assets", "generated", "buildings", name + ".png")
        x0, y0, x1, y1 = h["box"]
        info[name] = {"w": im.size[0] // T, "h": rows, "door": None if h["door"] is None else [h["door"][0] - x0, h["door"][1] - y0], "content_bbox": list(bb)}
    for name, s in STAMPS.items():
        im = render_cells(s["box"], s["layers"])
        if name == "town_stone_mill":
            im = finish_mill_base(im)
        save(im, "assets", "generated", "buildings", name + ".png")
        info[name] = {"w": im.size[0] // T, "h": im.size[1] // T, "door": None, "content_bbox": list(im.getbbox())}
    info.update(town_frontages.build_art())
    return info

# ---------------------------------------------------------------- UI pieces
def build_ui():
    U = ASSETS + "/UI"
    for prefix, name in (("w", "box_white"), ("lt", "box_light"), ("dt", "box_dark")):
        im = Image.new("RGBA", (9, 9), (0, 0, 0, 0))
        for j, r in enumerate(("t", "", "b")):
            for i, c in enumerate(("l", "c", "r")):
                key = (r + c) if r else (c + "c" if c != "c" else "c")
                # file names: tl tc tr / lc c rc / bl bc br
                fn = {("t", "l"): "tl", ("t", "c"): "tc", ("t", "r"): "tr", ("", "l"): "lc", ("", "c"): "c", ("", "r"): "rc", ("b", "l"): "bl", ("b", "c"): "bc", ("b", "r"): "br"}[(r, c)]
                piece = Image.open(f"{U}/9slice_box_white/{prefix}_box_9slice_{fn}.png").convert("RGBA")
                im.alpha_composite(piece, (i * 3, j * 3))
        save(im, "assets", "generated", "ui", name + ".png")
    lab = Image.new("RGBA", (24, 13), (0, 0, 0, 0))
    lab.alpha_composite(Image.open(U + "/label_left.png").convert("RGBA"), (0, 0))
    lab.alpha_composite(Image.open(U + "/label_middle.png").convert("RGBA"), (4, 0))
    lab.alpha_composite(Image.open(U + "/label_right.png").convert("RGBA"), (20, 0))
    save(lab, "assets", "generated", "ui", "label.png")
    cur = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    cur.alpha_composite(Image.open(U + "/selectbox_tl.png").convert("RGBA"), (0, 0))
    cur.alpha_composite(Image.open(U + "/selectbox_tr.png").convert("RGBA"), (12, 0))
    cur.alpha_composite(Image.open(U + "/selectbox_bl.png").convert("RGBA"), (0, 11))
    cur.alpha_composite(Image.open(U + "/selectbox_br.png").convert("RGBA"), (12, 11))
    save(cur, "assets", "generated", "ui", "tile_cursor.png")
    # game icon: the pumpkin, scaled up
    pk = Image.open(ASSETS + "/Elements/Crops/pumpkin_05.png").convert("RGBA")
    ic = Image.new("RGBA", (16, 16), hexc("#63c74d")); ic.alpha_composite(pk, (2, 1))
    ic.resize((128, 128), Image.NEAREST).save(out("icon.png"))

# ---------------------------------------------------------------- placeholders (not in the pack)
PAL = {".": (0, 0, 0, 0), "o": hexc("#181425"), "R": hexc("#e43b44"), "r": hexc("#a22633"), "w": hexc("#ffffff"), "g": hexc("#c0cbdc"), "G": hexc("#8b9bb4"),
       "b": hexc("#b86f50"), "B": hexc("#733e39"), "d": hexc("#3e2731"), "t": hexc("#e4a672"), "T": hexc("#ead4aa"), "y": hexc("#feae34"), "Y": hexc("#fee761"),
       "n": hexc("#d77643"), "N": hexc("#be4a2f"), "e": hexc("#63c74d"), "E": hexc("#3e8948"), "k": hexc("#265c42"), "p": hexc("#b55088"), "P": hexc("#68386c"),
       "s": hexc("#0099db"), "S": hexc("#124e89"), "c": hexc("#2ce8f5"), "m": hexc("#5a6988"), "M": hexc("#3a4466"), "f": hexc("#f6757a"), "x": (24, 20, 37, 70)}
def draw(rows):
    h = len(rows); w = max(len(r) for r in rows)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0)); px = im.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row): px[x, y] = PAL[ch]
    return im

PLACEHOLDERS = {
"mailbox": [
"................",
"....oooooooo....",
"...oSSSSSSSSo.oo",
"..oSssssssssSoRo",
"..oSssssssssSoRo",
"..oSsswwwwssSoRo",
"..oSsswoowssSooo",
"..oSsswwwwssSo..",
"..oSssssssssSo..",
"..oSSSSSSSSSSo..",
"...oooooooooo...",
"......oBBo......",
"......obBo......",
"......oBBo......",
"......obBo......",
"......oBBo......",
"......obBo......",
"......oBBo......",
".....xoBBox.....",
"....xxooooxx....",
".....xxxxxx.....",
],
"notice_board": [
"................................",
".oooooooooooooooooooooooooooooo.",
".oBBBBBBBBBBBBBBBBBBBBBBBBBBBBo.",
".oBbbbbbbbbbbbbbbbbbbbbbbbbbbBo.",
".oBbTTTTTbbwwwwwwwwwwbbYYYYbbBo.",
".oBbToooTbbwRRwRRwRRwbbYooYbbBo.",
".oBbTTTTTbbwwwwwwwwwwbbYYYYbbBo.",
".oBbToooTbbwggwggwggwbbYooYbbBo.",
".oBbTTTTTbbwwwwwwwwwwbbYYYYbbBo.",
".oBbbbbbbbbwggwggwggwbbbbbbbbBo.",
".oBbffffbbbwwwwwwwwwwbbTTTTbbBo.",
".oBbfoofbbbwggwggwggwbbToTTbbBo.",
".oBbffffbbbwwwwwwwwwwbbTTTTbbBo.",
".oBbbbbbbbbbbbbbbbbbbbbbbbbbbBo.",
".oBBBBBBBBBBBBBBBBBBBBBBBBBBBBo.",
".oooooooooooooooooooooooooooooo.",
"....oBBo................oBBo....",
"....obBo................obBo....",
"....oBBo................oBBo....",
"....obBo................obBo....",
"....oBBo................oBBo....",
"...xoBBox..............xoBBox...",
"..xxooooxx............xxooooxx..",
"...xxxxxx..............xxxxxx...",
],
"icon_bread": [
"................",
"................",
"....oooooooo....",
"..ootttttttto...",
".otTtTttTttTto..",
".otTttTttTtttbo.",
".obtttttttttbbo.",
".obbttttttbbbbo.",
".oBbbbbbbbbbbBo.",
"..oBBBBBBBBBBo..",
"...oooooooooo...",
"................",
"................",
"................",
"................",
"................",
],
"icon_honey_bun": [
"................",
"................",
".....oooooo.....",
"...ooyyyyyyoo...",
"..oyYYyyyyYYyo..",
".oyYyynnnnyyYyo.",
".oyynnyyyynnyyo.",
".oyynyynnyynyyo.",
".oyynyynnyynyno.",
".onynnyyyynnyno.",
".onnyynnnnyynno.",
"..onnnyyyynnno..",
"...oonnnnnnoo...",
".....oooooo.....",
"................",
"................",
],
"icon_pie": [
"................",
"................",
"................",
"....oooooooo....",
"..ootttttttto...",
".otTtnttntttto..",
".otttnttnttnto..",
".otntttttttnto..",
".obtttnttnttbo..",
"oooooooooooooooo",
"oggggggggggggggo",
".oGggggggggggGo.",
"..oGGGGGGGGGGo..",
"...oooooooooo...",
"................",
"................",
],
"icon_tea": [
"................",
"....g...g.......",
".....g...g......",
"....g...g.......",
"................",
".oooooooooo.....",
".owwwwwwwwwooo..",
".owEEEEEEEwowo..",
".owEeeeeeEwowo..",
".owwwwwwwwwowo..",
".owwwwwwwwwooo..",
"..owwwwwwwo.....",
"..ogwwwwwgo.....",
"...ooooooo......",
".oooooooooooo...",
"..oggggggggo....",
],
"bouquet_wrap": [
"................",
"................",
"................",
"................",
"................",
"................",
"..ooooooooooo...",
"..oTwTwTwTwTo...",
"...oTTTTTTTo....",
"...oTwTTTwTo....",
"....oTTTTTo.....",
"....opppppo.....",
".....oTTTo......",
".....oTwTo......",
"......oTo.......",
"......ooo.......",
],
"seed_bag": [
"................",
"....oo....oo....",
"...otToooooTo...",
"...oBttttttBo...",
"....oBBBBBBo....",
"...ottttttTTo...",
"..ottttttttTTo..",
"..otttttttttTo..",
"..otttttttttto..",
"..obttttttttto..",
"..obttttttttto..",
"..obbttttttbbo..",
"...obbbbbbbbo...",
"....oooooooo....",
"................",
"................",
],
"icon_letter": [
"................",
"................",
"................",
".oooooooooooooo.",
".oTwwwwwwwwwwTo.",
".owTwwwwwwwwTwo.",
".owwTwwwwwwTwwo.",
".owwwTwRRwTwwwo.",
".owwwwTRRTwwwwo.",
".owwwTwwwwTwwwo.",
".owwTwwwwwwTwwo.",
".owTwwwwwwwwTwo.",
".oooooooooooooo.",
"................",
"................",
"................",
],
}

def build_placeholders():
    for name, rows in PLACEHOLDERS.items():
        save(draw(rows), "assets", "placeholder", name + ".png")
    # bouquet = pack flowers on a drawn paper wrap
    b = draw(PLACEHOLDERS["bouquet_wrap"])
    for fx, fy, ox, oy in ((33, 1, -1, -3), (33, 2, 5, -4), (33, 3, 2, -1), (34, 2, -3, 0), (34, 3, 6, 0)):
        f = TS.crop((fx * T, fy * T, fx * T + T, fy * T + T))
        b.alpha_composite(trim(f), (4 + ox, 5 + oy) if True else (0, 0))
    out_b = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); out_b.alpha_composite(draw(PLACEHOLDERS["bouquet_wrap"])); 
    # flowers on top of the wrap opening
    for fx, fy, px_, py_ in ((33, 1, 2, 0), (34, 2, 7, 0), (33, 3, 4, 2), (34, 3, 9, 3), (33, 2, 0, 3)):
        f = trim(TS.crop((fx * T, fy * T, fx * T + T, fy * T + T)))
        out_b.alpha_composite(f, (min(px_, 16 - f.size[0]), py_))
    save(out_b, "assets", "placeholder", "icon_bouquet.png")
    os.remove(out("assets", "placeholder", "bouquet_wrap.png"))
    # one seed-bag icon per crop: the placeholder bag with the crop's own seed sprite on it
    bag = draw(PLACEHOLDERS["seed_bag"])
    crops = sorted(set(f.rsplit("_", 1)[0] for f in os.listdir(ASSETS + "/Elements/Crops") if f.endswith("_00.png") and not f.startswith(".") and not f.startswith("soil")))
    for c in crops:
        im = bag.copy()
        seed = Image.open(f"{ASSETS}/Elements/Crops/{c}_00.png").convert("RGBA")
        im.alpha_composite(seed, ((16 - seed.size[0]) // 2, 6 + (6 - seed.size[1]) // 2))
        save(im, "assets", "generated", "icons", f"seeds_{c}.png")
    os.remove(out("assets", "placeholder", "seed_bag.png"))
    save(bag, "assets", "placeholder", "seed_bag.png")
    return crops

if __name__ == "__main__":
    n = copy_originals(); print("copied originals:", n)
    props = cut_props()
    houses = build_houses()
    build_ui()
    crops = build_placeholders()
    json.dump({"props": props, "houses": houses}, open(out("tools", "props_layout.json"), "w"), indent=1)
    for k, v in houses.items(): print(k, v)
    print("crops:", crops)
    print({k: v["size"] for k, v in props.items()})
