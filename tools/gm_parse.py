import sys, re, json
def load_yy(path):
    s = open(path, encoding='utf-8', errors='replace').read()
    s = re.sub(r',(\s*[}\]])', r'\1', s)   # GameMaker writes trailing commas
    return json.loads(s)
if __name__ == '__main__':
    G = sys.argv[1]
    ts = load_yy(G + "/tilesets/tileset_sunnysideworld/tileset_sunnysideworld.yy")
    print("tileset keys:", [k for k in ts.keys()])
    print("autoTileSets:")
    for a in ts.get("autoTileSets", []):
        print("  ", a["name"], len(a["tiles"]), a["tiles"], "closed" if a.get("closed_edge") else "open")
    print("tile_animation frames:", len(ts.get("tile_animation_frames", [])))
    for a in ts.get("tile_animation_frames", [])[:40]:
        print("  anim", a.get("name"), a.get("frames"))
    print("macroPageTiles:", {k:(v if not isinstance(v, list) else len(v)) for k,v in ts.get("macroPageTiles", {}).items()})
    room = load_yy(G + "/rooms/Room1/Room1.yy")
    print("room keys:", list(room.keys()))
    print("room settings:", room.get("roomSettings"))
    def walk(layers, depth=0):
        for L in layers:
            info = L.get("resourceType"), L.get("name"), "depth", L.get("depth"), "visible", L.get("visible")
            extra = ""
            if L.get("resourceType") == "GMRTileLayer":
                t = L["tiles"]
                extra = f" tiles {t.get('SerialiseWidth')}x{t.get('SerialiseHeight')} keys={list(t.keys())} tileset={L.get('tilesetId',{}).get('name') if L.get('tilesetId') else None} off=({L.get('x')},{L.get('y')})"
            elif L.get("resourceType") == "GMRAssetLayer":
                extra = f" assets={len(L.get('assets', []))}"
            elif L.get("resourceType") == "GMRInstanceLayer":
                extra = f" instances={len(L.get('instances', []))}"
            print("  "*depth, info, extra)
            if L.get("layers"): walk(L["layers"], depth+1)
    walk(room["layers"])
