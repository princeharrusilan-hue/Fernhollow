"""Fernhollow relief. Outlines and stair widths are in map cells, rises in pixels."""
from dataclasses import dataclass
from math import floor

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from mapkit import T, tile


@dataclass(frozen=True)
class Stair:
    left: int
    right: int  # outer edge, exclusive
    crest: float
    timber: bool = False


@dataclass(frozen=True)
class Terrace:
    outline: tuple
    rise: int
    stairs: tuple
    grass_shift: tuple


# The high street follows a common contour. Hattie's hill rises again behind it.
# The mill terrace ends at the river, and the school occupies a separate low bluff.
HIGH_STREET = Terrace((
    (-2,-2), (55,-2), (56.2,3), (56.1,7), (56.7,9), (56.5,14),
    (57.25,15.5), (57.25,17.5), (56.35,18), (53.5,18),
    (52.5,18.55), (48.5,18.55), (47.5,18), (42,18), (41,18.55),
    (37.5,18.55), (36,18), (34.5,18), (33.4,18.55), (29.5,18.55),
    (28,18), (24,18), (22,18.65), (17.25,18.65), (16,18), (12,18),
    (11,18.25), (8.5,18.25), (7.3,17.25), (4.4,17.25), (2.75,16.1), (-2,16.1)),
    22, (Stair(9,11,18.25), Stair(30,33,18.55), Stair(54,56,18)), (4,1,-3))

KITCHEN_HILL = Terrace((
    (-2,-2), (12.4,-2), (13.1,2.7), (12.35,4.3), (12.7,7.4),
    (13.15,8.3), (13.15,10.55), (11.4,12), (7.65,12), (6.5,11.3),
    (3.5,11.3), (2.1,10.25), (-2,10.25)),
    25, (Stair(8,11,12),), (3,2,-3))

MILL_HILL = Terrace((
    (62.4,-2), (76,-2), (76,10.5), (73.1,11.8), (71.55,13.3),
    (69,14.25), (64.8,14.25), (63,13.05), (62.2,11), (62.5,8.2),
    (61.7,6.25), (62.35,3.25)),
    25, (Stair(65,67,14.25,True),), (5,3,-4))

SCHOOL_BLUFF = Terrace((
    (33.4,31.5), (34.3,30), (36.35,28.45), (39.7,28), (42,28.6),
    (45.15,28.55), (47.2,28.05), (49.25,28.45), (51.3,29.6),
    (52.2,31.1), (51.65,32.25), (49.45,33.45), (46.5,33.45),
    (45.6,33.9), (37.45,33.9), (36.25,33.2), (35,33.2), (33.65,32.45)),
    15, (Stair(39,42,33.9),), (4,2,-3))

BARN_RIDGE = Terrace((
    (43.6,-2), (55.3,-2), (55.65,3.4), (56,5.75), (56,10.75),
    (56.4,12), (56.2,13.1), (54.25,13.7), (53.1,14.4), (50.65,14.4),
    (49.1,13.6), (46.1,13.6), (44.9,12.85), (43.4,12.85), (42.55,12),
    (42,10.35), (42.7,8.95), (42.55,6.65), (43.35,5.5)),
    22, (Stair(51,53,14.4),), (3,2,-2))

TERRACES = (HIGH_STREET, KITCHEN_HILL, BARN_RIDGE, MILL_HILL, SCHOOL_BLUFF)


def shifted(mask, dx, dy):
    result = Image.new("L", mask.size)
    result.paste(mask, (dx, dy))
    return result


def draw_stair(m, stair, rise):
    left, right = stair.left*T, stair.right*T-1
    top, bottom = round(stair.crest*T)-3, round(stair.crest*T)+rise+2
    d = ImageDraw.Draw(m.ground)
    if stair.timber:
        joint, riser, tread, light, cap = "#785342", "#a77051", "#cd9769", "#edbe89", "#a77856"
    else:
        joint, riser, tread, light, cap = "#867967", "#ac9981", "#d1bea2", "#e4d2b4", "#bda98c"
    d.rectangle((left-2,top,right+2,bottom), fill=joint)
    step_count = max(4, round((bottom-top)/5))
    for i in range(step_count):
        y = top + (bottom-top)*i//step_count
        end = top + (bottom-top)*(i+1)//step_count
        d.rectangle((left,y,right,end-1), fill=riser)
        d.rectangle((left,y,right,end-3), fill=tread)
        d.line((left,y,right,y),fill=light)
        if not stair.timber:
            for x in range(left+9+i%2*9,right-3,23):
                d.line((x,y+1,x,end-3),fill=cap)
    d.line((left,bottom,right,bottom),fill=joint)
    for x in (left-2,right):
        d.rectangle((x,top-1,x+2,bottom-1),fill=cap)
        d.line((x,top-1,x,bottom-1),fill=light)
        for y in (top-3,bottom-3):
            d.rectangle((x-1,y,x+3,y+3),fill=riser)
            d.line((x-1,y,x+3,y),fill=light)


def paint(m):
    """Paint the projected faces and block them everywhere except authored stairs."""
    size = m.ground.size
    rock = tile(11,3)
    rockfield = Image.new("RGBA", size)
    for x in range(m.w):
        for y in range(m.h):
            rockfield.paste(rock, (x*T,y*T))
    wall_cells = set()
    stair_cells = set()
    for shelf in TERRACES:
        top = Image.new("L",size)
        ImageDraw.Draw(top).polygon([(round(x*T),round(y*T)) for x,y in shelf.outline],fill=255)
        top = top.filter(ImageFilter.GaussianBlur(3)).point(lambda a: 255 if a>=128 else 0)
        # A small colour shift separates the sunny upper turf from the low meadow.
        rgb = m.ground.convert("RGB")
        r,g,b = rgb.split()
        grass = ImageChops.subtract(g,r).point(lambda a: 255 if a>68 else 0)
        grass = ImageChops.darker(grass, ImageChops.subtract(g,b).point(lambda a: 255 if a>58 else 0))
        warmer = Image.merge("RGB",tuple(c.point(lambda v, n=n: v+n) for c,n in zip((r,g,b),shelf.grass_shift)))
        m.ground.paste(warmer, (0,0), ImageChops.darker(top,grass))
        volume = top.copy()
        for dy in range(1,shelf.rise+1):
            volume = ImageChops.lighter(volume,shifted(top,0,dy))
        face = ImageChops.subtract(volume,top)
        shadow = ImageChops.subtract(shifted(volume,2,3),volume)
        m.ground.paste("#58984e", mask=shadow)
        m.ground.paste(rockfield, (0,0), face)
        # The source clay tile supplies the strata. Low shadow and the overhanging
        # grassy lip describe their height, even where the bluff bends diagonally.
        foot = ImageChops.subtract(volume,shifted(volume,0,-2))
        m.ground.paste("#99674e",mask=ImageChops.darker(face,foot))
        for offset, colour in ((4,"#9d674d"),(2,"#537e3e"),(1,"#74a448")):
            lip = ImageChops.subtract(shifted(top,0,offset),top)
            m.ground.paste(colour, mask=ImageChops.darker(face,lip))
        turf = ImageChops.subtract(top,shifted(top,0,-1))
        m.ground.paste("#8bce5b",mask=turf)
        # Preserve crisp side and back edges, where the projected face is thin.
        outline = ImageChops.subtract(top,top.filter(ImageFilter.MinFilter(3)))
        m.ground.paste("#67ad4b", mask=ImageChops.subtract(outline,turf))

        high = {(x,y) for y in range(m.h) for x in range(m.w)
                if top.getpixel((x*T+8,y*T+8))}
        outside_rim = {(x+dx,y+dy) for x,y in high for dx,dy in ((1,0),(-1,0),(0,1),(0,-1))
                       if 0 <= x+dx < m.w and 0 <= y+dy < m.h and (x+dx,y+dy) not in high}
        cliff = outside_rim | {(x,y) for y in range(m.h) for x in range(m.w)
                              if face.getpixel((x*T+8,y*T+8))}
        for stair in shelf.stairs:
            passage = {(x,y) for x in range(stair.left,stair.right)
                       for y in range(floor(stair.crest)-1, (round(stair.crest*T)+shelf.rise)//T+2)}
            cliff -= passage
            stair_cells |= passage
            draw_stair(m,stair,shelf.rise)
        wall_cells |= cliff
    for x,y in wall_cells:
        m.block(x,y)
    return wall_cells, stair_cells


def grove_floor(m, roots, protected):
    """Paint leaf litter and cooler grass only beneath planted groups."""
    if not roots:
        return
    bed = Image.new("L", m.ground.size)
    d = ImageDraw.Draw(bed)
    for x,y in roots:
        cx, cy = x*T+8, y*T+10
        width = 15 + (x+2*y)%5
        d.polygon([(cx-width,cy-1),(cx-width+4,cy-8),(cx-5,cy-12),
                   (cx+8,cy-12),(cx+width,cy-6),(cx+width,cy+3),
                   (cx+9,cy+7),(cx+1,cy+7),(cx-4,cy+9),(cx-13,cy+6)],fill=255)
    for x,y in protected:
        d.rectangle((x*T,y*T,(x+1)*T-1,(y+1)*T-1),fill=0)
    r,g,b = m.ground.convert("RGB").split()
    grass = ImageChops.darker(ImageChops.subtract(g,r),ImageChops.subtract(g,b))
    mask = ImageChops.darker(bed,grass.point(lambda a: 255 if a>72 else 0))
    cool = Image.merge("RGB",(r.point(lambda v:v-12),g.point(lambda v:v-14),b.point(lambda v:v+3)))
    m.ground.paste(cool,(0,0),mask)
