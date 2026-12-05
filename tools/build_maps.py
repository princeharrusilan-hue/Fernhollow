import os
"""Composes the seven Fernhollow maps from the Sunnyside tileset: a ground image (+ tree overlay), and a JSON file with
collision, doors, exits, interactable objects, depth-sorted props and named spots for NPC schedules."""
import sys, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mapkit import *
import town_streets
import town_terraces
import town_frontages
from PIL import Image, ImageDraw, ImageFilter, ImageChops

LAYOUT = json.load(open(out("tools", "props_layout.json")))
HOUSES = LAYOUT["houses"]

P = "assets/generated/props/"
B = "assets/generated/buildings/"
D = "assets/sunnyside/deco/"
E = "assets/sunnyside/elements/"
PH = "assets/placeholder/"
CROPS = "assets/sunnyside/crops/"

def place(m, tex, cx, cy, wc=1, hc=1, solid=True, dx=0, dy=0, layer="sort", frames=1, fps=0.0, festival=False, flip=False, name=""):
    """Stand a prop on the cell block (cx, cy, wc x hc): centred horizontally, bottom on the block's bottom edge."""
    if m.outdoor and not getattr(m, "planting", False) and any(
            word in tex.split("/")[-1] for word in ("tree_", "bush_", "berry_bush")):
        m.plantings.append((tex, cx, cy, wc, hc, solid, dx, dy, layer, frames, fps, festival, flip, name))
        return
    im = Image.open(out(*tex.split("/")))
    w = im.size[0] // frames; h = im.size[1]
    px = cx * T + (wc * T - w) // 2 + dx
    py = (cy + hc) * T - h + dy
    d = m.prop(tex, px, py, sort_y=(cy + hc) * T + dy, layer=layer, frames=frames, fps=fps, festival=festival, flip=flip, name=name)
    if solid: m.block_rect(cx, cy, cx + wc - 1, cy + hc - 1)
    return d

def plant_clearings(m, paths, clear_canopies=()):
    """Place crowns only where their complete animation clears scenery and water."""
    obstacle = Image.new("L", m.ground.size)
    for prop in m.props:
        if prop["layer"] == "floor":
            continue
        art = Image.open(out(prop["tex"][6:])).convert("RGBA")
        width = prop["w"]
        for frame in range(prop.get("frames", 1)):
            mask = art.crop((frame * width, 0, (frame + 1) * width, prop["h"])).getchannel("A")
            obstacle.paste(255, (prop["x"], prop["y"]), mask)
    obstacle = ImageChops.lighter(obstacle, m.overlay.getchannel("A"))
    draw = ImageDraw.Draw(obstacle)
    for x, y in set(paths if m.id == "town" else clear_canopies):
        draw.rectangle((x*T, y*T, (x+1)*T-1, (y+1)*T-1), fill=255)
    for x, y in m.water_cells:
        draw.rectangle((x*T-6, y*T-6, (x+1)*T+5, (y+1)*T+5), fill=255)
    for y, row in enumerate(m.solid):
        for x, solid in enumerate(row):
            if solid:
                draw.rectangle((x*T, y*T, (x+1)*T-1, (y+1)*T-1), fill=255)
    m.planting = True
    paths = set(paths)
    grove_roots = []
    for args in m.plantings:
        tex, x, y, wc, hc, _, dx, dy, _, frames, _, _, flip, _ = args
        if (x, y) in paths or y < 3 or m.solid[y][x]:
            continue
        art = Image.open(out(tex)).convert("RGBA")
        width, height = art.width // frames, art.height
        mask = Image.new("L", (width, height))
        for i in range(frames):
            frame = art.crop((i*width, 0, (i+1)*width, height)).getchannel("A")
            mask = ImageChops.lighter(mask, frame)
        if flip:
            mask = mask.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        px = x*T + (wc*T-width)//2 + dx
        py = (y+hc)*T-height + dy
        region = obstacle.crop((px, py, px+width, py+height))
        if ImageChops.multiply(region, mask).getbbox():
            continue
        place(m, *args)
        if args[-1] == "copse_tree":
            grove_roots.append((x,y))
        obstacle.paste(255, (px, py), mask)
    if grove_roots:
        town_terraces.grove_floor(m,grove_roots,paths | m.water_cells)


def house(m, name, x, y, door=None, shadow=True, exterior=None):
    """Place a building and its door. A local exterior can share an existing building identity."""
    art = exterior or name
    info = HOUSES[art]
    w, h = info["w"], info["h"]
    im = Image.open(out(B + art + ".png")).convert("RGBA")
    m.prop(B + art + ".png", x * T, y * T, sort_y=(y + h) * T - 2, name=name)
    if "footprint" in info:
        for x0, y0, x1, y1 in info["footprint"]:
            m.block_rect(x + x0, y + y0, x + x1, y + y1)
    else:
        for cy in range(h):
            for cx in range(w):
                cell = im.crop((cx * T, cy * T, (cx + 1) * T, (cy + 1) * T))
                if sum(1 for p in pixels(cell) if p[3] > 40) > 70:
                    m.block(x + cx, y + cy)
    if shadow:
        m.ground_shadows.append((x * T, y * T, town_frontages.foundation_shadow(im)))
    if door is not None and info["door"] is not None:
        dc = (x + info["door"][0], y + info["door"][1])
        m.block(dc[0], dc[1])
        e = {"x": dc[0], "y": dc[1]}; e.update(door); m.doors.append(e)
        return dc
    return None

def scatter(m, avoid, n_flowers=0.02, n_tufts=0.03, n_rocks=0.004):
    flowers = [(32, 1), (33, 1), (34, 1), (32, 2), (33, 2), (34, 2), (32, 3), (33, 3), (34, 3), (31, 1), (31, 2), (31, 3)]
    tufts = [(27, 1), (28, 1), (29, 1), (30, 1), (27, 2), (28, 2), (29, 2), (30, 2), (27, 3), (28, 3), (29, 3), (30, 3)]
    rocks = [(32, 4), (33, 4), (34, 4)]
    for y in range(3, m.h - 2):
        for x in range(m.w):
            if (x, y) in avoid or m.solid[y][x]: continue
            r = m.rnd.random()
            if r < n_flowers: tx, ty = m.rnd.choice(flowers)
            elif r < n_flowers + n_tufts: tx, ty = m.rnd.choice(tufts)
            elif r < n_flowers + n_tufts + n_rocks: tx, ty = m.rnd.choice(rocks)
            else: continue
            m.t(x, y, tx, ty, mirror=m.rnd.random() < 0.5)

def tree(m, cx, cy, kind=1):
    """A swaying tree whose trunk stands on cell (cx, cy)."""
    if kind == 1: place(m, E + "spr_deco_tree_01_strip4.png", cx, cy, frames=4, fps=4.0, dy=1)
    else: place(m, E + "spr_deco_tree_02_strip4.png", cx, cy, frames=4, fps=4.0, dy=1)

def fence_h(m, x0, x1, y):
    m.t(x0, y, 42, 2, mirror=True)
    for x in range(x0 + 1, x1): m.t(x, y, 39, 2)
    m.t(x1, y, 42, 2)
    for x in range(x0, x1 + 1): m.block(x, y)

def forest_border(m, gaps=(), extra=(), clearings=()):
    """Trees all round the map edge. gaps = set of (fx, fy) forest cells to leave open."""
    fw, fh = m.w // 2, m.h // 2
    cells = set()
    for fx in range(-1, fw + 1):
        for fy in (-1, 0, fh - 1, fh): cells.add((fx, fy))
    for fy in range(-1, fh + 1):
        for fx in (-1, 0, fw - 1, fw): cells.add((fx, fy))
    cells |= set(extra)
    cells -= set(gaps)
    cells = {(fx, fy) for fx, fy in cells
             if all((x, y) not in m.water_cells
                    for x in range(2*fx-3, 2*fx+5) for y in range(2*fy-3, 2*fy+5))}
    m.forest(cells, clearings=clearings)
    return cells.difference(clearings)

# =============================================================================================== DECOR HELPERS
# Inspired by how Stardew Valley Expanded dresses its town: cobbled streets, lamp posts, hedges,
# fenced yards with gardens and flower beds, dense tree groups with blossom trees, water and bridges.

LAMP = PH + "lamp_post.png"
BLOSSOM = ["assets/generated/props/tree_blossom_01_strip4.png", "assets/generated/props/tree_blossom_02_strip4.png"]
FLOWERS = [(32, 1), (33, 1), (34, 1), (32, 2), (33, 2), (34, 2), (32, 3), (33, 3), (34, 3), (31, 1), (31, 2), (31, 3), (35, 1), (35, 2), (35, 3)]
HEDGE = [(27, 1), (28, 1), (29, 1), (30, 1), (27, 4), (28, 4), (29, 4), (30, 4)]

def lamp(m, cx, cy):
    place(m, LAMP, cx, cy, dy=1, name="lamp")

def blossom(m, cx, cy, kind=1):
    place(m, BLOSSOM[kind - 1], cx, cy, frames=4, fps=4.0, dy=1)

def hedge(m, cells, keep_clear=()):
    """A row of round bushes, packed tightly so they read as a hedge (solid)."""
    for (x, y) in cells:
        if (x, y) in keep_clear: continue
        place(m, P + "bush_round.png", x, y, dy=2, flip=(x + y) % 2 == 0)

BIG_FLOWERS = [(33, 1), (33, 2), (33, 3), (34, 1), (34, 2), (35, 3), (35, 1), (35, 2)]

def flower_bed(m, cells, solid=True, soil=True):
    """Dark soil packed with flowers (three per tile, slightly offset)."""
    cells = list(cells)
    if soil:
        if m.id == "town":
            town_streets.flowering_border(m, cells)
        else:
            m.auto("path_dirt", cells)
    for (x, y) in cells:
        for (ox, oy) in ((-4, -4), (4, -2), (-1, 4)):
            tx, ty = m.rnd.choice(BIG_FLOWERS)
            f = tile(tx, ty, mirror=m.rnd.random() < 0.5)
            m.put_px(x * T + ox, y * T + oy, f)
        if solid: m.block(x, y)

def flowers_loose(m, cells):
    """Flowers on grass or paving, still walkable."""
    for (x, y) in cells:
        tx, ty = m.rnd.choice(FLOWERS)
        m.t(x, y, tx, ty, mirror=m.rnd.random() < 0.5)

def fence_rect(m, x0, y0, x1, y1, gaps=()):
    """A wooden fence round a yard. gaps = cells left open as gates."""
    gaps = set(gaps)
    for x in range(x0 + 1, x1):
        for y in (y0, y1):
            if (x, y) not in gaps: m.t(x, y, 39, 2); m.block(x, y)
    for y in range(y0 + 1, y1):
        for x in (x0, x1):
            if (x, y) not in gaps: m.t(x, y, 40, 3); m.block(x, y)
    for (x, y) in ((x0, y0), (x1, y0)):
        m.t(x, y, 40, 1); m.block(x, y)
    for (x, y) in ((x0, y1), (x1, y1)):
        m.t(x, y, 40, 4); m.block(x, y)

def garden(m, x0, y0, x1, y1, crops, stage=4, solid=True):
    """Rows of tilled soil with growing crops (decoration)."""
    i = 0
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            c = crops[(y - y0) % len(crops)]
            m.prop(CROPS + "soil_01.png", x * T, y * T + 2, layer="floor")
            st = stage if isinstance(stage, int) else stage[(x + y) % len(stage)]
            place(m, CROPS + "%s_%02d.png" % (c, st), x, y, solid=False, dy=-6)
            if solid: m.block(x, y)
            i += 1

def bridge_h(m, x0, x1, y):
    """Put a two-tile deck on both banks, with separate near and far rails."""
    left, right = x0 * T, (x1 + 1) * T
    top, bottom = y * T, (y + 2) * T
    shade = Image.new("RGBA", (right - left, 5), (22, 62, 83, 105))
    m.put_px(left, bottom, shade)
    for x in range(x0, x1 + 1):
        for row in (y, y + 1):
            m.t(x, row, 40, 12)
            m.block(x, row, False)
        m.block(x, y - 1)
        m.block(x, y + 2)
    draw = ImageDraw.Draw(m.ground)
    draw.line((left, top + 1, right - 1, top + 1), fill="#ad7457")
    draw.line((left, bottom - 2, right - 1, bottom - 2), fill="#c98c65")
    draw.line((left, bottom - 1, right - 1, bottom - 1), fill="#875a50")
    for at, layer in ((top - 10, "ground"), (bottom - 9, "overlay")):
        for x in range(x0, x1 + 1):
            if x in (x0, x1):
                rail = tile(42, 2, mirror=x == x0)
            else:
                rail = tile(39, 2)
            m.put_px(x * T, at, rail, layer)


def water(m, cells):
    """Paint Sunnyside shallows, darker pools and a clipped native ripple texture."""
    cells = set(cells)
    m.water_cells = cells
    m.plantings = []
    m.auto("river", cells)
    for x, y in cells:
        m.block(x, y)

    # Keep the original shoreline silhouette. Mask out the grass in the edge tiles.
    mask = Image.new("L", m.ground.size)
    mask.putdata([255 if b > 190 and r < 80 and a else 0
                  for r, g, b, a in pixels(m.ground)])
    channel = mask.filter(ImageFilter.MinFilter(13))
    m.ground.paste("#62d5d6", mask=mask)
    m.ground.paste("#36b9d2", mask=channel)
    rng = random.Random(m.w * m.h)
    for x, y in sorted(cells):
        if rng.random() < 0.34:
            continue
        art = tile(rng.randint(31, 33), 8, rot=True, mirror=rng.random() < 0.5)
        ripples = Image.new("L", (T, T))
        ripples.putdata([69 if g == 204 else 0 for _, g, _, _ in pixels(art)])
        bounds = (x * T, y * T, (x + 1) * T, (y + 1) * T)
        m.ground.paste("#128bad", bounds, ImageChops.multiply(ripples, channel.crop(bounds)))


def dirt_trails(m, cells):
    """Autotile connected paths, then detail only their interior tiles."""
    interior = m.auto("path_dirt", cells)
    for (x, y), corners in interior.items():
        if corners == 0 and (x * 13 + y * 7) % 19 < 5:
            m.t(x, y, 14, 2, mirror=(x + y) % 2 == 0)


def seedbeds(m, plots):
    """Give the four playable plots a furrow at each usable row."""
    for plot in plots:
        m.auto("path_sand", plot)
    for plot in plots:
        for x, y in plot:
            m.farmable[y][x] = True
            base = Image.new("RGBA", (T, T), "#bd8f65" if y % 2 else "#c89b70")
            d = ImageDraw.Draw(base)
            d.line((0, 14, T - 1, 14), fill="#ad805b")
            d.line((0, 15, T - 1, 15), fill="#d0a77a")
            for _ in range(4):
                d.point((m.rnd.randrange(T), m.rnd.randrange(2, 13)), fill="#d1a77b")
            m.put(x, y, base)


def smoke(m, bx, by, cx, cy, kind=2):
    """Chimney smoke rising from pixel (cx, cy) of a building placed at tile (bx, by)."""
    tex = E + "chimneysmoke_%02d_strip30.png" % kind
    im = Image.open(out(*tex.split("/")))
    fw = im.size[0] // 30
    m.prop(tex, bx * T + cx - fw // 2, by * T + cy - im.size[1] + 2, layer="top", frames=30, fps=10.0)

def critter(m, tex, cx, cy, frames=4, fps=4.0, flip=False, dy=6, wc=1, solid=True, kind="", name="", farm=False, egg=None):
    """An animated animal. It blocks the tiles it stands on so the player can't walk through it.
    With a kind and name it can be petted (E); farm animals also give products (data/animals.json)."""
    place(m, tex, cx, cy, wc=wc, solid=solid, frames=frames, fps=fps, flip=flip, dy=dy, name="animal")
    if kind:
        aid = "%s_%s" % (m.id, name.lower())
        a = {"id": aid, "kind": kind, "name": name, "x": cx, "y": cy, "w": wc, "farm": farm}
        if egg: a["egg"] = list(egg)
        m.extra.setdefault("animals", []).append(a)
        for i in range(wc):
            m.interact.append({"x": cx + i, "y": cy, "type": "animal", "animal": aid})
        if egg:
            m.interact.append({"x": egg[0], "y": egg[1], "type": "egg", "animal": aid})

def glints(m, cells):
    for (x, y) in cells:
        m.prop(E + "spr_deco_glint_01_strip6.png", x * T + 4, y * T + 5, layer="floor", frames=6, fps=5.0 + m.rnd.random() * 3)

def reeds(m, cells):
    for (x, y) in cells:
        m.t(x, y, m.rnd.choice([27, 28, 29, 30]), m.rnd.choice([2, 3]), mirror=m.rnd.random() < 0.5)

def cluster(m, cx, cy):
    """A small clump of trees and bushes, the way SVE fills its corners."""
    tree(m, cx, cy, 1)
    blossom(m, cx + 1, cy + 1, 2)
    tree(m, cx - 1, cy + 2, 2)
    place(m, P + "bush_round.png", cx + 2, cy + 2, dy=2)
    place(m, P + "bush_berry_red.png", cx, cy + 3)

def grove(m, cells32):
    m.forest(set(cells32))

def stone_windmill(m, porch_x, porch_y):
    """Stand the Sunnyside mill on a three-cell footing with the entrance facing south."""
    left = (porch_x - 1) * T - T // 2
    foot = (porch_y + 1) * T - 4
    roof = foot - 12 * T
    axle_x, axle_y = left + 32, roof + 58

    # This part of the forest stands far behind the mill. Let the crown and sails
    # appear against the treeline while the lower tower sorts with people at its feet.
    woods = (left - 24, 0, left + 88, axle_y + 56)
    m.put_px(woods[0], woods[1], m.overlay.crop(woods))
    m.overlay.paste((0, 0, 0, 0), woods)

    footing = Image.new("RGBA", (60, 13))
    shadow = ImageDraw.Draw(footing)
    shadow.polygon([(1, 0), (48, 0), (57, 5), (57, 9), (51, 11),
                    (19, 11), (13, 9), (3, 8)], fill=(44, 40, 47, 46))
    shadow.polygon([(1, 3), (47, 3), (52, 6), (50, 8), (11, 8), (3, 7)],
                   fill=(44, 40, 47, 77))
    m.put_px(left + 7, foot - 6, footing)
    # A shallow two-stone landing meets each map's lane and can be walked over.
    landing = Image.new("RGBA", (32, 6))
    step = ImageDraw.Draw(landing)
    step.polygon([(3, 0), (28, 0), (28, 1), (30, 1), (31, 3), (30, 4),
                  (28, 5), (2, 5), (0, 3)], fill="#576078")
    step.polygon([(3, 0), (27, 0), (29, 1), (30, 3), (2, 3), (1, 2)], fill="#8696b0")
    step.line((3, 1, 13, 1), fill="#b6c1d4")
    step.line((15, 1, 14, 3), fill="#66728e")
    m.put_px(left + 21, foot, landing)
    m.prop(P + "town_mill_sail_shadow.png", axle_x - 36, foot - 15, layer="floor",
           frames=9, fps=6.0, name="windmill_shadow")
    m.prop(B + "town_stone_mill.png", left, roof, sort_y=foot, name="windmill_base")
    m.prop(E + "spr_deco_windmill_strip9.png", axle_x - 56, axle_y - 56, sort_y=foot + 1,
           frames=9, fps=6.0, name="windmill")
    m.block_rect(porch_x - 1, porch_y - 2, porch_x + 1, porch_y)

# =============================================================================================== FARM V2 — SUNNYSIDE MEADOW DETAIL
# Keep all detail painting cosmetic: do not create collision, move animals, or modify
# the 4 crop plots. All sprites below are cut from the user's Sunnyside World tileset.
# Keeping this in the generation script makes the improvements rebuildable.
def farm_meadow_detail(m, reserved):
    """Naturalistic patches, grouped flowers and darker grassy thickets.

    Uses a dedicated RNG so existing seeded prop placement / flowers remain stable.
    Only paints on walkable grass and avoids entrances, interactive spots, paths,
    planted fields, the pond, and farm boundaries.
    """
    import random
    rng = random.Random(230417)
    reserved = set(reserved)
    # Preserve an unbroken 2-cell zone around all major walkways and farm fields.
    def safe(x, y):
        if not (3 <= x < m.w-3 and 3 <= y < m.h-3): return False
        if m.solid[y][x] or m.farmable[y][x] or (x, y) in reserved: return False
        if any((x+dx,y+dy) in reserved for dx,dy in ((1,0),(-1,0),(0,1),(0,-1))): return False
        return True

    grass = [(27,1),(28,1),(29,1),(30,1),(27,2),(28,2),(29,2),(30,2),
             (27,3),(28,3),(29,3),(30,3)]
    flowers = [(31,1),(32,1),(33,1),(34,1),(31,2),(32,2),(33,2),
               (34,2),(31,3),(32,3),(33,3),(34,3)]
    stone = [(32,4),(33,4),(34,4)]
    # Landscape motifs instead of uniform scattered noise: thickets along edges,
    # meadow pockets near the orchard, and blossom pockets at the pond-side clearing.
    zones = [
        (9,7, 3,3,'thicket'), (16,7, 3,2,'meadow'), (19,5, 3,3,'thicket'),
        (45,5, 3,2,'meadow'), (53,5, 3,2,'thicket'),
        (15,33, 4,3,'meadow'), (20,39, 4,2,'thicket'),
        (38,39, 4,2,'meadow'), (45,38, 4,2,'thicket'),
        (52,39, 3,2,'meadow'), (53,20, 3,2,'meadow'),
        (47,22, 3,2,'thicket'), (18,11, 2,2,'meadow'),
    ]
    painted=set()
    for cx,cy,rx,ry,kind in zones:
        for y in range(cy-ry,cy+ry+1):
            for x in range(cx-rx,cx+rx+1):
                nx=(x-cx)/float(rx+0.5); ny=(y-cy)/float(ry+0.5)
                if nx*nx+ny*ny > rng.uniform(0.72,1.35): continue
                if not safe(x,y): continue
                chance = .70 if kind=='thicket' else .52
                if rng.random() > chance: continue
                group = grass if kind=='thicket' and rng.random()<.78 else flowers
                tx,ty=rng.choice(group)
                m.t(x,y,tx,ty,mirror=rng.random()<.5)
                painted.add((x,y))
    # Single tiny stones and wildflowers between clusters, never on usable soil.
    for y in range(4,m.h-3):
        for x in range(3,m.w-3):
            if (x,y) in painted or not safe(x,y): continue
            r = rng.random()
            if r < .010: group=stone
            elif r < .032: group=flowers
            elif r < .065: group=grass
            else: continue
            tx,ty=rng.choice(group)
            m.t(x,y,tx,ty,mirror=rng.random()<.5)

# =============================================================================================== FARM
def build_farm():
    m = Map("farm", "{farm}", 60, 42, seed=7)
    m.grass(0.10)
    plots = [rect(14, 14, 27, 20), rect(30, 14, 43, 20), rect(14, 23, 27, 29), rect(30, 23, 43, 29)]
    field = [c for p in plots for c in p]
    # Draw the entire trail network together so corners and crossings share autotiles.
    paths = (rect(19, 9, 27, 11) + rect(25, 10, 29, 12) + rect(27, 12, 29, 13)
             + rect(8, 21, 45, 22) + rect(28, 13, 29, 31)
             + rect(44, 20, 50, 21) + rect(49, 20, 52, 22) + rect(51, 21, 60, 22)
             + rect(44, 22, 45, 31) + rect(42, 30, 46, 31) + rect(35, 30, 43, 31)
             + rect(28, 30, 35, 31) + rect(18, 31, 25, 32) + rect(23, 30, 28, 31)
             + rect(16, 9, 19, 10) + rect(13, 8, 16, 9) + rect(10, 8, 13, 9)
             + rect(30, 9, 32, 10) + rect(31, 10, 36, 11) + rect(36, 9, 37, 10)
             + rect(49, 18, 50, 20) + rect(50, 16, 52, 18)
             + rect(9, 8, 10, 12) + rect(10, 11, 11, 16)
             + rect(5, 16, 10, 17) + rect(8, 17, 9, 21))
    # The wagon lane links the tool shed, mill threshold and orchard gate.
    # Its lower verge runs along the top-right corner of the grain fields.
    mill_lane = (rect(37, 9, 42, 10) + rect(42, 10, 44, 11) + rect(44, 11, 45, 14)
                 + rect(45, 14, 46, 15) + rect(46, 15, 49, 16) + rect(49, 16, 51, 17))
    paths += mill_lane
    pond = (rect(25, 33, 32, 37) + rect(22, 35, 25, 36)
            + rect(23, 34, 27, 37) + rect(30, 32, 33, 35) + rect(32, 33, 35, 35))
    water(m, pond)
    dirt_trails(m, paths)
    seedbeds(m, plots)
    _farm_gaps = [(29, 10), (30, 10), (29, 11), (30, 11),   # east gate (exit to town)
                  (5, 0), (12, 0), (20, 0),                 # uneven top edge
                  (7, 20), (15, 20), (22, 20)]              # uneven bottom edge
    forest_border(m, gaps=_farm_gaps, extra=[(1, 19), (1, 20), (28, 1), (27, 1),
                                                       (6, 1), (7, 1), (15, 1), (16, 1),
                                                       (3, 19), (4, 19), (25, 19), (26, 19)])
    for y in (21, 22):
        for x in range(54, 60): m.block(x, y, False)

    # --- Farmhouse courtyard: the front walk meets the driveway on the east.
    house(m, "house_red", 20, 4, door={"to": "house", "spawn": "door", "label": "Farmhouse"})
    smoke(m, 20, 4, 11, 7)
    m.cobble(rect(20, 9, 23, 9) + rect(21, 10, 22, 10))
    place(m, PH + "mailbox.png", 19, 9, name="mailbox")
    m.interact.append({"x": 19, "y": 9, "type": "mailbox"})
    place(m, CROPS + "crate_base.png", 24, 9, name="bin")
    m.interact.append({"x": 24, "y": 9, "type": "bin"})
    house(m, "house_green_b", 35, 5, door={"locked": "Grandpa's tool shed. Rakes, cobwebs, and a calendar from twenty years ago."})
    place(m, P + "barrel.png", 34, 8); place(m, P + "crate_pair.png", 40, 8)
    place(m, P + "well.png", 17, 7, hc=2)
    place(m, P + "bucket.png", 18, 8, solid=False)
    for x in (20, 23):
        place(m, P + "pot_daisies.png", x, 9)
    flower_bed(m, [(19, 7), (19, 8), (25, 7), (25, 8), (26, 8)])
    place(m, P + "bench_small.png", 26, 6)
    tree(m, 16, 7, 1); blossom(m, 27, 7, 2)
    hedge(m, [(17, 11), (18, 11), (19, 11), (23, 12), (24, 12), (33, 8)])
    for x, y in ((18, 10), (24, 10), (30, 12), (43, 21), (46, 29), (54, 20)):
        lamp(m, x, y)
    blossom(m, 42, 6, 2)
    cluster(m, 47, 4)

    # --- Four plots share the original farming cells, framed by short fence runs.
    for left, right in ((14, 19), (22, 25), (31, 36), (39, 43)):
        fence_h(m, left, right, 13)
    for left, right in ((14, 18), (20, 24), (31, 33), (38, 42)):
        fence_h(m, left, right, 30)
    place(m, P + "crate_tall.png", 13, 19, dy=-2)
    place(m, P + "sign_board.png", 13, 20)
    place(m, P + "barrel_water.png", 30, 13)
    place(m, P + "crate_pair.png", 44, 26)
    m.interact.append({"x": 13, "y": 20, "type": "sign",
                       "text": "{farm} seedbeds. Use the hoe on the marked rows to prepare a tile."})

    # --- animal farm (left): supplies, barn, coop and pasture
    place(m, P + "crates_wide.png", 5, 9, wc=2, hc=2)
    place(m, P + "barrel.png", 7, 10)
    fence_rect(m, 2, 11, 12, 37, gaps=rect(12, 21, 12, 22) + rect(9, 11, 11, 11))
    house(m, "house_barn", 3, 12)
    house(m, "house_red_small", 8, 13)
    farm_animals = [  # texture, x, y, flip, fps, kind, name, egg spot
        (E + "spr_deco_cow_strip4.png", 4, 19, False, 3.0, "cow", "Clover", None),
        (E + "spr_deco_cow_strip4.png", 8, 25, True, 3.5, "cow", "Daisy", None),
        (E + "spr_deco_sheep_01_strip4.png", 5, 29, False, 4.0, "sheep", "Puff", None),
        (E + "spr_deco_sheep_01_strip4.png", 9, 31, True, 4.2, "sheep", "Nimbus", None),
        (E + "spr_deco_pig_01_strip4.png", 4, 34, False, 4.0, "pig", "Truffles", None),
        (E + "spr_deco_pig_01_strip4.png", 8, 35, True, 3.6, "pig", "Biscuit", None),
        (E + "spr_deco_chicken_01_strip4.png", 10, 19, False, 5.0, "chicken", "Pepper", (7, 17)),
        (E + "spr_deco_chicken_01_strip4.png", 8, 20, True, 4.5, "chicken", "Sage", (9, 17)),
        (E + "spr_deco_chicken_01_strip4.png", 6, 19, False, 4.2, "chicken", "Nutmeg", (11, 17)),
    ]
    for (tex, cx, cy, flip, fps, kind, nm, egg) in farm_animals:
        critter(m, tex, cx, cy, fps=fps, flip=flip, wc=2 if kind in ("cow", "sheep", "pig") else 1, kind=kind, name=nm, farm=True, egg=egg)
    place(m, P + "trough.png", 5, 24, wc=2); place(m, P + "crates_wide.png", 10, 27, wc=2, hc=2)
    fence_h(m, 3, 6, 27)
    fence_h(m, 8, 11, 32)
    place(m, P + "barrel_water.png", 3, 17)
    tree(m, 3, 24, 2)
    blossom(m, 11, 35, 2)
    reeds(m, [(3, 26), (10, 30), (4, 32), (11, 34), (6, 22), (9, 23)])

    # --- mill and orchard (right, north)
    stone_windmill(m, 47, 14)
    _orchard = [((48, 8, 1), (51, 8, "bush_berry_red"), (55, 8, 2)),
                ((47, 11, 2), (50, 11, 1), (54, 11, "bush_berry_orange"), (56, 11, 1)),
                ((49, 14, 1), (52, 14, 2), (55, 14, 1)),
                ((47, 17, "bush_berry_orange"), (50, 17, 1), (53, 17, 2), (56, 17, "bush_berry_red"))]
    for _row in _orchard:
        for (_ox, _oy, _it) in _row:
            if isinstance(_it, int): tree(m, _ox, _oy, _it)
            else: place(m, P + _it + ".png", _ox, _oy)
    fence_rect(m, 46, 25, 57, 36, gaps=set(rect(46, 30, 46, 31)))
    for r, y in enumerate((27, 29, 31, 33)):
        flower_bed(m, rect(48, y, 55, y))
    place(m, P + "bench_small.png", 51, 35); blossom(m, 47, 35, 2); blossom(m, 56, 26, 1)

    # --- pond (bottom) with Grandpa's thinking stump
    place(m, P + "stump.png", 21, 34)
    m.interact.append({"x": 21, "y": 34, "type": "letter_spot", "letter": "letter_2", "idle_text": "Grandpa's old thinking stump by the pond. Moss has grown over the opening."})
    critter(m, E + "spr_deco_duck_01_strip4.png", 27, 34, dy=0); critter(m, E + "spr_deco_duck_01_strip4.png", 31, 33, flip=True, dy=0)
    place(m, E + "spr_deco_coracle_land.png", 36, 36, solid=True)
    reeds(m, [(22, 33), (35, 32), (22, 37), (34, 37), (25, 38), (32, 38)])
    glints(m, [(26, 33), (30, 35), (29, 33)])
    blossom(m, 20, 31, 1); blossom(m, 37, 34, 2); place(m, P + "bench_small.png", 36, 32)

    # edge trees: pond corner group + a pair by the orchard; open yard (well/mailbox) kept clear
    for (cx, cy, k) in ((15, 33, 1), (17, 37, 2), (40, 33, 1), (42, 37, 2), (45, 9, 2), (45, 12, 1)):
        tree(m, cx, cy, k)
    for (cx, cy, nm) in ((19, 36, "bush_berry_red"), (39, 37, "bush_round"), (14, 11, "bush_small"), (43, 34, "rock_big"), (13, 36, "bush_round")):
        place(m, P + nm + ".png", cx, cy)
    # keep the dirt paths clear of scattered tufts (they read as stray bushes on the path):
    # the col-45 orchard branch and the pasture gate path are drawn separately from `paths`.
    # Dress the quiet spaces without blocking paths, farmable ground, doors or spawns.
    farm_reserved = (set(paths) | set(field) | set(pond)
                     | set(rect(2, 11, 12, 37)) | set(rect(45, 23, 45, 31))
                     | set(rect(8, 21, 12, 22)) | set(rect(21, 7, 41, 12))
                     | set(rect(54, 20, 59, 23)) | set(rect(18, 30, 40, 38)))
    farm_meadow_detail(m, farm_reserved)
    # Designed miniature flowerbeds: existing Sunnyside flower pixels over the
    # existing dirt autotile. These beds are walkable and do not alter logic.
    flower_bed(m, [(13, 11), (14, 11), (15, 11)], solid=False, soil=True)
    flower_bed(m, [(30, 6), (31, 6), (31, 7), (32, 7)], soil=True)
    place(m, P + "bench_small.png", 32, 8)
    tree(m, 33, 6, 1)
    place(m, P + "bush_berry_orange.png", 29, 7)
    place(m, P + "barrel_small.png", 39, 8)
    for x, y in ((23, 33), (34, 36), (35, 35), (30, 38)):
        m.t(x, y, 32 + (x + y) % 3, 4)
    for x, y in ((10, 11), (8, 20), (9, 21), (20, 31), (25, 31), (44, 27), (48, 20), (55, 22)):
        m.t(x, y, 33, 4, mirror=(x + y) % 2 == 0)
    flower_bed(m, rect(39, 12, 41, 12), solid=False, soil=False)
    flower_bed(m, rect(14, 34, 15, 34), solid=False, soil=True)
    # Scattered tiny blossoms frame the orchard without covering the harvest area.
    flowers_loose(m, [(49, 20), (51, 21), (54, 20), (56, 22),
                       (49, 38), (51, 38), (54, 38)])
    # Light background scatter, with the same gameplay-safe exclusions.
    scatter(m, farm_reserved, n_flowers=0.017, n_tufts=0.025, n_rocks=0.002)

    place(m, P + "sign_post.png", 56, 20)
    m.interact.append({"x": 56, "y": 20, "type": "sign",
                       "text": "Fernhollow is east. Follow the road through the trees."})
    m.warps += [{"x": 59, "y": 21, "to": "town", "spawn": "from_farm"}, {"x": 59, "y": 22, "to": "town", "spawn": "from_farm2"}]
    m.spawns.update({"default": [21, 9, "s"], "door": [21, 9, "s"], "from_town": [57, 21, "w"], "from_town2": [57, 22, "w"]})
    m.spots.update({"farm_door": [21, 10], "farm_gate": [55, 21], "farm_field": [29, 21], "farm_pond": [28, 31],
                    "windmill": [47, 15],
                    "end_1": [18, 9], "end_2": [20, 11], "end_3": [22, 11], "end_4": [23, 10], "end_5": [24, 11], "end_6": [22, 12],
                    "end_7": [19, 10], "end_8": [25, 10], "end_player": [21, 10]})
    plant_clearings(m, paths + field, clear_canopies=mill_lane)
    m.finish_ground_shadows()
    m.extra["overview"] = "res://assets/generated/maps/farm_overview.png"
    m.extra["music"] = "farm"
    return m

# =============================================================================================== TOWN
def town_shop_sign(m, door, key, label, icon_path):
    """Hang the shop emblem on its front wall and leave the approach clear."""
    sign_art = Image.new("RGBA", (17, 18))
    draw = ImageDraw.Draw(sign_art)
    draw.rectangle((0, 0, 15, 1), fill="#694c3e")
    draw.line((1, 2, 1, 5), fill="#705447")
    draw.line((13, 2, 13, 4), fill="#705447")
    draw.rounded_rectangle((0, 4, 16, 17), radius=2, fill="#754e3e")
    draw.rectangle((1, 5, 15, 15), fill="#e2c695")
    draw.line((2, 5, 14, 5), fill="#f3deb0")
    icon = Image.open(out(icon_path)).convert("RGBA")
    icon = icon.crop(icon.getbbox())
    icon.thumbnail((12, 10), Image.Resampling.NEAREST)
    sign_art.alpha_composite(icon, ((17-icon.width)//2, 6+(10-icon.height)//2))
    tex = P + "trade_" + key + ".png"
    sign_art.save(out(tex))
    x, y = door
    baseline = (y+1)*T
    m.prop(tex, (x+1)*T+1, baseline-20, sort_y=baseline-1, name="shop_sign")
    m.interact.append({"x": x+1, "y": y, "type": "sign", "text": label})


def town_verge_lamps(m, walks, stone_mask):
    # Use a few memorable lights at the gate, shops, square, bridges and mill.
    # Keep a full cell of verge between every lamp base and the nearest walk.
    lights = [(4, 19), (12, 14), (32, 13), (44, 20), (24, 27), (70, 33),
              (69, 18), (57, 32), (23, 39), (42, 38), (8, 32)]
    reserved = {tuple(v[:2]) for v in list(m.spots.values()) + list(m.spawns.values())}
    for x, y in lights:
        if m.solid[y][x] or (x, y) in reserved or any(c in walks for c in rect(x-1, y-1, x+1, y+1)):
            raise ValueError(f"Lamp at {(x, y)} needs an open grass verge")
        lamp_prop = place(m, LAMP, x, y, dy=1, name="lamp")
        px, py = lamp_prop["x"], lamp_prop["y"]
        bounds = (px, py, px + lamp_prop["w"], py + lamp_prop["h"])
        if stone_mask.crop(bounds).getbbox() or m.overlay.crop(bounds).getbbox():
            raise ValueError(f"Lamp at {(x, y)} overlaps paving or the canopy")
        lamp_prop["glow_diameter"] = 100
        # A small footing grounds the post. Its walking collision is the verge cell.
        stone = ImageDraw.Draw(m.ground)
        bx, by = x*T + 8, (y+1)*T - 3
        stone.ellipse((bx-6, by-2, bx+6, by+2), fill="#8f8970")
        stone.line((bx-4, by-2, bx+4, by-2), fill="#c2b69a")


def dress_lantern_fair(m):
    """The square is dressed for one day. Its counters become solid in the runtime map."""
    art = "assets/generated/lantern_fair/"
    for activity, x, y in (("lantern", 23, 23), ("bakery", 25, 29), ("rings", 37, 23)):
        booth = place(m, art + activity + "_booth.png", x, y, wc=3, solid=False, festival=True, frames=4, fps=3)
        runner = m.prop(art + "counter_runners.png", x * T + 2, (y + 1) * T - 2, layer="floor", frames=3, festival=True)
        runner["variant"] = ("lantern", "bakery", "rings").index(activity)
        booth.update(footprint=[x, y, 3, 1], activity=activity, glow=[28, 24, 43])
    hearth = place(m, art + "hearth.png", 34, 26, solid=False, festival=True, frames=4, fps=7)
    hearth.update(footprint=[34, 26, 1, 1], activity="hearth", glow=[16, 12, 54])
    # Fastened to the two awning finials, high over the east-west street.
    strand = m.prop(art + "lantern_strand.png", 413, 337, sort_y=382, festival=True)
    strand["strand_lights"] = [[x, 5 + round(8 * (1 - (2 * x / (strand["w"] - 1) - 1) ** 2))]
                               for x in range(11, strand["w"] - 4, 20)]
    m.spots.update({"fair_2": [26, 23], "fair_3": [40, 23], "fair_6": [28, 28],
                    "fair_letter_player": [30, 25], "fair_letter_hattie": [31, 25]})


def build_town():
    m = Map("town", "Fernhollow", 74, 44, seed=11)
    m.grass(0.08)
    lanes, paving, mill_yard = town_streets.street_plan()
    walks = paving | mill_yard
    river = []
    for y0, y1, west, east in ((0, 4, 58, 61), (5, 9, 57, 60), (10, 13, 57, 61),
                               (14, 17, 58, 62), (18, 20, 59, 62), (21, 24, 58, 61),
                               (25, 28, 59, 62), (29, 31, 60, 63), (32, 33, 59, 62),
                               (34, 37, 58, 61), (38, 43, 58, 61)):
        river.extend(rect(west, y0, east, y1))
    pond = rect(44, 25, 48, 26) + [(43, 26), (49, 26), (45, 27), (46, 27), (47, 27)]
    wpond = rect(3, 27, 7, 30) + rect(4, 31, 6, 31)
    water(m, river + pond + wpond)
    dirt_trails(m, mill_yard)
    stone_mask = town_streets.pave(m, paving)
    town_frontages.paint_workyard(m)
    cliffs, stairways = town_terraces.paint(m)
    town_streets.statue_inlay(m)
    # Gateposts flank a two-cell entrance. The threshold is the only public
    # stone-to-earth transition and lines up with the mouth of the mill yard.
    m.t(64, 13, 40, 1); m.block(64, 13)
    fence_h(m, 67, 68, 13)
    bridge_h(m, 56, 63, 22)
    bridge_h(m, 56, 63, 35)
    reeds(m, [(57, 2), (62, 2), (57, 41), (62, 41)])
    # uneven forest edge: west gate + the two river mouths + scattered small clearings
    _town_gaps = [(-1, 10), (0, 10), (-1, 11), (0, 11),          # west gate (entrance from the farm)
                  (29, 0), (30, 0), (29, -1), (30, -1),          # top river mouth
                  (29, 21), (30, 21), (29, 22), (30, 22),        # bottom river mouth
                  (7, 0), (15, 0), (25, 0), (33, 0),             # uneven top edge
                  (9, 21), (19, 21), (33, 21),                  # uneven bottom edge
                  (-1, 1), (0, 1), (-1, 2), (0, 2), (-1, 3), (0, 3),
                  (-1, 4), (0, 4), (-1, 5), (0, 5)]              # NW yard: clear left-edge trees off the fence
    _town_gaps += [(fx, fy) for fx in (36, 37) for fy in range(12, 17)]
    forest_border(m, gaps=_town_gaps, clearings=[(33, -1)],
                  extra=[(11, 1), (12, 1), (21, 1), (22, 1), (23, 1), (1, 14), (1, 15), (1, 16), (1, 17),
                         (14, 20), (15, 20), (16, 20), (22, 20), (23, 20), (24, 20), (25, 20), (26, 20), (27, 20), (28, 20), (29, 20), (34, 1), (35, 1)])
    for y in (21, 22):
        for x in range(0, 4): m.block(x, y, False)

    # Pocket woods frame paths where neighborhoods meet. Only the trees that fit
    # with every animation frame on dry grass receive their woodland floor.
    copses = (
        ((14,5),(16,5),(15,7),(17,7),(19,6),(21,6)),
        ((32,5),(34,5),(32,7),(34,8),(31,8)),
        ((4,15),(6,15),(5,25),(7,25)),
        ((3,35),(5,35),(4,37),(6,38),(7,36)),
        ((54,5),), ((28,30),),
        ((51,26),(52,28)),
        ((64,39),(66,39),(68,38),(69,36)),
        ((68,20),(69,21)),
        ((63,3),(63,11)),
    )
    for grove in copses:
        for i,(x,y) in enumerate(grove):
            species = 2 if i%3==1 else 1
            place(m,E + "spr_deco_tree_0%d_strip4.png" % species,x,y,
                  frames=4,fps=4.0,dy=1,name="copse_tree")
    place(m, E + "spr_deco_tree_01_strip4.png", 44, 7, dx=-3, dy=-5,
          frames=4, fps=4.0, name="copse_tree")

    # ---- north row (doors open onto the north street)
    house(m, "house_green_a", 7, 7, door={"locked": "Hattie's house. The curtains are drawn and the door is locked."})
    dc = house(m, "house_blue_big", 14, 9, door={"to": "general_store", "spawn": "door", "shop": "general_store", "label": "Fernhollow General"})
    town_shop_sign(m, dc, "general", "Fernhollow General", "assets/generated/icons/seeds_carrot.png")
    dc = house(m, "house_orange", 25, 9, door={"to": "bakery", "spawn": "door", "shop": "bakery", "label": "The Warm Crumb"})
    town_shop_sign(m, dc, "bakery", "The Warm Crumb", PH + "icon_bread.png")
    dc = house(m, "house_blue_flat", 34, 9, exterior="ember_anvil_exterior",
               door={"to": "blacksmith", "spawn": "door", "shop": "blacksmith", "label": "Ember & Anvil"})
    m.interact.append({"x": dc[0]+1, "y": dc[1], "type": "sign", "text": "Ember & Anvil"})
    house(m, "house_red_small", 44, 7, exterior="tobin_cottage",
          door={"locked": "Tobin's place. Sawdust on the step, nobody home."})
    place(m, P + "tobin_firewood.png", 43, 11, dx=-4, dy=-2, name="tobin_firewood")
    house(m, "house_barn", 48, 5)
    smoke(m, 14, 9, 70, 17, 2); smoke(m, 25, 9, 23, 32, 4); smoke(m, 48, 5, 71, 18, 2)
    # The fire sits inside the masonry opening and shares the front wall's depth.
    smoke(m, 34, 9, 99, 3, 2)
    m.prop(E + "spr_deco_fire_02_strip4.png", 34*T+96, 9*T+57, sort_y=14*T-1,
           frames=4, fps=7.0, name="smithy_forge_out")
    place(m, P + "smithy_block_anvil.png", 41, 14, name="smithy_anvil_out")
    place(m, D + "barrel_water.png", 43, 14, dx=-2, dy=-4, name="smithy_quench")
    place(m, P + "barrel.png", 13, 14); place(m, P + "barrel_water.png", 31, 14)
    # produce stand outside the general store
    place(m, P + "crates_wide.png", 21, 13, wc=2, hc=2)
    for (cx, crop) in ((21, "pumpkin_05"), (22, "carrot_05")):
        place(m, CROPS + crop + ".png", cx, 13, solid=False, dy=-14)
    place(m, P + "crate_pair.png", 23, 14)
    # back gardens behind the north houses
    fence_rect(m, 2, 4, 6, 9, gaps=[(5, 9)])
    garden(m, 3, 5, 5, 8, ["cabbage", "carrot", "kale", "beetroot"], stage=[3, 4])
    fence_rect(m, 22, 4, 30, 8, gaps=[(22, 6), (22, 7)])
    flower_bed(m, rect(23, 5, 25, 6)); flower_bed(m, rect(27, 5, 29, 6))
    fence_rect(m, 36, 4, 42, 8, gaps=[(39, 8)])
    for (cx, cy, fl, nm) in ((37, 6, False, "Henrietta"), (39, 5, True, "Dot"), (40, 7, False, "Pip"), (41, 5, True, "Marigold")):
        critter(m, E + "spr_deco_chicken_01_strip4.png", cx, cy, fps=4.5, flip=fl, kind="chicken", name=nm)
    place(m, P + "crate_tall.png", 37, 5)
    for (cx, cy, k) in ((13, 6, 1), (20, 5, 2), (33, 6, 1), (36, 8, 2)):
        blossom(m, cx, cy, k)
    # a small fenced paddock by the barn
    fence_rect(m, 48, 9, 55, 12, gaps=[(52, 12)])
    critter(m, E + "spr_deco_sheep_01_strip4.png", 50, 11, wc=2, fps=4.0, kind="sheep", name="Woolsey")
    critter(m, E + "spr_deco_cow_strip4.png", 53, 11, wc=2, fps=3.0, kind="cow", name="Buttercup")

    # ---- south row (doors open onto the south street)
    dc = house(m, "house_purple", 13, 29, door={"to": "flower_shop", "spawn": "door", "shop": "flower_shop", "label": "Petal & Stem"})
    town_shop_sign(m, dc, "florist", "Petal & Stem", P + "flower_red.png")
    house(m, "house_green_flat", 21, 29, door={"locked": "Wren's cottage. A row of seedlings lines the windowsill."})
    house(m, "house_blue_gable", 36, 29, door={"locked": "The schoolhouse door is locked. A brass plate reads: H. Marlowe, Teacher."})
    house(m, "house_blue_tower", 43, 28, door={"locked": "Fenwick's house. It smells faintly of river mud."})
    house(m, "house_green_b", 68, 26, door={"locked": "The empty cottage is locked. Dust has gathered on the doorstep."})
    for (cx, cy, nm) in ((12, 34, "pot_sunflower_blue"), (19, 34, "pot_daisies"), (20, 32, "pot_sunflower"), (25, 32, "pot_daisies"), (36, 32, "pot_sunflower_blue"), (48, 32, "pot_daisies"), (71, 30, "pot_sunflower")):
        place(m, P + nm + ".png", cx, cy)
    # front-yard flower beds by the south houses
    flower_bed(m, rect(26, 32, 27, 33)); flower_bed(m, rect(47, 31, 49, 31))

    # ---- Founder's square
    for (cx, cy, nm) in ((30, 22, "pot_sunflower_blue"), (30, 23, "pot_daisies"), (33, 22, "pot_daisies"), (33, 23, "pot_sunflower_blue")):
        place(m, P + nm + ".png", cx, cy)
    place(m, P + "statue.png", 31, 22, wc=2, hc=2, name="statue")
    m.interact += [{"x": 31, "y": 23, "type": "sign", "text": "A weathered statue of the town's founder. Someone has left fresh daisies at its feet."},
                   {"x": 32, "y": 23, "type": "sign", "text": "A weathered statue of the town's founder. Someone has left fresh daisies at its feet."}]
    place(m, P + "well.png", 27, 20, hc=1, name="well")
    m.interact.append({"x": 27, "y": 20, "type": "letter_spot", "letter": "letter_3", "idle_text": "The plaza well. The water is cold and clear."})
    place(m, PH + "notice_board.png", 38, 20, wc=2, name="board")
    m.interact += [{"x": 38, "y": 20, "type": "calendar"}, {"x": 39, "y": 20, "type": "calendar"}]
    place(m, P + "bench_small.png", 27, 26); place(m, P + "bench_small.png", 36, 26)
    for (cx, cy, nm) in ((26, 20, "pot_daisies"), (37, 20, "pot_sunflower"), (26, 27, "pot_sunflower_blue"), (37, 27, "pot_daisies")):
        place(m, P + nm + ".png", cx, cy)
    # Low planters keep the everyday square readable while leaving room for the fair.
    for x, y in ((25, 26), (26, 26), (37, 26), (38, 26)):
        place(m, P + "bush_small.png", x, y, dy=1)
    # ---- street dressing: hedges and lamps along the cobbles
    hedge(m, rect(12, 33, 12, 33) + rect(38, 24, 40, 24) + rect(50, 24, 52, 24) + rect(12, 24, 13, 24))
    hedge(m, rect(7, 23, 9, 23) + rect(7, 20, 9, 20))
    # ---- NW block: flower garden
    flower_bed(m, rect(13, 20, 15, 20)); flower_bed(m, rect(21, 20, 23, 20))
    place(m, P + "bench_small.png", 17, 20)
    # ---- SW block: community vegetable garden
    fence_rect(m, 14, 24, 22, 28)
    garden(m, 15, 25, 21, 27, ["potato", "radish", "parsnip"], stage=[2, 3, 4])
    blossom(m, 24, 25, 1); blossom(m, 13, 27, 2)
    # The river garden fills the hollow between the market and school bluff.
    glints(m, [(45, 25), (47, 26)])
    critter(m, E + "spr_deco_duck_01_strip4.png", 46, 25, dy=0)
    reeds(m, [(43, 25), (50, 26), (44, 27)])
    place(m, P + "bench_small.png", 42, 24)
    for x,y in ((40,26),(51,27),(48,29)):
        place(m, P + "bush_berry_red.png", x, y)
    place(m, P + "table_cloth.png", 47, 20)
    place(m, P + "stool.png", 46, 20); place(m, P + "stool.png", 48, 20)
    flower_bed(m, rect(42,20,43,20))
    tree(m, 52, 29, 2)
    # The open common below the bluff and the gardens by the school.
    for x,y,k in ((51,32,1), (50,31,2), (47,32,1), (51,38,2), (49,38,1),
                  (45,38,1), (46,39,2), (27,8,1), (32,8,2), (17,6,1),
                  (12,7,2), (30,6,1), (53,20,2), (5,22,1)):
        tree(m,x,y,k)

    # ---- west entrance: welcome sign, pond
    place(m, P + "sign_post.png", 5, 20, name="welcome_sign")
    m.interact.append({"x": 5, "y": 20, "type": "sign", "text": "FERNHOLLOW - West gate: {farm}\nUp the stone steps: general store, bakery and smithy.\nSouth lane: florist and schoolhouse.\nAcross the river: mill and cottage."})
    flower_bed(m, [(4, 20), (6, 20)])
    critter(m, E + "spr_deco_duck_01_strip4.png", 5, 28, dy=0)
    reeds(m, [(2, 27), (8, 28), (3, 32), (7, 32)])
    glints(m, [(4, 29), (6, 28)])

    # ---- riverside and the east bank (picnic meadow, fishing dock, windmill)
    place(m, P + "bench_small.png", 53, 25); place(m, P + "stump.png", 56, 29)
    m.interact.append({"x": 56, "y": 29, "type": "letter_spot", "letter": "letter_5", "idle_text": "A fishing stump worn smooth. Somebody sat here a great deal."})
    critter(m, E + "spr_deco_duck_01_strip4.png", 59, 18, dy=0); critter(m, E + "spr_deco_duck_01_strip4.png", 61, 31, flip=True, dy=0)
    place(m, E + "spr_deco_coracle_strip4.png", 58, 26, wc=3, solid=False, frames=4, fps=3.0, dy=10)
    glints(m, [(59, 8), (60, 14), (60, 28), (59, 39), (61, 33)])
    reeds(m, [(56, 6), (56, 12), (61, 9), (63, 16), (63, 28), (57, 39), (62, 40)])
    # The grain bed is beside the mill, clear of its front door.
    garden(m, 68, 10, 70, 11, ["wheat"], stage=4)
    flower_bed(m, rect(69, 32, 70, 32))
    for (cx, cy, k) in ((63, 15, 1), (69, 15, 2), (63, 26, 2), (69, 19, 1), (64, 39, 1), (69, 38, 2), (63, 19, 2)):
        blossom(m, cx, cy, k)
    for (cx, cy, k) in ((69, 33, 1), (62, 39, 2)):
        tree(m, cx, cy, k)
    place(m, P + "bench_small.png", 64, 25); place(m, P + "bench_small.png", 69, 23)
    for x, y in ((57, 17), (57, 18), (58, 19), (63, 19), (63, 20), (58, 27),
                 (59, 30), (64, 32), (58, 38), (62, 39), (43, 25), (50, 27)):
        m.t(x, y, 32 + (x + y) % 3, 4, mirror=x % 2 == 0)
    for x, y in ((56, 4), (63, 6), (56, 10), (57, 26), (64, 31), (56, 38)):
        place(m, P + "bush_small.png", x, y, solid=False)

    # ---- trees: groups, with blossom trees mixed in. Trees that were inside flower beds,
    # hedges and on fence lines have been moved to open grass (NW flower bed, SW garden
    # fence, NW back-garden fence, barn paddock fence).
    for (cx, cy, k) in ((5, 17, 2), (4, 25, 1), (6, 33, 2), (8, 39, 1), (16, 39, 2), (25, 39, 1), (24, 23, 1), (19, 23, 2), (40, 19, 1),
                        (44, 26, 2), (50, 21, 2), (47, 28, 1), (41, 39, 1), (50, 39, 2), (56, 18, 1), (56, 33, 2), (33, 39, 2), (5, 12, 1),
                        (23, 2, 2), (33, 3, 1), (42, 3, 2), (55, 8, 1), (56, 39, 1), (28, 31, 1), (19, 39, 1), (29, 40, 2), (45, 40, 1), (9, 26, 1)):
        if (cx + cy) % 3 == 0: blossom(m, cx, cy, k)
        else: tree(m, cx, cy, k)
    for (cx, cy) in ((3, 10), (52, 38), (14, 37), (62, 13), (69, 36)):
        cluster(m, cx, cy)
    # wildflower meadow along the south edge
    flowers_loose(m, [(x, y) for x in range(6, 56) for y in (37, 38, 39)
                      if (x, y) not in walks and not m.solid[y][x] and m.rnd.random() < 0.18])
    for (cx, cy) in ((20, 38), (36, 38), (48, 38)):
        place(m, P + "bench_small.png", cx, cy)
    for (cx, cy, tex) in ((23, 38, "spr_deco_bird_01_strip4.png"), (44, 39, "spr_deco_bird_01_strip4.png"), (17, 38, "spr_deco_bird_01_strip4.png")):
        critter(m, E + tex, cx, cy, fps=3.0, dy=0)
    # The meadow stamps are authored positions. Editing a house or its footprint
    # must not move flowers and stones in other neighbourhoods.
    yards = set(rect(65, 8, 67, 9) + rect(34, 9, 43, 15) + rect(44, 8, 47, 12))
    reserved = walks | m.water_cells | cliffs | stairways | yards
    with open(out("tools", "town_meadow_tiles.json")) as meadow:
        for x, y, tx, ty, mirror in json.load(meadow):
            if (x, y) not in reserved and not m.solid[y][x]:
                m.t(x, y, tx, ty, mirror=bool(mirror))
    stone_windmill(m, 65, 12)

    m.warps += [{"x": 0, "y": 21, "to": "farm", "spawn": "from_town"}, {"x": 0, "y": 22, "to": "farm", "spawn": "from_town2"}]
    m.spawns.update({"default": [2, 21, "e"], "from_farm": [2, 21, "e"], "from_farm2": [2, 22, "e"],
                     "general_store": [17, 15, "s"], "bakery": [26, 15, "s"], "blacksmith": [37, 15, "s"], "flower_shop": [16, 35, "s"],
                     "river_stump": [55, 29, "e"]})
    m.spots.update({"store_door": [18, 15], "bakery_door": [27, 16], "smithy_door": [38, 16], "smithy_anvil": [40, 14], "hattie_door": [9, 11], "tobin_door": [46, 12],
                    "flower_door": [17, 36], "wren_door": [23, 33], "fenwick_door": [44, 33], "school_door": [38, 33], "west_gate": [6, 21],
                    "plaza_n": [32, 20], "plaza_w": [28, 23], "plaza_e": [36, 22], "plaza_s": [32, 27], "plaza_board": [38, 21], "plaza_well": [28, 21], "plaza_statue": [33, 24],
                    "plaza_bench_w": [28, 26], "plaza_bench_e": [35, 26],
                    "river_bench": [54, 25], "river_fish": [57, 30], "river_oak": [57, 19], "granary": [52, 13], "south_lane": [30, 36],
                    "flower_garden": [18, 20], "park_pond": [46, 24], "orchard": [51, 28], "east_bank": [66, 25], "windmill": [66, 13], "meadow": [30, 38],
                    "fair_1": [29, 25], "fair_4": [36, 25], "fair_5": [27, 24], "fair_7": [30, 27], "fair_8": [36, 21], "fair_9": [32, 25],
                    "event_plaza_player": [29, 21], "event_river_player": [56, 26], "event_river_npc": [57, 26]})
    town_verge_lamps(m, walks, stone_mask)
    plant_clearings(m, walks | stairways)
    m.finish_ground_shadows()
    blocked = sorted((x, y) for x, y in lanes if m.solid[y][x])
    if blocked:
        raise ValueError(f"Town street occupied at {blocked}")
    m.extra["preferred_paths"] = [
        "".join("1" if (x, y) in walks else "0" for x in range(m.w)) for y in range(m.h)
    ]
    m.extra["overview"] = "res://assets/generated/maps/town_overview.png"
    m.extra["music"] = "town"
    dress_lantern_fair(m)
    return m

def check_reachable(m):
    """Every spot, spawn and door must be reachable on foot from the first spawn."""
    from collections import deque
    start = tuple(list(m.spawns.values())[0][:2])
    seen = {start}; q = deque([start])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 <= n[0] < m.w and 0 <= n[1] < m.h and n not in seen and not m.solid[n[1]][n[0]]:
                seen.add(n); q.append(n)
    bad = []
    for k, s in list(m.spots.items()) + [("spawn:" + k, v) for k, v in m.spawns.items()]:
        if (s[0], s[1]) not in seen: bad.append((k, s[:2], "solid" if m.solid[s[1]][s[0]] else "unreachable"))
    for d in m.doors:
        adj = [(d["x"] + dx, d["y"] + dy) for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0))]
        if not any(a in seen for a in adj): bad.append(("door", (d["x"], d["y"]), "no open side"))
    for it in m.interact:
        adj = [(it["x"] + dx, it["y"] + dy) for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0), (0, 0))]
        if not any(a in seen for a in adj): bad.append(("interact " + it["type"], (it["x"], it["y"]), "unreachable"))
    for w in m.warps:
        if (w["x"], w["y"]) not in seen: bad.append(("warp", (w["x"], w["y"]), "unreachable"))
    return bad

# =============================================================================================== INTERIORS
def room(mid, name, w=12, h=7, mw=20, mh=13, dark=None):
    """An indoor map: plank floor (w x h tiles) with wall outlines, centred on the canvas, and a door in the bottom wall."""
    m = Map(mid, name, mw, mh, outdoor=False, seed=3)
    x0 = (mw - w) // 2; y0 = 3
    x1, y1 = x0 + w - 1, y0 + h - 1
    cells = rect(x0, y0, x1, y1)
    m.auto("wood", cells)
    if dark:
        for (x, y) in dark: m.t(x, y, 10, 9)
    m.auto("inner", cells)
    for y in range(mh):
        for x in range(mw): m.solid[y][x] = (x, y) not in set(cells)
    cx = x0 + w // 2
    m.t(cx, y1 + 1, 12, 11)                       # the front door, set into the bottom wall
    m.t(cx - 2, y1 + 1, 14, 13); m.t(cx + 2, y1 + 1, 14, 13)   # windows either side
    m.doors.append({"x": cx, "y": y1 + 1, "to": "", "spawn": ""})
    m.spawns.update({"default": [cx, y1, "n"], "door": [cx, y1, "n"]})
    m.box = (x0, y0, x1, y1, cx)
    return m

def shop_counter(m, cx, cy, shop, n=3, tex="counter_a"):
    for i in range(n):
        place(m, P + ("counter_a" if i % 2 == 0 else "counter_b") + ".png", cx + i, cy, dy=2)
        m.interact.append({"x": cx + i, "y": cy, "type": "shop", "shop": shop})

def build_house():
    m = room("house", "Farmhouse", w=10, h=6, mw=18, mh=12, dark=None)
    x0, y0, x1, y1, cx = m.box
    m.doors[0].update({"to": "farm", "spawn": "door"})
    place(m, P + "bed.png", x0, y0, hc=2, dy=-3)
    m.interact += [{"x": x0, "y": y0, "type": "bed"}, {"x": x0, "y": y0 + 1, "type": "bed"}]
    place(m, P + "dresser.png", x0 + 1, y0, dy=-4); place(m, P + "bookshelf.png", x0 + 3, y0, dy=-4); place(m, P + "cabinet.png", x0 + 4, y0, dy=-4)
    place(m, P + "candle.png", x0 + 1, y0, solid=False, dy=-14)
    place(m, P + "rug_big.png", x0 + 4, y0 + 2, wc=3, hc=3, solid=False, layer="floor", dy=-4)
    place(m, P + "table_big.png", x1 - 2, y0 + 2, wc=2, hc=2, dy=-2)
    m.interact += [{"x": x1 - 2, "y": y0 + 2, "type": "letter_spot", "letter": "letter_1", "idle_text": "Grandpa's old table. One leg is propped up with a seed catalogue."},
                   {"x": x1 - 1, "y": y0 + 2, "type": "letter_spot", "letter": "letter_1", "idle_text": "Grandpa's old table. One leg is propped up with a seed catalogue."},
                   {"x": x1 - 2, "y": y0 + 3, "type": "letter_spot", "letter": "letter_1", "idle_text": "Grandpa's old table. One leg is propped up with a seed catalogue."},
                   {"x": x1 - 1, "y": y0 + 3, "type": "letter_spot", "letter": "letter_1", "idle_text": "Grandpa's old table. One leg is propped up with a seed catalogue."}]
    place(m, P + "stool.png", x1, y0 + 3); place(m, P + "picture_b.png", x0 + 6, y0, solid=False, dy=-10); place(m, P + "pot_daisies.png", x1, y0, dy=-2)
    place(m, D + "chest_01_closed.png", x1 - 1, y0, dy=-2)
    m.interact.append({"x": x1 - 1, "y": y0, "type": "sign", "text": "Grandpa's chest. Inside: mothballs, a pressed larkspur, and a great many seed packets, all empty."})
    m.spots.update({"house_bed": [x0 + 1, y0 + 1], "house_table": [x1 - 3, y0 + 3]})
    m.spawns["bed"] = [x0 + 1, y0 + 1, "s"]
    m.extra["music"] = "home"
    return m

def build_general_store():
    m = room("general_store", "Fernhollow General", w=12, h=7)
    x0, y0, x1, y1, cx = m.box
    m.doors[0].update({"to": "town", "spawn": "general_store"})
    for i, nm in enumerate(("bookshelf", "shelf_open", "drawers", "bookshelf_b", "shelf_open", "cabinet")):
        place(m, P + nm + ".png", x0 + 1 + i * 2 if i < 3 else x0 + i * 2, y0, dy=-4)
    shop_counter(m, x0 + 2, y0 + 2, "general_store", n=4)
    place(m, P + "crates_wide.png", x1 - 1, y0 + 4, wc=2, hc=2); place(m, P + "barrel.png", x0, y0 + 5); place(m, P + "barrel_open.png", x0, y0 + 4)
    place(m, P + "crate_pair.png", x0, y0 + 1, dy=-2); place(m, P + "rug_medium.png", cx - 1, y1 - 2, wc=2, hc=2, solid=False, layer="floor")
    place(m, P + "table_cloth.png", x1 - 2, y0 + 1, dy=-1)
    place(m, CROPS + "pumpkin_05.png", x1 - 2, y0 + 1, solid=False, dy=-9)
    place(m, CROPS + "carrot_05.png", x0 + 2, y0 + 2, solid=False, dy=-13)
    place(m, CROPS + "cauliflower_05.png", x0 + 5, y0 + 2, solid=False, dy=-13)
    place(m, D + "coins.png", x0 + 4, y0 + 2, solid=False, dy=-15)
    m.spots.update({"store_keeper": [x0 + 3, y0 + 1], "store_browse": [x1 - 2, y0 + 3], "store_floor": [cx, y0 + 4]})
    m.extra["music"] = "shop"
    return m

def build_bakery():
    m = room("bakery", "The Warm Crumb", w=11, h=7)
    x0, y0, x1, y1, cx = m.box
    m.doors[0].update({"to": "town", "spawn": "bakery"})
    place(m, D + "cook_chimney.png", x0, y0, wc=2, hc=2, dy=-8)
    place(m, P + "cabinet.png", x0 + 3, y0, dy=-4); place(m, P + "drawers.png", x0 + 4, y0, dy=-4); place(m, P + "shelf_open.png", x1, y0, dy=-4)
    shop_counter(m, x0 + 3, y0 + 2, "bakery", n=4)
    place(m, D + "plate_food.png", x0 + 3, y0 + 2, solid=False, dy=-12); place(m, P + "mug_a.png", x0 + 5, y0 + 2, solid=False, dy=-12); place(m, D + "plate_food.png", x0 + 6, y0 + 2, solid=False, dy=-12)
    place(m, P + "table_cloth.png", x1 - 1, y0 + 4); place(m, P + "stool.png", x1 - 2, y0 + 4); place(m, P + "stool.png", x1, y0 + 4)
    place(m, P + "table_cloth.png", x0 + 1, y0 + 5); place(m, P + "stool.png", x0, y0 + 5)
    place(m, P + "rug_small.png", cx, y1 - 1, solid=False, layer="floor", dy=2)
    place(m, P + "barrel_small.png", x0, y0 + 2, dy=-2)
    m.spots.update({"bakery_keeper": [x0 + 4, y0 + 1], "bakery_oven": [x0 + 2, y0 + 1], "bakery_table": [x1 - 1, y0 + 5], "bakery_floor": [cx, y0 + 4]})
    m.extra["music"] = "shop"
    return m

def build_blacksmith():
    m = room("blacksmith", "Ember & Anvil", w=11, h=7)
    x0, y0, x1, y1, cx = m.box
    m.doors[0].update({"to": "town", "spawn": "blacksmith"})
    place(m, P + "forge.png", x1 - 1, y0, wc=2, hc=2, dy=-6)
    place(m, E + "spr_deco_fire_02_strip4.png", x1 - 1, y0 + 1, solid=False, frames=4, fps=10.0, dy=-9, dx=-3)
    place(m, P + "anvil.png", x1 - 3, y0 + 1, wc=2); place(m, P + "barrel_swords.png", x0, y0, dy=-2); place(m, P + "barrel_water.png", x0 + 1, y0, dy=-2)
    place(m, P + "trough.png", x0 + 6, y0, wc=2, dy=-3)
    shop_counter(m, x0 + 1, y0 + 2, "blacksmith", n=3)
    place(m, P + "sword_ground.png", x0 + 2, y0 + 2, solid=False, dy=-13)
    place(m, P + "crate_tall.png", x0, y0 + 5, dy=0); place(m, P + "crates_wide.png", x1 - 1, y0 + 5, wc=2, hc=2)
    place(m, D + "ore_gold.png", x0 + 5, y0, solid=False, dy=-4); place(m, D + "ore_coal.png", x0 + 4, y0, solid=False, dy=-3); place(m, D + "ore_silver.png", x0 + 3, y0, solid=False, dy=-5)
    m.spots.update({"smith_keeper": [x0 + 2, y0 + 1], "smith_anvil": [x1 - 3, y0 + 2], "smith_floor": [cx, y0 + 4]})
    m.extra["music"] = "shop"
    return m

def build_flower_shop():
    m = room("flower_shop", "Petal & Stem", w=11, h=7)
    x0, y0, x1, y1, cx = m.box
    m.doors[0].update({"to": "town", "spawn": "flower_shop"})
    for i, nm in enumerate(("pot_sunflower", "pot_daisies", "pot_sunflower_blue", "vase_blue", "pot_daisies", "vase_orange", "pot_sunflower")):
        place(m, P + "bench_small.png", x0 + 4 + i, y0, dy=-1)
        place(m, P + nm + ".png", x0 + 4 + i, y0, solid=False, dy=-9)
    shop_counter(m, x0 + 1, y0 + 2, "flower_shop", n=3)
    place(m, P + "daisies.png", x0 + 2, y0 + 2, solid=False, dy=-13)
    place(m, P + "table_tall.png", x1 - 1, y0 + 3, hc=2); place(m, P + "pot_sunflower_blue.png", x1 - 1, y0 + 3, solid=False, dy=-8); place(m, P + "herb.png", x1 - 1, y0 + 4, solid=False, dy=-8)
    place(m, P + "vase_tall.png", x0, y0 + 5); place(m, P + "pot_daisies.png", x0, y0 + 4); place(m, P + "pot_sunflower.png", x1, y1)
    place(m, P + "rug_medium.png", cx - 1, y1 - 2, wc=2, hc=2, solid=False, layer="floor")
    place(m, P + "bucket_blue.png", x0, y0); place(m, P + "bookshelf_b.png", x0 + 2, y0, dy=-4)
    m.spots.update({"flower_keeper": [x0 + 2, y0 + 1], "flower_work": [x1 - 2, y0 + 3], "flower_floor": [cx, y0 + 4], "event_flower_player": [x1 - 3, y0 + 4], "event_flower_npc": [x1 - 2, y0 + 3]})
    m.extra["music"] = "shop"
    return m

BUILDERS = [build_farm, build_town, build_house, build_general_store, build_bakery, build_blacksmith, build_flower_shop]

def add_people(m, path, scale):
    """Draw the player sprite on every spawn so the preview shows scale."""
    im = Image.open(path).convert("RGBA")
    sheet = Image.open(out("assets", "generated", "characters", "player.png")).convert("RGBA")
    who = sheet.crop((0, 0, 64, 48)).resize((64 * scale, 48 * scale), Image.NEAREST)
    for k, s in m.spawns.items():
        fx, fy = (s[0] * T + 8) * scale, (s[1] * T + 14) * scale
        im.alpha_composite(who, (fx - 32 * scale, fy - 39 * scale))
    im.convert("RGB").save(path)

if __name__ == "__main__":
    only = sys.argv[1:]
    for b in BUILDERS:
        if only and b.__name__.removeprefix("build_") not in only:
            continue
        m = b()
        bad = check_reachable(m)
        if bad:
            raise SystemExit(f"{m.id}: unreachable map targets: {bad}")
        m.export()
        sc = 2 if m.outdoor else 4
        p = os.path.join(CACHE, f"map_{m.id}.png")
        m.preview(p, scale=sc, show_solid=False); add_people(m, p, sc)
        m.preview(os.path.join(CACHE, f"map_{m.id}_logic.png"), scale=sc, show_solid=True)
        print(m.id, m.w, m.h, "props", len(m.props), "doors", len(m.doors), "warps", len(m.warps), "interact", len(m.interact))
