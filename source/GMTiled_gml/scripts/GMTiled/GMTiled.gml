// GMTiled: maps made with the Tiled map editor, loaded while the game runs. See docs/GUIDE.md.
// Uses GMTiled by Kaguva Games. Tiled is a program of its own: https://www.mapeditor.org

#macro TILED_VERSION "1.0.0"
#macro __TILED_BLOCK 32
#macro __TILED_FLAGS 268435456

/// @ignore What all maps share: pictures by file name, the last error.
function __tiled_global() {
    static g = { images: {}, leaving: [], error: "", quiet: false };
    return g;
}

/// @ignore Keeps an error and writes it to the output window.
function __tiled_fail(text) {
    var g = __tiled_global();
    g.error = text;
    if (!g.quiet) show_debug_message("GMTiled: " + text);
}

/// @func tiled_error()
/// @desc What went wrong last, or "" when nothing did. `tiled_load` empties it at its start.
/// @returns {String}
function tiled_error() {
    return __tiled_global().error;
}

// ---- loading --------------------------------------------------------------------------------------

/// @func tiled_load(file, [options])
/// @desc Loads a map (.tmx, or .tmj/.json) with its tilesets, templates and pictures. Tilesets (.tsx, .tsj), templates (.tx, .tj)
/// and pictures are looked for relative to the file that names them, as Tiled saves them. Nothing is drawn or created yet.
/// @param {String} file an included file, such as "maps/village.tmx"
/// @param {Struct} [options] `images`: a struct { "tiles.png": spr_tiles } or a function(path) that returns a sprite of your project
/// (or undefined), to use sprites instead of picture files. `unzstd`: a function(buffer, size) that returns an unpacked buffer, to
/// use a faster Zstandard than the one in here.
/// @returns {Struct.TiledMap} the map, or undefined: `tiled_error` says why
function tiled_load(file, options = {}) {
    var g = __tiled_global();
    g.error = "";
    var root = __tiled_document(file);
    if (root == undefined) return undefined;
    return __tiled_build(root, file, options);
}

/// @func tiled_load_text(text, folder, [options])
/// @desc The same from text that you already have, for example from a server.
/// @param {String} text what a .tmx or .tmj file holds
/// @param {String} folder where its tilesets and pictures are, with a slash at the end, or ""
/// @param {Struct} [options] as in `tiled_load`
/// @returns {Struct.TiledMap} the map, or undefined
function tiled_load_text(text, folder, options = {}) {
    var g = __tiled_global();
    g.error = "";
    var root = __tiled_document_text(text, "the text");
    if (root == undefined) return undefined;
    return __tiled_build(root, folder + "text", options);
}

/// @func tiled_free(map)
/// @desc Frees a map: its vertex buffers, and its pictures when no other map uses them. Instances and layers that `tiled_place`
/// made go too. The struct can't be used afterwards.
/// @param {Struct.TiledMap} map
function tiled_free(map) {
    if (map == undefined) return;
    if (map.freed) return;
    map.freed = true;
    __tiled_unplace(map);
    var i;
    for (i = 0; i < array_length(map.layers); i++) __tiled_layer_drop(map.layers[i]);
    for (i = 0; i < array_length(map.__images); i++) __tiled_image_release(map.__images[i]);
    map.__images = [];
}

/// A map that `tiled_load` made. Read its fields, and change them through the functions.
function TiledMap() constructor {
    file = "";                 // where it was loaded from
    folder = "";
    class_name = "";           // its class in Tiled
    orientation = "orthogonal"; // or "isometric", "staggered", "hexagonal", "oblique"
    width = 0;                 // in tiles, as Tiled saved it
    height = 0;
    tile_width = 0;            // of the grid, in pixels
    tile_height = 0;
    infinite = false;          // true: tiles may lie anywhere, also at negative places
    pixel_x = 0;               // the rectangle the tiles are in, in pixels. An infinite map starts where its tiles start
    pixel_y = 0;
    pixel_width = 0;
    pixel_height = 0;
    background = c_black;      // its background colour, and how much of it is seen: 0 when none is set
    background_alpha = 0;
    draw_background = true;    // whether `tiled_draw` fills the view with it
    parallax_x = 0;            // the point where all layers lie as if there was no parallax
    parallax_y = 0;
    time = undefined;          // milliseconds for the animated tiles. undefined: the game's clock
    properties = {};           // its custom properties
    layers = [];               // all layers from back to front, also those in groups (see `parent`)
    tilesets = [];
    objects = [];              // all objects of all layers
    freed = false;
    __render = "right-down";
    __side = 0;
    __stagger_x = false;
    __even = false;
    __skew_x = 0;
    __skew_y = 0;
    __origin = 0;
    __images = [];
    __options = {};
    __tiles = [];
    __stamps = array_create(16, undefined);
    __anims = [];
    __anim_time = -1;
    __placed = undefined;
    __watch = undefined;
    __shape = undefined;
    __by_id = {};
    __over = undefined;
    __wait = undefined;
}

/// A layer of a map. `kind` says what it holds.
function TiledLayer() constructor {
    map = undefined;           // the map it belongs to
    parent = undefined;        // the group it is in, or undefined
    layer_id = 0;              // its number in Tiled
    name = "";
    class_name = "";
    kind = "tiles";            // or "objects", "image", "group"
    shown = true;              // hidden layers can be collided with, but aren't drawn
    opacity = 1;
    offset_x = 0;
    offset_y = 0;
    parallax_x = 1;
    parallax_y = 1;
    tint = c_white;
    blend = "normal";          // "add", "multiply", "screen" and "exclusion" are drawn, others as "normal"
    properties = {};
    objects = [];              // of an object layer, in the order in which they are drawn
    image = undefined;         // of an image layer
    repeat_x = false;
    repeat_y = false;
    __tint_alpha = 1;
    __rows = [];
    __by = 0;
    __pieces = undefined;
    __big = undefined;
    __topdown = true;
    __fine = false;
}

/// An object of an object layer.
function TiledObject() constructor {
    map = undefined;
    layer = undefined;         // the layer it is in
    object_id = 0;             // its number in Tiled
    name = "";
    class_name = "";
    shape = "rectangle";       // or "point", "ellipse", "capsule", "polygon", "polyline", "tile", "text"
    x = 0;                     // where it is on the map in pixels, layer offset not counted
    y = 0;
    width = 0;
    height = 0;
    angle = 0;                 // in degrees, clockwise as in Tiled. GameMaker's image_angle is the negative
    opacity = 1;
    shown = true;
    gid = 0;                   // of a tile object: its tile, for `tiled_tile_info`
    points = [];               // its outline: [x, y, x, y, ...] on the map, turned already. A point has none
    text = undefined;          // of a text object: { text, size, colour, alpha, wrap, halign, valign, font, bold, italic }
    template = "";             // the template it was made from
    properties = {};           // with those of its template and tile
    instance = noone;          // the instance `tiled_spawn` made for it. The map doesn't draw it any more then
    __order = 0;
}

/// @ignore
function __tiled_build(root, file, options) {
    if (!is_array(root[$ "layers"]) || is_undefined(root[$ "tilewidth"])) {
        __tiled_fail(file + " is not a map");
        return undefined;
    }
    var map = new TiledMap(), i, c, sets = __tiled_arr(root, "tilesets"), first, tw, th;
    map.file = file;
    map.folder = __tiled_folder(file);
    map.__options = options;
    map.class_name = __tiled_str(root, "class");
    map.orientation = __tiled_str(root, "orientation", "orthogonal");
    map.width = __tiled_num(root, "width");
    map.height = __tiled_num(root, "height");
    map.tile_width = __tiled_num(root, "tilewidth");
    map.tile_height = __tiled_num(root, "tileheight");
    map.infinite = __tiled_num(root, "infinite") != 0;
    map.parallax_x = __tiled_num(root, "parallaxoriginx");
    map.parallax_y = __tiled_num(root, "parallaxoriginy");
    map.__render = __tiled_str(root, "renderorder", "right-down");
    map.properties = __tiled_properties(root[$ "properties"], map.folder);
    c = __tiled_colour(root[$ "backgroundcolor"]);
    if (c != undefined) {
        map.background = c[0];
        map.background_alpha = c[1];
    }
    tw = map.tile_width;
    th = map.tile_height;
    if (tw < 1 || th < 1 || tw > 65536 || th > 65536 || map.width < 0 || map.height < 0) {
        __tiled_fail(file + " has no usable tile size");
        return undefined;
    }
    switch (map.orientation) {
        case "orthogonal": break;
        case "isometric": map.__origin = map.height * tw / 2; break;
        case "hexagonal": case "staggered":
            if (map.orientation == "hexagonal") map.__side = __tiled_num(root, "hexsidelength");
            map.__stagger_x = __tiled_str(root, "staggeraxis", "y") == "x";
            map.__even = __tiled_str(root, "staggerindex", "odd") == "even";
            break;
        case "oblique":
            map.__skew_x = __tiled_num(root, "skewx");
            map.__skew_y = __tiled_num(root, "skewy");
            break;
        default:
            __tiled_fail(file + ": maps of the kind \"" + map.orientation + "\" are not known");
            return undefined;
    }
    // tilesets: inside the map, or files of their own
    for (i = 0; i < array_length(sets); i++) {
        first = __tiled_num(sets[i], "firstgid", 1);
        if (__tiled_tileset(map, sets[i], first, map.folder) == undefined) {
            tiled_free(map);
            return undefined;
        }
    }
    if (__tiled_layers(map, __tiled_arr(root, "layers"), undefined)) {
        tiled_free(map);
        return undefined;
    }
    __tiled_bounds(map);
    __tiled_resolve_all(map);
    return map;
}

/// @ignore Adds a tileset to a map. `s` is what the map or template says about it.
function __tiled_tileset(map, s, first, folder) {
    var source = __tiled_str(s, "source"), t, i, c, list, tile, path, e, tw, th, k, frames;
    if (source != "") {
        path = __tiled_path(folder, source);
        t = __tiled_document(path);
        if (t == undefined) return undefined;
        if (is_undefined(t[$ "tilewidth"]) || is_array(t[$ "layers"])) {
            __tiled_fail(path + " is not a tileset");
            return undefined;
        }
        s = t;
        folder = __tiled_folder(path);
        source = path;
    }
    var set = {
        name: __tiled_str(s, "name"), class_name: __tiled_str(s, "class"), file: source, first_gid: first, last_gid: first,
        tile_width: __tiled_num(s, "tilewidth"), tile_height: __tiled_num(s, "tileheight"),
        columns: __tiled_num(s, "columns"), tile_count: __tiled_num(s, "tilecount"),
        properties: __tiled_properties(s[$ "properties"], folder), image: undefined, tiles: {},
        __spacing: __tiled_num(s, "spacing"), __margin: __tiled_num(s, "margin"), __x: 0, __y: 0,
        __align: __tiled_str(s, "objectalignment", "unspecified"), __grid: __tiled_str(s, "tilerendersize", "tile") == "grid",
        __fit: __tiled_str(s, "fillmode", "stretch") == "preserve-aspect-fit", __late: false
    };
    t = s[$ "tileoffset"];
    if (is_struct(t)) {
        set.__x = __tiled_num(t, "x");
        set.__y = __tiled_num(t, "y");
    }
    tw = max(1, set.tile_width);
    th = max(1, set.tile_height);
    if (__tiled_str(s, "image") != "" || __tiled_str(s, "imagedata") != "") {
        set.image = __tiled_image(map, s, folder);
        // old files leave out how many tiles there are: the picture says it, in browsers once it has arrived
        set.__late = set.columns < 1 || set.tile_count < 1;
        if (set.__late && set.image.width > 1) __tiled_count(set);
    }
    set.last_gid = set.__late ? first + 65535 : first + max(1, set.tile_count) - 1;
    list = __tiled_arr(s, "tiles");
    for (i = 0; i < array_length(list); i++) {
        t = list[i];
        k = __tiled_num(t, "id");
        c = __tiled_str(t, "type");
        if (c == "") c = __tiled_str(t, "class");
        tile = { tile_id: k, class_name: c, properties: __tiled_properties(t[$ "properties"], folder), shapes: [], frames: undefined, image: undefined, __at: undefined };
        if (__tiled_str(t, "image") != "" || __tiled_str(t, "imagedata") != "") {
            tile.image = __tiled_image(map, t, folder);
            tile.__at = [__tiled_num(t, "x"), __tiled_num(t, "y"), __tiled_num(t, "width", tile.image.width), __tiled_num(t, "height", tile.image.height)];
        }
        frames = __tiled_arr(t, "animation");
        if (array_length(frames) > 0) {
            tile.frames = [];
            e = 0;
            for (c = 0; c < array_length(frames); c++) {
                e += max(0, __tiled_num(frames[c], "duration"));
                array_push(tile.frames, { tile_id: __tiled_num(frames[c], "tileid"), until_time: e });
            }
            if (e <= 0) tile.frames = undefined;
        }
        c = t[$ "objectgroup"];
        if (is_struct(c)) {
            c = __tiled_arr(c, "objects");
            for (e = 0; e < array_length(c); e++) array_push(tile.shapes, __tiled_object(undefined, undefined, c[e], folder));
        }
        set.tiles[$ string(k)] = tile;
        set.last_gid = max(set.last_gid, first + k);
    }
    array_push(map.tilesets, set);
    array_sort(map.tilesets, function(a, b) { return a.first_gid - b.first_gid; });
    return set;
}

/// @ignore Counts the tiles of a tileset from the size of its picture.
function __tiled_count(set) {
    set.__late = false;
    set.columns = max(1, floor((set.image.width - set.__margin * 2 + set.__spacing) / (max(1, set.tile_width) + set.__spacing)));
    set.tile_count = set.columns * max(1, floor((set.image.height - set.__margin * 2 + set.__spacing) / (max(1, set.tile_height) + set.__spacing)));
    set.last_gid = set.first_gid + set.tile_count - 1;
}

/// @ignore Reads a list of layers and puts them behind the others. True when something is wrong.
function __tiled_layers(map, list, parent) {
    var i, j, s, l, c, o, chunks, k, cells, w, h;
    for (i = 0; i < array_length(list); i++) {
        s = list[i];
        if (!is_struct(s)) continue;
        l = new TiledLayer();
        l.map = map;
        l.parent = parent;
        l.layer_id = __tiled_num(s, "id");
        l.name = __tiled_str(s, "name");
        l.class_name = __tiled_str(s, "class");
        l.shown = __tiled_num(s, "visible", 1) != 0;
        l.opacity = __tiled_num(s, "opacity", 1);
        l.offset_x = __tiled_num(s, "offsetx");
        l.offset_y = __tiled_num(s, "offsety");
        l.parallax_x = __tiled_num(s, "parallaxx", 1);
        l.parallax_y = __tiled_num(s, "parallaxy", 1);
        l.blend = __tiled_str(s, "mode", "normal");
        l.properties = __tiled_properties(s[$ "properties"], map.folder);
        c = __tiled_colour(s[$ "tintcolor"]);
        if (c != undefined) {
            l.tint = c[0];
            l.__tint_alpha = c[1];
        }
        array_push(map.layers, l);
        switch (__tiled_str(s, "type")) {
            case "tilelayer":
                chunks = s[$ "chunks"];
                if (is_array(chunks)) {
                    for (j = 0; j < array_length(chunks); j++) {
                        k = chunks[j];
                        w = __tiled_num(k, "width");
                        h = __tiled_num(k, "height");
                        if (w < 1 || h < 1 || w * h > 16777216) continue;
                        cells = __tiled_layer_cells(map, k[$ "data"], s, w * h, l.name);
                        if (cells == undefined) return true;
                        __tiled_put(l, __tiled_num(k, "x"), __tiled_num(k, "y"), w, h, cells);
                    }
                }
                else {
                    w = __tiled_num(s, "width", map.width);
                    h = __tiled_num(s, "height", map.height);
                    if (w < 1 || h < 1) break;
                    if (w * h > 67108864) {
                        __tiled_fail("the layer \"" + l.name + "\" is too large");
                        return true;
                    }
                    cells = __tiled_layer_cells(map, s[$ "data"], s, w * h, l.name);
                    if (cells == undefined) return true;
                    __tiled_put(l, 0, 0, w, h, cells);
                }
                break;
            case "objectgroup":
                l.kind = "objects";
                l.__topdown = __tiled_str(s, "draworder", "topdown") != "index";
                c = __tiled_arr(s, "objects");
                for (j = 0; j < array_length(c); j++) {
                    o = __tiled_object(map, l, c[j], map.folder);
                    if (o == undefined) return true;
                    array_push(l.objects, o);
                    array_push(map.objects, o);
                }
                __tiled_objects_sort(l);
                break;
            case "imagelayer":
                l.kind = "image";
                l.offset_x += __tiled_num(s, "x");
                l.offset_y += __tiled_num(s, "y");
                l.repeat_x = __tiled_num(s, "repeatx") != 0;
                l.repeat_y = __tiled_num(s, "repeaty") != 0;
                if (__tiled_str(s, "image") != "" || __tiled_str(s, "imagedata") != "") l.image = __tiled_image(map, s, map.folder);
                break;
            case "group":
                l.kind = "group";
                if (__tiled_layers(map, __tiled_arr(s, "layers"), l)) return true;
                break;
        }
    }
    return false;
}

/// @ignore
function __tiled_layer_cells(map, data, s, count, name) {
    var pack = __tiled_str(s, "compression"), f = map.__options[$ "unzstd"], b, r, out, i;
    if (pack == "zstd" && f != undefined && is_string(data)) {
        b = __tiled_base64(data);
        if (b < 0) return undefined;
        r = f(b, count * 4);
        buffer_delete(b);
        if (!is_numeric(r)) r = -1;
        if (r < 0) {
            __tiled_fail("the layer \"" + name + "\": unzstd gave nothing back");
            return undefined;
        }
        out = array_create(count, 0);
        buffer_seek(r, buffer_seek_start, 0);
        for (i = 0; i < count; i++) out[i] = buffer_read(r, buffer_u32);
        buffer_delete(r);
        return out;
    }
    return __tiled_cells(data, __tiled_str(s, "encoding"), pack, count, "the layer \"" + name + "\"");
}

/// @ignore Tiled draws objects from top to bottom, or in the order of its list.
function __tiled_objects_sort(l) {
    if (!l.__topdown) return;
    var i, n = array_length(l.objects);
    for (i = 0; i < n; i++) l.objects[i].__order = i;
    array_sort(l.objects, function(a, b) {
        if (a.y < b.y) return -1;
        if (a.y > b.y) return 1;
        return a.__order - b.__order;
    });
}

/// @ignore Reads one object. Without a map: a shape of a tile.
function __tiled_object(map, l, s, folder) {
    var o = new TiledObject(), base, from, set, i, c, t, list, first, props = {}, gid = __tiled_num(s, "gid");
    o.map = map;
    o.layer = l;
    o.object_id = __tiled_num(s, "id");
    from = __tiled_str(s, "template");
    if (from != "" && map != undefined) {
        from = __tiled_path(folder, from);
        o.template = from;
        t = __tiled_document(from);
        if (t == undefined) return undefined;
        base = t[$ "object"];
        if (!is_struct(base)) {
            __tiled_fail(from + " is not a template");
            return undefined;
        }
        props = __tiled_properties(base[$ "properties"], __tiled_folder(from));
        if (gid == 0 && !is_undefined(base[$ "gid"])) {
            // its tile counts in the template's own tileset: look for that one in the map, or add it
            gid = __tiled_num(base, "gid");
            t = t[$ "tileset"];
            if (is_struct(t)) {
                c = __tiled_path(__tiled_folder(from), __tiled_str(t, "source"));
                set = undefined;
                first = 1;
                for (i = 0; i < array_length(map.tilesets); i++) {
                    if (map.tilesets[i].file == c) set = map.tilesets[i];
                    first = max(first, map.tilesets[i].last_gid + 1);
                }
                if (set == undefined) set = __tiled_tileset(map, t, first, __tiled_folder(from));
                if (set == undefined) return undefined;
                gid = gid - __tiled_num(t, "firstgid", 1) + set.first_gid;
            }
        }
        // what the object says itself comes before the template
        list = struct_get_names(base);
        for (i = 0; i < array_length(list); i++) if (is_undefined(s[$ list[i]]) && list[i] != "id" && list[i] != "properties") s[$ list[i]] = base[$ list[i]];
    }
    c = __tiled_properties(s[$ "properties"], folder);
    list = struct_get_names(c);
    for (i = 0; i < array_length(list); i++) props[$ list[i]] = c[$ list[i]];
    o.name = __tiled_str(s, "name");
    o.class_name = __tiled_str(s, "type");
    if (o.class_name == "") o.class_name = __tiled_str(s, "class");
    o.width = __tiled_num(s, "width");
    o.height = __tiled_num(s, "height");
    o.angle = __tiled_num(s, "rotation");
    o.opacity = __tiled_num(s, "opacity", 1);
    o.shown = __tiled_num(s, "visible", 1) != 0;
    o.gid = gid;
    if (gid > 0) {
        o.shape = "tile";
        // it takes the class and the properties of its tile
        t = map == undefined ? undefined : tiled_tile_info(map, gid);
        if (t != undefined) {
            if (o.class_name == "") o.class_name = t.class_name;
            list = struct_get_names(t.properties);
            for (i = 0; i < array_length(list); i++) if (is_undefined(props[$ list[i]])) props[$ list[i]] = t.properties[$ list[i]];
            if (is_undefined(s[$ "width"])) o.width = t.width;
            if (is_undefined(s[$ "height"])) o.height = t.height;
        }
    }
    o.properties = props;
    var raw = undefined;
    if (__tiled_num(s, "ellipse") != 0) o.shape = "ellipse";
    else if (__tiled_num(s, "capsule") != 0) o.shape = "capsule";
    else if (__tiled_num(s, "point") != 0) o.shape = "point";
    else if (is_array(s[$ "polygon"])) { o.shape = "polygon"; raw = s[$ "polygon"]; }
    else if (is_array(s[$ "polyline"])) { o.shape = "polyline"; raw = s[$ "polyline"]; }
    else if (is_struct(s[$ "text"])) {
        t = s[$ "text"];
        o.shape = "text";
        c = __tiled_colour(__tiled_str(t, "color", "#000000"));
        if (c == undefined) c = [c_black, 1];
        o.text = {
            text: __tiled_str(t, "text"), size: __tiled_num(t, "pixelsize", 16), colour: c[0], alpha: c[1],
            wrap: __tiled_num(t, "wrap") != 0, halign: __tiled_str(t, "halign", "left"), valign: __tiled_str(t, "valign", "top"),
            font: __tiled_str(t, "fontfamily", "sans-serif"), bold: __tiled_num(t, "bold") != 0, italic: __tiled_num(t, "italic") != 0
        };
    }
    __tiled_object_shape(map, o, __tiled_num(s, "x"), __tiled_num(s, "y"), raw);
    return o;
}

/// @ignore Works out the place and the outline of an object.
function __tiled_object_shape(map, o, x, y, raw) {
    var p = [], i, n, a, w = o.width, h = o.height, r, ox = x, oy = y, c, s, px, py;
    switch (o.shape) {
        case "point": break;
        case "ellipse":
            n = 24;
            for (i = 0; i < n; i++) {
                a = i * 2 * pi / n;
                array_push(p, w / 2 + cos(a) * w / 2, h / 2 + sin(a) * h / 2);
            }
            break;
        case "capsule":
            // half a circle at each of its short ends
            r = min(w, h) / 2;
            for (i = 0; i <= 12; i++) {
                a = i * pi / 12;
                if (w >= h) array_push(p, w - r + sin(a) * r, r - cos(a) * r);
                else array_push(p, r + cos(a) * r, h - r + sin(a) * r);
            }
            for (i = 0; i <= 12; i++) {
                a = i * pi / 12;
                if (w >= h) array_push(p, r - sin(a) * r, r + cos(a) * r);
                else array_push(p, r - cos(a) * r, r - sin(a) * r);
            }
            break;
        case "polygon": case "polyline":
            for (i = 0; i < array_length(raw); i++) array_push(p, __tiled_num(raw[i], "x"), __tiled_num(raw[i], "y"));
            break;
        default: p = [0, 0, w, 0, w, h, 0, h];
    }
    if (map != undefined) {
        c = __tiled_object_point(map, x, y);
        ox = c[0];
        oy = c[1];
        if (o.shape == "tile") {
            // the picture stands upright whatever the map is, and hangs on the point the tileset names
            c = __tiled_align(map, o);
            px = -w * c[0];
            py = h - h * c[1];
            if ((floor(o.gid / __TILED_FLAGS) div 2) mod 2 == 1) {
                // a quarter turn: the picture lies on its side, its bottom left corner stays
                r = w;
                w = h;
                h = r;
            }
            p = [px, py - h, px + w, py - h, px + w, py, px, py];
        }
        else if (map.orientation == "isometric" || map.orientation == "oblique") {
            for (i = 0; i < array_length(p); i += 2) {
                c = __tiled_object_point(map, x + p[i], y + p[i + 1]);
                p[i] = c[0] - ox;
                p[i + 1] = c[1] - oy;
            }
        }
    }
    o.x = ox;
    o.y = oy;
    c = 1;
    s = 0;
    if (o.angle != 0) {
        c = dcos(o.angle);
        s = dsin(o.angle);
    }
    for (i = 0; i < array_length(p); i += 2) {
        px = p[i];
        py = p[i + 1];
        p[i] = ox + px * c - py * s;
        p[i + 1] = oy + px * s + py * c;
    }
    o.points = p;
}

/// @ignore Objects of isometric maps have their places along the slanted axes, measured in tile heights.
function __tiled_object_point(map, x, y) {
    if (map.orientation == "isometric") {
        x /= map.tile_height;
        y /= map.tile_height;
        return [(x - y) * map.tile_width / 2 + map.__origin, (x + y) * map.tile_height / 2];
    }
    if (map.orientation == "oblique") return [x + y / map.tile_height * map.__skew_x, y + x / map.tile_width * map.__skew_y];
    return [x, y];
}

/// @ignore The point of a tile object's picture that lies on its place, 0 to 1.
function __tiled_align(map, o) {
    var set = __tiled_set_of(map, o.gid mod __TILED_FLAGS), a = set == undefined ? "unspecified" : set.__align;
    if (a == "unspecified") a = map.orientation == "isometric" ? "bottom" : "bottomleft";
    switch (a) {
        case "topleft": return [0, 0];
        case "top": return [0.5, 0];
        case "topright": return [1, 0];
        case "left": return [0, 0.5];
        case "center": return [0.5, 0.5];
        case "right": return [1, 0.5];
        case "bottom": return [0.5, 1];
        case "bottomright": return [1, 1];
    }
    return [0, 1];
}

/// @ignore Properties that name an object get the object itself.
function __tiled_resolve_all(map) {
    var i, by = map.__by_id;
    for (i = 0; i < array_length(map.objects); i++) by[$ string(map.objects[i].object_id)] = map.objects[i];
    __tiled_resolve(map.properties, by);
    for (i = 0; i < array_length(map.layers); i++) __tiled_resolve(map.layers[i].properties, by);
    for (i = 0; i < array_length(map.objects); i++) __tiled_resolve(map.objects[i].properties, by);
}

/// @ignore
function __tiled_resolve(v, by) {
    var i, f, names;
    if (is_array(v)) {
        for (i = 0; i < array_length(v); i++) {
            f = v[i];
            if (is_struct(f) || is_array(f)) v[@ i] = __tiled_resolved(f, by);
        }
        return;
    }
    names = struct_get_names(v);
    for (i = 0; i < array_length(names); i++) {
        f = v[$ names[i]];
        if (is_struct(f) || is_array(f)) v[$ names[i]] = __tiled_resolved(f, by);
    }
}

/// @ignore
function __tiled_resolved(f, by) {
    if (is_struct(f)) {
        if (is_instanceof(f, TiledObject)) return f;
        var n = f[$ "__tiled_ref"];
        if (!is_undefined(n)) return by[$ string(n)];
    }
    __tiled_resolve(f, by);
    return f;
}

// ---- cells ------------------------------------------------------------------------------------------

/// @ignore Writes a rectangle of cells into a layer's blocks of 32 x 32.
function __tiled_put(l, x0, y0, w, h, cells) {
    var _y, _x, i = 0, g, block = undefined, by, bx, last, cx, cy, base;
    for (_y = 0; _y < h; _y++) {
        cy = y0 + _y;
        by = floor(cy / __TILED_BLOCK);
        base = (cy - by * __TILED_BLOCK) * __TILED_BLOCK;
        last = undefined;
        for (_x = 0; _x < w; _x++) {
            g = cells[i];
            i++;
            if (g == 0) continue;
            cx = x0 + _x;
            bx = floor(cx / __TILED_BLOCK);
            if (bx != last) {
                block = __tiled_block(l, bx, by, true);
                last = bx;
            }
            block[@ base + cx - bx * __TILED_BLOCK] = g;
        }
    }
}

/// @ignore The block at a place in blocks: an array of 1024 numbers, or undefined. `make`: there is one afterwards.
function __tiled_block(l, bx, by, make) {
    var row, k;
    if (array_length(l.__rows) == 0) {
        if (!make) return undefined;
        l.__by = by;
        array_push(l.__rows, undefined);
    }
    if (by < l.__by) {
        if (!make) return undefined;
        repeat (l.__by - by) array_insert(l.__rows, 0, undefined);
        l.__by = by;
    }
    k = by - l.__by;
    if (k >= array_length(l.__rows)) {
        if (!make) return undefined;
        while (array_length(l.__rows) <= k) array_push(l.__rows, undefined);
    }
    row = l.__rows[k];
    if (row == undefined) {
        if (!make) return undefined;
        row = { from: bx, list: [], built: [] };
        l.__rows[k] = row;
    }
    if (bx < row.from) {
        if (!make) return undefined;
        repeat (row.from - bx) {
            array_insert(row.list, 0, undefined);
            if (array_length(row.built) > 0) array_insert(row.built, 0, 0);
        }
        row.from = bx;
    }
    k = bx - row.from;
    if (k >= array_length(row.list)) {
        if (!make) return undefined;
        while (array_length(row.list) <= k) array_push(row.list, undefined);
    }
    if (row.list[k] == undefined) {
        if (!make) return undefined;
        row.list[k] = array_create(__TILED_BLOCK * __TILED_BLOCK, 0);
    }
    return row.list[k];
}

/// @ignore The rectangle of cells that holds all tiles of a layer: [x0, y0, x1, y1], the last ones not included.
function __tiled_extent(l) {
    var x0 = infinity, y0 = infinity, x1 = -infinity, y1 = -infinity, i, j, k, row, _x, _y, b;
    for (i = 0; i < array_length(l.__rows); i++) {
        row = l.__rows[i];
        if (row == undefined) continue;
        for (j = 0; j < array_length(row.list); j++) {
            b = row.list[j];
            if (b == undefined) continue;
            _x = (row.from + j) * __TILED_BLOCK;
            _y = (l.__by + i) * __TILED_BLOCK;
            for (k = 0; k < __TILED_BLOCK * __TILED_BLOCK; k++) if (b[k] != 0) {
                x0 = min(x0, _x + k mod __TILED_BLOCK);
                y0 = min(y0, _y + k div __TILED_BLOCK);
                x1 = max(x1, _x + k mod __TILED_BLOCK + 1);
                y1 = max(y1, _y + k div __TILED_BLOCK + 1);
            }
        }
    }
    if (x0 > x1) return [0, 0, 0, 0];
    return [x0, y0, x1, y1];
}

/// @ignore The rectangle in pixels of a rectangle of cells.
function __tiled_cells_box(map, x0, y0, x1, y1) {
    var tw = map.tile_width, th = map.tile_height, a, b, c, step;
    switch (map.orientation) {
        case "orthogonal": return [x0 * tw, y0 * th, x1 * tw, y1 * th];
        case "isometric": return [(x0 - y1) * tw / 2 + map.__origin, (x0 + y0) * th / 2, (x1 - y0) * tw / 2 + map.__origin, (x1 + y1) * th / 2];
        case "oblique":
            a = map.__skew_x;
            b = map.__skew_y;
            return [x0 * tw + min(y0 * a, y1 * a), y0 * th + min(x0 * b, x1 * b), x1 * tw + max(y0 * a, y1 * a), y1 * th + max(x0 * b, x1 * b)];
    }
    // the staggered rows or columns hang half a tile further
    a = __tiled_cell_corner(map, x0, y0);
    b = __tiled_cell_corner(map, x1 - 1, y1 - 1);
    if (map.__stagger_x) {
        c = __tiled_cell_corner(map, x0 + 1, y0);
        step = x1 - x0 > 1;
        return [a[0], step ? min(a[1], c[1]) : a[1], b[0] + tw, y1 * th + (step || a[1] > y0 * th ? th / 2 : 0)];
    }
    c = __tiled_cell_corner(map, x0, y0 + 1);
    step = y1 - y0 > 1;
    return [step ? min(a[0], c[0]) : a[0], a[1], x1 * tw + (step || a[0] > x0 * tw ? tw / 2 : 0), b[1] + th];
}

/// @ignore Where the box of a cell starts.
function __tiled_cell_corner(map, x, y) {
    var tw = map.tile_width, th = map.tile_height, odd;
    switch (map.orientation) {
        case "orthogonal": return [x * tw, y * th];
        case "isometric": return [(x - y - 1) * tw / 2 + map.__origin, (x + y) * th / 2];
        case "oblique": return [x * tw + y * map.__skew_x, y * th + x * map.__skew_y];
    }
    if (map.__stagger_x) {
        odd = x - floor(x / 2) * 2 == 1;
        return [x * ((tw - map.__side) / 2 + map.__side), y * th + (odd != map.__even ? th / 2 : 0)];
    }
    odd = y - floor(y / 2) * 2 == 1;
    return [x * tw + (odd != map.__even ? tw / 2 : 0), y * ((th - map.__side) / 2 + map.__side)];
}

/// @ignore
function __tiled_bounds(map) {
    var r = undefined, i, e, l, b;
    if (!map.infinite) r = __tiled_cells_box(map, 0, 0, map.width, map.height);
    else for (i = 0; i < array_length(map.layers); i++) {
        l = map.layers[i];
        if (l.kind != "tiles") continue;
        e = __tiled_extent(l);
        if (e[2] <= e[0]) continue;
        b = __tiled_cells_box(map, e[0], e[1], e[2], e[3]);
        r = r == undefined ? b : [min(r[0], b[0]), min(r[1], b[1]), max(r[2], b[2]), max(r[3], b[3])];
    }
    if (r == undefined) r = [0, 0, 0, 0];
    map.pixel_x = r[0];
    map.pixel_y = r[1];
    map.pixel_width = r[2] - r[0];
    map.pixel_height = r[3] - r[1];
}

// ---- finding things ---------------------------------------------------------------------------------

/// @func tiled_layer(map, which)
/// @desc Finds a layer.
/// @param {Struct.TiledMap} map
/// @param {String|Real|Struct.TiledLayer} which its name, its name with its groups ("Cave/Walls"), or its number in Tiled
/// @returns {Struct.TiledLayer} or undefined
function tiled_layer(map, which) {
    if (is_struct(which)) return which;
    var i, l, path;
    for (i = 0; i < array_length(map.layers); i++) {
        l = map.layers[i];
        if (is_string(which)) {
            if (l.name == which) return l;
        }
        else if (l.layer_id == which) return l;
    }
    if (!is_string(which)) return undefined;
    if (string_pos("/", which) > 0) for (i = 0; i < array_length(map.layers); i++) {
        l = map.layers[i];
        path = l.name;
        while (l.parent != undefined) {
            l = l.parent;
            path = l.name + "/" + path;
        }
        if (path == which) return map.layers[i];
    }
    return undefined;
}

/// @func tiled_object(map, which)
/// @desc Finds an object: the first one with this name, or the one with this number in Tiled.
/// @param {Struct.TiledMap} map
/// @param {String|Real} which
/// @returns {Struct.TiledObject} or undefined
function tiled_object(map, which) {
    if (!is_string(which)) return map.__by_id[$ string(which)];
    for (var i = 0; i < array_length(map.objects); i++) if (map.objects[i].name == which) return map.objects[i];
    return undefined;
}

/// @func tiled_objects(map, [class_name], [which])
/// @desc All objects of a class, or of a layer, or both.
/// @param {Struct.TiledMap} map
/// @param {String} [class_name] undefined or "": every class
/// @param {String|Real|Struct.TiledLayer} [which] a layer. undefined: every layer. A group: all layers in it
/// @returns {Array<Struct.TiledObject>}
function tiled_objects(map, class_name = undefined, which = undefined) {
    var out = [], i, o, l, inside;
    if (class_name == "") class_name = undefined;
    if (which != undefined) {
        which = tiled_layer(map, which);
        if (which == undefined) return out;
    }
    for (i = 0; i < array_length(map.objects); i++) {
        o = map.objects[i];
        if (class_name != undefined && o.class_name != class_name) continue;
        inside = which == undefined;
        l = o.layer;
        while (l != undefined && !inside) {
            if (l.layer_id == which.layer_id) inside = true;
            l = l.parent;
        }
        if (inside) array_push(out, o);
    }
    return out;
}

/// @func tiled_object_at(map, x, y, [class_name])
/// @desc The topmost object whose shape holds a point of the map. Layer offsets count, parallax doesn't.
/// @param {Struct.TiledMap} map
/// @param {Real} x
/// @param {Real} y
/// @param {String} [class_name] only objects of this class
/// @returns {Struct.TiledObject} or undefined
function tiled_object_at(map, x, y, class_name = undefined) {
    var i, j, l, o, s;
    if (class_name == "") class_name = undefined;
    for (i = array_length(map.layers) - 1; i >= 0; i--) {
        l = map.layers[i];
        if (l.kind != "objects") continue;
        s = __tiled_offset(l);
        for (j = array_length(l.objects) - 1; j >= 0; j--) {
            o = l.objects[j];
            if (class_name != undefined && o.class_name != class_name) continue;
            if (tiled_object_holds(o, x - s[0], y - s[1])) return o;
        }
    }
    return undefined;
}

/// @func tiled_object_holds(object, x, y)
/// @desc Whether a point lies in an object's shape. Points and open lines hold nothing. Layer offsets don't count.
/// @param {Struct.TiledObject} object
/// @param {Real} x
/// @param {Real} y
/// @returns {Bool}
function tiled_object_holds(object, x, y) {
    if (object.shape == "point" || object.shape == "polyline") return false;
    return __tiled_poly_holds(object.points, x, y);
}

/// @ignore Whether a point is in a closed outline.
function __tiled_poly_holds(p, x, y) {
    var n = array_length(p), i, j = n - 2, r = false, a, b;
    for (i = 0; i < n; i += 2) {
        a = p[i + 1];
        b = p[j + 1];
        // tolerance-free comparisons: GameMaker takes numbers less than 0.00001 apart for equal
        if ((sign(a - y) > 0) != (sign(b - y) > 0)) {
            if (x < (p[j] - p[i]) * (y - a) / (b - a) + p[i]) r = !r;
        }
        j = i;
    }
    return r;
}

/// @func tiled_property(thing, name, [normal])
/// @desc A custom property. Numbers, booleans and text come as such, a colour as a GameMaker colour, a file as its path, an object as
/// its TiledObject, a class as a struct and a list as an array.
/// @param {Struct} thing a map, layer, object, tileset, or what `tiled_tile_info` gives
/// @param {String} name
/// @param {Any} [normal] what comes back when it isn't there. Without it: undefined
/// @returns {Any}
function tiled_property(thing, name, normal = undefined) {
    if (thing == undefined) return normal;
    var v = __tiled_get(thing.properties, name);
    return is_undefined(v) ? normal : v;
}

// ---- tiles --------------------------------------------------------------------------------------------

/// @ignore The tileset a tile number belongs to.
function __tiled_set_of(map, id_number) {
    var i, s;
    for (i = array_length(map.tilesets) - 1; i >= 0; i--) {
        s = map.tilesets[i];
        if (id_number >= s.first_gid) return s;
    }
    return undefined;
}

/// @ignore Everything about a tile without its flips, kept for the next time.
function __tiled_tile(map, g) {
    if (g < array_length(map.__tiles)) {
        if (map.__tiles[g] != 0) return map.__tiles[g];
    }
    var set = __tiled_set_of(map, g), k, more, r = undefined, _x = 0, _y = 0, w, h, image, a;
    if (set == undefined || g < 1) return undefined;
    if (g > set.last_gid) return undefined;
    k = g - set.first_gid;
    more = set.tiles[$ string(k)];
    w = set.tile_width;
    h = set.tile_height;
    image = set.image;
    if (image != undefined) {
        _x = set.__margin + (k mod set.columns) * (w + set.__spacing);
        _y = set.__margin + (k div set.columns) * (h + set.__spacing);
    }
    r = { tileset: set, tile_id: k, gid: g, width: w, height: h, class_name: "", properties: {}, shapes: [], animated: false, __image: image, __x: _x, __y: _y, __anim: undefined };
    if (more != undefined) {
        r.class_name = more.class_name;
        r.properties = more.properties;
        r.shapes = more.shapes;
        if (more.image != undefined) {
            r.__image = more.image;
            r.__x = more.__at[0];
            r.__y = more.__at[1];
            r.width = more.__at[2];
            r.height = more.__at[3];
        }
        if (more.frames != undefined) {
            // frames that are pictures of their own can't share one drawing step with other tiles
            a = { frames: more.frames, total: more.frames[array_length(more.frames) - 1].until_time, at: 0, mixed: set.image == undefined, first: set.first_gid };
            r.animated = true;
            r.__anim = a;
            array_push(map.__anims, a);
            __tiled_frame(a, map.__anim_time);
        }
    }
    while (array_length(map.__tiles) <= g) array_push(map.__tiles, 0);
    map.__tiles[g] = r;
    return r;
}

/// @ignore Finds the frame that an animation shows at a time.
function __tiled_frame(a, time) {
    var t = time - floor(time / a.total) * a.total, i;
    for (i = 0; i < array_length(a.frames) - 1; i++) if (t < a.frames[i].until_time) break;
    a.at = i;
}

/// @func tiled_tile_info(map, gid)
/// @desc What is known about a tile number, with or without flips: { tileset, tile_id, gid, width, height, class_name, properties,
/// shapes, animated }. `shapes` are its collision shapes as TiledObjects, measured from its top left corner.
/// @param {Struct.TiledMap} map
/// @param {Real} gid as from `tiled_tile_get`
/// @returns {Struct} or undefined for an empty cell or a number that no tileset has
function tiled_tile_info(map, gid) {
    if (gid <= 0) return undefined;
    return __tiled_tile(map, gid mod __TILED_FLAGS);
}

/// @func tiled_tile_flips(gid)
/// @desc How a tile lies: { flip_x, flip_y, diagonal, turn_120 }. The diagonal swap comes first, then the flips. On hexagonal maps
/// `diagonal` is a turn of 60 degrees and `turn_120` one of 120.
/// @param {Real} gid
/// @returns {Struct}
function tiled_tile_flips(gid) {
    var f = floor(gid / __TILED_FLAGS);
    return { flip_x: f >= 8, flip_y: (f div 4) mod 2 == 1, diagonal: (f div 2) mod 2 == 1, turn_120: f mod 2 == 1 };
}

/// @func tiled_gid(map, tileset_name, tile_id, [flip_x], [flip_y], [diagonal])
/// @desc Makes a tile number for `tiled_tile_set`.
/// @param {Struct.TiledMap} map
/// @param {String|Real} tileset_name its name, or its place in `map.tilesets`
/// @param {Real} tile_id the tile's number in the tileset, as Tiled shows it
/// @param {Bool} [flip_x]
/// @param {Bool} [flip_y]
/// @param {Bool} [diagonal]
/// @returns {Real} 0 when there is no such tileset
function tiled_gid(map, tileset_name, tile_id, flip_x = false, flip_y = false, diagonal = false) {
    var s = undefined, i;
    if (is_string(tileset_name)) {
        for (i = 0; i < array_length(map.tilesets); i++) if (map.tilesets[i].name == tileset_name) { s = map.tilesets[i]; break; }
    }
    else if (tileset_name >= 0 && tileset_name < array_length(map.tilesets)) s = map.tilesets[tileset_name];
    if (s == undefined) return 0;
    return s.first_gid + tile_id + __TILED_FLAGS * ((flip_x ? 8 : 0) + (flip_y ? 4 : 0) + (diagonal ? 2 : 0));
}

/// @func tiled_tile_get(map, which, cell_x, cell_y)
/// @desc The tile number in a cell, flips included. 0: empty.
/// @param {Struct.TiledMap} map
/// @param {String|Real|Struct.TiledLayer} which the layer
/// @param {Real} cell_x whole numbers
/// @param {Real} cell_y
/// @returns {Real}
function tiled_tile_get(map, which, cell_x, cell_y) {
    var l = is_struct(which) ? which : tiled_layer(map, which), bx, by, k, row;
    if (l == undefined) return 0;
    bx = floor(cell_x / __TILED_BLOCK);
    by = floor(cell_y / __TILED_BLOCK);
    k = by - l.__by;
    if (k < 0 || k >= array_length(l.__rows)) return 0;
    row = l.__rows[k];
    if (row == undefined) return 0;
    k = bx - row.from;
    if (k < 0 || k >= array_length(row.list)) return 0;
    row = row.list[k];
    if (row == undefined) return 0;
    return row[(cell_y - by * __TILED_BLOCK) * __TILED_BLOCK + cell_x - bx * __TILED_BLOCK];
}

/// @func tiled_tile_set(map, which, cell_x, cell_y, gid)
/// @desc Puts a tile into a cell, also outside the map's size. Only the tiles around it are built again.
/// @param {Struct.TiledMap} map
/// @param {String|Real|Struct.TiledLayer} which the layer
/// @param {Real} cell_x whole numbers
/// @param {Real} cell_y
/// @param {Real} gid 0 empties the cell. See `tiled_gid`
/// @returns {Bool} false when there is no such tile layer
function tiled_tile_set(map, which, cell_x, cell_y, gid) {
    var l = tiled_layer(map, which), bx, by, b, k;
    if (l == undefined) return false;
    if (l.kind != "tiles") return false;
    cell_x = floor(cell_x);
    cell_y = floor(cell_y);
    bx = floor(cell_x / __TILED_BLOCK);
    by = floor(cell_y / __TILED_BLOCK);
    b = __tiled_block(l, bx, by, gid != 0);
    if (b == undefined) return true;
    k = (cell_y - by * __TILED_BLOCK) * __TILED_BLOCK + cell_x - bx * __TILED_BLOCK;
    if (b[k] == gid) return true;
    b[@ k] = gid;
    __tiled_touch(map, l, cell_x, cell_y, gid);
    return true;
}

/// @func tiled_tile_at(map, which, x, y)
/// @desc The tile number at a point of the map in pixels. The layer's offset counts, parallax doesn't.
/// @param {Struct.TiledMap} map
/// @param {String|Real|Struct.TiledLayer} which the layer
/// @param {Real} x
/// @param {Real} y
/// @returns {Real} 0: empty
function tiled_tile_at(map, which, x, y) {
    var l = tiled_layer(map, which), c;
    if (l == undefined) return 0;
    c = tiled_to_cell(map, x, y, l);
    return tiled_tile_get(map, l, c.x, c.y);
}

/// @func tiled_to_cell(map, x, y, [which])
/// @desc The cell at a point in pixels, for every kind of map.
/// @param {Struct.TiledMap} map
/// @param {Real} x
/// @param {Real} y
/// @param {String|Real|Struct.TiledLayer} [which] counts this layer's offset
/// @returns {Struct} { x, y } in whole numbers, also outside the map
function tiled_to_cell(map, x, y, which = undefined) {
    var tw = map.tile_width, th = map.tile_height, a, b, c, i, j, best, d, p, w, h, rx, ry;
    if (which != undefined) {
        which = tiled_layer(map, which);
        if (which != undefined) {
            a = __tiled_offset(which);
            x -= a[0];
            y -= a[1];
        }
    }
    switch (map.orientation) {
        case "orthogonal": return { x: floor(x / tw), y: floor(y / th) };
        case "isometric":
            a = (x - map.__origin) / tw;
            b = y / th;
            return { x: floor(b + a), y: floor(b - a) };
        case "oblique":
            d = tw * th - map.__skew_x * map.__skew_y;
            if (d == 0) return { x: 0, y: 0 };
            return { x: floor((x * th - y * map.__skew_x) / d), y: floor((y * tw - x * map.__skew_y) / d) };
    }
    // look at the cells around: the one whose outline holds the point, or else the nearest
    p = __tiled_cell_shape(map);
    w = map.__stagger_x ? (tw + map.__side) / 2 : tw;
    h = map.__stagger_x ? th : (th + map.__side) / 2;
    a = floor(x / w);
    b = floor(y / h);
    rx = a;
    ry = b;
    best = infinity;
    for (j = b - 1; j <= b + 1; j++) for (i = a - 1; i <= a + 1; i++) {
        c = __tiled_cell_corner(map, i, j);
        if (__tiled_poly_holds(p, x - c[0], y - c[1])) return { x: i, y: j };
        d = sqr(x - c[0] - tw / 2) + sqr(y - c[1] - th / 2);
        if (d < best) {
            best = d;
            rx = i;
            ry = j;
        }
    }
    return { x: rx, y: ry };
}

/// @func tiled_to_pixel(map, cell_x, cell_y, [which])
/// @desc The middle of a cell in pixels.
/// @param {Struct.TiledMap} map
/// @param {Real} cell_x
/// @param {Real} cell_y
/// @param {String|Real|Struct.TiledLayer} [which] counts this layer's offset
/// @returns {Struct} { x, y }
function tiled_to_pixel(map, cell_x, cell_y, which = undefined) {
    var c = __tiled_cell_corner(map, cell_x, cell_y), o = [0, 0];
    if (which != undefined) {
        which = tiled_layer(map, which);
        if (which != undefined) o = __tiled_offset(which);
    }
    // the skews are 0 on all maps but the oblique ones
    return { x: c[0] + (map.tile_width + map.__skew_x) / 2 + o[0], y: c[1] + (map.tile_height + map.__skew_y) / 2 + o[1] };
}

/// @ignore The outline of a cell, measured from the corner of its box.
function __tiled_cell_shape(map) {
    if (map.__shape != undefined) return map.__shape;
    var w = map.tile_width, h = map.tile_height, s = map.__side, a = map.__skew_x, b = map.__skew_y, p;
    switch (map.orientation) {
        case "orthogonal": p = [0, 0, w, 0, w, h, 0, h]; break;
        case "oblique": p = [0, 0, w, b, w + a, h + b, a, h]; break;
        default:
            if (s <= 0) p = [w / 2, 0, w, h / 2, w / 2, h, 0, h / 2];
            else if (map.__stagger_x) p = [(w - s) / 2, 0, (w + s) / 2, 0, w, h / 2, (w + s) / 2, h, (w - s) / 2, h, 0, h / 2];
            else p = [w / 2, 0, w, (h - s) / 2, w, (h + s) / 2, w / 2, h, 0, (h + s) / 2, 0, (h - s) / 2];
    }
    map.__shape = p;
    return p;
}

/// @ignore A layer's offset with those of its groups.
function __tiled_offset(l) {
    var _x = 0, _y = 0;
    while (l != undefined) {
        _x += l.offset_x;
        _y += l.offset_y;
        l = l.parent;
    }
    return [_x, _y];
}
