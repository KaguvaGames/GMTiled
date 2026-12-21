"""Draws the pixel art of the demo and writes its three maps: open them in Tiled and change them.

    python tools/make_demo_maps.py [another folder to write to]

Everything is drawn here: nobody else's art. Needs Pillow. Running it again throws away changes made in Tiled.
"""
import math, os, random, sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "source", "GMTiled_gml", "datafiles", "maps")
ART = os.path.join(ROOT, "tools", "art")
rnd = random.Random(11)
T = 16
GRASS, GRASS2, GRASS3 = (106, 176, 76), (92, 160, 68), (124, 194, 88)
SAND, SAND2, SAND3 = (222, 190, 128), (206, 170, 108), (236, 208, 150)
WATER, WATER2, FOAM = (70, 140, 208), (92, 164, 226), (196, 232, 246)
DARK = (44, 40, 58)


def rgba(c, a=255):
    return tuple(c) + (a,)


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def grass_tile(seed):
    r = random.Random(seed)
    im = Image.new("RGBA", (T, T), rgba(GRASS))
    for _ in range(9):
        x, y = r.randrange(T), r.randrange(T)
        im.putpixel((x, y), rgba(r.choice((GRASS2, GRASS2, GRASS3))))
        if r.random() < 0.5:
            im.putpixel((x, max(0, y - 1)), rgba(GRASS3))
    return im


def edge(x, y, corners, seed):
    """How far inside the area a pixel lies when only some corners of the tile belong to it."""
    u, v = (x + 0.5) / T, (y + 0.5) / T
    k = corners[0] * (1 - u) * (1 - v) + corners[1] * u * (1 - v) + corners[2] * (1 - u) * v + corners[3] * u * v
    wave = math.sin((x + y * 0.6) * 0.9 + seed) * 0.05 * (1 if 0 < x < T - 1 and 0 < y < T - 1 else 0)
    return k - 0.5 + wave


def area_tile(corners, kind, frame=0):
    """Sand or water that ends in grass: `corners` says which of the four corners belong to it."""
    im = grass_tile(sum(c << i for i, c in enumerate(corners)) + 40)
    r = random.Random(5 + sum(c << i for i, c in enumerate(corners)))
    for y in range(T):
        for x in range(T):
            k = edge(x, y, corners, 1.0)
            if k <= 0:
                continue
            if kind == "sand":
                c = SAND if r.random() > 0.12 else r.choice((SAND2, SAND3))
                if k < 0.07:
                    c = SAND2
            else:
                w = math.sin((x * 2 + y * 0.5) * math.pi / 8 + frame * math.pi / 2) + math.sin((y * 2 - x * 0.5) * math.pi / 8 - frame * math.pi / 2)
                c = WATER2 if w > 1.25 else WATER
                if k < 0.10:
                    c = FOAM if (x + y + frame * 2) % 8 < 5 else WATER2
                elif k < 0.16:
                    c = shade(WATER, 0.88)
            im.putpixel((x, y), rgba(c))
            if k < 0.05 and kind == "water" and y > 0 and edge(x, y - 1, corners, 1.0) <= 0:
                im.putpixel((x, y), rgba((132, 104, 70)))
    return im


def blob(d, x, y, r, c, squash=0.85):
    d.ellipse([x - r, y - r * squash, x + r, y + r * squash], fill=rgba(c))


def prop(name, w=T, h=T):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if name == "flower":
        for x, y, c in ((4, 5, (240, 90, 100)), (11, 9, (250, 210, 90)), (6, 12, (250, 250, 250))):
            d.line([(x, y + 1), (x, y + 3)], fill=rgba(GRASS2))
            for a, b in ((0, -1), (0, 1), (-1, 0), (1, 0)):
                im.putpixel((x + a, y + b), rgba(c))
            im.putpixel((x, y), rgba((255, 236, 150)))
    elif name == "tuft":
        for x in (3, 6, 9, 12):
            d.line([(x, 13), (x + (1 if x % 2 else -1), 7 + x % 3)], fill=rgba(shade(GRASS, 0.75)))
            d.line([(x + 1, 13), (x + 2, 8)], fill=rgba(GRASS3))
    elif name == "rock":
        d.ellipse([2, 12, 14, 15], fill=(30, 50, 30, 70))
        d.polygon([(2, 13), (3, 7), (7, 4), (12, 6), (14, 11), (13, 14), (4, 14)], fill=rgba((130, 134, 150)), outline=rgba((74, 76, 96)))
        d.line([(5, 7), (8, 6)], fill=rgba((190, 194, 206)))
        d.line([(4, 9), (4, 10)], fill=rgba((168, 172, 186)))
    elif name == "bush":
        d.ellipse([1, 12, 15, 15], fill=(30, 50, 30, 70))
        for x, y, r in ((5, 10, 4.5), (11, 10, 4.5), (8, 7, 5)):
            blob(d, x, y, r + 0.7, (38, 84, 50))
        for x, y, r in ((5, 10, 3.5), (11, 10, 3.5), (8, 7, 4)):
            blob(d, x, y, r, (62, 130, 66))
        blob(d, 7, 5.5, 2, (96, 166, 82))
        for x, y in ((5, 10), (11, 9), (9, 12)):
            im.putpixel((x, y), rgba((226, 70, 84)))
    elif name in ("fence", "fence_end"):
        for x in ((2, 10) if name == "fence" else (2,)):
            d.rectangle([x, 4, x + 3, 14], fill=rgba((168, 120, 74)), outline=rgba((100, 66, 42)))
            im.putpixel((x + 1, 5), rgba((210, 164, 110)))
        d.rectangle([0, 7, 15 if name == "fence" else 5, 8], fill=rgba((190, 140, 88)))
        d.line([(0, 9), (15 if name == "fence" else 5, 9)], fill=rgba((100, 66, 42)))
    elif name == "sign":
        d.rectangle([7, 9, 8, 15], fill=rgba((110, 74, 46)))
        d.rectangle([1, 2, 14, 10], fill=rgba((196, 148, 92)), outline=rgba((100, 66, 42)))
        for y in (5, 7):
            d.line([(4, y), (11, y)], fill=rgba((120, 82, 52)))
    elif name == "bridge":
        d.rectangle([0, 0, 15, 15], fill=rgba((170, 122, 76)))
        for x in (0, 4, 8, 12):
            d.line([(x, 0), (x, 15)], fill=rgba((112, 76, 48)))
        d.rectangle([0, 0, 15, 1], fill=rgba((206, 158, 104)))
        d.rectangle([0, 14, 15, 15], fill=rgba((112, 76, 48)))
    elif name == "coin":
        d.ellipse([3, 3, 12, 12], fill=rgba((250, 204, 70)), outline=rgba((166, 110, 30)))
        d.line([(6, 5), (6, 9)], fill=rgba((255, 244, 190)))
    elif name == "barrel":
        d.ellipse([2, 12, 14, 15], fill=(30, 50, 30, 70))
        d.rounded_rectangle([3, 2, 12, 14], 2, fill=rgba((158, 104, 62)), outline=rgba((84, 54, 36)))
        for y in (5, 11):
            d.line([(3, y), (12, y)], fill=rgba((84, 84, 98)))
        d.line([(5, 3), (5, 13)], fill=rgba((196, 142, 92)))
    elif name == "tree":
        d.ellipse([w // 2 - 11, h - 7, w // 2 + 11, h - 1], fill=(30, 50, 30, 70))
        d.rectangle([w // 2 - 3, h - 18, w // 2 + 2, h - 4], fill=rgba((126, 84, 54)), outline=rgba((74, 48, 36)))
        lump = [(16, 13, 11), (8, 20, 7.5), (24, 20, 7.5), (16, 24, 8)]
        for x, y, r in lump:
            blob(d, x, y, r + 1, (30, 72, 48), 0.95)
        for x, y, r in lump:
            blob(d, x, y, r, (54, 122, 62), 0.95)
        for x, y, r in ((13, 9, 6), (6, 18, 3.5), (22, 18, 3.5), (14, 22, 3)):
            blob(d, x, y, r, (84, 156, 76), 0.9)
        r = random.Random(3)
        for _ in range(26):
            x, y = r.randrange(5, 27), r.randrange(3, 30)
            if im.getpixel((x, y))[3] == 255:
                im.putpixel((x, y), rgba(r.choice(((112, 184, 92), (44, 104, 56)))))
    elif name == "pine":
        d.ellipse([w // 2 - 8, h - 6, w // 2 + 8, h - 1], fill=(30, 50, 30, 70))
        d.rectangle([w // 2 - 2, h - 10, w // 2 + 1, h - 4], fill=rgba((112, 74, 50)), outline=rgba((66, 44, 34)))
        for i, (y, r) in enumerate(((2, 6), (10, 8), (18, 10))):
            m = w // 2
            d.polygon([(m, y), (m + r, y + 14), (m - r, y + 14)], fill=rgba((40, 100, 78)), outline=rgba((24, 60, 52)))
            d.line([(m - 1, y + 3), (m - r + 4, y + 12)], fill=rgba((78, 148, 106)))
    elif name == "house":
        d.ellipse([2, h - 8, w - 3, h - 1], fill=(30, 50, 30, 70))
        d.rectangle([8, 34, w - 9, h - 4], fill=rgba((238, 220, 184)), outline=rgba(DARK))
        for y in range(39, h - 6, 5):
            for x in range(10 + (y % 2) * 5, w - 12, 11):
                d.line([(x, y), (x + 4, y)], fill=rgba((214, 190, 150)))
        m = w // 2
        d.polygon([(2, 38), (m, 4), (w - 3, 38)], fill=rgba((196, 82, 70)), outline=rgba(DARK))
        for y in range(12, 37, 5):
            k = (y - 4) * (m - 2) / 34
            d.line([(m - k + 2, y), (m + k - 2, y)], fill=rgba((158, 58, 58)))
        d.line([(3, 37), (m, 5)], fill=rgba((232, 122, 98)))
        d.rounded_rectangle([m - 7, h - 24, m + 6, h - 4], 3, fill=rgba((128, 84, 56)), outline=rgba(DARK))
        im.putpixel((m + 3, h - 13), rgba((250, 210, 90)))
        for x in (14, w - 27):
            d.rectangle([x, h - 28, x + 12, h - 16], fill=rgba((134, 200, 226)), outline=rgba(DARK))
            d.line([(x + 6, h - 28), (x + 6, h - 16)], fill=rgba(DARK))
            d.line([(x + 2, h - 26), (x + 4, h - 26)], fill=rgba((230, 248, 255)))
        d.rectangle([w - 24, 6, w - 17, 22], fill=rgba((150, 140, 150)), outline=rgba(DARK))
    return im


def sheet(tiles, cols, w, h, path):
    im = Image.new("RGBA", (cols * w, math.ceil(len(tiles) / cols) * h), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        im.paste(t, (i % cols * w, i // cols * h))
    im.save(path)
    return im.size


def write(name, text):
    with open(os.path.join(OUT, name), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def csv(rows):
    return '<data encoding="csv">\n%s\n</data>' % ",\n".join(",".join(map(str, r)) for r in rows)


def layer(n, name, rows, extra="", props=""):
    return ' <layer id="%d" name="%s" width="%d" height="%d"%s>%s\n  %s\n </layer>\n' % (n, name, len(rows[0]), len(rows), extra, props, csv(rows))


SOLID = '<properties><property name="solid" type="bool" value="true"/></properties>'
HEAD = '<?xml version="1.0" encoding="UTF-8"?>\n'


def village():
    W, H = 64, 44
    # ---- tiles: 0 grass, 16 sand, 32 water (4 frames), 96 props
    tiles = [grass_tile(i) for i in range(4)] + [Image.alpha_composite(grass_tile(9 + i), prop(p)) for i, p in enumerate(("flower", "tuft"))]
    tiles += [grass_tile(20 + i) for i in range(10)]
    corner = lambda i: [(i >> k) & 1 for k in range(4)]
    tiles += [area_tile(corner(i), "sand") for i in range(16)]
    for f in range(4):
        tiles += [area_tile(corner(i), "water", f) for i in range(16)]
    names = ["rock", "bush", "fence", "fence_end", "sign", "bridge", "barrel", "coin"]
    tiles += [prop(n) for n in names]
    size = sheet(tiles, 16, T, T, os.path.join(OUT, "village.png"))
    inside = {"rock": '<object id="1" x="2" y="6" width="12" height="8"/>', "bush": '<object id="1" x="1" y="5" width="14" height="10"><ellipse/></object>', "fence": '<object id="1" x="0" y="8" width="16" height="6"/>',
              "fence_end": '<object id="1" x="0" y="8" width="6" height="6"/>', "sign": '<object id="1" x="5" y="10" width="6" height="5"/>', "barrel": '<object id="1" x="3" y="7" width="10" height="7"/>'}
    about = ""
    for i in range(1, 16):
        frames = "".join('<frame tileid="%d" duration="260"/>' % (32 + f * 16 + i) for f in range(4))
        # the water's outline from its corners: a box for each quarter would do, a polygon is closer
        c = corner(i)
        e = {(1, 1, 1, 1): "0,0 16,0 16,16 0,16", (1, 1, 0, 0): "0,0 16,0 16,7 0,7", (0, 0, 1, 1): "0,9 16,9 16,16 0,16", (1, 0, 1, 0): "0,0 7,0 7,16 0,16", (0, 1, 0, 1): "9,0 16,0 16,16 9,16",
             (1, 0, 0, 0): "0,0 7,0 0,7", (0, 1, 0, 0): "9,0 16,0 16,7", (0, 0, 1, 0): "0,9 7,16 0,16", (0, 0, 0, 1): "16,9 16,16 9,16",
             (0, 1, 1, 1): "9,0 16,0 16,16 0,16 0,9", (1, 0, 1, 1): "0,0 7,0 16,9 16,16 0,16", (1, 1, 0, 1): "0,0 16,0 16,16 9,16 0,7", (1, 1, 1, 0): "0,0 16,0 16,7 7,16 0,16",
             (1, 0, 0, 1): "0,0 7,0 16,9 16,16 9,16 0,7", (0, 1, 1, 0): "9,0 16,0 16,7 7,16 0,16 0,9"}[tuple(c)]
        about += ' <tile id="%d" type="Water"><objectgroup draworder="index" id="2"><object id="1" x="0" y="0"><polygon points="%s"/></object></objectgroup><animation>%s</animation></tile>\n' % (32 + i, e, frames)
    for n, shape in inside.items():
        about += ' <tile id="%d"><objectgroup draworder="index" id="2">%s</objectgroup></tile>\n' % (96 + names.index(n), shape)
    write("village.tsx", HEAD + '<tileset version="1.10" tiledversion="1.12.2" name="village" tilewidth="16" tileheight="16" tilecount="%d" columns="16">\n <image source="village.png" width="%d" height="%d"/>\n%s</tileset>\n' % (size[0] // T * size[1] // T, size[0], size[1], about))
    tall = [("tree", 32, 44, '<object id="1" x="11" y="34" width="10" height="8"/>'), ("pine", 24, 38, '<object id="1" x="8" y="29" width="8" height="7"/>'), ("house", 80, 74, '<object id="1" x="8" y="44" width="64" height="27"/>')]
    text = ""
    for i, (n, w, h, s) in enumerate(tall):
        prop(n, w, h).save(os.path.join(OUT, n + ".png"))
        text += ' <tile id="%d" type="%s"><image source="%s.png" width="%d" height="%d"/><objectgroup draworder="index" id="2">%s</objectgroup></tile>\n' % (i, n.capitalize(), n, w, h, s)
    write("tall.tsx", HEAD + '<tileset version="1.10" tiledversion="1.12.2" name="tall" tilewidth="80" tileheight="74" tilecount="3" columns="0">\n <grid orientation="orthogonal" width="1" height="1"/>\n%s</tileset>\n' % text)
    # ---- where what is: corners of the cells
    sand = [[0] * (W + 1) for _ in range(H + 1)]
    water = [[0] * (W + 1) for _ in range(H + 1)]

    def dot(a, x, y, r):
        for j in range(H + 1):
            for i in range(W + 1):
                if (i - x) ** 2 + (j - y) ** 2 <= r * r:
                    a[j][i] = 1

    def line(a, pts, r):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
            for k in range(n + 1):
                dot(a, x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n, r)
    line(water, [(44, -1), (45, 7), (42, 14), (43, 22), (47, 30), (45, 38), (46, 46)], 2.3)
    dot(water, 14, 33, 4.6); dot(water, 19, 35, 3.6)
    line(sand, [(-1, 20), (10, 20), (20, 19), (31, 20), (41, 19)], 1.3)
    line(sand, [(47, 19), (54, 18), (65, 18)], 1.3)
    line(sand, [(20, 19), (20, 11)], 1.1); line(sand, [(31, 20), (32, 28), (28, 33)], 1.1); line(sand, [(54, 18), (55, 30)], 1.1); line(sand, [(9, 20), (9, 12)], 1.1)
    line(sand, [(28, 33), (29, 39)], 1.6)
    for j in range(H + 1):
        for i in range(W + 1):
            if water[j][i]:
                sand[j][i] = 0
    code = lambda a, x, y: a[y][x] | a[y][x + 1] << 1 | a[y + 1][x] << 2 | a[y + 1][x + 1] << 3
    bridge = {(x, y) for x in range(40, 49) for y in (18, 19)}
    ground, water_l, details, trees = ([[0] * W for _ in range(H)] for _ in range(4))
    for y in range(H):
        for x in range(W):
            s, w = code(sand, x, y), code(water, x, y)
            r = rnd.random()
            ground[y][x] = 1 + (16 + s if s else (rnd.randrange(4) if r < 0.86 else 4 + (r > 0.92)))
            if w and (x, y) not in bridge:
                water_l[y][x] = 1 + 32 + w
            elif (x, y) in bridge and (w or code(water, max(0, x - 1), y) or code(water, min(W - 1, x + 1), y)):
                details[y][x] = 1 + 96 + 5
                ground[y][x] = 1
    free = lambda x, y, m=1: all(0 <= i < W and 0 <= j < H and not details[j][i] and not water_l[j][i] and not trees[j][i] and code(sand, i, j) == 0 for i in range(x - m, x + m + 1) for j in range(y - m, y + m + 1))
    houses = [(18, 11), (7, 12), (53, 31), (26, 39)]
    put = {}
    for x, y in houses:
        put[(x, y)] = 3
    near_house = lambda x, y: any(hx - 2 <= x <= hx + 6 and hy - 5 <= y <= hy + 2 for hx, hy in houses)
    for y in range(1, H - 1):
        for x in range(1, W - 2):
            n = math.sin(x * 0.37 + 1) + math.sin(y * 0.43 + x * 0.11) + (1.2 if y < 5 or y > H - 5 else 0)
            if free(x, y, 0) and free(x + 1, y, 0) and not near_house(x, y) and trees[y][x - 1] == 0 and trees[y - 1][x] == 0 and trees[y - 1][x - 1] == 0 and trees[y - 1][x + 1] == 0 and rnd.random() < 0.10 + 0.22 * max(0, n):
                trees[y][x] = 201 + (rnd.random() < 0.35 + (0.4 if x > 47 else 0))
    for (x, y), t in put.items():
        trees[y][x] = 200 + t
    for _ in range(120):
        x, y = rnd.randrange(1, W - 1), rnd.randrange(2, H - 1)
        if free(x, y, 0) and not near_house(x, y):
            details[y][x] = 1 + 96 + rnd.choice((0, 0, 1, 1, 1))
    for x0, x1, y in ((11, 16, 14), (22, 26, 14), (33, 38, 25), (49, 52, 33)):
        for x in range(x0, x1 + 1):
            if not trees[y][x] and not water_l[y][x]:
                details[y][x] = 1 + 96 + (2 if x < x1 else 3)
    for x, y in ((23, 11), (24, 11), (12, 12), (58, 31)):
        details[y][x] = 1 + 96 + 6
    signs = [(22, 18, "Welcome to the village! This map was made for Tiled: open datafiles/maps/village.tmx and change it."), (39, 17, "The bridge. Water is solid where Tiled's tile collision editor says so."), (33, 27, "Coins are objects of the class Coin. tiled_spawn makes an instance of obj_coin for each."), (56, 20, "Walk around the pines: tiled_draw_sorted draws you between them.")]
    for x, y, _ in signs:
        details[y][x] = 1 + 96 + 4
        trees[y][x] = 0
    ob = '  <object id="1" name="Start" type="Start" x="%d" y="%d"><point/></object>\n' % (25 * 16, 20 * 16 + 4)
    k = 1
    for x, y, t in signs:
        k += 1
        ob += '  <object id="%d" name="Sign" type="Sign" x="%d" y="%d" width="48" height="40"><properties><property name="words" value="%s"/></properties></object>\n' % (k, x * 16 - 16, y * 16 - 8, t.replace("'", "&apos;"))
    coins = 0
    spots = [(x, 20) for x in range(4, 38, 6)] + [(50, 19), (54, 24), (55, 28), (60, 18), (28, 36), (29, 37), (9, 16), (20, 14), (31, 24)]
    while len(spots) < 34:
        x, y = rnd.randrange(2, W - 2), rnd.randrange(3, H - 2)
        if free(x, y, 1) and not near_house(x, y):
            spots.append((x, y))
    for x, y in spots:
        if details[y][x] or water_l[y][x] or trees[y][x]:
            continue
        k += 1
        coins += 1
        ob += '  <object id="%d" type="Coin" gid="104" x="%d" y="%d" width="16" height="16"><properties><property name="worth" type="int" value="%d"/></properties></object>\n' % (k, x * 16, y * 16 + 16, 5 if k % 9 == 0 else 1)
    cloud = Image.new("RGBA", (256, 192), (0, 0, 0, 0))
    d = ImageDraw.Draw(cloud)
    for x, y, r in ((60, 60, 26), (88, 52, 32), (118, 64, 24), (186, 132, 22), (208, 124, 27), (230, 136, 18)):
        d.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=(18, 40, 60, 255))
    cloud.save(os.path.join(OUT, "cloud.png"))
    write("village.tmx", HEAD + '<map version="1.10" tiledversion="1.12.2" orientation="orthogonal" renderorder="right-down" width="%d" height="%d" tilewidth="16" tileheight="16" infinite="0" backgroundcolor="#3f6e4a">\n <properties><property name="title" value="The village"/></properties>\n <tileset firstgid="1" source="village.tsx"/>\n <tileset firstgid="201" source="tall.tsx"/>\n%s%s%s <objectgroup id="4" name="Things">\n%s </objectgroup>\n%s <imagelayer id="6" name="Clouds" opacity="0.16" parallaxx="1.25" parallaxy="1.25" repeatx="1" repeaty="1"><image source="cloud.png" width="256" height="192"/></imagelayer>\n</map>\n' % (
        W, H, layer(1, "Ground", ground), layer(2, "Water", water_l), layer(3, "Details", details), ob, layer(5, "Tall", trees)))
    return coins


def iso_tile(kind, seed=0):
    w, h = 64, 64
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    top = {"grass": GRASS, "stone": (176, 172, 186), "water": WATER, "wall": (206, 160, 118), "hedge": (70, 142, 78), "sand": SAND}[kind]
    up = {"wall": 28, "hedge": 18}.get(kind, 0)
    low = 0 if up else -4 if kind == "water" else 0
    y = h - 32 - up - low
    if up:
        d.polygon([(0, y + 16), (32, y + 32), (32, h - 1), (0, h - 17)], fill=rgba(shade(top, 0.62)))
        d.polygon([(63, y + 16), (32, y + 32), (32, h - 1), (63, h - 17)], fill=rgba(shade(top, 0.8)))
        if kind == "wall":
            for k in range(8, up, 7):
                d.line([(0, y + 16 + k), (31, y + 31 + k)], fill=rgba(shade(top, 0.5)))
                d.line([(63, y + 16 + k), (32, y + 31 + k)], fill=rgba(shade(top, 0.66)))
        else:
            r = random.Random(4)
            for _ in range(90):
                x = r.randrange(1, 62)
                yy = r.randrange(y + 16, h - 17) + (x if x < 32 else 63 - x) // 2
                im.putpixel((x, min(h - 2, yy)), rgba(shade(top, r.choice((0.5, 0.95, 1.1)))))
    # two pixels to the side for each one down, as Tiled's grid has it
    for j in range(32):
        a = 2 * (j + 1) if j < 16 else 2 * (32 - j)
        for x in range(32 - a, 32 + a):
            if up or 0 <= y + j < h:
                im.putpixel((x, min(h - 1, y + j)), rgba(top))
    r = random.Random(seed + 7)
    p = im.load()
    for _ in range(34 if kind != "water" else 0):
        x, j = r.randrange(6, 58), r.randrange(4, 28)
        if abs(x - 32) / 2 + abs(j - 16) < 14:
            p[x, y + j] = rgba(shade(top, r.choice((0.9, 1.1, 1.14))))
    if kind == "water":
        for _ in range(6):
            x, j = r.randrange(14, 46), r.randrange(8, 24)
            if abs(x + 3 - 32) / 2 + abs(j - 16) < 12:
                for q in range(5):
                    p[x + q, y + j] = rgba(FOAM if q in (1, 2, 3) else WATER2)
    if kind == "stone":
        for j in range(32):
            for x in (32 - 2 * j, 32 - 2 * j + 1, 32 + 2 * j, 32 + 2 * j + 1):
                pass
        d.line([(16, y + 8), (47, y + 23)], fill=rgba(shade(top, 0.86)))
        d.line([(47, y + 8), (16, y + 23)], fill=rgba(shade(top, 0.86)))
    return im


def isometric():
    N = 20
    kinds = [iso_tile("grass", 1), iso_tile("grass", 2), iso_tile("stone"), iso_tile("sand"), iso_tile("water", 1), iso_tile("water", 2), iso_tile("water", 3), iso_tile("wall"), iso_tile("hedge")]
    tree = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    t = prop("tree", 32, 44)
    tree.paste(t.resize((46, 63), 0), (9, -5), t.resize((46, 63), 0))
    kinds.append(tree)
    size = sheet(kinds, 5, 64, 64, os.path.join(OUT, "garden.png"))
    about = ' <tile id="4" type="Water">%s<animation><frame tileid="4" duration="350"/><frame tileid="5" duration="350"/><frame tileid="6" duration="350"/></animation></tile>\n' % SOLID
    about += "".join(' <tile id="%d">%s</tile>\n' % (i, SOLID) for i in (7, 8))
    about += ' <tile id="9"><objectgroup draworder="index" id="2"><object id="1" x="24" y="44" width="16" height="9"><ellipse/></object></objectgroup></tile>\n'
    write("garden.tsx", HEAD + '<tileset version="1.10" tiledversion="1.12.2" name="garden" tilewidth="64" tileheight="64" tilecount="10" columns="5">\n <grid orientation="isometric" width="64" height="32"/>\n <image source="garden.png" width="%d" height="%d"/>\n%s</tileset>\n' % (size + (about,)))
    ground = [[1 + rnd.randrange(2) for _ in range(N)] for _ in range(N)]
    up = [[0] * N for _ in range(N)]
    for i in range(N):
        for j in range(N):
            if (i - 13) ** 2 + (j - 6) ** 2 < 9:
                ground[j][i] = 5
            elif (i - 13) ** 2 + (j - 6) ** 2 < 16:
                ground[j][i] = 4
            if j in (12, 13) or i in (6, 7):
                if ground[j][i] != 5:
                    ground[j][i] = 3
            if i in (0, N - 1) or j in (0, N - 1):
                up[j][i] = 0 if (j in (12, 13) or i in (6, 7)) and (i == N - 1 or j == N - 1) else 8
    for i in range(2, 5):
        for j in (3, 5, 7, 9):
            up[j][i] = 9
    for i, j in ((10, 15), (12, 16), (15, 15), (16, 17), (9, 17), (17, 3), (17, 9), (10, 3), (3, 16), (4, 15), (9, 9)):
        up[j][i] = 10
    for i in range(11, 17):
        up[10][i] = 9 if i != 13 else 0
    ob = '  <object id="1" name="Start" type="Start" x="%d" y="%d"><point/></object>\n' % (6.9 * 32, 14.5 * 32)
    for k, (i, j) in enumerate(((3, 4), (3, 6), (3, 8), (13, 2), (17, 6), (13, 14), (15, 17), (11, 17), (2, 17))):
        ob += '  <object id="%d" type="Coin" x="%d" y="%d"><point/></object>\n' % (k + 2, i * 32 + 16, j * 32 + 16)
    write("garden.tmx", HEAD + '<map version="1.10" tiledversion="1.12.2" orientation="isometric" renderorder="right-down" width="%d" height="%d" tilewidth="64" tileheight="32" infinite="0" backgroundcolor="#2b3550">\n <properties><property name="title" value="The isometric garden"/></properties>\n <tileset firstgid="1" source="garden.tsx"/>\n%s <objectgroup id="2" name="Things">\n%s </objectgroup>\n%s</map>\n' % (N, N, layer(1, "Ground", ground), ob, layer(3, "Tall", up)))


def hexagons():
    W, H, w, h, s = 22, 17, 28, 32, 16
    kinds = [("sea", (62, 126, 196)), ("shore", (96, 172, 220)), ("beach", SAND), ("meadow", GRASS), ("wood", (74, 148, 74)), ("rock", (150, 146, 160)), ("snow", (234, 240, 248))]
    tiles = []
    for i, (n, c) in enumerate(kinds):
        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        p = im.load()
        r = random.Random(i)
        for y in range(h):
            a = (y + 1) * w // (h - s) if y < (h - s) // 2 else (h - y) * w // (h - s) if y >= h - (h - s) // 2 else w // 2
            a = min(a, w // 2)
            for x in range(w // 2 - a, w // 2 + a):
                k = 1 if r.random() > 0.08 else r.choice((0.93, 1.06))
                rim = x <= w // 2 - a or x >= w // 2 + a - 1 or y == 0 or y == h - 1
                p[x, y] = rgba(shade(c, k * (0.88 if rim else 1)))
        d = ImageDraw.Draw(im)
        if n == "wood":
            for x, y in ((9, 13), (18, 15), (13, 21)):
                d.polygon([(x, y - 9), (x + 5, y + 2), (x - 5, y + 2)], fill=rgba((38, 98, 70)), outline=rgba((24, 62, 50)))
        elif n == "rock" or n == "snow":
            d.polygon([(5, 23), (13, 7), (18, 14), (20, 11), (24, 23)], fill=rgba((112, 108, 128)), outline=rgba((70, 68, 90)))
            d.polygon([(10, 13), (13, 7), (16, 12), (13, 15)], fill=rgba((248, 250, 255)))
        elif n == "sea":
            d.line([(8, 12), (12, 12)], fill=rgba((104, 164, 222)))
            d.line([(15, 20), (20, 20)], fill=rgba((104, 164, 222)))
        tiles.append(im)
    size = sheet(tiles, 7, w, h, os.path.join(OUT, "island.png"))
    about = "".join(' <tile id="%d" type="%s">%s</tile>\n' % (i, n.capitalize(), SOLID if i in (0, 5, 6) else "") for i, (n, _) in enumerate(kinds))
    write("island.tsx", HEAD + '<tileset version="1.10" tiledversion="1.12.2" name="island" tilewidth="%d" tileheight="%d" tilecount="7" columns="7">\n <image source="island.png" width="%d" height="%d"/>\n%s</tileset>\n' % (w, h, size[0], size[1], about))
    rows = []
    for y in range(H):
        row = []
        for x in range(W):
            u, v = (x + (y % 2) * 0.5 - W / 2) / (W / 2), (y - H / 2) / (H / 2)
            k = 1.05 - math.hypot(u, v) + 0.16 * math.sin(x * 0.9 + 1) * math.cos(y * 0.8) + 0.1 * math.sin(y * 1.7 + x * 0.3)
            row.append(1 + (0 if k < 0.2 else 1 if k < 0.32 else 2 if k < 0.43 else 3 if k < 0.66 else 4 if k < 0.84 else 5 if k < 0.96 else 6))
        rows.append(row)
    rows[9][8] = rows[9][9] = 4
    cell = lambda x, y: (x * w + (y % 2) * w // 2 + w // 2, y * (h + s) // 2 + h // 2)
    ob = '  <object id="1" name="Start" type="Start" x="%d" y="%d"><point/></object>\n' % cell(8, 9)
    land = [(x, y) for y in range(H) for x in range(W) if rows[y][x] in (3, 4)]
    for k, (x, y) in enumerate(rnd.sample(land, 12)):
        ob += '  <object id="%d" type="Coin" x="%d" y="%d"><point/></object>\n' % ((k + 2,) + cell(x, y))
    write("island.tmx", HEAD + '<map version="1.10" tiledversion="1.12.2" orientation="hexagonal" renderorder="right-down" width="%d" height="%d" tilewidth="%d" tileheight="%d" infinite="0" hexsidelength="%d" staggeraxis="y" staggerindex="odd" backgroundcolor="#24507e">\n <properties><property name="title" value="The island of hexagons"/></properties>\n <tileset firstgid="1" source="island.tsx"/>\n%s <objectgroup id="2" name="Things">\n%s </objectgroup>\n</map>\n' % (W, H, w, h, s, layer(1, "Tall", rows), ob))


def sprites():
    """The hero in four directions and two steps, and a coin that turns: sprites of the project."""
    os.makedirs(ART, exist_ok=True)
    prop("coin").save(os.path.join(ART, "spr_coin.png"))
    im = Image.new("RGBA", (16, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([3, 16, 12, 19], fill=(30, 40, 30, 80))
    d.rectangle([5, 14, 6, 17], fill=rgba((70, 60, 90)))
    d.rectangle([9, 14, 10, 17], fill=rgba((70, 60, 90)))
    d.rounded_rectangle([3, 8, 12, 15], 2, fill=rgba((70, 110, 200)), outline=rgba(DARK))
    d.ellipse([2, 0, 13, 11], fill=rgba((250, 214, 176)), outline=rgba(DARK))
    d.pieslice([2, 0, 13, 11], 180, 360, fill=rgba((214, 104, 60)), outline=rgba(DARK))
    im.putpixel((6, 7), rgba(DARK)); im.putpixel((9, 7), rgba(DARK))
    im.save(os.path.join(ART, "spr_hero.png"))
    d.rectangle([4, 14, 11, 17], fill=(0, 0, 0, 0))
    d.ellipse([3, 16, 12, 19], fill=(30, 40, 30, 80))
    d.rectangle([4, 14, 5, 16], fill=rgba((70, 60, 90)))
    d.rectangle([10, 14, 11, 18], fill=rgba((70, 60, 90)))
    d.rounded_rectangle([3, 8, 12, 15], 2, fill=rgba((70, 110, 200)), outline=rgba(DARK))
    d.ellipse([2, 0, 13, 11], fill=rgba((250, 214, 176)), outline=rgba(DARK))
    d.pieslice([2, 0, 13, 11], 180, 360, fill=rgba((214, 104, 60)), outline=rgba(DARK))
    im.putpixel((6, 7), rgba(DARK)); im.putpixel((9, 7), rgba(DARK))
    im.save(os.path.join(ART, "spr_hero_step.png"))
    t = Image.new("RGBA", (32, 24), (230, 120, 60, 255))
    ImageDraw.Draw(t).rectangle([0, 0, 9, 5], fill=(60, 60, 200, 255))
    t.save(os.path.join(ART, "spr_test.png"))


if __name__ == "__main__":
    if len(sys.argv) > 1:
        OUT, ART = sys.argv[1], sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    print("coins:", village())
    isometric()
    hexagons()
    sprites()
