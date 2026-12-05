"""Rebuild the Fernhollow sunrise title at the game's native 480 x 270 resolution.

The landscape and lettering are original. The mill uses the same tower and
axle as the playable farm. Godot layers the native Sunnyside sail, animals,
smoke and river shine over this scenery. The wooden menu signs are separate authored atlases.
Run with Python and Pillow.
"""
from bisect import bisect_right
from math import cos, hypot, pi, sin
from pathlib import Path
from random import Random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ASSETS = Path(__file__).resolve().parents[1] / "assets"
DEST = ASSETS / "generated/title"
W, H = 480, 270
SIZE = W, H
NEAREST = Image.Resampling.NEAREST
GREEN_LEAF = ("#304943", "#42715a", "#6c965f", "#9bb86f", "#d1cb85")


def source(path):
    with Image.open(ASSETS / (path + ".png")) as im:
        return im.convert("RGBA")


def rgba(size=SIZE):
    return Image.new("RGBA", size)


def rgb(colour):
    return tuple(bytes.fromhex(colour.lstrip("#")))


def mix(a, b, t):
    return tuple(round(v + (w-v)*t) for v, w in zip(a, b))


def gradient(image, stops):
    draw = ImageDraw.Draw(image)
    for (y0,c0),(y1,c1) in zip(stops,stops[1:]):
        for y in range(y0,y1+1):
            colour = mix(rgb(c0),rgb(c1),(y-y0)/(y1-y0))
            draw.line((0,y,image.width-1,y), fill=colour)


def height_at(points, x):
    """Interpolate a top edge on the pixel grid."""
    i = max(0,min(len(points)-2,bisect_right(points,(x,10000))-1))
    (xa,ya),(xb,yb) = points[i:i+2]
    return round(ya+(yb-ya)*(x-xa)/(xb-xa))


def ridge(draw, points, colour):
    draw.polygon([*points,(points[-1][0],H),(points[0][0],H)],fill=colour)


def cut(draw, box, n, colour):
    x,y,r,b = box
    draw.polygon([(x+n,y),(r-n,y),(r,y+n),(r,b-n),(r-n,b),(x+n,b),(x,b-n),(x,y+n)],fill=colour)


def scaled_sprite(dest, key, x, y, scale=1, frame_count=1, frame=0, haze=None):
    im = source(key)
    fw = im.width // frame_count
    im = im.crop((frame*fw,0,(frame+1)*fw,im.height))
    if scale != 1:
        im = im.resize((max(1,round(fw*scale)),max(1,round(im.height*scale))),NEAREST)
    if haze:
        alpha = im.getchannel("A")
        im = Image.blend(im,Image.new("RGBA",im.size,haze[0]),haze[1])
        im.putalpha(alpha)
    dest.alpha_composite(im,(x,y))


def dawn():
    im = Image.new("RGB", SIZE)
    gradient(im, [(0,"68a7bd"),(42,"94c9cb"),(75,"c1d6c9"),(104,"f7dbaf"),
                  (122,"ffdaa4"),(154,"e9b092"),(269,"e9b092")])
    d = ImageDraw.Draw(im)
    # A few fine horizontal streaks let the low sun read behind the ridgelines.
    for x,y,w,c in [(6,81,27,"#cad9cd"),(40,82,15,"#d5deca"),(134,105,31,"#f8dbb0"),
                     (275,100,21,"#efdbb7"),(355,93,21,"#efdcbb"),(419,86,31,"#dddfc2"),
                     (39,108,53,"#f7d7ab"),(369,113,34,"#f8d6ab")]:
        d.line((x,y,x+w,y),fill=c)
    for radius, colour in [(17,"#f8ddb0"),(14,"#ffe6ac"),(11,"#fff0b6"),(9,"#fff4c4")]:
        d.ellipse((325-radius,109-radius,325+radius,109+radius),fill=colour)
    for x,y,w in [(307,112,13),(331,113,17),(318,117,19)]:
        d.line((x,y,x+w,y),fill="#f9e4b7")
    return im


def clouds():
    """Three different cloud banks in warm light, drifting behind the ridges."""
    specs = [
        [(0,24,24,5),(11,19,21,9),(21,16,23,13),(31,10,28,17),(41,8,22,17),
         (52,13,29,15),(69,17,21,11),(78,20,17,7),(88,24,20,3)],
        [(2,25,20,3),(12,21,21,6),(23,18,23,8),(36,12,18,12),(44,9,23,17),
         (62,15,19,10),(75,17,16,8),(82,22,24,4)],
        [(2,26,29,3),(19,22,21,5),(33,18,23,8),(49,20,21,6),(60,23,32,4),(86,25,19,2)]]
    sheet=rgba((112*len(specs),33))
    for i,shapes in enumerate(specs):
        mask=Image.new("L",(112,33))
        m=ImageDraw.Draw(mask)
        for x,y,w,h in shapes:
            m.ellipse((x,y,x+w,y+h),fill=255)
        cloud=rgba(mask.size)
        for dx,dy,c in [(0,0,"#c7c6bf"),(-1,-1,"#ddd2c2"),(-2,-3,"#efe1ca"),(-3,-5,"#fff1d5")]:
            layer=Image.new("L",mask.size)
            layer.paste(mask,(dx,dy))
            cloud.paste(c,(0,0,112,33),ImageChops.darker(layer,mask))
        cloud.putalpha(mask)
        sheet.alpha_composite(cloud,(i*112,0))
    return sheet


def ridgelines(im):
    d=ImageDraw.Draw(im)
    distant=[(0,120),(16,117),(31,121),(47,115),(63,118),(82,108),(101,99),(111,103),(124,114),
             (144,123),(161,114),(179,119),(198,129),(225,128),(245,119),(257,122),(275,115),
             (294,120),(312,126),(326,130),(343,123),(363,113),(376,118),(396,105),(408,101),
             (416,96),(431,108),(447,101),(456,105),(472,98),(479,102)]
    ridge(d,distant,"#c2a6a6")
    for points,c in [
            ([(76,112),(101,99),(94,108),(86,110),(74,117),(64,119)],"#eed0b7"),
            ([(101,99),(111,103),(124,114),(130,118),(107,108)],"#b89fa6"),
            ([(150,121),(161,114),(158,119),(166,118),(170,121)],"#dfc3b3"),
            ([(144,123),(157,120),(161,116),(176,120),(165,125)],"#cdb1ac"),
            ([(236,124),(245,119),(255,121),(249,123),(246,122),(243,124)],"#e3c6b3"),
            ([(341,125),(363,113),(360,117),(354,119),(351,122)],"#e8c8b3"),
            ([(383,118),(396,105),(416,96),(412,101),(407,104),(404,107),(400,108),(394,115)],"#efd1b8"),
            ([(416,96),(431,108),(436,109),(428,109),(421,104)],"#b195a0"),
            ([(451,109),(471,98),(477,100),(468,101),(465,105)],"#e4c8b4")]:
        d.polygon(points,fill=c)
    # Strata follow the faces of the high peaks and break their even slopes.
    for x,y,dx,dy in [(72,118,17,-9),(84,116,7,-4),(107,111,11,5),(115,113,8,4),
                       (149,124,7,-3),(351,123,8,-4),(389,114,11,-7),(401,108,6,-3),
                       (424,106,6,4),(438,112,8,-5),(461,105,5,-2)]:
        d.line((x,y,x+dx,y+dy),fill="#ccb1ad")
    middle=[(0,121),(13,123),(33,130),(48,124),(65,130),(83,128),(99,121),(114,117),
            (133,126),(143,127),(154,133),(165,131),(180,136),(202,132),(217,135),(228,137),
            (247,133),(263,127),(276,128),(290,123),(305,126),(326,134),(347,132),(362,137),
            (387,124),(405,118),(415,115),(436,122),(446,121),(455,125),(470,119),(479,119)]
    ridge(d,middle,"#98abab")
    for points in [[(93,126),(114,117),(122,121),(111,122),(102,128),(88,130)],
                   [(246,135),(260,129),(270,128),(269,130),(260,132),(257,134)],
                   [(373,132),(403,119),(414,115),(409,120),(391,125),(384,130)]]:
        d.polygon(points,fill="#b7bcb1")
    front=[(0,138),(26,135),(47,139),(72,140),(101,135),(125,137),(150,144),
           (178,142),(205,147),(232,143),(257,145),(281,142),(307,137),(329,138),
           (349,142),(367,141),(391,134),(415,134),(438,136),(461,129),(479,131)]
    ridge(d,front,"#799897")
    rng=Random(408)
    for x in range(-1,481,2):
        h=rng.choice([0,1,1,2,2,3,4])
        y=height_at(front,x)
        d.polygon([(x-2,y+1),(x,y-h),(x+2,y+1)],fill="#799897")
    for x in range(4,477):
        if rng.random()<.18:
            y=height_at(front,x)+rng.randrange(2,5)
            d.line((x,y,x+rng.randrange(2,6),y-1),fill="#8fa79d")


def field(im, outline, colour, furrow=None, stride=9, lean=-.7):
    mask=Image.new("L",SIZE)
    ImageDraw.Draw(mask).polygon(outline,fill=255)
    fill=Image.new("RGBA",SIZE,colour)
    if furrow:
        d=ImageDraw.Draw(fill)
        x0,y0,x1,y1=mask.getbbox()
        dx=round((y1-y0)*lean)
        for x in range(x0-abs(dx)-stride,x1+abs(dx)+stride,stride):
            d.line((x,y0,x+dx,y1),fill=furrow)
    im.paste(fill,(0,0),mask)


def river(d):
    # Each cross-section is (height, centre, half-width). The stream broadens towards the viewer.
    turns=[(147,270,1),(150,260,1),(152,264,2),(154,285,2),(157,284,3),(160,262,3),
           (164,232,4),(168,225,5),(171,231,6),(174,248,7),(177,256,9),(180,256,9),
           (185,238,10),(190,216,13),(196,201,15),(202,207,16),(211,226,19),(221,215,21)]
    rng=Random(86)
    for (y0,c0,w0),(y1,c1,w1) in zip(turns,turns[1:]):
        for y in range(y0,y1):
            t=(y-y0)/(y1-y0)
            c=round(c0+(c1-c0)*t)
            w=round(w0+(w1-w0)*t)
            d.line((c-w-2,y,c+w+1,y),fill="#85a87c")
            d.line((c-w-1,y,c+w,y),fill="#e0cf97")
            d.line((c-w,y,c+w-1,y),fill="#85b5b0" if y<167 else "#64a9a6")
            if w>4:
                d.line((c-w,y,c-w+1,y),fill="#578f90")
            if w>1 and y%3==0:
                x=c+rng.randint(-w//2,w//2)
                d.line((x,y,min(x+max(1,w//2),c+w-1),y),fill="#cee0c0")


def tree_line(d, points, seed, palette):
    rng=Random(seed)
    x=points[0][0]
    while x<=points[-1][0]:
        y=height_at(points,x)
        size=rng.choice([2,2,3,3,4])
        d.rectangle((x-size,y-1,x+size,y+1),fill=palette[0])
        d.ellipse((x-size,y-size,x+size-1,y),fill=palette[1])
        d.line((x-size+1,y-size+1,x,y-size),fill=palette[2])
        x+=rng.randint(3,6)


def valley():
    im=rgba()
    ridgelines(im)
    d=ImageDraw.Draw(im)
    back=[(0,150),(42,148),(87,151),(128,147),(161,149),(194,146),(221,149),(252,148),
          (272,146),(300,148),(335,143),(366,145),(393,143),(426,141),(455,143),(479,140)]
    ridge(d,back,"#b5c28e")
    # Contoured pastures on both sides of the river, seen between the near hills.
    fields=[
        ([(0,153),(76,150),(134,152),(124,157),(52,157),(0,162)],"#c6c690","#b5b785",13,-1.4),
        ([(115,150),(188,147),(214,149),(191,153),(143,154)],"#ddcd96",None,8,0),
        ([(182,155),(223,150),(258,150),(246,154),(218,158)],"#9fb789","#aabe90",8,-1.4),
        ([(63,157),(155,156),(177,153),(185,156),(153,161),(87,163)],"#9fb385",None,7,0),
        ([(147,164),(198,156),(229,156),(207,161),(185,167),(141,171)],"#d9c68a","#bbad74",9,-1.4),
        ([(189,169),(216,158),(258,156),(255,160),(226,166),(216,171)],"#a1b782",None,9,0),
        ([(70,165),(119,162),(140,165),(106,174),(41,178)],"#dac38a","#c4b179",9,-1.6),
        ([(94,180),(139,167),(175,165),(154,177),(110,185)],"#96ab76","#809971",8,-1.8),
        ([(155,180),(183,168),(211,168),(222,174),(202,181),(166,188)],"#d8bb7e","#bea976",9,-1.1),
        ([(276,150),(306,146),(349,146),(333,151),(296,154)],"#cfcb95",None,8,0),
        ([(292,156),(325,152),(370,148),(383,153),(350,159),(306,160)],"#acb983","#bdbe84",9,1.2),
        ([(265,164),(293,159),(349,160),(364,165),(324,168),(275,169)],"#dfc78c","#c3b177",8,1.7),
        ([(262,171),(286,169),(336,169),(364,176),(343,181),(288,177)],"#96ad79",None,8,0),
        ([(272,182),(287,178),(354,184),(332,190),(284,187)],"#dec28a","#c1a675",9,1.3),
        ([(141,192),(188,183),(213,182),(194,190),(164,199)],"#a5b67d",None,8,0)]
    for args in fields:
        field(im,*args)
    d=ImageDraw.Draw(im)
    tree_line(d,[(0,152),(38,149),(81,151),(121,149),(154,148)],613,("#789c89","#86a68c","#9eb393"))
    tree_line(d,[(303,148),(334,145),(358,146),(390,141),(424,140),(441,137),(479,139)],614,("#769987","#83a289","#9bb294"))
    tree_line(d,[(93,169),(124,163),(146,161),(159,158)],216,("#789680","#8ea781","#a4b187"))
    tree_line(d,[(302,173),(313,171),(326,171),(342,169)],217,("#70947c","#86a27c","#a2ac7e"))
    # A distant hamlet makes the farm a place in Fernhollow's valley.
    for x,y,s,h in [(162,142,.18,"house_barn"),(179,141,.16,"house_red"),(191,139,.18,"house_green_a"),
                    (345,140,.14,"house_orange"),(355,138,.17,"house_red_small")]:
        scaled_sprite(im,"generated/buildings/"+h,x,y,s,haze=("#c3c39f",.44))
    river(d)
    # Low shrubs follow the bends without hiding the narrow source.
    for pts in [[(206,174),(216,173),(221,174)],[(269,177),(280,178),(289,179)],
                [(165,184),(175,181),(185,179)],[(263,157),(268,156),(274,156)]]:
        tree_line(d,pts,244+pts[0][0],("#849f80","#92ac85","#abb78c"))
    # The near banks slope away from the grazing meadow to reveal the river between them.
    left=[(-5,161),(18,163),(39,170),(65,174),(91,174),(116,182),(146,184),
          (165,189),(184,195),(203,201),(222,211),(246,223),(276,235),(479,250)]
    right=[(0,245),(174,232),(216,215),(249,207),(277,196),(307,185),(339,178),
           (370,174),(397,167),(426,166),(450,160),(479,159)]
    ridge(d,left,"#8dab72")
    ridge(d,right,"#8eae75")
    d.line(left,fill="#c1c28a")
    d.line(right,fill="#b6c28b")
    field(im,[(-5,174),(31,176),(72,183),(105,185),(132,191),(142,197),(103,197),(64,191),(24,189),(-5,184)],
          "#b6b87a","#a1a873",12,1.3)
    field(im,[(290,195),(327,183),(350,183),(331,191),(303,199)],"#acba7e",None)
    field(im,[(355,193),(386,183),(445,175),(479,173),(479,179),(435,180),(394,188),(366,198)],"#a5b777",None)
    field(im,[(-1,200),(47,191),(75,193),(88,199),(59,203),(24,212),(-1,214)],"#9fb476",None)
    # Footpaths taper as they approach the windmill and farmhouse doors.
    field(im,[(73,197),(75,197),(86,202),(98,206),(120,211),(136,217),(132,219),(95,208),(83,204)],"#c7b483",None)
    field(im,[(388,194),(391,194),(380,203),(362,212),(356,213),(365,207),(377,201)],"#c7b483",None)
    rng=Random(47)
    for _ in range(2000):
        x=rng.randrange(W); y=rng.randrange(162,225)
        if y<min(height_at(left,x),height_at(right,x))+2:
            continue
        c=im.getpixel((x,y))
        if c[:3] not in [rgb(p) for p in ("#8dab72","#8eae75","#9fb476","#a5b777","#acba7e")]:
            continue
        col=rng.choice(("#a9b879","#7c9f70","#99b276","#b7be81"))
        d.line((x,y,x+rng.randint(0,3),y),fill=col)
        if rng.random()<.09: d.point((x+1,y-1),fill=col)
    grow_farm(im)
    return im


def fence(draw, points, step=10):
    for dy,colour in [(1,"#64795e"),(-4,"#966f53"),(-5,"#d6b47c"),(-1,"#a18860")]:
        draw.line([(x,y+dy) for x,y in points],fill=colour,width=1)
    for x in range(points[0][0],points[-1][0]+1,step):
        y=height_at(points,x)
        draw.rectangle((x,y-7,x+2,y+1),fill="#795e4b")
        draw.line((x,y-6,x,y),fill="#dbb581")
        draw.point((x+1,y-7),fill="#efd5a1")


def grow_farm(im):
    d=ImageDraw.Draw(im)
    # Trees stand behind the buildings. Their trunks meet the lip of each slope.
    for x,y,s in [(-11,137,.87),(6,142,.70),(20,147,.59),(30,149,.62),
                  (435,143,.61),(443,137,.75),(454,144,.60),(468,132,.91)]:
        scaled_sprite(im,"sunnyside/elements/spr_deco_tree_01_strip4",x,y,s,4,haze=("#b6b989",.19))
    for x,y,s in [(15,129,.84),(-5,129,.73),(38,145,.61),(422,144,.60),(463,125,.82)]:
        scaled_sprite(im,"sunnyside/elements/spr_deco_tree_02_strip4",x,y,s,4,haze=("#b5b591",.2))
    fence(d,[(-4,188),(18,187),(39,189),(55,191)])
    fence(d,[(90,189),(111,192),(127,194)],9)
    fence(d,[(327,186),(352,182),(369,180)],10)
    fence(d,[(418,182),(449,177),(477,176)],10)
    field(im,[(3,187),(28,186),(49,190),(47,197),(18,196),(4,193)],"#9f8764","#bd9d73",5,.75)
    for x,y,s,stage in [(6,177,.72,3),(17,177,.72,4),(29,178,.73,4),(39,179,.7,3),
                         (10,181,.75,4),(23,182,.75,4),(35,183,.73,4)]:
        scaled_sprite(im,f"sunnyside/crops/wheat_0{stage}",x,y,s,haze=("#bbae7c",.17))
    # Geometry matches the playable mill: 64x192 tower and axle at local (32,58).
    d.ellipse((51,196,84,201),fill="#778868")
    d.line((65,200,79,200),fill="#b4a78b")
    scaled_sprite(im,"generated/buildings/town_stone_mill",56,104,.5)
    d.ellipse((369,193,420,198),fill="#788d69")
    scaled_sprite(im,"generated/buildings/house_red",367,137,.75)
    field(im,[(420,193),(433,189),(456,186),(465,189),(452,195),(427,199)],"#a18a69","#bb9c71",5,1)
    for x,y,s in [(424,183,.76),(433,181,.70),(443,181,.73),(450,179,.76),
                  (436,187,.85),(447,185,.83),(455,183,.82)]:
        scaled_sprite(im,"sunnyside/crops/sunflower_04",x,y,s,haze=("#d3bb8d",.06))
    scaled_sprite(im,"generated/props/pot_daisies",371,185,.75)
    scaled_sprite(im,"sunnyside/deco/barrel_closed",414,186,.63)
    scaled_sprite(im,"sunnyside/deco/crate_01",420,191,.49)
    d.line((390,197,398,197),fill="#aa967a")
    d.line((390,196,398,196),fill="#dbc498")


def curve(start,bend,end,count=25):
    return [tuple(round((1-t)**2*a+2*t*(1-t)*b+t*t*c) for a,b,c in zip(start,bend,end))
            for t in (i/(count-1) for i in range(count))]


def leaf(draw, base, tip, width, palette=GREEN_LEAF):
    x,y=base; tx,ty=tip
    length=max(hypot(tx-x,ty-y),1)
    nx,ny=-(ty-y)/length,(tx-x)/length
    def p(t,w):
        return round(x+(tx-x)*t+nx*w),round(y+(ty-y)*t+ny*w)
    draw.polygon([base,p(.23,width*.7),p(.48,width),p(.76,width*.56),tip,
                  p(.63,-width*.65),p(.38,-width*.82),p(.14,-width*.42)],fill=palette[0])
    draw.polygon([p(.12,0),p(.36,width*.65),p(.66,width*.55),p(.87,0),p(.38,-width*.43)],fill=palette[2])
    draw.polygon([p(.16,0),p(.4,-width*.68),p(.63,-width*.43),p(.83,0)],fill=palette[1])
    draw.line([p(.13,0),p(.51,width*.13),p(.8,0)],fill=palette[3])


def fern(draw,base,bend,tip,scale=1,palette=GREEN_LEAF):
    spine=curve(base,bend,tip)
    for i in (3,6,9,12,15,18,21):
        x,y=spine[i]; dx=spine[i+2][0]-spine[i-2][0]; dy=spine[i+2][1]-spine[i-2][1]
        length=max(1,hypot(dx,dy)); dx/=length; dy/=length
        reach=(4+6*sin(i*pi/24))*scale
        for side in (-1,1):
            end=round(x+dx*reach*.58-side*dy*reach),round(y+dy*reach*.58+side*dx*reach)
            leaf(draw,(x,y),end,max(1.3,reach*.23),palette)
    draw.line(spine,fill=palette[1],width=2)
    draw.line(spine,fill=palette[3])
    leaf(draw,spine[-4],tip,2,palette)


def meadow():
    im=rgba()
    d=ImageDraw.Draw(im)
    skyline=[(-1,204),(16,205),(32,211),(54,212),(71,215),(96,213),(132,218),
             (161,217),(184,221),(206,219),(229,222),(252,220),(277,216),(302,215),
             (323,213),(345,215),(365,212),(387,211),(410,206),(433,206),(457,199),(480,196)]
    ridge(d,skyline,"#628c62")
    rng=Random(73)
    for _ in range(620):
        x=rng.randrange(W); y=height_at(skyline,x)+rng.randrange(-2,13)
        if y>=height_at(skyline,x):
            d.line((x-1,y,x+1,y-rng.randrange(0,3)),fill=rng.choice(("#80a06c","#8ea970","#69956a")))
    lower=[(x,y+9+round(2*sin(x*.03))) for x,y in skyline]
    mask=Image.new('L',SIZE)
    ridge(ImageDraw.Draw(mask),lower,255)
    shade=rgba()
    gradient(shade,[(0,"638c65"),(204,"628865"),(218,"4a745b"),(236,"365a4c"),
                    (251,"2c4c44"),(269,"233f3b")])
    im.paste(shade,(0,0),mask)
    # Wildflowers are clustered along the foreground edges, leaving open pasture in the centre.
    for cx,cy,s in [(4,219,1),(28,220,.9),(59,221,.8),(113,221,.65),(276,222,.6),
                    (355,217,.59),(416,212,.8),(452,209,1),(470,207,.8)]:
        for _ in range(round(9*s)):
            x=cx+rng.randint(-9,9); y=cy+rng.randint(-3,3)
            d.line((x,y,x+1,y-3),fill="#537652")
            c=rng.choice(("#f0cd80","#eed4c4","#e5a78b"))
            d.point((x+1,y-4),fill=c); d.point((x+2,y-3),fill=c)
    for _ in range(500):
        x=rng.randrange(W); y=rng.randrange(218,H)
        if y<height_at(lower,x)+2: continue
        c=im.getpixel((x,y))
        if c[3]==0: continue
        col=mix(c[:3],rgb("#9ab777"),.12)
        d.line((x,y,x+rng.randint(1,3),y-1),fill=col)
    shadow_leaf=("#294f46","#3e6953","#527e59","#7b9964","#a5ad72")
    for base,bend,tip,s in [((0,256),(14,235),(18,213),.72),((5,249),(13,234),(33,228),.62),
                             ((475,248),(462,224),(452,216),.7),((480,243),(477,214),(472,204),.73)]:
        fern(d,base,bend,tip,s,shadow_leaf)
    # Close poppies and buttercups hold the near corners of the panorama.
    for x,y,sway,high,petal,light in [
            (8,238,-3,12,"#c57563","#e7a07d"),(19,237,2,9,"#d99b64","#f7d27f"),
            (3,244,2,6,"#c79c65","#f2cb87"),(22,243,3,6,"#ad7362","#e8bb88"),
            (458,230,-4,13,"#c27e71","#e9a48a"),(470,221,-2,11,"#c99766","#f2cb81"),
            (476,230,-3,7,"#cc8071","#f2ac90")]:
        tip=x+sway,y-high
        d.line([(x,y),(x+1,y-4),tip],fill="#344f45")
        d.line([(x,y-1),(x+2,y-5),(x+4,y-6)],fill="#889b69")
        px,py=tip
        d.line((px-2,py,px+2,py),fill="#805e55")
        d.line((px-2,py-1,px+2,py-1),fill=petal)
        d.point((px-2,py-2),fill=light); d.point((px+1,py-2),fill=light)
        d.point((px,py),fill="#f0c174")
    return im


def glyph(letter):
    """Draw the bracketed slab serifs on a 44-pixel master grid."""
    widths={"F":26,"E":28,"R":32,"N":34,"H":33,"O":32,"L":27,"W":43}
    w=widths[letter]
    im=Image.new("L",(w,44)); d=ImageDraw.Draw(im)
    def poly(points,colour=255):
        d.polygon(points,fill=colour)
    def stem(x):
        poly([(x,0),(x+14,0),(x+14,2),(x+11,4),(x+10,7),(x+10,36),
              (x+11,39),(x+14,41),(x+14,43),(x,43),(x,41),(x+3,39),(x+4,36),
              (x+4,7),(x+3,4),(x,2)])
    if letter in "FERHL":
        stem(0)
    if letter in "FE":
        poly([(5,0),(w-1,0),(w-1,11),(w-3,11),(w-6,6),(w-9,5),(6,5)])
        poly([(8,19),(w-9,19),(w-6,16),(w-5,16),(w-5,27),(w-7,27),(w-9,24),(8,24)])
    if letter in "EL":
        poly([(7,38),(w-9,38),(w-5,36),(w-3,32),(w-1,32),(w-2,43),(5,43)])
    if letter=="R":
        poly([(7,0),(19,0),(25,2),(29,6),(30,10),(30,16),(27,21),(22,23),(15,24),(7,24)])
        poly([(11,5),(17,5),(21,7),(23,11),(23,16),(20,20),(11,20)],0)
        poly([(13,23),(21,21),(26,31),(28,37),(31,40),(31,43),(24,43),(21,40)])
    if letter=="N":
        stem(0); stem(19)
        poly([(4,0),(11,0),(29,33),(29,42),(24,42),(6,12)])
    if letter=="H":
        stem(18)
        poly([(8,19),(24,19),(24,24),(8,24)])
    if letter=="O":
        poly([(9,0),(21,0),(26,2),(29,6),(31,12),(31,30),(29,36),(25,41),(20,43),(10,43),
              (5,41),(2,37),(0,31),(0,13),(2,7),(5,3)])
        poly([(12,5),(18,5),(22,8),(23,14),(23,30),(21,36),(18,38),(13,38),(9,36),(8,31),
              (8,14),(9,9)],0)
    if letter=="W":
        poly([(0,0),(14,0),(14,2),(11,5),(15,31),(20,10),(24,9),(29,31),(33,6),(30,3),
              (30,0),(42,0),(42,2),(38,6),(31,43),(26,43),(21,23),(16,43),(10,43),(4,7),(0,2)])
    return im


def shifted(mask,x,y):
    result=Image.new('L',mask.size)
    result.paste(mask,(x,y))
    return result


def logotype():
    # A free-standing sign-painter's wordmark, with a single illuminated face and a carved edge.
    size=(460,95)
    im=rgba(size); d=ImageDraw.Draw(im)
    gold_leaf=("#695647","#8b6b4c","#b88953","#dcc178","#eee0a1")
    for base,mid,tip,scale,palette in [
            ((75,63),(33,55),(20,21),.92,GREEN_LEAF),((73,66),(39,72),(17,58),.67,GREEN_LEAF),
            ((385,63),(426,54),(440,20),.92,GREEN_LEAF),((387,66),(424,73),(445,57),.66,GREEN_LEAF),
            ((80,63),(58,76),(35,77),.4,gold_leaf),((382,64),(405,78),(425,76),.4,gold_leaf)]:
        fern(d,base,mid,tip,scale,palette)
    word='FERNHOLLOW'
    faces=[]
    for i,ch in enumerate(word):
        g=glyph(ch)
        tall=i in (0,4,9)
        width=round(g.width*(1.04 if tall else .99))
        height=49 if tall else 42
        faces.append(g.resize((width,height),NEAREST))
    gap=4
    x=(size[0]-(sum(g.width for g in faces)+gap*(len(faces)-1)))//2
    mask=Image.new('L',size)
    for i,g in enumerate(faces):
        arch=round(7*(abs(i-4.5)/4.5)**1.6)
        base=62+arch
        mask.paste(g,(x,base-g.height))
        x+=g.width+gap
    # Small leaves grow directly off the first and last letters.
    leaf(d,(66,29),(54,12),4.2)
    leaf(d,(389,28),(403,15),3.7)
    union=ImageChops.lighter(mask,shifted(mask,1,3)).filter(ImageFilter.MaxFilter(5))
    im.paste("#3a4e46",(0,0,*size),shifted(union,0,1))
    im.paste("#4b453c",(0,0,*size),union)
    im.paste("#966341",(0,0,*size),shifted(mask,1,3).filter(ImageFilter.MaxFilter(3)))
    im.paste("#714b3a",(0,0,*size),mask.filter(ImageFilter.MaxFilter(3)))
    colour=Image.new("RGB",size)
    gradient(colour,[(0,"fff5cb"),(24,"fff1c2"),(37,"fbe5a5"),(54,"f6d28b"),(70,"eab77a"),(94,"dfac78")])
    im.paste(colour,(0,0),mask)
    im.paste("#fff7ce",(0,0,*size),ImageChops.subtract(mask,shifted(mask,1,2)))
    im.paste("#d6a16a",(0,0,*size),ImageChops.subtract(mask,shifted(mask,-1,-1)))
    # A restrained maker's ornament, an unfurling fern, below the centre of the title.
    for flip in (-1,1):
        for dist,extent in [(14,27),(49,18)]:
            y=76 if dist==14 else 75
            start=230+flip*dist
            d.line((start,y,start+extent*flip,y),fill="#6d886e")
            d.point((start+(extent+3)*flip,y),fill="#8da181")
        draw_spine=curve((230,78),(237+4*flip,75),(230+flip*12,70),11)
        d.line(draw_spine,fill="#627e63")
        leaf(d,(230+flip*5,76),(230+flip*13,69),2.3)
    return im


def panel():
    im=rgba((24,24));d=ImageDraw.Draw(im)
    cut(d,(0,1,23,23),2,"#395348")
    cut(d,(0,0,22,21),2,"#675c47")
    cut(d,(1,1,21,20),2,"#c9a376")
    cut(d,(2,2,20,19),1,"#f2e5c5")
    d.line((3,3,19,3),fill="#fff0d0")
    d.line((3,18,19,18),fill="#ded0aa")
    return im


if __name__=='__main__':
    DEST.mkdir(parents=True,exist_ok=True)
    for name,im in [('dawn',dawn()),('clouds',clouds()),('valley',valley()),('meadow',meadow()),
                    ('wordmark',logotype()),('panel',panel())]:
        im.save(DEST/(name+'.png'),optimize=True)
