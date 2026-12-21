// Drawing of maps with vertex buffers: tiles in blocks, so that a whole screen needs a handful of drawing steps.

/// @ignore
function __tiled_format() {
    static f = undefined;
    if (f == undefined) {
        vertex_format_begin();
        vertex_format_add_position_3d();
        vertex_format_add_colour();
        vertex_format_add_texcoord();
        f = vertex_format_end();
    }
    return f;
}

// ---- pictures -----------------------------------------------------------------------------------------

/// @ignore The picture that a tileset, tile or layer names. Maps that use the same file share it.
function __tiled_image(map, s, folder) {
    var g = __tiled_global(), source = __tiled_str(s, "image"), data = __tiled_str(s, "imagedata"), path, img, sprite = -1, own = true, hook, trans = __tiled_colour(s[$ "transparentcolor"]), key, b;
    __tiled_image_sweep();
    path = source == "" ? "" : __tiled_path(folder, source);
    hook = map.__options[$ "images"];
    if (path != "" && hook != undefined) {
        if (is_struct(hook) && !is_method(hook)) {
            sprite = hook[$ source];
            if (is_undefined(sprite)) sprite = hook[$ path];
            if (is_undefined(sprite)) sprite = hook[$ filename_name(path)];
        }
        else sprite = hook(path);
        if (is_undefined(sprite)) sprite = -1;
        else if (sprite_exists(sprite)) own = false;
        else sprite = -1;
    }
    key = (own ? path : "sprite " + string(sprite)) + (trans == undefined ? "" : " without " + string(trans[0]));
    if (data != "") key = "data " + md5_string_utf8(data) + key;
    img = g.images[$ key];
    if (is_undefined(img)) {
        if (own) {
            if (data != "") {
                if (os_browser != browser_not_a_browser) path = "data:image/" + __tiled_str(s, "imageformat", "png") + ";base64," + data;
                else {
                    path = "tiled_" + md5_string_utf8(data) + "." + __tiled_str(s, "imageformat", "png");
                    b = __tiled_base64(data);
                    if (b >= 0) {
                        buffer_save(b, path);
                        buffer_delete(b);
                    }
                }
            }
            sprite = sprite_add(path, 1, false, false, 0, 0);
            if (sprite < 0) __tiled_fail("can't read the picture " + path);
        }
        img = { key: key, path: path, sprite: sprite, own: own, refs: 0, width: __tiled_num(s, "imagewidth"), height: __tiled_num(s, "imageheight"), trans: trans, __uv: undefined, __slot: undefined };
        if (sprite >= 0 && os_browser == browser_not_a_browser) {
            img.width = sprite_get_width(sprite);
            img.height = sprite_get_height(sprite);
        }
        g.images[$ key] = img;
    }
    img.refs++;
    array_push(map.__images, img);
    return img;
}

/// @ignore Deletes the pictures that were freed before they arrived, once they are here.
function __tiled_image_sweep() {
    var list = __tiled_global().leaving, i;
    for (i = array_length(list) - 1; i >= 0; i--) if (__tiled_image_ready(list[i])) {
        sprite_delete(list[i].sprite);
        array_delete(list, i, 1);
    }
}

/// @ignore
function __tiled_image_release(img) {
    img.refs--;
    if (img.refs > 0) return;
    // a picture that is still on its way to a browser would arrive in the next sprite that takes its place: wait for it
    if (img.own && img.sprite >= 0) {
        if (os_browser == browser_not_a_browser || __tiled_image_ready(img)) sprite_delete(img.sprite);
        else array_push(__tiled_global().leaving, { sprite: img.sprite, width: img.width, __uv: undefined });
    }
    img.sprite = -1;
    struct_remove(__tiled_global().images, img.key);
}

/// @ignore Whether a picture has arrived: in browsers that takes some frames.
function __tiled_image_ready(img) {
    if (img.__uv != undefined) return true;
    if (img.sprite < 0) return false;
    var w = sprite_get_width(img.sprite), h = sprite_get_height(img.sprite), r;
    if (w < 1 || h < 1 || (w <= 1 && img.width != 1)) return false;
    r = sprite_get_uvs(img.sprite, 0);
    img.width = w;
    img.height = h;
    // [u of pixel 0, u per pixel, v of pixel 0, v per pixel]
    var du = (r[2] - r[0]) / (w * r[6]), dv = (r[3] - r[1]) / (h * r[7]);
    img.__uv = [r[0] - r[4] * du, du, r[1] - r[5] * dv, dv];
    return true;
}

/// @func tiled_ready(map)
/// @desc Whether all pictures of a map have arrived. In browsers they come some time after `tiled_load`, and the map is drawn once they
/// are there; everywhere else this is true at once. A picture that can't be read counts as arrived.
/// @param {Struct.TiledMap} map
/// @returns {Bool}
function tiled_ready(map) {
    if (map.freed) return false;
    var i, n = 0, img, w;
    w = map.__wait;
    if (w == undefined) {
        w = { since: current_time, left: -1, gave_up: false };
        map.__wait = w;
    }
    if (w.left == 0 && w.gave_up == false) return true;
    for (i = 0; i < array_length(map.__images); i++) {
        img = map.__images[i];
        if (!__tiled_image_ready(img) && img.sprite >= 0) n++;
    }
    if (n != w.left && w.gave_up) for (i = 0; i < array_length(map.layers); i++) __tiled_layer_drop(map.layers[i]);
    w.left = n;
    if (n == 0) {
        w.gave_up = false;
        for (i = 0; i < array_length(map.tilesets); i++) if (map.tilesets[i].__late) {
            __tiled_count(map.tilesets[i]);
            map.__tiles = [];
        }
        return true;
    }
    // after ten seconds the map is drawn with what is there
    if (current_time - w.since > 10000) w.gave_up = true;
    return w.gave_up;
}

// ---- how a tile lies in its cell -----------------------------------------------------------------------

/// @ignore The place of a tile's picture, measured from the bottom left corner of its cell:
/// `m` turns a pixel of the tile into a place, `c` has the corners [x, y, u, v] of the picture.
function __tiled_stamp(map, gid) {
    var flags = floor(gid / __TILED_FLAGS), g = gid - flags * __TILED_FLAGS, list = map.__stamps[flags], r;
    if (list == undefined) {
        list = [];
        map.__stamps[flags] = list;
    }
    if (g < array_length(list)) {
        r = list[g];
        if (r != 0) return r;
    }
    r = __tiled_stamp_make(map, flags, g);
    while (array_length(list) <= g) array_push(list, 0);
    list[@ g] = r;
    return r;
}

/// @ignore
function __tiled_stamp_make(map, flags, g) {
    var t = __tiled_tile(map, g), tw = map.tile_width, th = map.tile_height, w, h, sx = 1, sy = 1, ox, oy, a, b, c, d, k, e, hx, hy, i, px, py, _x, _y, fits = true, corners = [], fx = flags >= 8, fy = (flags div 4) mod 2 == 1, fd = (flags div 2) mod 2 == 1;
    if (t == undefined) return undefined;
    if (t.__image == undefined) return undefined;
    w = t.width;
    h = t.height;
    if (w <= 0 || h <= 0) return undefined;
    ox = t.tileset.__x;
    oy = t.tileset.__y;
    if (t.tileset.__grid) {
        sx = tw / w;
        sy = th / h;
        ox *= sx;
        oy *= sy;
        if (t.tileset.__fit) {
            k = min(sx, sy);
            // Tiled swaps the two margins for tiles that lie on their side
            ox += (fd ? th - h * k : tw - w * k) / 2;
            oy -= (fd ? tw - w * k : th - h * k) / 2;
            sx = k;
            sy = k;
        }
    }
    // a pixel (px, py) counted from the middle goes to (a px + c py, b px + d py)
    a = sx;
    b = 0;
    c = 0;
    d = sy;
    hx = w * sx / 2;
    hy = h * sy / 2;
    if (map.orientation == "hexagonal") {
        if (fx) a = -a;
        if (fy) d = -d;
        k = (fd ? 60 : 0) + (flags mod 2 == 1 ? 120 : 0);
        if (k != 0) {
            e = dcos(k);
            k = dsin(k);
            b = a * k;
            a = a * e;
            c = -d * k;
            d = d * e;
        }
    }
    else {
        if (fd) {
            b = sx;
            c = sy;
            a = 0;
            d = 0;
            k = hx;
            hx = hy;
            hy = k;
        }
        if (fx) { a = -a; c = -c; }
        if (fy) { b = -b; d = -d; }
    }
    ox += hx + map.__skew_x;   // on oblique maps the bottom left corner of the cell itself
    oy -= hy;
    for (i = 0; i < 4; i++) {
        px = i == 1 || i == 2 ? w : 0;
        py = i > 1 ? h : 0;
        _x = ox + a * (px - w / 2) + c * (py - h / 2);
        _y = oy + b * (px - w / 2) + d * (py - h / 2);
        if (_x < -0.001 || _x > tw + 0.001 || _y < -th - 0.001 || _y > 0.001) fits = false;
        // a hair inside the tile, so that no neighbour shows at its edges
        array_push(corners, _x, _y, t.__x + (px == 0 ? 0.01 : w - 0.01), t.__y + (py == 0 ? 0.01 : h - 0.01));
    }
    return { image: t.__image, anim: t.__anim, flags: flags, fits: fits, c: corners, m: [a, b, c, d, ox - a * w / 2 - c * h / 2, oy - b * w / 2 - d * h / 2], __uv: false, own: undefined };
}

/// @ignore Turns the picture places of a stamp from pixels into parts of its texture.
function __tiled_stamp_uv(s) {
    var r = s.image.__uv, i;
    if (r == undefined) return false;
    for (i = 0; i < 16; i += 4) {
        s.c[i + 2] = r[0] + s.c[i + 2] * r[1];
        s.c[i + 3] = r[2] + s.c[i + 3] * r[3];
    }
    s.__uv = true;
    return true;
}

/// @ignore Two triangles.
function __tiled_quad(vb, c, x, y, alpha) {
    var x0 = x + c[0], y0 = y + c[1], x2 = x + c[8], y2 = y + c[9];
    vertex_position_3d(vb, x0, y0, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, c[2], c[3]);
    vertex_position_3d(vb, x + c[4], y + c[5], 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, c[6], c[7]);
    vertex_position_3d(vb, x2, y2, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, c[10], c[11]);
    vertex_position_3d(vb, x0, y0, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, c[2], c[3]);
    vertex_position_3d(vb, x2, y2, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, c[10], c[11]);
    vertex_position_3d(vb, x + c[12], y + c[13], 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, c[14], c[15]);
}

// ---- batches: tiles that are drawn in one step -------------------------------------------------------------
// A batch is { image, vb } for tiles that stand still, { image, items, anims, keys, vbs, pics } with animated ones, or { text }.

/// @ignore Starts collecting. `sorted`: tiles overlap, so their order counts; else each picture gets one batch.
function __tiled_collect(map, sorted) {
    return { map: map, sorted: sorted, list: [], last: undefined };
}

/// @ignore Adds one tile at a place.
function __tiled_add(to, s, x, y, alpha) {
    var b = undefined, i, n, a = s.anim, alone = false;
    if (!s.__uv) if (!__tiled_stamp_uv(s) && a == undefined) return;
    if (a != undefined) alone = a.mixed;
    if (to.sorted) {
        b = to.last;
        if (b != undefined) {
            if (b.image != s.image || b.alone != undefined || alone) b = undefined;
        }
    }
    else {
        n = array_length(to.list);
        for (i = 0; i < n; i++) {
            b = to.list[i];
            if (b.image == s.image && b.moves == (a != undefined) && b.alone == (alone ? a : undefined)) break;
            b = undefined;
        }
    }
    if (b == undefined && alone && to.last != undefined) {
        if (to.last.alone == a && to.sorted) b = to.last;
    }
    if (b == undefined) {
        b = { image: s.image, moves: a != undefined, items: [], anims: [], alone: alone ? a : undefined, vb: -1, keys: [], vbs: [], pics: [], text: undefined, long: false };
        array_push(to.list, b);
    }
    to.last = b;
    if (a != undefined) if (!array_contains(b.anims, a)) array_push(b.anims, a);
    array_push(b.items, s, x, y, alpha);
}

/// @ignore Makes the buffers of what stands still. Batches with animated tiles keep their list: they get a buffer for each frame.
function __tiled_collected(to) {
    var i, j, b, m, items;
    for (i = 0; i < array_length(to.list); i++) {
        b = to.list[i];
        if (b.text != undefined) continue;
        if (array_length(b.anims) > 0) {
            m = 1;
            for (j = 0; j < array_length(b.anims); j++) m *= array_length(b.anims[j].frames);
            b.long = m > 1000000000000;
            continue;
        }
        items = b.items;
        b.items = undefined;
        b.vb = vertex_create_buffer();
        vertex_begin(b.vb, __tiled_format());
        for (j = 0; j < array_length(items); j += 4) __tiled_quad(b.vb, items[j].c, items[j + 1], items[j + 2], items[j + 3]);
        vertex_end(b.vb);
        vertex_freeze(b.vb);
    }
    return to.list;
}

/// @ignore
function __tiled_batches_free(list) {
    var i, j, b;
    if (list == undefined) return;
    for (i = 0; i < array_length(list); i++) {
        b = list[i];
        if (b.vb != -1) vertex_delete_buffer(b.vb);
        for (j = 0; j < array_length(b.vbs); j++) if (b.vbs[j] != -1) vertex_delete_buffer(b.vbs[j]);
    }
}

/// @ignore Draws the batches of a piece.
function __tiled_batches_draw(map, list, pen) {
    var i, n = array_length(list), b, j, k, key, a, f, s, vb, image, items, m;
    for (i = 0; i < n; i++) {
        b = list[i];
        if (b.text != undefined) {
            __tiled_text_draw(b.text, pen);
            continue;
        }
        vb = b.vb;
        image = b.image;
        if (b.items != undefined) {
            // one buffer for each state of its animations, made when it is first seen
            if (b.long) {
                key = "";
                for (j = 0; j < array_length(b.anims); j++) key += string(b.anims[j].at) + " ";
            }
            else {
                key = 0;
                for (j = 0; j < array_length(b.anims); j++) key = key * array_length(b.anims[j].frames) + b.anims[j].at;
            }
            m = array_length(b.keys);
            for (j = 0; j < m; j++) if (b.keys[j] == key) break;
            if (j == m) {
                if (m >= 32) {
                    for (k = 0; k < m; k++) if (b.vbs[k] != -1) vertex_delete_buffer(b.vbs[k]);
                    b.keys = [];
                    b.vbs = [];
                    b.pics = [];
                    j = 0;
                }
                vb = vertex_create_buffer();
                vertex_begin(vb, __tiled_format());
                items = b.items;
                m = 0;
                for (k = 0; k < array_length(items); k += 4) {
                    s = items[k];
                    a = s.anim;
                    if (a != undefined) {
                        if (s.own != undefined) s = s.own[a.at];
                        else {
                            f = a.first + a.frames[a.at].tile_id + s.flags * __TILED_FLAGS;
                            s = __tiled_stamp(map, f);
                        }
                        if (s == undefined) continue;
                    }
                    if (!s.__uv) if (!__tiled_stamp_uv(s)) continue;
                    image = s.image;
                    __tiled_quad(vb, s.c, items[k + 1], items[k + 2], items[k + 3]);
                    m++;
                }
                vertex_end(vb);
                if (m > 0) vertex_freeze(vb);
                else {
                    vertex_delete_buffer(vb);
                    vb = -1;
                }
                array_push(b.keys, key);
                array_push(b.vbs, vb);
                array_push(b.pics, image);
            }
            vb = b.vbs[j];
            image = b.pics[j];
        }
        if (vb == -1 || image.sprite < 0) continue;
        __tiled_pen_key(pen, image);
        vertex_submit(vb, pr_trianglelist, sprite_get_texture(image.sprite, 0));
        pen.steps++;
    }
}

// ---- pieces of a layer: what is built and left out of view together ------------------------------------------

/// @ignore Forgets everything that was built for a layer.
function __tiled_layer_drop(l) {
    var i, j, row;
    for (i = 0; i < array_length(l.__rows); i++) {
        row = l.__rows[i];
        if (row == undefined) continue;
        for (j = 0; j < array_length(row.built); j++) if (row.built[j] != 0) __tiled_batches_free(row.built[j]);
        row.built = [];
    }
    if (l.__pieces != undefined) for (i = 0; i < array_length(l.__pieces); i++) __tiled_batches_free(l.__pieces[i].batches);
    l.__pieces = undefined;
    l.__big = undefined;
}

/// @ignore How far tiles of this map can reach out of their cells: [left, up, right, down].
function __tiled_reach(map) {
    var r = map.__over, i, s, w, n;
    if (r != undefined) {
        if (r[4] == array_length(map.tilesets)) return r;
    }
    r = [0, 0, 0, 0, array_length(map.tilesets), false];
    for (i = 0; i < array_length(map.tilesets); i++) {
        s = map.tilesets[i];
        n = max(s.tile_width, s.tile_height);
        w = map.orientation == "hexagonal" ? n / 2 : 0;
        if (s.__grid) n = max(map.tile_width, map.tile_height);
        r[0] = max(r[0], w - s.__x);
        r[1] = max(r[1], n + w - s.__y - map.tile_height);
        r[2] = max(r[2], n + w + s.__x - map.tile_width);
        r[3] = max(r[3], w + s.__y);
        if (s.tile_width > map.tile_width || s.tile_height > map.tile_height || s.tile_width != s.tile_height || s.__x != 0 || s.__y != 0) r[5] = true;
    }
    map.__over = r;
    return r;
}

/// @ignore Whether some tile of a layer reaches out of its cell, so that the order of drawing counts.
function __tiled_layer_big(map, l) {
    var r, i, j, k, row, b, s;
    if (map.orientation != "orthogonal") return true;
    r = __tiled_reach(map);
    if (!r[5]) return false;
    for (i = 0; i < array_length(l.__rows); i++) {
        row = l.__rows[i];
        if (row == undefined) continue;
        for (j = 0; j < array_length(row.list); j++) {
            b = row.list[j];
            if (b == undefined) continue;
            for (k = 0; k < __TILED_BLOCK * __TILED_BLOCK; k++) if (b[k] != 0) {
                s = __tiled_stamp(map, b[k]);
                if (s != undefined) if (!s.fits) return true;
            }
        }
    }
    return false;
}

/// @ignore A tile was changed: what holds it must be built again.
function __tiled_touch(map, l, x, y, gid) {
    var s, k, i, p;
    if (l.__big == undefined) return;
    if (!l.__big) {
        s = gid == 0 ? undefined : __tiled_stamp(map, gid);
        if (s != undefined) if (!s.fits) {
            __tiled_layer_drop(l);
            return;
        }
        s = l.__rows[floor(y / __TILED_BLOCK) - l.__by];
        k = floor(x / __TILED_BLOCK) - s.from;
        if (k < array_length(s.built)) {
            if (s.built[k] != 0) __tiled_batches_free(s.built[k]);
            s.built[k] = 0;
        }
        return;
    }
    if (l.__pieces == undefined) return;
    k = map.orientation == "isometric" ? x + y : y;
    for (i = 0; i < array_length(l.__pieces); i++) {
        p = l.__pieces[i];
        if (k < p.from || k >= p.to) continue;
        if (x < p.x0 || x >= p.x1 || y < p.y0 || y >= p.y1) break;
        __tiled_batches_free(p.batches);
        p.batches = undefined;
        return;
    }
    __tiled_layer_drop(l);
}

/// @ignore The tiles of one block of a layer in which no tile reaches out of its cell.
function __tiled_build_block(map, b, bx, by) {
    var to = __tiled_collect(map, false), k, s, _x = bx * __TILED_BLOCK, _y = by * __TILED_BLOCK, tw = map.tile_width, th = map.tile_height;
    for (k = 0; k < __TILED_BLOCK * __TILED_BLOCK; k++) if (b[k] != 0) {
        s = __tiled_stamp(map, b[k]);
        if (s != undefined) __tiled_add(to, s, (_x + k mod __TILED_BLOCK) * tw, (_y + k div __TILED_BLOCK + 1) * th, 1);
    }
    return __tiled_collected(to);
}

/// @ignore Cuts a layer in which the order counts into strips: rows, or lines from left to right on isometric maps.
function __tiled_strips(map, l) {
    var e = __tiled_extent(l), out = [], r = __tiled_reach(map), i, n, step, first, last, box, iso = map.orientation == "isometric";
    l.__pieces = out;
    if (e[2] <= e[0]) return;
    first = iso ? e[0] + e[1] : e[1];
    last = iso ? e[2] + e[3] - 1 : e[3];
    n = iso ? min(e[2] - e[0], e[3] - e[1]) : e[2] - e[0];
    step = l.__fine ? 1 : clamp(floor(4096 / n), 1, 32);
    for (i = first; i < last; i += step) {
        n = min(last, i + step);
        if (iso) {
            box = __tiled_cells_box(map, e[0], e[1], e[2], e[3]);
            box[1] = i * map.tile_height / 2;
            box[3] = (n + 1) * map.tile_height / 2;
        }
        else box = __tiled_cells_box(map, e[0], i, e[2], n);
        array_push(out, { from: i, to: n, x0: e[0], y0: e[1], x1: e[2], y1: e[3], batches: undefined, left: box[0] - r[0], top: box[1] - r[1], right: box[2] + r[2], bottom: box[3] + r[3] });
    }
}

/// @ignore Builds one strip, in the order in which Tiled draws the tiles.
function __tiled_build_strip(map, l, p) {
    var to = __tiled_collect(map, true), i, _x, _y, g, th = map.tile_height, pass, passes = 1, c, s, k, rows, up = false, left = false;
    if (map.orientation == "isometric") {
        for (i = p.from; i < p.to; i++) for (_x = max(p.x0, i - p.y1 + 1); _x < min(p.x1, i - p.y0 + 1); _x++) {
            g = tiled_tile_get(map, l, _x, i - _x);
            if (g == 0) continue;
            s = __tiled_stamp(map, g);
            if (s != undefined) __tiled_add(to, s, (2 * _x - i - 1) * map.tile_width / 2 + map.__origin, i * th / 2 + th, 1);
        }
        return __tiled_collected(to);
    }
    if (map.orientation == "orthogonal") {
        up = map.__render == "right-up" || map.__render == "left-up";
        left = map.__render == "left-down" || map.__render == "left-up";
    }
    if (map.__stagger_x) passes = 2;   // in each row the columns that hang lower come last
    for (i = p.from; i < p.to; i++) {
        _y = up ? p.from + p.to - 1 - i : i;
        rows = l.__rows[floor(_y / __TILED_BLOCK) - l.__by];
        if (rows == undefined) continue;
        for (pass = 0; pass < passes; pass++) for (k = p.x0; k < p.x1; k++) {
            _x = left ? p.x0 + p.x1 - 1 - k : k;
            if (passes == 2) if (((_x - floor(_x / 2) * 2 == 1) != map.__even) != (pass == 1)) continue;
            g = tiled_tile_get(map, l, _x, _y);
            if (g == 0) continue;
            s = __tiled_stamp(map, g);
            if (s == undefined) continue;
            c = __tiled_cell_corner(map, _x, _y);
            __tiled_add(to, s, c[0], c[1] + th, 1);
        }
    }
    return __tiled_collected(to);
}

/// @ignore Cuts an object layer into pieces of up to 256 objects.
function __tiled_object_pieces(map, l) {
    var out = [], i, j, o, p = undefined, q, t;
    for (i = 0; i < array_length(l.objects); i++) {
        o = l.objects[i];
        if (!o.shown || o.instance != noone || (o.gid == 0 && o.text == undefined)) continue;
        if (p != undefined) if (array_length(p.objects) >= 256) p = undefined;
        if (p == undefined) {
            p = { objects: [], batches: undefined, left: infinity, top: infinity, right: -infinity, bottom: -infinity };
            array_push(out, p);
        }
        array_push(p.objects, o);
        q = o.points;
        for (j = 0; j < array_length(q); j += 2) {
            p.left = min(p.left, q[j]);
            p.right = max(p.right, q[j]);
            p.top = min(p.top, q[j + 1]);
            p.bottom = max(p.bottom, q[j + 1]);
        }
        t = o.gid == 0 ? undefined : tiled_tile_info(map, o.gid);
        if (t != undefined) {
            j = max(abs(t.tileset.__x), abs(t.tileset.__y)) * 2 * max(1, o.width / max(1, t.width), o.height / max(1, t.height));
            p.left -= j;
            p.right += j;
            p.top -= j;
            p.bottom += j;
        }
    }
    l.__pieces = out;
}

/// @ignore Builds the pictures of a piece of an object layer.
function __tiled_build_objects(map, p) {
    var to = __tiled_collect(map, true), i, j, o, s, t, q, c, flags, a, b, e, f, k;
    for (i = 0; i < array_length(p.objects); i++) {
        o = p.objects[i];
        if (o.text != undefined) {
            array_push(to.list, { image: undefined, moves: false, items: undefined, anims: [], alone: undefined, vb: -1, keys: [], vbs: [], pics: [], text: o, long: false });
            to.last = undefined;
            continue;
        }
        t = tiled_tile_info(map, o.gid);
        if (t == undefined) continue;
        if (t.__image == undefined) continue;
        // the outline is where the picture goes; a stamp of its own holds its corners
        flags = floor(o.gid / __TILED_FLAGS);
        q = o.points;
        c = [];
        a = dcos(o.angle);
        b = dsin(o.angle);
        e = t.tileset.__x * o.width / max(1, t.width);
        f = t.tileset.__y * o.height / max(1, t.height);
        for (j = 0; j < 4; j++) {
            k = [j == 1 || j == 2 ? 1 : 0, j > 1 ? 1 : 0];
            if (flags >= 8) k[0] = 1 - k[0];
            if ((flags div 4) mod 2 == 1) k[1] = 1 - k[1];
            if ((flags div 2) mod 2 == 1) k = [k[1], k[0]];
            array_push(c, q[j * 2] + e * a - f * b, q[j * 2 + 1] + e * b + f * a, k[0], k[1]);
        }
        __tiled_add_object(to, map, t, c, o.opacity);
    }
    return __tiled_collected(to);
}

/// @ignore Tile objects have sizes of their own, so each gets its own stamps: one, or one for each frame.
function __tiled_add_object(to, map, t, c, alpha) {
    var s = __tiled_object_stamp(t, c), i, f;
    if (t.__anim != undefined) {
        s.own = [];
        for (i = 0; i < array_length(t.__anim.frames); i++) {
            f = __tiled_tile(map, t.__anim.first + t.__anim.frames[i].tile_id);
            array_push(s.own, f == undefined ? undefined : __tiled_object_stamp(f, c));
        }
    }
    __tiled_add(to, s, 0, 0, alpha);
}

/// @ignore
function __tiled_object_stamp(t, c) {
    var k = [], i;
    for (i = 0; i < 16; i += 4) array_push(k, c[i], c[i + 1], t.__x + (c[i + 2] == 0 ? 0.01 : t.width - 0.01), t.__y + (c[i + 3] == 0 ? 0.01 : t.height - 0.01));
    return { image: t.__image, anim: t.__anim, flags: 0, fits: false, c: k, __uv: false, own: undefined };
}

/// @func tiled_object_changed(object)
/// @desc Call it after changing `x`, `y`, `shown`, `opacity`, `gid` or the like of an object that the map draws. Objects that move all
/// the time are better instances: see `tiled_spawn`.
/// @param {Struct.TiledObject} object
/// @param {Real} [x] a new place
/// @param {Real} [y]
function tiled_object_changed(object, x = undefined, y = undefined) {
    var i, dx, dy;
    if (x != undefined && y != undefined) {
        dx = x - object.x;
        dy = y - object.y;
        object.x = x;
        object.y = y;
        for (i = 0; i < array_length(object.points); i += 2) {
            object.points[i] += dx;
            object.points[i + 1] += dy;
        }
        if (object.layer != undefined) __tiled_objects_sort(object.layer);
    }
    if (object.layer != undefined) __tiled_layer_drop(object.layer);
}

// ---- drawing ----------------------------------------------------------------------------------------------

/// @ignore The part of the map that can be seen, from the matrices: right for cameras, surfaces, zoom and turned views alike.
/// [left, top, right, bottom, middle x, middle y], or undefined when a 3D camera looks at it.
function __tiled_view(x, y) {
    var m = matrix_multiply(matrix_multiply(matrix_get(matrix_world), matrix_get(matrix_view)), matrix_get(matrix_projection)), d, i, px, py, r, u, v;
    if (abs(m[3]) + abs(m[7]) > 0.00002) return undefined;
    d = (m[0] * m[5] - m[1] * m[4]) * 1000000;   // GameMaker takes very small numbers for 0
    if (d == 0) return undefined;
    d /= 1000000;
    r = [infinity, infinity, -infinity, -infinity, 0, 0];
    for (i = 0; i < 4; i++) {
        u = (i == 1 || i == 2 ? 1 : -1) * m[15] - m[12];
        v = (i > 1 ? 1 : -1) * m[15] - m[13];
        px = (u * m[5] - v * m[4]) / d - x;
        py = (v * m[0] - u * m[1]) / d - y;
        r[0] = min(r[0], px);
        r[1] = min(r[1], py);
        r[2] = max(r[2], px);
        r[3] = max(r[3], py);
    }
    r[4] = (r[0] + r[2]) / 2;
    r[5] = (r[1] + r[3]) / 2;
    return r;
}

/// @ignore Everything a drawing call needs: the shader and its uniforms, the view, the matrix to put back.
function __tiled_pen(map, x, y) {
    static own = undefined;
    if (own == undefined) own = { tint: shader_get_uniform(shd_tiled, "u_tiled_tint"), key: shader_get_uniform(shd_tiled, "u_tiled_key") };
    var pen = { view: __tiled_view(x, y), x: x, y: y, world: matrix_get(matrix_world), set: false, u_tint: own.tint, u_key: own.key, sorted: undefined, key: undefined, soft: 0, alpha: 1, tint: c_white, steps: 0, left: 0, top: 0, right: 0, bottom: 0, cull: false }, s = shader_current(), t, i;
    if (s == -1) {
        shader_set(shd_tiled);
        pen.set = true;
    }
    else if (s != shd_tiled) {
        // a shader of yours stays. It can declare the same uniforms to get the tint
        pen.u_tint = shader_get_uniform(s, "u_tiled_tint");
        pen.u_key = shader_get_uniform(s, "u_tiled_key");
    }
    if (pen.u_key != -1) shader_set_uniform_f(pen.u_key, 0, 0, 0, 0);
    // the frame of each animation
    t = map.time == undefined ? current_time : map.time;
    if (t != map.__anim_time) {
        map.__anim_time = t;
        for (i = 0; i < array_length(map.__anims); i++) __tiled_frame(map.__anims[i], t);
    }
    return pen;
}

/// @ignore Sets the colour that a picture has instead of transparency.
function __tiled_pen_key(pen, image) {
    if (image.trans == pen.key || pen.u_key == -1) return;
    pen.key = image.trans;
    if (image.trans == undefined) shader_set_uniform_f(pen.u_key, 0, 0, 0, pen.soft);
    else shader_set_uniform_f(pen.u_key, colour_get_red(image.trans[0]) / 255, colour_get_green(image.trans[0]) / 255, colour_get_blue(image.trans[0]) / 255, 2 + pen.soft);
}

/// @ignore
function __tiled_pen_end(pen) {
    matrix_set(matrix_world, pen.world);
    if (pen.set) shader_reset();
}

/// @func tiled_draw(map, [x], [y])
/// @desc Draws a map in a Draw event: its background colour and its layers from back to front, only what the camera sees. Objects are
/// drawn when they have a tile or are text, and no instance was made for them.
/// @param {Struct.TiledMap} map
/// @param {Real} [x] where the map's corner (0, 0) lies in the room
/// @param {Real} [y]
/// @returns {Real} how many drawing steps (vertex buffers) it took
function tiled_draw(map, x = 0, y = 0) {
    if (map == undefined) return 0;
    if (map.freed) return 0;
    if (map.draw_background && map.background_alpha > 0) tiled_draw_background(map, x, y);
    if (!tiled_ready(map)) return 0;
    var pen = __tiled_pen(map, x, y), i;
    for (i = 0; i < array_length(map.layers); i++) __tiled_layer_draw(map, map.layers[i], pen);
    __tiled_pen_end(pen);
    return pen.steps;
}

/// @func tiled_draw_layer(map, which, [x], [y])
/// @desc Draws one layer, or a group with all its layers, even if it is hidden in Tiled (the layers in a group keep their own setting).
/// So your own drawing can go between the layers.
/// @param {Struct.TiledMap} map
/// @param {String|Real|Struct.TiledLayer} which
/// @param {Real} [x]
/// @param {Real} [y]
/// @returns {Real} how many drawing steps it took
function tiled_draw_layer(map, which, x = 0, y = 0) {
    if (map == undefined) return 0;
    if (map.freed) return 0;
    var l = tiled_layer(map, which), pen, i, p, was;
    if (l == undefined) return 0;
    if (!tiled_ready(map)) return 0;
    pen = __tiled_pen(map, x, y);
    was = l.shown;
    l.shown = true;
    if (l.kind != "group") __tiled_layer_draw(map, l, pen, l);
    else for (i = 0; i < array_length(map.layers); i++) {
        p = map.layers[i].parent;
        while (p != undefined) {
            if (p.layer_id == l.layer_id) {
                __tiled_layer_draw(map, map.layers[i], pen, l);
                break;
            }
            p = p.parent;
        }
    }
    l.shown = was;
    __tiled_pen_end(pen);
    return pen.steps;
}

/// @func tiled_draw_sorted(map, which, things, [draw], [x], [y])
/// @desc Draws a tile layer with characters in between, so that they walk behind and in front of its trees and walls: each is drawn
/// after the row of tiles it stands in (on isometric maps the line of tiles from left to right). Costs a drawing step per visible row.
/// @param {Struct.TiledMap} map
/// @param {String|Real|Struct.TiledLayer} which the tile layer with what stands upright
/// @param {Array} things instances or structs with `x` and `y`: where their feet are. Switch off `visible` of the instances
/// @param {Function} [draw] a function(thing) that draws one. Without it: `draw_self`
/// @param {Real} [x]
/// @param {Real} [y]
/// @returns {Real} how many drawing steps it took, the characters not counted
function tiled_draw_sorted(map, which, things, draw = undefined, x = 0, y = 0) {
    if (map == undefined) return 0;
    if (map.freed) return 0;
    var l = tiled_layer(map, which), pen, i, c, list = [], was;
    if (l == undefined) return 0;
    if (l.kind != "tiles" || !tiled_ready(map)) return 0;
    if (!l.__fine || l.__big != true) {
        __tiled_layer_drop(l);
        l.__fine = true;
        l.__big = true;
    }
    for (i = 0; i < array_length(things); i++) {
        c = tiled_to_cell(map, things[i].x - x, things[i].y - y, l);
        array_push(list, { thing: things[i], line: map.orientation == "isometric" ? c.x + c.y : c.y, feet: things[i].y });
    }
    array_sort(list, function(a, b) {
        if (a.line != b.line) return a.line - b.line;
        return sign(a.feet - b.feet);
    });
    pen = __tiled_pen(map, x, y);
    pen.sorted = { list: list, at: 0, draw: draw };
    was = l.shown;
    l.shown = true;
    __tiled_layer_draw(map, l, pen, l);
    l.shown = was;
    __tiled_things_draw(pen, infinity);
    __tiled_pen_end(pen);
    return pen.steps;
}

/// @ignore Draws the characters that stand above a row.
function __tiled_things_draw(pen, line) {
    var s = pen.sorted, n = array_length(s.list), world, t, f = s.draw;
    if (s.at >= n) return;
    if (s.list[s.at].line >= line) return;
    world = matrix_get(matrix_world);
    matrix_set(matrix_world, pen.world);
    if (pen.set) shader_reset();
    while (s.at < n) {
        if (s.list[s.at].line >= line) break;
        t = s.list[s.at].thing;
        s.at++;
        if (f != undefined) f(t);
        else with (t) draw_self();
    }
    if (pen.set) __tiled_pen_again(pen);
    matrix_set(matrix_world, world);
}

/// @ignore Sets the shader again after something else was drawn.
function __tiled_pen_again(pen) {
    shader_set(shd_tiled);
    shader_set_uniform_f(pen.u_tint, colour_get_red(pen.tint) / 255, colour_get_green(pen.tint) / 255, colour_get_blue(pen.tint) / 255, pen.alpha);
    shader_set_uniform_f(pen.u_key, 0, 0, 0, pen.soft);
    pen.key = undefined;
}

/// @func tiled_draw_background(map, [x], [y])
/// @desc Fills the view with the map's background colour. `tiled_draw` does it by itself.
/// @param {Struct.TiledMap} map
/// @param {Real} [x]
/// @param {Real} [y]
function tiled_draw_background(map, x = 0, y = 0) {
    var v = __tiled_view(0, 0);
    if (map.background_alpha <= 0) return;
    if (v == undefined) v = [x + map.pixel_x, y + map.pixel_y, x + map.pixel_x + map.pixel_width, y + map.pixel_y + map.pixel_height];
    draw_sprite_stretched_ext(__tiled_white(), 0, v[0], v[1], v[2] - v[0], v[3] - v[1], map.background, map.background_alpha);
}

/// @ignore A white dot.
function __tiled_white() {
    static dot = -1;
    if (dot != -1) if (sprite_exists(dot)) return dot;
    var s = surface_create(4, 4);
    surface_set_target(s);
    draw_clear(c_white);
    surface_reset_target();
    dot = sprite_create_from_surface(s, 0, 0, 4, 4, false, false, 0, 0);
    surface_free(s);
    return dot;
}

/// @ignore Draws one layer. `top`: the layer the caller named: groups above it don't decide whether it is seen.
function __tiled_layer_draw(map, l, pen, top = undefined) {
    if (l.kind == "group") return;
    var p = l, alpha = 1, ox = 0, oy = 0, px = 1, py = 1, r = 1, g = 1, b = 1, ask = true, v = pen.view, blend = "normal", soft, i, j, row, x0, y0, x1, y1, reach, piece, last, w, h;
    // what the groups say counts too
    while (p != undefined) {
        if (ask && !p.shown) return;
        if (top != undefined) if (p.layer_id == top.layer_id) ask = false;
        alpha *= p.opacity * p.__tint_alpha;
        ox += p.offset_x;
        oy += p.offset_y;
        px *= p.parallax_x;
        py *= p.parallax_y;
        r *= colour_get_red(p.tint) / 255;
        g *= colour_get_green(p.tint) / 255;
        b *= colour_get_blue(p.tint) / 255;
        if (blend == "normal") blend = p.blend;
        p = p.parent;
    }
    if (alpha <= 0) return;
    if (v != undefined) {
        ox += (1 - px) * (v[4] - map.parallax_x);
        oy += (1 - py) * (v[5] - map.parallax_y);
        pen.left = v[0] - ox;
        pen.top = v[1] - oy;
        pen.right = v[2] - ox;
        pen.bottom = v[3] - oy;
        pen.cull = true;
    }
    pen.alpha = alpha;
    pen.tint = make_colour_rgb(round(r * 255), round(g * 255), round(b * 255));
    if (pen.u_tint != -1) shader_set_uniform_f(pen.u_tint, r, g, b, alpha);
    matrix_set(matrix_world, matrix_multiply(matrix_build(pen.x + ox, pen.y + oy, 0, 0, 0, 0, 1, 1, 1), pen.world));
    soft = false;
    if (blend == "add" || blend == "multiply" || blend == "screen" || blend == "exclusion") {
        soft = true;
        gpu_push_state();
        gpu_set_blendenable(true);
        pen.soft = blend == "add" ? 0 : 1;
        pen.key = -1;
        switch (blend) {
            case "add": gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_one, bm_one, bm_inv_src_alpha); break;
            case "multiply": gpu_set_blendmode_ext_sepalpha(bm_dest_colour, bm_inv_src_alpha, bm_one, bm_inv_src_alpha); break;
            case "screen": gpu_set_blendmode_ext_sepalpha(bm_one, bm_inv_src_colour, bm_one, bm_inv_src_alpha); break;
            case "exclusion": gpu_set_blendmode_ext_sepalpha(bm_inv_dest_colour, bm_inv_src_colour, bm_one, bm_inv_src_alpha); break;
        }
    }
    switch (l.kind) {
        case "image":
            if (l.image != undefined) __tiled_image_draw(l, pen);
            break;
        case "objects":
            if (l.__pieces == undefined) __tiled_object_pieces(map, l);
            for (i = 0; i < array_length(l.__pieces); i++) {
                piece = l.__pieces[i];
                if (pen.cull) if (piece.right < pen.left || piece.left > pen.right || piece.bottom < pen.top || piece.top > pen.bottom) continue;
                if (piece.batches == undefined) piece.batches = __tiled_build_objects(map, piece);
                __tiled_batches_draw(map, piece.batches, pen);
            }
            break;
        case "tiles":
            if (array_length(l.__rows) == 0) break;
            if (l.__big == undefined) l.__big = __tiled_layer_big(map, l);
            if (l.__big) {
                if (l.__pieces == undefined) __tiled_strips(map, l);
                for (i = 0; i < array_length(l.__pieces); i++) {
                    piece = l.__pieces[i];
                    if (pen.sorted != undefined) __tiled_things_draw(pen, piece.from);
                    if (pen.cull) if (piece.right < pen.left || piece.left > pen.right || piece.bottom < pen.top || piece.top > pen.bottom) continue;
                    if (piece.batches == undefined) piece.batches = __tiled_build_strip(map, l, piece);
                    __tiled_batches_draw(map, piece.batches, pen);
                }
                if (pen.sorted != undefined) __tiled_things_draw(pen, infinity);
                break;
            }
            w = map.tile_width * __TILED_BLOCK;
            h = map.tile_height * __TILED_BLOCK;
            y0 = l.__by;
            y1 = l.__by + array_length(l.__rows) - 1;
            if (pen.cull) {
                y0 = max(y0, floor(pen.top / h));
                y1 = min(y1, floor(pen.bottom / h));
            }
            for (i = y0; i <= y1; i++) {
                row = l.__rows[i - l.__by];
                if (row == undefined) continue;
                x0 = row.from;
                x1 = row.from + array_length(row.list) - 1;
                if (pen.cull) {
                    x0 = max(x0, floor(pen.left / w));
                    x1 = min(x1, floor(pen.right / w));
                }
                last = x1 - row.from;
                for (j = x0 - row.from; j <= last; j++) {
                    if (row.list[j] == undefined) continue;
                    while (array_length(row.built) <= j) array_push(row.built, 0);
                    if (row.built[j] == 0) row.built[j] = __tiled_build_block(map, row.list[j], row.from + j, i);
                    __tiled_batches_draw(map, row.built[j], pen);
                }
            }
            break;
    }
    if (soft) {
        gpu_pop_state();
        pen.soft = 0;
        pen.key = -1;
    }
}

/// @ignore The picture of an image layer, repeated over the view when the layer says so.
function __tiled_image_draw(l, pen) {
    var img = l.image, w, h, x0 = 0, y0 = 0, x1 = 0, y1 = 0, i, j, s = img.sprite;
    if (s < 0) return;
    if (!__tiled_image_ready(img)) return;
    w = img.width;
    h = img.height;
    __tiled_pen_key(pen, img);
    if (pen.cull) {
        if (l.repeat_x) { x0 = floor(pen.left / w); x1 = floor(pen.right / w); }
        else if (pen.right < 0 || pen.left > w) return;
        if (l.repeat_y) { y0 = floor(pen.top / h); y1 = floor(pen.bottom / h); }
        else if (pen.bottom < 0 || pen.top > h) return;
        if ((x1 - x0 + 1) * (y1 - y0 + 1) > 10000) return;
    }
    // the tint comes from the shader; a shader of yours that doesn't take it gets it in the corners' colours
    var c = pen.u_tint == -1 ? pen.tint : c_white, a = pen.u_tint == -1 ? pen.alpha : 1;
    for (j = y0; j <= y1; j++) for (i = x0; i <= x1; i++) draw_sprite_ext(s, 0, i * w + sprite_get_xoffset(s), j * h + sprite_get_yoffset(s), 1, 1, 0, c, a);
    pen.steps++;
}

/// @ignore A text object, in the font that is set: `draw_set_font` before `tiled_draw`.
function __tiled_text_draw(o, pen) {
    var t = o.text, ha = draw_get_halign(), va = draw_get_valign(), k, _x = 0, _y = 0, a = dcos(o.angle), b = dsin(o.angle), own = pen.set;
    draw_set_halign(t.halign == "center" ? fa_center : (t.halign == "right" ? fa_right : fa_left));
    draw_set_valign(t.valign == "center" ? fa_middle : (t.valign == "bottom" ? fa_bottom : fa_top));
    if (t.halign == "center") _x = o.width / 2;
    else if (t.halign == "right") _x = o.width;
    if (t.valign == "center") _y = o.height / 2;
    else if (t.valign == "bottom") _y = o.height;
    k = t.size * 1.2 / max(1, string_height("Mg"));
    if (own) shader_reset();
    draw_text_ext_transformed_colour(o.points[0] + _x * a - _y * b, o.points[1] + _x * b + _y * a, t.text, -1, t.wrap ? o.width / k : -1, k, k, -o.angle, t.colour, t.colour, t.colour, t.colour, t.alpha * o.opacity * pen.alpha);
    if (own) __tiled_pen_again(pen);
    draw_set_halign(ha);
    draw_set_valign(va);
    pen.steps++;
}

/// @func tiled_draw_shapes(map, [which], [x], [y])
/// @desc Draws the outlines of objects in the current colour, to look at what a map holds while you build the game.
/// @param {Struct.TiledMap} map
/// @param {String|Real|Struct.TiledLayer} [which] a layer. undefined: all
/// @param {Real} [x]
/// @param {Real} [y]
function tiled_draw_shapes(map, which = undefined, x = 0, y = 0) {
    var list = tiled_objects(map, undefined, which), i, j, o, p, n, s;
    for (i = 0; i < array_length(list); i++) {
        o = list[i];
        s = __tiled_offset(o.layer);
        s[0] += x;
        s[1] += y;
        p = o.points;
        n = array_length(p);
        if (n == 0) {
            draw_circle(o.x + s[0], o.y + s[1], 3, true);
            continue;
        }
        for (j = o.shape == "polyline" ? 2 : 0; j < n; j += 2) draw_line(p[(j + n - 2) mod n] + s[0], p[(j + n - 1) mod n] + s[1], p[j] + s[0], p[j + 1] + s[1]);
    }
}
