"""Draws the tilesets and writes the maps of the self-test, and lets Tiled's own renderer make the pictures they are compared with.

    python tools/make_test_maps.py <folder of the Tiled program> [another folder to write to]

Everything in datafiles/test comes from here: nobody else's art. Needs Pillow, and Python 3.14 or Node.js for Zstandard.
"""
import base64, gzip, json, math, os, random, struct, subprocess, sys, zlib
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "source", "GMTiled_gml", "datafiles", "test")
X, Y, D, R = 0x80000000, 0x40000000, 0x20000000, 0x10000000
rnd = random.Random(7)


def pack_zstd(data):
    try:
        from compression import zstd
        return zstd.compress(data, 12)
    except ImportError:   # before Python 3.14: Node.js can do it
        return subprocess.run(["node", "-e", "let d=[];process.stdin.on('data',c=>d.push(c)).on('end',()=>process.stdout.write(require('zlib').zstdCompressSync(Buffer.concat(d),{params:{100:12}})))"], input=data, capture_output=True, check=True).stdout


def colour(i, light=1.0):
    import colorsys
    r, g, b = colorsys.hsv_to_rgb((i * 0.381966) % 1, 0.55, 0.85 * light)
    return int(r * 255), int(g * 255), int(b * 255), 255


def glyph(d, x, y, w, h, i):
    """A mark that looks different in every flip and turn."""
    c = colour(i, 0.45)
    a, b = x + w // 4, y + h // 5
    d.line([(a, b), (a, y + h - h // 5)], fill=c, width=2)
    d.line([(a, b), (x + w - w // 4, b)], fill=c, width=2)
    d.line([(a, y + h // 2), (x + w // 2, y + h // 2)], fill=c, width=2)
    d.rectangle([x + 2 + i % 5, y + h - 5, x + 4 + i % 5, y + h - 4], fill=(255, 255, 255, 255))


def sheet(name, cols, rows, w, h, margin=0, spacing=0, shape="box", key=None):
    im = Image.new("RGBA", (margin * 2 + cols * (w + spacing) - spacing, margin * 2 + rows * (h + spacing) - spacing), key or (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(cols * rows):
        x, y = margin + i % cols * (w + spacing), margin + i // cols * (h + spacing)
        tile = Image.new("RGBA", (w, h), key or (0, 0, 0, 0))
        t = ImageDraw.Draw(tile)
        if shape == "box":
            if i % 4 == 3:
                t.ellipse([3, 3, w - 4, h - 4], fill=colour(i))
            else:
                t.rectangle([0, 0, w - 1, h - 1], fill=colour(i))
                t.rectangle([0, 0, w - 1, h - 1], outline=colour(i, 0.7))
        elif shape == "iso":      # a slab: the diamond sits at the bottom
            g = h - w // 2
            up = 0 if i % 3 == 0 else g * (i % 3) // 2
            p = lambda dy: [(w // 2, g + dy), (w - 1, g + w // 4 + dy), (w // 2, h - 1 + dy), (0, g + w // 4 + dy)]
            top = p(-up)
            t.polygon([top[3], top[2], top[1], p(0)[1], p(0)[2], p(0)[3]], fill=colour(i, 0.6))
            t.polygon(top, fill=colour(i), outline=colour(i, 0.75))
        elif shape == "hexy" or shape == "hexx":
            s = 14
            if shape == "hexy":
                a = (h - s) // 2
                q = [(w // 2, 0), (w - 1, a), (w - 1, a + s), (w // 2, h - 1), (0, a + s), (0, a)]
            else:
                a = (w - s) // 2
                q = [(a, 0), (a + s, 0), (w - 1, h // 2), (a + s, h - 1), (a, h - 1), (0, h // 2)]
            t.polygon(q, fill=colour(i), outline=colour(i, 0.7))
        glyph(t, 0, h - w // 2 if shape == "iso" else 0, w, w // 2 if shape == "iso" else h, i)
        im.paste(tile, (x, y))
    if key:
        im = im.convert("RGB")
    im.save(os.path.join(OUT, name))
    return im.size


def picture(name, w, h, i, tree=True):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if tree:
        d.rectangle([w // 2 - 3, h // 2, w // 2 + 3, h - 1], fill=(110, 74, 40, 255))
        d.ellipse([1, 1, w - 2, h * 2 // 3], fill=colour(i), outline=colour(i, 0.6))
    else:
        d.rectangle([0, 0, w - 1, h - 1], fill=colour(i), outline=colour(i, 0.5))
    glyph(d, 0, 0, w, h * 2 // 3, i)
    im.save(os.path.join(OUT, name))


def write(name, text):
    with open(os.path.join(OUT, name), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def cells(rows):
    return ",\n".join(",".join(str(c) for c in r) for r in rows)


def data(rows, how="csv"):
    flat = [c for r in rows for c in r]
    raw = struct.pack("<%dI" % len(flat), *flat)
    if how == "csv":
        return '<data encoding="csv">\n%s\n</data>' % cells(rows)
    if how == "xml":
        return "<data>\n%s\n</data>" % "".join('<tile gid="%d"/>' % c if c else "<tile/>" for c in flat)
    if how == "base64":
        return '<data encoding="base64">\n   %s\n  </data>' % base64.b64encode(raw).decode()
    packed = {"zlib": lambda: zlib.compress(raw), "gzip": lambda: gzip.compress(raw, mtime=0), "zstd": lambda: pack_zstd(raw)}[how]()
    return '<data encoding="base64" compression="%s">\n   %s\n  </data>' % (how, base64.b64encode(packed).decode())


ids = [0]


def layer(name, rows, how="csv", extra=""):
    ids[0] += 1
    return ' <layer id="%d" name="%s" width="%d" height="%d"%s>\n  %s\n </layer>\n' % (ids[0], name, len(rows[0]), len(rows), extra, data(rows, how))


def tmx(name, body, w, h, tw, th, sets, extra="", kind="orthogonal"):
    write(name + ".tmx", '<?xml version="1.0" encoding="UTF-8"?>\n<map version="1.10" tiledversion="1.12.2" orientation="%s" width="%d" height="%d" tilewidth="%d" tileheight="%d" %s>\n%s%s</map>\n' % (
        kind, w, h, tw, th, extra if "infinite" in extra else extra + ' infinite="0"', "".join(" <tileset firstgid=\"%d\" source=\"%s\"/>\n" % s for s in sets), body))
    ids[0] = 0
    MAPS.append(name)


MAPS = []
# where Tiled's pictures start, when not at 0, 0
CORNER = {"layers": (-4, -3), "infinite_csv": (-384, -384), "infinite_zstd": (-384, -384), "oblique_both": (-54, 0)}


def grid(w, h, n, first=1, holes=0.15, flags=(0,), step=1):
    return [[0 if rnd.random() < holes else first + step * rnd.randrange(n) + rnd.choice(flags) for _ in range(w)] for _ in range(h)]


def main(tiled):
    os.makedirs(os.path.join(OUT, "ref"), exist_ok=True)
    F8 = [a | b | c for a in (0, X) for b in (0, Y) for c in (0, D)]
    # ---- tilesets
    s = sheet("boxes.png", 6, 4, 24, 24, 2, 3)
    anim = lambda *f: "<animation>%s</animation>" % "".join('<frame tileid="%d" duration="%d"/>' % x for x in f)
    write("boxes.tsx", '''<?xml version="1.0" encoding="UTF-8"?>
<tileset version="1.10" tiledversion="1.12.2" name="boxes" class="Set" tilewidth="24" tileheight="24" spacing="3" margin="2" tilecount="24" columns="6">
 <properties><property name="author" value="me &amp; nobody else"/></properties>
 <image source="boxes.png" width="%d" height="%d"/>
 <tile id="1" type="Wall"><properties><property name="solid" type="bool" value="true"/><property name="strength" type="int" value="5"/></properties></tile>
 <tile id="2" type="Slope"><objectgroup draworder="index" id="2"><object id="1" x="0" y="24"><polygon points="0,0 24,-24 24,0"/></object></objectgroup></tile>
 <tile id="3"><objectgroup draworder="index" id="2"><object id="1" x="4" y="4" width="16" height="16"><ellipse/></object><object id="2" x="2" y="20" width="20" height="4"/></objectgroup></tile>
 <tile id="4"><properties><property name="solid" type="bool" value="true"/><property name="one_way" type="bool" value="true"/></properties></tile>
 <tile id="5"><objectgroup draworder="index" id="2"><object id="1" x="0" y="0"><polygon points="0,0 24,0 24,8 8,8 8,24 0,24"/></object></objectgroup></tile>
 <tile id="6">%s</tile>
 <tile id="12">%s</tile>
</tileset>
''' % (s + (anim((6, 100), (7, 250), (8, 50)), anim((12, 90), (13, 90)))))
    sheet("keyed.png", 4, 1, 24, 24, key=(255, 0, 255))
    write("keyed.tsx", '<?xml version="1.0" encoding="UTF-8"?>\n<tileset version="1.10" name="keyed" tilewidth="24" tileheight="24" tilecount="4" columns="4">\n <image source="keyed.png" trans="ff00ff" width="96" height="24"/>\n</tileset>\n')
    sizes = [(24, 24), (40, 66), (60, 44), (18, 30), (33, 50), (33, 50)]
    for i, (w, h) in enumerate(sizes):
        picture("pic%d.png" % i, w, h, i + 30, i != 2)
    write("pics.tsx", '<?xml version="1.0" encoding="UTF-8"?>\n<tileset version="1.10" name="pics" tilewidth="60" tileheight="66" tilecount="6" columns="0">\n <tileoffset x="-5" y="4"/>\n' + "".join(
        ' <tile id="%d"%s><image source="pic%d.png" width="%d" height="%d"/>%s</tile>\n' % (i * 2, ' type="Tree"' if i == 1 else "", i, w, h, anim((8, 120), (10, 120)) if i == 4 else "") for i, (w, h) in enumerate(sizes)) + "</tileset>\n")
    s = sheet("tall.png", 4, 2, 24, 40)
    write("tall.tsx", '<?xml version="1.0" encoding="UTF-8"?>\n<tileset version="1.10" name="tall" tilewidth="24" tileheight="40" tilecount="8" columns="4">\n <image source="tall.png" width="%d" height="%d"/>\n <tile id="2">%s</tile>\n</tileset>\n' % (s + (anim((2, 100), (3, 100)),)))
    for fit in ("stretch", "preserve-aspect-fit"):
        write("grid_%s.tsx" % fit[:7], '<?xml version="1.0" encoding="UTF-8"?>\n<tileset version="1.10" name="grid" tilewidth="24" tileheight="40" tilecount="8" columns="4" tilerendersize="grid" fillmode="%s">\n <image source="tall.png" width="96" height="80"/>\n</tileset>\n' % fit)
    s = sheet("iso.png", 6, 2, 48, 40, shape="iso")
    write("iso.tsx", '<?xml version="1.0" encoding="UTF-8"?>\n<tileset version="1.10" name="iso" tilewidth="48" tileheight="40" tilecount="12" columns="6">\n <grid orientation="isometric" width="48" height="24"/>\n <image source="iso.png" width="%d" height="%d"/>\n <tile id="4">%s</tile>\n</tileset>\n' % (s + (anim((4, 100), (5, 100)),)))
    for k in "xy":
        w, h = (32, 28) if k == "x" else (28, 32)
        s = sheet("hex%s.png" % k, 6, 1, w, h, shape="hex" + k)
        write("hex%s.tsx" % k, '<?xml version="1.0" encoding="UTF-8"?>\n<tileset version="1.10" name="hex" tilewidth="%d" tileheight="%d" tilecount="6" columns="6">\n <image source="hex%s.png" width="%d" height="%d"/>\n</tileset>\n' % ((w, h, k) + s))
    wall = Image.new("RGBA", (50, 34), (0, 0, 0, 0))
    d = ImageDraw.Draw(wall)
    d.polygon([(0, 33), (18, 4), (33, 22), (41, 12), (49, 33)], fill=(90, 120, 170, 255))
    glyph(d, 6, 8, 24, 24, 9)
    wall.save(os.path.join(OUT, "hills.png"))
    boxes, keyed, pics, tall = (1, "boxes.tsx"), (40, "keyed.tsx"), (50, "pics.tsx"), (70, "tall.tsx")
    # ---- the same cells in all ways of saving them
    body = grid(13, 9, 24, flags=[0, 0, 0, X, Y, D, X | D, X | Y | D])
    for how in ("csv", "xml", "base64", "zlib", "gzip", "zstd"):
        tmx("save_" + how, layer("Ground", body, how), 13, 9, 24, 24, [boxes])
    huge = [[(1 + (x * 7 + y * 13) % 24) if (x * x + y * y * 3) % 11 else 0 for x in range(150)] for y in range(120)]
    for how in ("zlib", "gzip", "zstd"):
        tmx("large_" + how, layer("Ground", huge, how), 150, 120, 24, 24, [boxes])
        MAPS.pop()   # these are only read, not drawn
    # ---- flips, sizes, orders
    tmx("flips", layer("Flips", [[1 + i + f for f in F8] for i in (0, 3, 6, 7, 11)]) + layer("Keyed", [[40 + (x + y) % 4 + F8[(x + y) % 8] if (x + y) % 2 else 0 for x in range(8)] for y in range(5)]), 8, 5, 24, 24, [boxes, keyed])
    for order in ("right-down", "right-up", "left-down", "left-up"):
        tmx("order_" + order, layer("Ground", grid(9, 7, 24)) + layer("Big", grid(9, 7, 6, 50, 0.45, F8, 2)) + layer("Tall", grid(9, 7, 8, 70, 0.6, F8)), 9, 7, 24, 24, [boxes, pics, tall], 'renderorder="%s"' % order)
    for fit in ("stretch", "preserv"):
        tmx("grid_" + fit, layer("Tiles", grid(8, 6, 8, flags=F8)), 8, 6, 30, 24, [(1, "grid_%s.tsx" % fit)])
    # ---- other kinds
    iso = (1, "iso.tsx")
    tmx("iso", layer("Ground", grid(9, 7, 12, flags=F8)) + layer("More", grid(9, 7, 6, 50, 0.7, step=2)), 9, 7, 48, 24, [iso, pics], kind="isometric")
    for axis in "xy":
        for index in ("odd", "even"):
            tmx("stagger_%s_%s" % (axis, index), layer("Ground", grid(6, 9, 12, flags=(0, X))), 6, 9, 48, 24, [iso], 'staggeraxis="%s" staggerindex="%s"' % (axis, index), "staggered")
            w, h = (32, 28) if axis == "x" else (28, 32)
            tmx("hex_%s_%s" % (axis, index), layer("Ground", grid(8, 7, 6, flags=[a | b for a in F8 for b in (0, R)])), 8, 7, w, h, [(1, "hex%s.tsx" % axis)], 'hexsidelength="14" staggeraxis="%s" staggerindex="%s"' % (axis, index), "hexagonal")
    tmx("oblique", layer("Ground", grid(8, 6, 24, flags=(0, X))), 8, 6, 24, 24, [boxes], 'skewx="12" skewy="0"', "oblique")
    tmx("oblique_both", layer("Ground", grid(8, 6, 24)), 8, 6, 24, 24, [boxes], 'skewx="-9" skewy="6"', "oblique")
    # ---- infinite, saved in pieces
    for how in ("csv", "zstd"):
        chunks = "".join('   <chunk x="%d" y="%d" width="16" height="16">%s</chunk>\n' % (cx, cy, data([[(1 + (x * 5 + y * 3) % 24) if abs(x) + abs(y) < 17 and (x * y) % 5 else 0 for x in range(cx, cx + 16)] for y in range(cy, cy + 16)], how).split(">", 1)[1].rsplit("<", 1)[0]) for cy in (-16, 0) for cx in (-16, 0))
        attr = 'encoding="csv"' if how == "csv" else 'encoding="base64" compression="zstd"'
        tmx("infinite_" + how, ' <layer id="1" name="Ground" width="16" height="16">\n  <data %s>\n%s  </data>\n </layer>\n' % (attr, chunks), 16, 16, 24, 24, [boxes], 'infinite="1"')
    # ---- layers
    g2 = lambda: grid(12, 8, 24, holes=0.5)
    ids[0] = 20
    tmx("layers", ''' <imagelayer id="1" name="Hills" offsetx="7" offsety="13" repeatx="1"><image source="hills.png" width="50" height="34"/></imagelayer>
 <imagelayer id="2" name="Once" offsetx="150" offsety="90" opacity="0.6" tintcolor="#ffd080"><image source="hills.png" width="50" height="34"/></imagelayer>
%s%s <group id="3" name="Group" offsetx="6" offsety="-3" opacity="0.8" tintcolor="#a0ffc0">
%s  <group id="4" name="Inner" offsetx="3" offsety="5" opacity="0.7" tintcolor="#80ffffff">
%s  </group>
 </group>
 <group id="5" name="Gone" visible="0">
%s </group>
%s''' % (layer("Back", g2(), extra=' opacity="0.5" offsetx="-4" offsety="2"'), layer("Tint", g2(), extra=' tintcolor="#ff8040"'), layer("In group", g2()), layer("Deep", g2(), extra=' tintcolor="#c0c0ff"'), layer("Hidden", g2()), layer("Off", g2(), extra=' visible="0"')),
        12, 8, 24, 24, [boxes], 'backgroundcolor="#203040"')
    write("parallax.tmx", '''<?xml version="1.0" encoding="UTF-8"?>
<map version="1.10" orientation="orthogonal" width="12" height="8" tilewidth="24" tileheight="24" infinite="0" parallaxoriginx="40" parallaxoriginy="30">
 <tileset firstgid="1" source="boxes.tsx"/>
 <group id="1" name="Far" parallaxx="0.5" offsetx="6">
%s </group>
</map>
''' % layer("Ground", grid(12, 8, 24), extra=' parallaxx="0.5" parallaxy="1.5"'))
    for mode in ("add", "multiply", "screen", "exclusion"):
        # the lower layer has no holes: Tiled blends with nothing there, a game with what it drew before
        tmx("blend_" + mode, layer("Under", grid(6, 5, 6, 1, 0, step=4)) + layer("Over", grid(6, 5, 24, holes=0.2), extra=' mode="%s" opacity="%s"' % (mode, "1" if mode == "add" else "0.75")), 6, 5, 24, 24, [boxes])
    # ---- objects
    ob = []
    aligns = ["unspecified", "topleft", "top", "topright", "left", "center", "right", "bottomleft", "bottom", "bottomright"]
    for i, a in enumerate(aligns):
        write("align_%s.tsx" % a, '<?xml version="1.0" encoding="UTF-8"?>\n<tileset version="1.10" name="align_%s" tilewidth="24" tileheight="40" tilecount="8" columns="4" objectalignment="%s">\n <tileoffset x="2" y="-1"/>\n <image source="tall.png" width="96" height="80"/>\n</tileset>\n' % (a, a))
    sets = [boxes, pics] + [(100 + 10 * i, "align_%s.tsx" % a) for i, a in enumerate(aligns)]

    def objects():
        out, n = [], 0
        for i in range(10):
            n += 1
            out.append('  <object id="%d" name="a%d" gid="%d" x="%d" y="%d" width="24" height="40" rotation="%d"/>\n' % (n, i, 100 + 10 * i + i % 8, 50 + i % 5 * 48, 60 + i // 5 * 60, (0, 90, 180, 270)[i % 4]))
        for i, f in enumerate(F8):
            n += 1
            out.append('  <object id="%d" gid="%d" x="%d" y="180" width="%d" height="24"/>\n' % (n, 1 + 7 + f, 10 + i * 34, 24 + i % 3 * 12))
        for i, f in enumerate(F8):
            n += 1
            out.append('  <object id="%d" gid="%d" x="%d" y="110" width="30" height="16" rotation="%d"/>\n' % (n, 101 + 10 * (i + 1) + f, 24 + i * 34, i % 4 * 90))
        out.append('  <object id="90" gid="1" x="30" y="150" width="48" height="48" opacity="0.5"/>\n')
        out.append('  <object id="91" gid="58" x="200" y="140" width="33" height="50"/>\n')
        out.append('  <object id="92" gid="7" x="230" y="140" width="24" height="24" visible="0"/>\n')
        return "".join(out)
    for order in ("topdown", "index"):
        tmx("objects_" + order, layer("Ground", grid(12, 8, 24, holes=0.6)) + ' <objectgroup id="9" name="Things" draworder="%s">\n%s </objectgroup>\n' % (order, objects()), 12, 8, 24, 24, sets)
    tmx("objects_iso", layer("Ground", grid(7, 7, 12)) + ' <objectgroup id="9" name="Things">\n%s </objectgroup>\n' % "".join('  <object id="%d" gid="%d" x="%d" y="%d" width="24" height="40"/>\n' % (i + 1, 100 + 10 * i, 24 + i % 4 * 36, 24 + i // 4 * 48) for i in range(10)), 7, 7, 48, 24, [iso] + sets[2:], kind="isometric")
    # ---- everything an object can be, with templates and properties. Not drawn by the test
    write("slime.tx", '<?xml version="1.0" encoding="UTF-8"?>\n<template>\n <tileset firstgid="1" source="tall.tsx"/>\n <object name="Slime" type="Enemy" gid="3" width="24" height="40">\n  <properties>\n   <property name="hp" type="int" value="3"/>\n   <property name="loot" value="gel"/>\n  </properties>\n </object>\n</template>\n')
    write("zone.tj", json.dumps({"type": "template", "object": {"name": "Zone", "type": "Zone", "width": 40, "height": 20, "id": 1, "rotation": 0, "visible": True, "x": 0, "y": 0, "properties": [{"name": "wind", "type": "float", "value": 1.5}]}}, indent=1))
    things = '''<?xml version="1.0" encoding="UTF-8"?>
<!-- a comment -->
<map version="1.10" tiledversion="1.12.2" class="Level" orientation="orthogonal" renderorder="right-down" width="12" height="8" tilewidth="24" tileheight="24" infinite="0" backgroundcolor="#80102030">
 <properties>
  <property name="title" value="Caf&#233; &lt;one&gt; &quot;two&quot; &apos;3&apos; &amp;"/>
  <property name="count" type="int" value="-12"/>
  <property name="ratio" type="float" value="0.375"/>
  <property name="on" type="bool" value="true"/>
  <property name="off" type="bool" value="false"/>
  <property name="paint" type="color" value="#80ff8000"/>
  <property name="none" type="color" value=""/>
  <property name="music" type="file" value="../music/song.ogg"/>
  <property name="hero" type="object" value="1"/>
  <property name="nobody" type="object" value="0"/>
  <property name="stats" type="class" propertytype="Stats"><properties><property name="power" type="int" value="7"/><property name="friend" type="object" value="2"/><property name="inner" type="class" propertytype="More"><properties><property name="deep" value="yes"/></properties></property></properties></property>
  <property name="lines">first
second</property>
  <property name="list" type="list"><item type="int" value="4"/><item value="four"/><item type="object" value="3"/></property>
 </properties>
 <tileset firstgid="1" source="boxes.tsx"/>
 <tileset firstgid="50" source="pics.tsx"/>
 <objectgroup id="1" name="Shapes" color="#ff0000" offsetx="5" offsety="7">
  <object id="1" name="Hero" type="Player" x="30.5" y="40"><point/></object>
  <object id="2" name="Box" x="10" y="20" width="40" height="30" rotation="90"/>
  <object id="3" name="Egg" class="Old" x="100" y="20" width="40" height="30"><ellipse/></object>
  <object id="4" name="Pill" x="150" y="20" width="60" height="20"><capsule/></object>
  <object id="5" name="Poly" x="20" y="100"><polygon points="0,0 40,0 40,40 20,20 0,40"/></object>
  <object id="6" name="Line" x="80" y="100"><polyline points="0,0 30,10 60,0.5"/></object>
  <object id="7" name="Words" x="150" y="100" width="90" height="40"><text wrap="1" color="#ff8000" pixelsize="12" fontfamily="Arial" bold="1" halign="center" valign="bottom">Hello &amp; good
morning</text></object>
  <object id="8" name="Tree" gid="52" x="200" y="180" width="40" height="66"/>
  <object id="9" template="slime.tx" x="60" y="180"/>
  <object id="10" template="slime.tx" name="Boss" x="100" y="180" width="48" height="80"><properties><property name="hp" type="int" value="50"/></properties></object>
  <object id="11" template="zone.tj" x="200" y="60"/>
  <object id="12" name="Wall" gid="2" x="240" y="180" width="24" height="24"><properties><property name="strength" type="int" value="9"/></properties></object>
  <object id="13" name="Solid" x="0" y="190" width="100" height="2"><properties><property name="solid" type="bool" value="true"/></properties></object>
 </objectgroup>
</map>
'''
    write("things.tmx", things)
    iso_things = '''<?xml version="1.0" encoding="UTF-8"?>
<map version="1.10" orientation="isometric" width="6" height="6" tilewidth="48" tileheight="24" infinite="0">
 <objectgroup id="1" name="Shapes"><object id="1" name="Cell" x="48" y="24" width="24" height="24"/></objectgroup>
</map>
'''
    write("things_iso.tmx", iso_things)
    # ---- what can be walked into
    w = lambda *a: [[int(c, 36) if c != "." else 0 for c in r] for r in a]
    tmx("solid", layer("Walls", w("222222222222", "2..........2", "2..........2", "2..555.....2", "2........322", "2.4.....3222", "26.....32222", "222222222222")), 12, 8, 24, 24, [boxes])
    tmx("solid_iso", layer("Walls", w("333333", "3....3", "3....3", "3..3.3", "3....3", "333333"), extra="").replace("</layer>", '<properties><property name="solid" type="bool" value="true"/></properties></layer>'), 6, 6, 48, 24, [iso], kind="isometric")
    # ---- worlds
    write("all.world", json.dumps({"type": "world", "onlyShowAdjacentMaps": False, "maps": [{"fileName": "save_csv.tmx", "x": 0, "y": 0, "width": 312, "height": 216}, {"fileName": "flips.tmx", "x": 312, "y": 0, "width": 192, "height": 120}, {"fileName": "iso.tmx", "x": 2000, "y": -400}], "properties": [{"name": "planet", "type": "string", "value": "Moon"}]}, indent=1))
    write("pattern.world", json.dumps({"type": "world", "patterns": [{"regexp": "room-(-?\\d+)-(\\d+)\\.tmx", "multiplierX": 312, "multiplierY": 216, "offsetX": 10, "offsetY": 20}]}, indent=1))
    for x, y in ((0, 0), (1, 0), (-1, 2)):
        tmx("room-%d-%d" % (x, y), layer("Ground", grid(13, 9, 24)), 13, 9, 24, 24, [boxes])
        MAPS.pop()
    # ---- Tiled makes the pictures, and the .tmj files
    if not tiled:
        print("no pictures: name the folder of the Tiled program")
        return
    jobs, refs = [], []
    ras, exe = os.path.join(tiled, "tmxrasterizer.exe"), os.path.join(tiled, "tiled.exe")
    if not os.path.exists(ras):
        ras, exe = os.path.join(tiled, "tmxrasterizer"), os.path.join(tiled, "tiled")
    for m in MAPS:
        for t in ((0, 110, 370) if m in ("flips", "order_right-down", "iso") else (0,)):
            ref = m if t == 0 else "%s_%d" % (m, t)
            refs.append({"map": m, "picture": ref, "ms": t, "x": CORNER.get(m, (0, 0))[0], "y": CORNER.get(m, (0, 0))[1], "scaled": m.startswith(("grid", "objects"))})
            jobs.append([ras, "--no-smoothing"] + (["--advance-animations", str(t)] if t else []) + [os.path.join(OUT, m + ".tmx"), os.path.join(OUT, "ref", ref + ".png")])
    # Tiled only writes class properties of classes that a project defines, so this one is put in afterwards
    write("things_.tmx", "\n".join(l for l in things.split("\n") if 'propertytype="Stats"' not in l))
    jobs.append([exe, "--export-map", os.path.join(OUT, "things_.tmx"), os.path.join(OUT, "things.tmj")])
    for m in ("layers", "objects_index", "infinite_zstd", "save_zstd", "hex_x_odd", "iso", "solid"):
        jobs.append([exe, "--export-map", os.path.join(OUT, m + ".tmx"), os.path.join(OUT, m + ".tmj")])
    for s in ("boxes", "pics"):
        jobs.append([exe, "--export-tileset", os.path.join(OUT, s + ".tsx"), os.path.join(OUT, s + ".tsj")])
    with ThreadPoolExecutor(6) as p:
        for j, r in zip(jobs, p.map(lambda j: subprocess.run(j, capture_output=True, text=True), jobs)):
            if r.returncode or r.stderr.strip():
                print(os.path.basename(j[-1]), r.returncode, r.stderr.strip()[:300])
    os.remove(os.path.join(OUT, "things_.tmx"))
    with open(os.path.join(OUT, "things.tmj"), encoding="utf-8") as f:
        t = json.load(f)
    t["properties"].append({"name": "stats", "type": "class", "propertytype": "Stats", "value": {"power": 7, "friend": 2, "inner": {"deep": "yes"}}})
    write("things.tmj", json.dumps(t, indent=1, ensure_ascii=False))
    for f in os.listdir(os.path.join(OUT, "ref")):
        p = os.path.join(OUT, "ref", f)
        im = Image.open(p).convert("RGBA")
        im.save(p, optimize=True)
    write("refs.json", json.dumps(refs, indent=0))
    print(len(refs), "pictures")


if __name__ == "__main__":
    if len(sys.argv) > 2:
        OUT = sys.argv[2]
    main(sys.argv[1] if len(sys.argv) > 1 else "")
