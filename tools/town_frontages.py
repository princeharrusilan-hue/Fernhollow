"""Building frontages and their contact shadows on the native Sunnyside pixel grid."""
from itertools import groupby

from PIL import Image, ImageChops, ImageDraw

from build_common import T, out, pixels, save

TIMBER = "#5a3737"
OAK = "#b27760"
HONEY = "#d1a57e"
SLATE = "#576078"
IRON = "#3a4466"
DARK = "#262b44"


def source(path):
    return Image.open(out("assets", *path.split("/"))).convert("RGBA")


def roof(source_name, crop, patch, palette):
    """Reuse an original Sunnyside gable. Restore tiles beneath its old chimney."""
    whole = source("generated/buildings/" + source_name + ".png")
    reflected = whole.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    whole.paste(reflected.crop(patch), patch[:2])
    piece = whole.crop(crop)
    colours = {tuple(bytes.fromhex(a)) + (255,): tuple(bytes.fromhex(b)) + (255,)
               for a, b in palette.items()}
    piece.putdata([colours.get(pixel, pixel) for pixel in pixels(piece)])
    return piece


def framed_wall(draw, left, right, top, bottom, plaster):
    draw.rectangle((left, top, right, bottom), fill=TIMBER)
    draw.rectangle((left + 3, top, right - 3, bottom - 4), fill=plaster)
    for x in (left + 1, right - 2):
        draw.rectangle((x, top, x + 1, bottom - 3), fill=OAK)
        draw.line((x, top, x, bottom - 5), fill=HONEY)
    draw.line((left + 1, bottom - 3, right - 1, bottom - 3), fill="#9e9089")
    draw.line((left + 1, bottom - 2, right - 1, bottom - 2), fill="#837981")
    for x in range(left + 6, right - 2, 12):
        draw.point((x, bottom - 2), fill=SLATE)


def oak_door(d, x, y, width, height, painted=False):
    d.rectangle((x - 2, y - 2, x + width + 1, y + height), fill=TIMBER)
    d.line((x - 2, y - 2, x + width + 1, y - 2), fill=HONEY)
    d.rectangle((x, y, x + width - 1, y + height - 1), fill="#955c4b" if painted else "#a76952")
    for i in range(1, width, 4):
        d.line((x + i, y + 1, x + i, y + height - 2), fill="#733e39")
        d.line((x + i + 1, y + 1, x + i + 1, y + height - 4), fill=OAK)
    if painted:
        for sy in (y + 4, y + height - 4):
            d.rectangle((x, sy, x + 4, sy + 1), fill=IRON)
            d.point((x + 1, sy), fill="#8696b0")
    else:
        d.line((x + 2, y + height - 3, x + width - 3, y + 6), fill="#7b4d42", width=2)
        d.line((x + 2, y + height - 4, x + width - 3, y + 5), fill="#c58a63")
    d.rectangle((x + width - 4, y + height // 2, x + width - 3, y + height // 2 + 2), fill=TIMBER)
    d.point((x + width - 4, y + height // 2), fill="#e6ba78")
    d.line((x - 3, y + height, x + width + 2, y + height), fill="#c7b59c")


def window(d, x, y, width, height, glass, shine):
    d.rectangle((x - 2, y - 2, x + width + 1, y + height + 1), fill=TIMBER)
    d.rectangle((x, y, x + width - 1, y + height - 1), fill=glass)
    d.line((x + 1, y + 1, x + 1, y + 3), fill=shine)
    d.line((x + 2, y + 1, x + 4, y + 1), fill=shine)
    d.line((x + width // 2, y, x + width // 2, y + height - 1), fill=TIMBER)
    d.line((x, y + height // 2, x + width - 1, y + height // 2), fill=TIMBER)
    d.line((x - 3, y + height + 2, x + width + 2, y + height + 2), fill=OAK)


def tobin_cottage():
    image = Image.new("RGBA", (64, 80))
    d = ImageDraw.Draw(image)
    framed_wall(d, 2, 61, 41, 76, "#d4ac84")
    for y in (54, 61, 68):
        d.line((5, y, 58, y), fill="#c09372")
    cottage_roof = roof("house_blue_gable", (8, 0, 72, 49), (52, 19, 63, 31), {
        "125b95": "984147", "1e68cc": "b84b4a", "008bc7": "d25b52",
        "2cb8c6": "e47962", "21d4ee": "ec906e", "8bcbd3": "e9a684", "a6f9ff": "f3c1a0",
    })
    image.alpha_composite(cottage_roof, (0, 5))
    # The original ridge runs beyond the stamp. Cap its peak with terracotta.
    d.polygon([(22, 6), (29, 1), (33, 1), (41, 6)], fill="#984147")
    d.line((24, 5, 30, 2), fill="#eb997d")
    d.line((31, 2, 38, 5), fill="#d66c59")
    # A small glazed dormer, a planted sill and an oak carpenter's door.
    d.rectangle((28, 27, 34, 30), fill="#88a8ab")
    d.line((28, 27, 30, 27), fill="#dee2c8")
    d.line((31, 27, 31, 30), fill=TIMBER)
    window(d, 11, 57, 15, 8, "#79989c", "#c6d3c5")
    d.rectangle((8, 68, 28, 71), fill=TIMBER)
    d.rectangle((9, 68, 27, 69), fill="#ad6d53")
    for px, py in ((10, 67), (12, 66), (16, 67), (20, 66), (24, 67), (26, 65)):
        d.line((px, py, px + 2, py), fill="#577449")
    for px, py in ((12, 65), (19, 66), (25, 64)):
        d.point((px, py), fill="#eee0ba")
    oak_door(d, 35, 55, 13, 20)
    d.rectangle((31, 76, 51, 78), fill="#927968")
    d.line((32, 76, 50, 76), fill="#cfb89b")
    d.line((32, 79, 50, 79), fill="#756964")
    return image


def ember_anvil():
    image = Image.new("RGBA", (128, 80))
    d = ImageDraw.Draw(image)
    # Open forge bay. The hearth, flue and hammering yard lie on the east side.
    d.rectangle((80, 39, 122, 74), fill="#654c46")
    d.rectangle((82, 43, 120, 72), fill="#866654")
    for x in range(85, 120, 7):
        d.line((x, 45, x, 71), fill="#775946")
    d.rectangle((80, 73, 123, 76), fill=SLATE)
    d.line((81, 73, 122, 73), fill="#9da6aa")
    # The forge opening has a dark throat and refractory brick lining.
    d.polygon([(85, 71), (85, 58), (91, 52), (94, 45), (104, 45),
               (107, 52), (114, 58), (114, 71)], fill="#59484b")
    d.polygon([(87, 69), (87, 58), (93, 52), (95, 45), (103, 45),
               (106, 53), (112, 58), (112, 69)], fill="#b47359")
    for y, l, r in ((51, 94, 104), (55, 91, 108), (59, 88, 111), (64, 88, 112)):
        d.line((l, y, r, y), fill="#925749")
        for x in range(l + 3 + (y % 2) * 3, r, 7):
            d.line((x, y - 2, x, y), fill="#925749")
    d.polygon([(90, 68), (90, 61), (94, 57), (105, 57), (109, 61), (109, 68)], fill="#743e37")
    d.polygon([(92, 68), (92, 61), (95, 59), (104, 59), (107, 61), (107, 68)], fill=DARK)
    d.line((92, 67, 106, 67), fill="#ab4937")
    d.line((95, 67, 103, 67), fill="#ee9b46")
    d.rectangle((84, 69, 115, 73), fill=IRON)
    d.line((85, 69, 114, 69), fill="#abb1af")
    d.line((88, 70, 111, 70), fill="#74849e")
    # Tools hang inside the sheltered bay, leaving the shop entrance free.
    d.line((115, 54, 120, 54), fill=TIMBER)
    d.line((117, 55, 117, 66), fill=IRON)
    d.line((119, 55, 119, 60), fill="#b5b8ad")
    d.line((119, 60, 118, 63), fill=IRON)
    d.rectangle((120, 45, 123, 76), fill=TIMBER)
    d.line((121, 48, 121, 73), fill=OAK)
    d.line((113, 48, 120, 55), fill="#c58a63", width=2)
    d.rectangle((119, 74, 124, 77), fill=SLATE)
    d.line((119, 74, 123, 74), fill="#9ea6ab")
    d.polygon([(76, 30), (116, 30), (127, 45), (127, 48), (80, 48)], fill=TIMBER)
    d.polygon([(77, 31), (115, 31), (125, 44), (80, 44)], fill="#70827f")
    for x in (81, 89, 98, 107, 115):
        d.line((x, 32, x + 8, 43), fill="#53656b")
        d.line((x + 1, 32, x + 9, 43), fill="#91a09a")
    d.line((81, 45, 126, 45), fill=HONEY)
    d.line((81, 46, 126, 46), fill=OAK)
    # Brick chimney comes through the lean-to, directly above the hearth.
    d.rectangle((92, 5, 106, 32), fill="#67484a")
    d.rectangle((93, 6, 102, 31), fill="#bb765c")
    d.rectangle((103, 6, 105, 31), fill="#96594c")
    for row, y in enumerate(range(8, 32, 4)):
        d.line((93, y, 105, y), fill="#93584d")
        x = 95 + 4 * (row % 2)
        d.line((x, y + 1, x, y + 3), fill="#92594b")
        d.line((x + 1, y + 1, x + 3, y + 1), fill="#d3936e")
    d.rectangle((90, 3, 107, 6), fill="#6d5151")
    d.rectangle((91, 2, 106, 4), fill="#ac806a")
    d.rectangle((93, 2, 103, 3), fill=DARK)
    d.line((91, 5, 105, 5), fill="#d59a77")
    d.line((91, 32, 107, 32), fill=IRON)
    # Main shop front and the original gable, re-tiled in iron-blue slate.
    framed_wall(d, 9, 85, 39, 77, "#c4a080")
    for y in (58, 65, 71):
        d.line((13, y, 81, y), fill="#b38c71")
    shop_roof = roof("house_barn", (8, 0, 88, 49), (60, 12, 77, 33), {
        "97432a": "445568", "be4a2f": "536d80", "df6a28": "648497",
        "ef9734": "86a4ab", "e5a74c": "9eb8b6", "763c26": "374653",
        "7d522c": "536b76", "542a27": "38424e", "662d2a": "414858",
    })
    image.alpha_composite(shop_roof, (8, 6))
    d.line((46, 38, 46, 47), fill="#995f50", width=2)
    window(d, 21, 56, 18, 9, "#c78d57", "#f3cd85")
    d.line((27, 56, 27, 64), fill=TIMBER)
    d.line((34, 56, 34, 64), fill=TIMBER)
    oak_door(d, 49, 54, 14, 22, painted=True)
    # The tools hang from a short rail on the shop wall.
    d.line((69, 55, 81, 55), fill=TIMBER)
    d.line((72, 57, 72, 65), fill="#825442", width=2)
    d.rectangle((69, 57, 75, 59), fill=IRON)
    d.line((70, 57, 74, 57), fill="#9aa8ad")
    d.line((78, 57, 80, 64), fill="#4c5362")
    d.line((81, 57, 78, 64), fill="#697883")
    d.point((79, 60), fill="#bcc6c8")
    d.rectangle((45, 77, 66, 79), fill="#827d79")
    d.line((46, 77, 65, 77), fill="#bdafa0")
    return image


def wood_stack():
    image = Image.new("RGBA", (24, 15))
    d = ImageDraw.Draw(image)
    d.ellipse((0, 10, 23, 14), fill=(48, 44, 37, 58))
    for x, y in ((0, 7), (7, 8), (4, 3)):
        d.polygon([(x, y + 1), (x + 11, y), (x + 15, y + 2),
                   (x + 14, y + 5), (x + 2, y + 6), (x, y + 4)], fill=TIMBER)
        d.line((x + 2, y + 2, x + 10, y + 1), fill="#b27760")
        d.line((x + 3, y + 4, x + 10, y + 3), fill="#90574a")
        d.rectangle((x + 11, y + 2, x + 13, y + 4), fill="#deb78b")
        d.point((x + 12, y + 3), fill="#aa7659")
    return image


def build_art():
    houses = {}
    for name, image, door, footprint in (
        ("tobin_cottage", tobin_cottage(), [2, 4], [[0, 2, 3, 4]]),
        ("ember_anvil_exterior", ember_anvil(), [3, 4], [[0, 2, 4, 4], [5, 3, 7, 4]]),
    ):
        save(image, "assets", "generated", "buildings", name + ".png")
        houses[name] = {"w": image.width // 16, "h": image.height // 16, "door": door,
                        "content_bbox": list(image.getbbox()), "footprint": footprint}
    save(wood_stack(), "assets", "generated", "props", "tobin_firewood.png")
    block = Image.new("RGBA", (24, 23))
    d = ImageDraw.Draw(block)
    d.ellipse((1, 18, 22, 22), fill=(48, 44, 37, 58))
    d.rounded_rectangle((3, 11, 18, 20), radius=2, fill=TIMBER)
    d.rectangle((5, 12, 16, 18), fill="#a66f53")
    d.line((6, 13, 6, 18), fill=HONEY)
    d.line((13, 13, 13, 19), fill="#875744")
    d.line((4, 17, 17, 17), fill=SLATE)
    d.line((5, 18, 16, 18), fill=IRON)
    # Keep the Sunnyside iron face and horn. Give them a waist and a flared foot.
    block.alpha_composite(source("sunnyside/deco/anvil.png").crop((0, 0, 22, 8)), (1, 0))
    d.polygon([(2, 7), (16, 7), (13, 9), (13, 10), (16, 12), (16, 13),
               (2, 13), (2, 12), (6, 10), (6, 9)], fill=IRON)
    d.line((6, 9, 12, 9), fill="#77869e")
    d.line((4, 12, 13, 12), fill="#8b9bb4")
    save(block, "assets", "generated", "props", "smithy_block_anvil.png")
    return houses


def foundation_shadow(sprite):
    """Cast a short southeast shadow from the masonry and front steps of each wing."""
    width, height = sprite.size
    alpha = sprite.getchannel("A")
    bottoms = []
    for x in range(width):
        box = alpha.crop((x, 0, x + 1, height)).getbbox()
        bottoms.append(box[3] - 1 if box else -1)

    # Sunnyside's recessed wings sit one tile behind the front wall. A roof tip
    # is only one or two pixels wide. Keep narrow pixels at the foot of a stoop.
    front = max(bottoms)
    spans = []
    left = 0
    for bottom, run in groupby(bottoms):
        right = left + sum(1 for _ in run)
        if bottom >= 0 and bottom >= front - T and (right - left >= 4 or bottom >= front - 3):
            spans.append((left, right, bottom))
        left = right

    size = (width + 3, height + 4)
    feet = Image.new("L", sprite.size)
    if spans:
        top = max(0, min(bottom for _, _, bottom in spans) - 5)
        draw = ImageDraw.Draw(feet)
        end, depth = spans[0][0], spans[0][2]
        for left, right, bottom in spans:
            if end < left:
                # At an inside corner the shallower wall continues behind the eave.
                draw.rectangle((end, top, left - 1, min(depth, bottom)), fill=255)
            draw.rectangle((left, top, right - 1, bottom), fill=255)
            end, depth = right, bottom
    feet = ImageChops.darker(feet, alpha)
    mask = Image.new("L", size)
    for dx, dy, opacity in ((3, 4, 26), (2, 3, 39), (1, 2, 53), (0, 1, 67)):
        shifted = Image.new("L", mask.size)
        shifted.paste(opacity, (dx, dy, dx + width, dy + height), feet)
        mask = ImageChops.lighter(mask, shifted)
    mask.paste(0, (0, 0, width, height), alpha)
    shadow = Image.new("RGBA", size, (48, 42, 41))
    shadow.putalpha(mask)
    return shadow


def paint_workyard(m):
    """Fit the ash-stained flagstones between the shop stoop and the public cobbles."""
    left, top = 38 * 16 + 8, 12 * 16 + 5
    pad = Image.new("RGBA", (87, 56), "#938b80")
    d = ImageDraw.Draw(pad)
    for row, y in enumerate(range(-2, pad.height, 7)):
        for col, x in enumerate(range(-19 + (row % 2) * 8, pad.width, 16)):
            value = (row * 5 + col * 7) % 4
            palette = ("#afa89a", "#aaa395", "#b4ac9e", "#a69e92")
            if 14 < x < 51 and 18 < y < 43:
                palette = ("#a49e95", "#9c968f", "#aaa296", "#a39b90")
            d.rectangle((x + 1, y + 1, x + 15, y + 6), fill=palette[value])
            d.line((x + 2, y + 1, x + 12, y + 1), fill="#bfb6a7")
    outline = [(1, 4), (8, 0), (69, 0), (78, 9), (85, 21), (85, 43),
               (79, 49), (69, 53), (5, 53), (1, 49)]
    mask = Image.new("L", pad.size)
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    d.line(outline + [outline[0]], fill="#958c80", width=1)
    for x, y in ((43, 33), (47, 39), (39, 41), (55, 30), (27, 39), (50, 35)):
        d.line((x, y, x + 1, y), fill="#827d78")
    pad.putalpha(mask)
    m.put_px(left, top, pad)
