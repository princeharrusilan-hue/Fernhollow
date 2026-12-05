import os
"""Tile helpers for composing Fernhollow maps from the Sunnyside tileset.

Terrain uses the pack's own 16-piece autotile sets (read from the GameMaker tileset definition).
A set is indexed by which corners of a tile are NOT covered: 1 = top-left, 2 = top-right, 4 = bottom-left, 8 = bottom-right.
"""
import sys, json, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_common import *
from PIL import Image

T = 16
# Map generation only needs the atlases already shipped with the Godot project.
ATLAS = "assets/sunnyside/tileset"
TS = Image.open(out(ATLAS, "spr_tileset_sunnysideworld_16px.png")).convert("RGBA")
TSF = Image.open(out(ATLAS, "spr_tileset_sunnysideworld_forest_32px.png")).convert("RGBA")

def rect(x0, y0, x1, y1):
    return [(x, y) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]

def rng_list(a, b): return list(range(a, b + 1))
AUTOSETS = {
    "land":     rng_list(193, 200) + rng_list(257, 264),
    "wood":     rng_list(577, 584) + rng_list(641, 648),      # plank floor / wooden wall
    "stone":    rng_list(961, 968) + rng_list(1025, 1031) + [0],
    "inner":    rng_list(769, 776) + rng_list(833, 840),      # thin interior wall outlines
    "path_sand": rng_list(449, 456) + rng_list(513, 519) + [0],
    "path_dirt": rng_list(460, 467) + rng_list(524, 530) + [0],
    "path_beach": rng_list(482, 489) + rng_list(546, 552) + [0],
    "river":    rng_list(470, 477) + rng_list(534, 540) + [0],
}
FOREST = rng_list(11, 18) + rng_list(21, 27) + [0]
FOREST_FULL_ALT = [11, 11, 11, 28, 38]

def tile(tx, ty, mirror=False, flip=False, rot=False):
    im = TS.crop((tx * T, ty * T, tx * T + T, ty * T + T))
    if mirror: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    if flip: im = im.transpose(Image.FLIP_TOP_BOTTOM)
    if rot: im = im.transpose(Image.ROTATE_270)
    return im

def tile_idx(idx):
    return TS.crop(((idx % 64) * T, (idx // 64) * T, (idx % 64) * T + T, (idx // 64) * T + T))

def corner_index(cells, x, y):
    """Autotile piece for cell (x, y) given the set of painted cells (GameMaker 16-tile rule)."""
    def v(vx, vy):   # a corner point is covered if any of the 4 cells touching it is painted
        return (vx - 1, vy - 1) in cells or (vx, vy - 1) in cells or (vx - 1, vy) in cells or (vx, vy) in cells
    tl, tr, bl, br = v(x, y), v(x + 1, y), v(x, y + 1), v(x + 1, y + 1)
    return (0 if tl else 1) + (0 if tr else 2) + (0 if bl else 4) + (0 if br else 8)

class Map:
    def __init__(self, mid, name, w, h, outdoor=True, seed=1):
        self.id, self.name, self.w, self.h, self.outdoor = mid, name, w, h, outdoor
        self.ground = Image.new("RGBA", (w * T, h * T), (0, 0, 0, 0))
        self.overlay = Image.new("RGBA", (w * T, h * T), (0, 0, 0, 0))
        self.ground_shadows = []
        self.solid = [[False] * w for _ in range(h)]
        self.farmable = [[False] * w for _ in range(h)]
        self.props, self.warps, self.doors, self.interact, self.spawns, self.spots = [], [], [], [], {}, {}
        self.extra = {}
        self.rnd = random.Random(seed)

    # ---- drawing
    def put(self, x, y, im, layer="ground"):
        if 0 <= x < self.w and 0 <= y < self.h:
            getattr(self, layer).alpha_composite(im, (x * T, y * T))
    def put_px(self, px, py, im, layer="ground"):
        getattr(self, layer).alpha_composite(im, (px, py))
    def finish_ground_shadows(self):
        """Apply contact shadows once all grass, paths and courtyards are painted."""
        for px, py, shadow in self.ground_shadows:
            self.put_px(px, py, shadow)
        self.ground_shadows.clear()
    def t(self, x, y, tx, ty, layer="ground", **kw):
        self.put(x, y, tile(tx, ty, **kw), layer)
    def fill(self, cells, tx, ty):
        for (x, y) in cells: self.t(x, y, tx, ty)

    def grass(self, variety=0.10):
        details = [(1, 2), (2, 2), (3, 2), (4, 2), (5, 2), (6, 2)]
        for y in range(self.h):
            for x in range(self.w):
                self.t(x, y, 1, 3)
                if self.rnd.random() < variety:
                    tx, ty = self.rnd.choice(details)
                    self.t(x, y, tx, ty, mirror=self.rnd.random() < 0.5)

    def auto(self, setname, cells, layer="ground"):
        cells = set(cells); tiles = AUTOSETS[setname]
        todo = set()
        for (x, y) in cells:
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1): todo.add((x + dx, y + dy))
        placed = {}
        for (x, y) in sorted(todo):
            i = corner_index(cells, x, y)
            if i == 15 or tiles[i] == 0: continue
            self.put(x, y, tile_idx(tiles[i]), layer); placed[(x, y)] = i
        return placed

    def cobble(self, cells):
        """Cobblestone paving (tools/cobble_autotile.png, built by build_extras.py)."""
        sheet = getattr(Map, "_cobble", None)
        if sheet is None:
            sheet = Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cobble_autotile.png")).convert("RGBA")
            Map._cobble = sheet
        cells = set(cells); todo = set()
        for (x, y) in cells:
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1): todo.add((x + dx, y + dy))
        for (x, y) in sorted(todo):
            i = corner_index(cells, x, y)
            if i == 15: continue
            k = 15 if i == 0 else i
            self.put(x, y, sheet.crop((k * T, 0, k * T + T, T)))

    def forest(self, cells32, layer="overlay", clearings=()):
        """cells32 are painted cells on the 32px forest grid (each = 2x2 game tiles). Trees stand on the corners."""
        cells32 = set(cells32); todo = set()
        remaining = cells32.difference(clearings)
        for (x, y) in cells32:
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1): todo.add((x + dx, y + dy))
        cols = TSF.size[0] // 32
        for (x, y) in sorted(todo):
            i = corner_index(cells32, x, y)
            if i == 15: continue
            idx = FOREST[i]
            if i == 0: idx = self.rnd.choice(FOREST_FULL_ALT)
            # Sample the original canopy first so opening a local clearing keeps
            # the surrounding forest variants and all later scenery deterministic.
            if clearings:
                visible = corner_index(remaining, x, y)
                if visible == 15: continue
                if visible != i: idx = FOREST[visible]
            im = TSF.crop(((idx % cols) * 32, (idx // cols) * 32, (idx % cols) * 32 + 32, (idx // cols) * 32 + 32))
            px, py = x * 32, y * 32
            if px < -31 or py < -31 or px >= self.w * T or py >= self.h * T: continue
            tmp = Image.new("RGBA", getattr(self, layer).size, (0, 0, 0, 0)); tmp.paste(im, (px, py))
            getattr(self, layer).alpha_composite(tmp)
        # every covered corner point holds a tree: block the 2x2 tiles around it
        verts = set()
        for (x, y) in remaining:
            verts.update([(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)])
        for (vx, vy) in verts:
            for cy in (vy * 2 - 1, vy * 2):
                for cx in (vx * 2 - 1, vx * 2): self.block(cx, cy)

    # ---- collision / logic
    def block(self, x, y, v=True):
        if 0 <= x < self.w and 0 <= y < self.h: self.solid[y][x] = v
    def block_rect(self, x0, y0, x1, y1, v=True):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): self.block(x, y, v)

    def prop(self, tex, px, py, sort_y=None, layer="sort", frames=1, fps=0.0, festival=False, flip=False, name=""):
        """tex is a path inside the project (assets/...). (px, py) = top-left pixel. sort_y = baseline used for depth sorting."""
        im = Image.open(out(*tex.split("/")))
        fw = im.size[0] // frames
        d = {"tex": "res://" + tex, "x": px, "y": py, "w": fw, "h": im.size[1], "sort_y": py + im.size[1] if sort_y is None else sort_y, "layer": layer}
        if frames > 1: d["frames"] = frames; d["fps"] = fps
        if festival: d["festival"] = True
        if flip: d["flip"] = True
        if name: d["name"] = name
        self.props.append(d)
        return d

    def export(self):
        g = save(self.ground, "assets", "generated", "maps", self.id + "_ground.png")
        data = {"id": self.id, "name": self.name, "width": self.w, "height": self.h, "tile": T, "outdoor": self.outdoor,
                "ground": res("assets", "generated", "maps", self.id + "_ground.png"), "overlay": "",
                "solid": ["".join("1" if c else "0" for c in row) for row in self.solid],
                "props": self.props, "warps": self.warps, "doors": self.doors, "interact": self.interact, "spawns": self.spawns, "spots": self.spots}
        if self.overlay.getbbox() is not None:
            save(self.overlay, "assets", "generated", "maps", self.id + "_overlay.png")
            data["overlay"] = res("assets", "generated", "maps", self.id + "_overlay.png")
        if any(any(r) for r in self.farmable):
            data["farmable"] = ["".join("1" if c else "0" for c in row) for row in self.farmable]
        data.update(self.extra)
        if "overview" in self.extra:
            self.preview(out(self.extra["overview"].removeprefix("res://")), scale=1, show_solid=False, festival=False)
        json.dump(data, open(out("data", "maps", self.id + ".json"), "w"), indent=1)
        return data

    def preview(self, path, scale=2, show_solid=True, festival=True):
        """Composite everything the way the game will, for checking by eye."""
        im = self.ground.copy()
        bg = Image.new("RGBA", im.size, (24, 20, 37, 255)); bg.alpha_composite(im); im = bg
        flat = [p for p in self.props if p["layer"] == "floor"]
        srt = sorted([p for p in self.props if p["layer"] == "sort"], key=lambda p: p["sort_y"])
        top = [p for p in self.props if p["layer"] == "top"]
        for p in flat + srt:
            if p.get("festival") and not festival: continue
            src = Image.open(out(*p["tex"][6:].split("/"))).convert("RGBA").crop((0, 0, p["w"], p["h"]))
            if p.get("flip"): src = src.transpose(Image.FLIP_LEFT_RIGHT)
            tmp = Image.new("RGBA", im.size, (0, 0, 0, 0)); tmp.paste(src, (p["x"], p["y"])); im.alpha_composite(tmp)
        im.alpha_composite(self.overlay)
        for p in top:
            src = Image.open(out(*p["tex"][6:].split("/"))).convert("RGBA").crop((0, 0, p["w"], p["h"]))
            tmp = Image.new("RGBA", im.size, (0, 0, 0, 0)); tmp.paste(src, (p["x"], p["y"])); im.alpha_composite(tmp)
        if show_solid:
            from PIL import ImageDraw
            ov = Image.new("RGBA", im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
            for y in range(self.h):
                for x in range(self.w):
                    if self.solid[y][x]: d.rectangle([x * T, y * T, x * T + T - 1, y * T + T - 1], fill=(255, 0, 0, 70))
                    if self.farmable[y][x]: d.rectangle([x * T + 5, y * T + 5, x * T + 10, y * T + 10], fill=(255, 255, 0, 120))
            for w_ in self.warps: d.rectangle([w_["x"] * T, w_["y"] * T, w_["x"] * T + T - 1, w_["y"] * T + T - 1], fill=(0, 120, 255, 130))
            for w_ in self.doors: d.rectangle([w_["x"] * T, w_["y"] * T, w_["x"] * T + T - 1, w_["y"] * T + T - 1], fill=(0, 255, 255, 150))
            for it in self.interact: d.rectangle([it["x"] * T + 2, it["y"] * T + 2, it["x"] * T + T - 3, it["y"] * T + T - 3], outline=(255, 255, 255, 255))
            for k, s in self.spawns.items(): d.ellipse([s[0] * T + 4, s[1] * T + 4, s[0] * T + 11, s[1] * T + 11], fill=(255, 0, 255, 220))
            for k, s in self.spots.items(): d.ellipse([s[0] * T + 5, s[1] * T + 5, s[0] * T + 10, s[1] * T + 10], fill=(255, 160, 0, 230))
            im.alpha_composite(ov)
        im = im.resize((im.size[0] * scale, im.size[1] * scale), Image.NEAREST)
        im.convert("RGB").save(path)
        return im.size
