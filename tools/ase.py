"""Minimal Aseprite (.ase/.aseprite) reader: header, layers, tags, cels (RGBA / indexed / grayscale)."""
import struct, zlib, sys
from PIL import Image

class Ase:
    def __init__(self, path):
        self.b = open(path, "rb").read()
        b = self.b
        (self.fsize, magic, self.nframes, self.w, self.h, self.depth, self.flags, self.speed) = struct.unpack_from("<IHHHHHIH", b, 0)
        assert magic == 0xA5E0, hex(magic)
        self.transparent_index = b[28]
        self.ncolors = struct.unpack_from("<H", b, 32)[0]
        self.layers = []; self.tags = []; self.frames = []; self.palette = {}
        self.unknown_chunks = {}
        pos = 128
        for fi in range(self.nframes):
            fbytes, fmagic, old_n, dur, _, new_n = struct.unpack_from("<IHHH2sI", b, pos)
            assert fmagic == 0xF1FA, (fi, hex(fmagic))
            n = new_n if new_n != 0 else old_n
            cels = []
            p = pos + 16
            for _ in range(n):
                csize, ctype = struct.unpack_from("<IH", b, p)
                d = p + 6
                if ctype == 0x2004:
                    lflags, ltype, child, _dw, _dh, blend, opacity = struct.unpack_from("<HHHHHHB", b, d)
                    nlen = struct.unpack_from("<H", b, d + 16)[0]
                    name = b[d+18:d+18+nlen].decode("utf-8", "replace")
                    self.layers.append(dict(name=name, flags=lflags, type=ltype, child=child, blend=blend, opacity=opacity, visible=bool(lflags & 1)))
                elif ctype == 0x2005:
                    li, x, y, op, cel_type, z = struct.unpack_from("<HhhBHh", b, d)
                    q = d + 16
                    cel = dict(layer=li, x=x, y=y, opacity=op, type=cel_type)
                    if cel_type in (0, 2):
                        cw, ch = struct.unpack_from("<HH", b, q)
                        raw = b[q+4:p+csize]
                        if cel_type == 2: raw = zlib.decompress(raw)
                        cel.update(w=cw, h=ch, raw=raw)
                    elif cel_type == 1:
                        cel["link"] = struct.unpack_from("<H", b, q)[0]
                    else:
                        cel["tilemap"] = True
                    cels.append(cel)
                elif ctype == 0x2018:
                    ntags = struct.unpack_from("<H", b, d)[0]
                    q = d + 10
                    for _t in range(ntags):
                        fr, to, loopdir, repeat = struct.unpack_from("<HHBH", b, q)
                        nlen = struct.unpack_from("<H", b, q + 17)[0]
                        name = b[q+19:q+19+nlen].decode("utf-8", "replace")
                        self.tags.append(dict(name=name, frm=fr, to=to, dir=loopdir))
                        q += 19 + nlen
                elif ctype == 0x2019:
                    psize, first, last = struct.unpack_from("<III", b, d)
                    q = d + 20
                    for i in range(first, last + 1):
                        fl, r, g, bl, a = struct.unpack_from("<HBBBB", b, q); q += 6
                        if fl & 1:
                            nlen = struct.unpack_from("<H", b, q)[0]; q += 2 + nlen
                        self.palette[i] = (r, g, bl, a)
                else:
                    self.unknown_chunks[ctype] = self.unknown_chunks.get(ctype, 0) + 1
                p += csize
            self.frames.append(dict(duration=dur, cels=cels))
            pos += fbytes

    def cel_image(self, cel):
        if "link" in cel:
            for c in self.frames[cel["link"]]["cels"]:
                if c["layer"] == cel["layer"]: return self.cel_image(c)
            return None, None
        if "raw" not in cel: return None, None
        w, h, raw = cel["w"], cel["h"], cel["raw"]
        if self.depth == 32:
            im = Image.frombytes("RGBA", (w, h), raw)
        elif self.depth == 16:
            im = Image.frombytes("LA", (w, h), raw).convert("RGBA")
        else:
            im = Image.new("RGBA", (w, h)); px = im.load()
            for i, v in enumerate(raw):
                if v != self.transparent_index: px[i % w, i // w] = self.palette.get(v, (255, 0, 255, 255))
        return im, cel

    def render(self, fi, layer_filter=None):
        """Composite one frame. layer_filter(layer_index, layer) -> bool"""
        out = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        for cel in sorted(self.frames[fi]["cels"], key=lambda c: c["layer"]):
            L = self.layers[cel["layer"]]
            if layer_filter is not None:
                if not layer_filter(cel["layer"], L): continue
            elif not L["visible"]: continue
            im, src = self.cel_image(cel)
            if im is None: continue
            op = (cel["opacity"] * L["opacity"]) // 255
            if op < 255:
                a = im.getchannel("A").point(lambda v: v * op // 255); im = im.copy(); im.putalpha(a)
            layer_im = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
            layer_im.paste(im, (src["x"], src["y"]))
            out.alpha_composite(layer_im)
        return out

if __name__ == "__main__":
    a = Ase(sys.argv[1])
    print(f"file bytes={len(a.b)} header size field={a.fsize} canvas={a.w}x{a.h} depth={a.depth}bpp frames={a.nframes} palette colours={len(a.palette)}")
    print("layers:")
    for i, L in enumerate(a.layers):
        kind = {0: "image", 1: "group", 2: "tilemap"}.get(L["type"], L["type"])
        ncel = sum(1 for f in a.frames for c in f["cels"] if c["layer"] == i)
        print(f"  [{i:2d}] {'  '*L['child']}{L['name']!r:34s} {kind:6s} visible={L['visible']} opacity={L['opacity']} cels={ncel}")
    print("tags:")
    for t in a.tags:
        durs = sorted(set(a.frames[i]["duration"] for i in range(t["frm"], t["to"] + 1)))
        print(f"  {t['name']!r:22s} frames {t['frm']:3d}-{t['to']:3d} ({t['to']-t['frm']+1:2d} frames) dir={t['dir']} durations(ms)={durs}")
    print("other chunk types:", {hex(k): v for k, v in a.unknown_chunks.items()})
