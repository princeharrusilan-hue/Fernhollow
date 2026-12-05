"""Street plan and ground art for Fernhollow. Coordinates are 16-pixel map cells."""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from mapkit import T, rect


def street_plan():
    # The two-cell bands are reserved for walking. Changes of direction overlap
    # across both lanes, including the turns onto the timber bridges.
    gate_street = rect(0, 21, 28, 22) + rect(17, 22, 28, 23)
    shop_street = rect(8, 16, 55, 17) + rect(9, 16, 10, 22)
    cottage_lane = (rect(10, 22, 11, 36) + rect(10, 36, 20, 37) + rect(19, 35, 26, 36)
                    + rect(25, 36, 40, 37) + rect(18, 35, 20, 37) + rect(25, 35, 27, 37)
                    + rect(38, 35, 55, 36) + rect(30, 26, 31, 37))
    river_walk = (rect(54, 16, 55, 36) + rect(36, 22, 67, 23)
                  + rect(54, 35, 67, 36) + rect(65, 14, 66, 24)
                  + rect(66, 22, 67, 36))
    around_statue = (rect(30, 16, 32, 20) + rect(28, 20, 35, 21)
                     + rect(28, 21, 29, 25) + rect(28, 24, 35, 25)
                     + rect(34, 21, 36, 25) + rect(30, 25, 31, 27))
    lanes = set(gate_street + shop_street + cottage_lane + river_walk + around_statue)

    square = (rect(26, 20, 37, 25) + rect(27, 19, 36, 26)
              + rect(29, 18, 34, 27))
    # Short entrance walks share the street material all the way to the door.
    north_stoops = (rect(8, 11, 10, 16) + rect(15, 15, 19, 16)
                    + rect(25, 14, 28, 16) + rect(36, 14, 38, 16)
                    + rect(39, 15, 42, 16) + rect(51, 13, 52, 16)
                    + rect(46, 13, 52, 13) + rect(46, 12, 47, 13))
    south_stoops = (rect(15, 35, 17, 36) + rect(22, 35, 24, 36)
                    + rect(37, 33, 45, 33) + rect(39, 33, 41, 36)
                    + rect(66, 30, 70, 30) + rect(22, 33, 23, 35))
    paved = lanes | set(square + north_stoops + south_stoops)
    mill_yard = set(rect(65, 10, 66, 13) + rect(66, 11, 68, 12))
    return lanes, paved, mill_yard


def cell_mask(size, cells, radius):
    """A pixel-aligned silhouette with eased corners and a hard alpha edge."""
    mask = Image.new("L", size)
    draw = ImageDraw.Draw(mask)
    for x, y in cells:
        draw.rectangle((x * T, y * T, (x + 1) * T - 1, (y + 1) * T - 1), fill=255)
    return mask.filter(ImageFilter.GaussianBlur(radius)).point(lambda v: 255 if v >= 128 else 0)


def pave(m, cells):
    # Vary the centre stone in the project's existing Sunnyside cobble tile.
    # Its perimeter stays seamless in every combination.
    sheet = Image.open(Path(__file__).with_name("cobble_autotile.png")).convert("L")
    native = sheet.crop((15 * T, 0, 16 * T, T))
    low, high = native.getextrema()
    faces = native.point(lambda v: 255 if v > (low + high) / 2 else 0)
    upper_edge = ImageChops.subtract(faces, ImageChops.offset(faces, 0, 1))
    variants = []
    for colour in ("#c7b79f", "#c2b29a", "#cfbfa6", "#c9baa2"):
        stone = Image.new("RGB", (T, T), "#b2a18a")
        stone.paste("#cabba3", mask=faces)
        ImageDraw.floodfill(stone, (8, 8), tuple(bytes.fromhex(colour[1:])))
        stone.paste("#d2c3ab", mask=upper_edge)
        variants.append(stone)
    field = Image.new("RGB", m.ground.size)
    # Include neighbouring tiles for the small fillets at inside corners.
    for y in range(m.h):
        for x in range(m.w):
            variant = (3*x + 7*y + (x//3) * (y//2)) % len(variants)
            field.paste(variants[variant], (x*T, y*T))
    mask = cell_mask(m.ground.size, cells, 4)
    m.ground.paste(field, (0, 0), mask)
    edge = ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(3)))
    m.ground.paste("#9d9579", mask=edge)
    return mask


def statue_inlay(m):
    """Set a jointed limestone band into the cobbles at the founder's feet."""
    cx, cy = 32*T, 23*T+3
    def ring(rx, ry, cut):
        return [(cx-rx+cut, cy-ry), (cx+rx-cut, cy-ry), (cx+rx, cy-ry+cut),
                (cx+rx, cy+ry-cut), (cx+rx-cut, cy+ry), (cx-rx+cut, cy+ry),
                (cx-rx, cy+ry-cut), (cx-rx, cy-ry+cut)]
    draw = ImageDraw.Draw(m.ground)
    for rx, ry, cut, ink in ((39, 28, 12, "#9f8f79"), (38, 27, 12, "#ded0b6"),
                             (37, 26, 12, "#d8c8ac"), (36, 25, 12, "#b3a28b")):
        draw.polygon(ring(rx, ry, cut), outline=ink)
    for x in range(cx-24, cx+25, 8):
        for y in (cy-27, cy+26):
            draw.line((x, y, x, y+1), fill="#b3a28b")
    for y in range(cy-12, cy+13, 8):
        for x in (cx-38, cx+37):
            draw.line((x, y, x+1, y), fill="#b3a28b")


def flowering_border(m, cells):
    """Keep garden soil and its low timber edging inside the planting bed."""
    xs, ys = zip(*cells)
    left, top = min(xs), min(ys)
    size = ((max(xs)-left+1)*T, (max(ys)-top+1)*T)
    mask = cell_mask(size, [(x-left,y-top) for x,y in cells], 2)
    # The margin keeps soil from overwriting the paving beside a flower bed.
    padded = Image.new("L", (size[0]+4, size[1]+4))
    padded.paste(mask, (2, 2))
    bed = Image.new("RGBA", padded.size)
    for width, ink in ((3, "#957355"), (5, "#d7ad7a"), (7, "#ac805f")):
        bed.paste(ink, mask=padded.filter(ImageFilter.MinFilter(width)))
    m.put_px(left*T-2, top*T-2, bed)
