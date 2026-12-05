import os
"""Decode the GameMaker example room so we can see how the artist combined tiles."""
import sys, json, pickle
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gm_parse import load_yy
from PIL import Image

G = sys.argv[1]; OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)
A = G + "/../Sunnyside_World_Assets"
TS = Image.open(A + "/Tileset/spr_tileset_sunnysideworld_16px.png").convert("RGBA")
TSF = Image.open(A + "/Tileset/spr_tileset_sunnysideworld_forest_32px.png").convert("RGBA")

def decompress(t):
    if "TileSerialiseData" in t:
        return list(t["TileSerialiseData"])
    data = t["TileCompressedData"]; out = []; i = 0
    while i < len(data):
        n = data[i]; i += 1
        if n < 0:
            out.extend([data[i]] * (-n)); i += 1
        else:
            out.extend(data[i:i+n]); i += n
    return out

room = load_yy(G + "/rooms/Room1/Room1.yy")
layers = {}
order = []
def walk(Ls):
    for L in Ls:
        if L.get("resourceType") == "GMRTileLayer":
            t = L["tiles"]; w, h = t["SerialiseWidth"], t["SerialiseHeight"]
            d = decompress(t)
            assert len(d) == w*h, (L["name"], len(d), w*h)
            layers[L["name"]] = dict(w=w, h=h, data=d, tileset=L["tilesetId"]["name"], depth=L["depth"])
            order.append(L["name"])
        elif L.get("resourceType") == "GMRAssetLayer":
            layers[L["name"]] = dict(assets=L["assets"], depth=L["depth"])
            order.append(L["name"])
        if L.get("layers"): walk(L["layers"])
walk(room["layers"])
pickle.dump(dict(layers=layers, order=order), open(OUT + "/room1.pkl", "wb"))

def tile_img(val, tileset):
    if val in (0, -2147483648) or val < 0 and (val & 0x7FFFFFFF) == 0: return None
    idx = val & 0x7FFFF
    if idx == 0: return None
    mirror = bool(val & (1<<28)); flip = bool(val & (1<<29)); rot = bool(val & (1<<30))
    if tileset == "tileset_forest":
        ts, sz, cols = TSF, 32, TSF.size[0]//32
    else:
        ts, sz, cols = TS, 16, 64
    x, y = idx % cols, idx // cols
    im = ts.crop((x*sz, y*sz, x*sz+sz, y*sz+sz))
    if mirror: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    if flip: im = im.transpose(Image.FLIP_TOP_BOTTOM)
    if rot: im = im.transpose(Image.ROTATE_270)
    return im

flagstats = {}
def render(names, bg=(40, 44, 52, 255)):
    W, H = 86*16, 48*16
    out = Image.new("RGBA", (W, H), bg)
    for n in names:
        L = layers[n]
        if "data" not in L: continue
        sz = 32 if L["tileset"] == "tileset_forest" else 16
        for i, v in enumerate(L["data"]):
            im = tile_img(v, L["tileset"])
            if im is None: continue
            if v & (7<<28): flagstats[n] = flagstats.get(n, 0) + 1
            x, y = i % L["w"], i // L["w"]
            out.alpha_composite(im, (x*sz, y*sz))
    return out

# draw order: deepest first
tile_layers = [n for n in order if "data" in layers[n]]
by_depth = sorted(tile_layers, key=lambda n: -layers[n]["depth"])
print("draw order:", by_depth)
full = render([n for n in by_depth if not n.startswith("cloud")])
full.save(OUT + "/room_all.png")
for n in by_depth:
    used = sorted(set((v & 0x7FFFF) for v in layers[n]["data"] if v not in (0, -2147483648)))
    print(f"{n:14s} tileset={layers[n]['tileset']:24s} nonempty={sum(1 for v in layers[n]['data'] if (v & 0x7FFFF)!=0 and v!=-2147483648):5d} distinct={len(used)}")
    render([n]).save(OUT + f"/room_layer_{n}.png")
print("flag usage per layer:", flagstats)
for n in order:
    if "assets" in layers[n]:
        a = layers[n]["assets"]
        from collections import Counter
        c = Counter(x.get("spriteId", {}).get("name") if x.get("spriteId") else x.get("resourceType") for x in a)
        print(n, len(a), c.most_common(60))
        print("  sample:", {k: a[0][k] for k in a[0] if k not in ("tags",)})
