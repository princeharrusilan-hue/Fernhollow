import os
"""Builds one sprite sheet per character from the Aseprite source (4-direction idle/walk + side-view tool use),
recolours outfits/hair so each villager looks different, and cuts head portraits."""
import sys, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_common import *
from ase import Ase
from PIL import Image

CELL_W, CELL_H = 64, 48          # one animation frame in the output sheet
CROP_X, CROP_Y = 16, 0           # where that cell sits inside the 96x64 Aseprite canvas
FEET = (48 - CROP_X, 39 - CROP_Y)  # feet position inside a cell -> (32, 39)

L_BASE, L_REAR, L_TOOLS = 4, 6, 14
HAIR = {"bowl": 8, "short": 9, "mop": 10, "spikey": 11, "curly": 12, "long": 13, "bald": None}

# sheet rows: (name, aseprite tag, occurrence index of that tag name)
ROWS = [("idle_s", "idle-s", 0), ("idle_se", "idle-se", 0), ("idle_ne", "idle-ne", 0), ("idle_n", "idle-n", 0),
        ("walk_s", "walk-s", 0), ("walk_se", "walk-se", 0), ("walk_ne", "walk-ne", 0), ("walk_n", "walk-n", 0),
        ("dig", "dig", 0), ("water", "watering", 0), ("doing", "doing", 0)]
WALK_HAIR_DY = [0, 0, 0, -1, 0, 0, 0, -1]   # measured head bob of the bowl hair on the walk frames

RED_D, RED_L = ("#a51f33", "#a61f34"), ("#e93245", "#e83145")
BLUE_D, BLUE_M = ("#252c43", "#242b42"), ("#374464", "#384565")
HAIR_KEYS = {  # original hair ramps: darkest .. lightest
    "curly": ["#3e2731", "#623530", "#945542"],
    "mop": ["#91402d", "#be4a2f", "#d36349", "#c58158"],
    "long": ["#60362f", "#954627", "#ba4e2a", "#e07317", "#f69345"],
    "bowl": ["#3e2630", "#753d3a", "#bb6d53", "#c87f5c"],
    "short": ["#3e2731", "#5d3b4a"],
    "spikey": ["#a22633", "#e43b44", "#ed5259"],
}

CHARS = {
    # id: hair style, outfit (scarf dark, scarf light, overalls dark, overalls mid) or None, hair ramp override or None
    "player":  dict(hair="bowl",   outfit=None, hair_ramp=None),
    "wren":    dict(hair="long",   outfit=("#265c42", "#63c74d", "#733e39", "#b86f50"), hair_ramp=["#68386c", "#b55088", "#b55088", "#f6757a", "#e8b796"]),
    "hattie":  dict(hair="curly",  outfit=("#8b9bb4", "#c0cbdc", "#68386c", "#b55088"), hair_ramp=["#262b44", "#3a4466", "#68386c"]),
    "tobin":   dict(hair="short",  outfit=("#be4a2f", "#f77622", "#193c3e", "#265c42"), hair_ramp=None),
    "fenwick": dict(hair="short",  outfit=("#124e89", "#0099db", "#3e2731", "#733e39"), hair_ramp=["#8b9bb4", "#c0cbdc"]),
    "bram":    dict(hair="mop",    outfit=("#c0cbdc", "#ffffff", "#124e89", "#0099db"), hair_ramp=["#3e2731", "#733e39", "#b86f50", "#b86f50"]),
    "odette":  dict(hair="curly",  outfit=("#b55088", "#f6757a", "#b86f50", "#e4a672"), hair_ramp=None),
    "garrick": dict(hair="spikey", outfit=("#733e39", "#be4a2f", "#262b44", "#3a4466"), hair_ramp=None),
    "maribel": dict(hair="long",   outfit=("#f77622", "#feae34", "#265c42", "#3e8948"), hair_ramp=["#3e2731", "#a22633", "#be4a2f", "#e43b44", "#f77622"]),
}

def remap(im, table):
    """Replace colours (within a small tolerance) using table {(r,g,b): (r,g,b)}"""
    if not table: return im
    px = im.load()
    keys = list(table.items())
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = px[x, y]
            if a == 0: continue
            for (kr, kg, kb), (nr, ng, nb) in keys:
                if abs(r - kr) <= 3 and abs(g - kg) <= 3 and abs(b - kb) <= 3:
                    px[x, y] = (nr, ng, nb, a); break
    return im

def outfit_table(o):
    if o is None: return {}
    t = {}
    for src, dst in ((RED_D, o[0]), (RED_L, o[1]), (BLUE_D, o[2]), (BLUE_M, o[3])):
        for s in src: t[hexc(s)[:3]] = hexc(dst)[:3]
    return t

def hair_table(style, ramp):
    if not ramp: return {}
    return {hexc(k)[:3]: hexc(v)[:3] for k, v in zip(HAIR_KEYS[style], ramp)}

def build():
    a = Ase(ASE_FILE)
    tags = {}
    for t in a.tags: tags.setdefault(t["name"], []).append(t)
    def layer(fi, lid):
        return a.render(fi, lambda i, L: i == lid)
    meta = {"cell": [CELL_W, CELL_H], "feet": list(FEET), "rows": {}, "characters": {}}
    for r, (name, tag, occ) in enumerate(ROWS):
        t = tags[tag][occ if tag != "axe" else -1]
        fps = round(1000.0 / a.frames[t["frm"]]["duration"], 2)
        meta["rows"][name] = {"row": r, "frames": t["to"] - t["frm"] + 1, "fps": fps}
    max_frames = max(v["frames"] for v in meta["rows"].values())
    for cid, c in CHARS.items():
        sheet = Image.new("RGBA", (CELL_W * max_frames, CELL_H * len(ROWS)), (0, 0, 0, 0))
        ot = outfit_table(c["outfit"]); ht = hair_table(c["hair"], c["hair_ramp"]) if c["hair"] != "bald" else {}
        hid = HAIR[c["hair"]]
        for r, (name, tag, occ) in enumerate(ROWS):
            t = tags[tag][occ]
            for k, fi in enumerate(range(t["frm"], t["to"] + 1)):
                frame = Image.new("RGBA", (a.w, a.h), (0, 0, 0, 0))
                frame.alpha_composite(remap(layer(fi, L_REAR), ot))
                frame.alpha_composite(remap(layer(fi, L_BASE), ot))
                if hid is not None:
                    h = layer(fi, hid)
                    if h.getbbox() is None and name.startswith("walk_"):
                        # this hairstyle has no walk art: reuse its idle hair for the same direction, with the head bob
                        d = name.split("_")[1]
                        src = layer(tags["idle-" + d][0]["frm"], hid)
                        h = Image.new("RGBA", (a.w, a.h), (0, 0, 0, 0))
                        h.paste(src, (0, WALK_HAIR_DY[k]))
                    frame.alpha_composite(remap(h, ht))
                frame.alpha_composite(remap(layer(fi, L_TOOLS), ot))
                sheet.alpha_composite(frame.crop((CROP_X, CROP_Y, CROP_X + CELL_W, CROP_Y + CELL_H)), (k * CELL_W, r * CELL_H))
        save(sheet, "assets", "generated", "characters", cid + ".png")
        # portrait: head and shoulders from the first front-facing idle frame (24x22 px, shown scaled up in game)
        first = sheet.crop((0, 0, CELL_W, CELL_H))
        hx, hy = FEET[0] - 12, FEET[1] - 23
        save(first.crop((hx, hy, hx + 24, hy + 22)), "assets", "generated", "portraits", cid + ".png")
        meta["characters"][cid] = {"hair": c["hair"]}
    meta["hframes"] = max_frames; meta["vframes"] = len(ROWS)
    json.dump(meta, open(out("tools", "character_sheet_layout.json"), "w"), indent=1)
    return meta

# ---- Player customization variants -------------------------------------------------
# Each hairstyle is baked into its own sheet with hair, shirt (scarf) and pants (overalls)
# painted in flat "key" colours. A palette-swap shader (player_recolor.gdshader) replaces
# those keys with the colours the player picked in the character creator, so one sheet
# serves every colour combination.
PLAYER_STYLES = ["bowl", "short", "mop", "spikey", "curly", "long", "bald"]

# canonical key colours the shader looks for: three hair shades (dark/mid/light),
# two shirt shades, two pants shades. Pure primaries so they never clash with skin/outline.
HAIR_CANON  = [(140, 0, 0), (200, 0, 0), (255, 0, 0)]      # dark -> light
SHIRT_CANON = [(0, 120, 0), (0, 200, 0), (0, 255, 0)]      # dark -> highlight
PANTS_CANON = [(0, 0, 120), (0, 0, 200)]                   # dark -> light

def _player_shirt_pants_table():
    t = {}
    # scarf (red) -> shirt keys
    for s in RED_D: t[hexc(s)[:3]] = SHIRT_CANON[0]
    for s in RED_L: t[hexc(s)[:3]] = SHIRT_CANON[1]
    t[hexc("#fa717a")[:3]] = SHIRT_CANON[2]
    # overalls (blue) -> pants keys
    for s in BLUE_D: t[hexc(s)[:3]] = PANTS_CANON[0]
    for s in BLUE_M: t[hexc(s)[:3]] = PANTS_CANON[1]
    return t

def _player_hair_table(style):
    ramp = HAIR_KEYS.get(style)
    if not ramp: return {}
    n = len(ramp); t = {}
    for i, k in enumerate(ramp):
        band = 0 if n == 1 else round(i / (n - 1) * 2)   # 0,1,2
        t[hexc(k)[:3]] = HAIR_CANON[band]
    return t

def build_player_variants(a, tags, meta):
    base_tbl = _player_shirt_pants_table()
    def layer(fi, lid): return a.render(fi, lambda i, L: i == lid)
    max_frames = meta["hframes"]
    for style in PLAYER_STYLES:
        hid = HAIR[style]
        htbl = dict(base_tbl); htbl.update(_player_hair_table(style))
        sheet = Image.new("RGBA", (CELL_W * max_frames, CELL_H * len(ROWS)), (0, 0, 0, 0))
        for r, (name, tag, occ) in enumerate(ROWS):
            t = tags[tag][occ]
            for k, fi in enumerate(range(t["frm"], t["to"] + 1)):
                frame = Image.new("RGBA", (a.w, a.h), (0, 0, 0, 0))
                frame.alpha_composite(remap(layer(fi, L_REAR), base_tbl))
                frame.alpha_composite(remap(layer(fi, L_BASE), base_tbl))
                if hid is not None:
                    h = layer(fi, hid)
                    if h.getbbox() is None and name.startswith("walk_"):
                        d = name.split("_")[1]
                        src = layer(tags["idle-" + d][0]["frm"], hid)
                        h = Image.new("RGBA", (a.w, a.h), (0, 0, 0, 0))
                        h.paste(src, (0, WALK_HAIR_DY[k]))
                    frame.alpha_composite(remap(h, htbl))
                frame.alpha_composite(remap(layer(fi, L_TOOLS), base_tbl))
                sheet.alpha_composite(frame.crop((CROP_X, CROP_Y, CROP_X + CELL_W, CROP_Y + CELL_H)), (k * CELL_W, r * CELL_H))
        save(sheet, "assets", "generated", "characters", "player_" + style + ".png")
    meta["player_styles"] = PLAYER_STYLES

if __name__ == "__main__":
    m = build()
    _a = Ase(ASE_FILE)
    _tags = {}
    for _t in _a.tags: _tags.setdefault(_t["name"], []).append(_t)
    build_player_variants(_a, _tags, m)
    json.dump(m, open(out("tools", "character_sheet_layout.json"), "w"), indent=1)
    print(json.dumps(m["rows"])); print("hframes", m["hframes"], "vframes", m["vframes"])
    print("player styles:", m.get("player_styles"))
