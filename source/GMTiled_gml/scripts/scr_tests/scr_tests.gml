// The self-test of GMTiled. It runs with GMTILED_AUTOTEST=1, the argument -autotest, or ?autotest=1 in a browser.
// The log (gmtiled_log.txt) and pictures are left in the save folder; in a browser they are sent to the test server.

function test_web() {
    return os_browser != browser_not_a_browser;
}

function test_log(line) {
    array_push(global.test.lines, line);
    show_debug_message("[gmtiled] " + line);
    if (test_web()) return;
    var f = file_text_open_append("gmtiled_log.txt");   // at once: a crash must not take the log with it
    file_text_write_string(f, line);
    file_text_writeln(f);
    file_text_close(f);
}

function test_ok(good, what) {
    if (good) {
        global.test.pass++;
        return true;
    }
    global.test.fail++;
    if (global.test.fail <= 60) test_log("FAIL " + what);
    return false;
}

function test_near(a, b, what, room_for = 0.001) {
    return test_ok(is_numeric(a) && is_numeric(b) && abs(a - b) <= room_for, what + ": " + string(a) + ", expected " + string(b));
}

function test_same(a, b, what) {
    return test_ok(a == b, what + ": " + string(a) + ", expected " + string(b));
}

function test_save_text(file, text) {
    if (test_web()) {
        http_request("/save?name=" + file, "POST", ds_map_create(), text);
        return;
    }
    var b = buffer_create(string_byte_length(text) + 1, buffer_grow, 1);
    buffer_write(b, buffer_text, text);
    buffer_save(b, file);
    buffer_delete(b);
}

function test_save_surface(s, name) {
    if (!test_web()) {
        surface_save(s, "gmtiled_" + name + ".png");
        return;
    }
    var w = surface_get_width(s), h = surface_get_height(s), b = buffer_create(w * h * 4, buffer_fixed, 1);
    buffer_get_surface(b, s, 0);
    test_save_text("gmtiled_" + name + "_" + string(w) + "x" + string(h) + ".rgba.b64", buffer_base64_encode(b, 0, w * h * 4));
    buffer_delete(b);
}

// ---- the queue ------------------------------------------------------------------------------------

function test_begin() {
    var i, list, r, f;
    global.test = { lines: [], pass: 0, fail: 0, jobs: [], done: false, quit_in: 30, wait: 0, maps: [], named: {}, pics: {}, worst: 0, camera: camera_create(), counted: 0, steps: 0 };
    if (!test_web() && file_exists("gmtiled_log.txt")) file_delete("gmtiled_log.txt");
    test_log("GMTiled " + TILED_VERSION + ", GameMaker " + GM_runtime_version + (test_web() ? ", browser" : ", os " + string(os_type)) + (code_is_compiled() ? ", compiled" : ""));
    list = json_parse(__tiled_text("test/refs.json"));
    for (i = 0; i < array_length(list); i++) {
        r = list[i];
        test_load(r[$ "map"] + ".tmx");
        global.test.pics[$ r[$ "picture"]] = sprite_add("test/ref/" + r[$ "picture"] + ".png", 1, false, false, 0, 0);
        test_add("picture " + r[$ "picture"], test_picture, [r, ".tmx"]);
        f = r[$ "map"] + ".tmj";
        if (file_exists("test/" + f) || (test_web() && array_contains(["layers", "objects_index", "infinite_zstd", "save_zstd", "hex_x_odd", "iso"], r[$ "map"]))) {
            test_load(f);
            test_add("picture " + r[$ "picture"] + " (.tmj)", test_picture, [r, ".tmj"]);
        }
    }
    list = ["things.tmx", "things.tmj", "things_iso.tmx", "solid.tmx", "solid_iso.tmx", "parallax.tmx", "large_zlib.tmx", "large_gzip.tmx", "large_zstd.tmx"];
    for (i = 0; i < array_length(list); i++) test_load(list[i]);
    test_add("ways to save tiles", test_cells);
    test_add("damaged data", test_damage);
    test_add("broken files", test_broken);
    test_add("properties (.tmx)", test_things, "things.tmx");
    test_add("properties (.tmj)", test_things, "things.tmj");
    test_add("objects", test_objects);
    test_add("tiles", test_tiles);
    test_add("places", test_places);
    test_add("changing tiles", test_changing);
    test_add("view", test_view);
    test_add("parallax", test_parallax);
    test_add("between the rows", test_sorted);
    test_add("solid: points and shapes", test_solid);
    test_add("solid: moving", test_moving);
    test_add("solid: random walks", test_walks);
    test_add("your own sprites", test_own_sprites);
    test_add("worlds", test_worlds);
    test_add("instances", test_instances);
    test_add("GameMaker layers", test_placed);
    test_add("speed", test_speed);
    test_add("freeing", test_freeing);
}

function test_add(name, f, arg = undefined) {
    array_push(global.test.jobs, { title: name, f: f, arg: arg });
}

function test_load(file, options = {}) {
    if (!is_undefined(global.test.named[$ file])) return;
    var map = tiled_load("test/" + file, options);
    if (!test_ok(map != undefined, file + " loads: " + tiled_error())) return;
    test_same(tiled_error(), "", file + " without errors");
    map.time = 0;
    global.test.named[$ file] = map;
    array_push(global.test.maps, map);
}

/// One test in each Draw event.
function test_draw() {
    var t = global.test, i, names, wait = false;
    if (t.wait < 1200) {
        // a browser is still loading the pictures
        for (i = 0; i < array_length(t.maps) && !wait; i++) if (!tiled_ready(t.maps[i])) wait = true;
        names = struct_get_names(t.pics);
        for (i = 0; i < array_length(names) && !wait; i++) if (sprite_get_width(t.pics[$ names[i]]) <= 1) wait = true;
        if (wait) {
            t.wait++;
            return;
        }
        t.wait = 1200;
    }
    if (t.done) {
        t.quit_in--;
        if (t.quit_in == 0 && !test_web()) game_end();
        return;
    }
    if (array_length(t.jobs) > 0) {
        var j = array_shift(t.jobs), fails = t.fail, t0 = get_timer(), f = j.f;
        try {
            f(j.arg);
        }
        catch (e) {
            test_ok(false, j.title + " stopped: " + (is_struct(e) ? string(e.message) + " " + string(e[$ "stacktrace"]) : string(e)));
        }
        test_log((t.fail == fails ? "ok   " : "BAD  ") + j.title + " (" + string((get_timer() - t0) / 1000) + " ms)");
        return;
    }
    t.done = true;
    test_log("worst difference of a colour in the pictures: " + string(t.worst) + " of 255");
    test_log("passed " + string(t.pass) + ", failed " + string(t.fail));
    test_log("RESULT=" + (t.fail == 0 && t.pass > 0 ? "PASS" : "FAIL"));
    show_debug_message("[gmtiled] autotest done pass=" + string(t.pass) + " fail=" + string(t.fail));
    if (test_web()) test_save_text("gmtiled_log.txt", string_join_ext("\n", t.lines) + "\n");
}

// ---- pictures --------------------------------------------------------------------------------------

/// A surface that shows a part of a room, over grey. Call test_canvas_end when done.
function test_canvas(x, y, w, h, scale = 1) {
    var s = surface_create(w * scale, h * scale), c = global.test.camera;
    surface_set_target(s);
    draw_clear_alpha(c_gray, 1);
    camera_set_view_pos(c, x, y);
    camera_set_view_size(c, w, h);
    camera_apply(c);
    gpu_set_texfilter(false);
    return s;
}

function test_canvas_end() {
    surface_reset_target();
}

/// How many pixels of two surfaces differ by more than `tolerance`.
function test_compare(a, b, tolerance = 3) {
    var w = surface_get_width(a), h = surface_get_height(a), n = w * h, p, q, i, u, v, k, d, worst = 0, count = 0;
    if (surface_get_width(b) != w || surface_get_height(b) != h) return n;
    p = buffer_create(n * 4, buffer_fixed, 1);
    q = buffer_create(n * 4, buffer_fixed, 1);
    buffer_get_surface(p, a, 0);
    buffer_get_surface(q, b, 0);
    for (i = 0; i < n * 4; i += 4) {
        u = buffer_peek(p, i, buffer_u32);
        v = buffer_peek(q, i, buffer_u32);
        if (u == v) continue;
        d = 0;
        for (k = 0; k < 3; k++) d = max(d, abs(buffer_peek(p, i + k, buffer_u8) - buffer_peek(q, i + k, buffer_u8)));
        if (d > tolerance) count++;
        else worst = max(worst, d);
    }
    buffer_delete(p);
    buffer_delete(q);
    global.test.worst = max(global.test.worst, worst);
    return count;
}

/// Against the picture that Tiled's own renderer made.
function test_picture(arg) {
    var r = arg[0], name = r[$ "map"] + arg[1], map = global.test.named[$ name], pic = global.test.pics[$ r[$ "picture"]], w, h, a, b, n, room_for, steps;
    if (!test_ok(map != undefined && sprite_exists(pic), name + " is there")) return;
    w = sprite_get_width(pic);
    h = sprite_get_height(pic);
    a = test_canvas(0, 0, w, h);
    draw_sprite(pic, 0, 0, 0);
    test_canvas_end();
    map.time = r[$ "ms"];
    map.draw_background = false;   // Tiled's renderer leaves it out
    b = test_canvas(r[$ "x"], r[$ "y"], w, h);
    steps = tiled_draw(map);
    test_canvas_end();
    n = test_compare(a, b);
    room_for = r[$ "scaled"] ? w * h * 0.02 : 0;   // where pixels are stretched, both round their own way
    if (test_web() && map.orientation == "hexagonal") room_for = w * h * 0.004;   // so do tiles turned by 60 degrees, in Edge's software drawing
    if (!test_ok(n <= room_for, name + ": " + string(n) + " of " + string(w * h) + " pixels differ")) test_save_surface(b, r[$ "picture"]);
    test_ok(steps > 0, name + " draws something");
    global.test.steps += steps;
    surface_free(a);
    surface_free(b);
    map.time = 0;
}

/// Draws a map with a function, and again with another, and compares.
function test_twice(what, w, h, f, g, allowed = 0) {
    var a = test_canvas(0, 0, w, h), b, n;
    f();
    test_canvas_end();
    b = test_canvas(0, 0, w, h);
    g();
    test_canvas_end();
    n = test_compare(a, b);
    if (!test_ok(n <= allowed, what + ": " + string(n) + " pixels differ")) {
        test_save_surface(a, "a_" + what);
        test_save_surface(b, "b_" + what);
    }
    surface_free(a);
    surface_free(b);
}

// ---- reading ---------------------------------------------------------------------------------------

function test_cells() {
    var kinds = ["csv", "xml", "base64", "zlib", "gzip", "zstd"], first = global.test.named[$ "save_csv.tmx"], m, i, _x, _y, bad, l, k, sum = 0, n = 0;
    for (i = 0; i < 6; i++) {
        m = global.test.named[$ "save_" + kinds[i] + ".tmx"];
        bad = 0;
        for (_y = -1; _y < 10; _y++) for (_x = -1; _x < 14; _x++) if (tiled_tile_get(m, "Ground", _x, _y) != tiled_tile_get(first, "Ground", _x, _y)) bad++;
        test_same(bad, 0, "tiles saved as " + kinds[i]);
    }
    for (i = 3; i < 6; i++) {
        m = global.test.named[$ "large_" + kinds[i] + ".tmx"];
        l = tiled_layer(m, "Ground");
        bad = 0;
        for (_y = 0; _y < 120; _y++) for (_x = 0; _x < 150; _x++) {
            k = (_x * _x + _y * _y * 3) mod 11 != 0 ? 1 + (_x * 7 + _y * 13) mod 24 : 0;
            if (tiled_tile_get(m, l, _x, _y) != k) bad++;
        }
        test_same(bad, 0, "18000 tiles saved as " + kinds[i]);
    }
    // our own unpacking, where GameMaker's could do it
    var b = buffer_create(5000, buffer_fixed, 1), z, r, f, md5;
    for (i = 0; i < 5000; i++) buffer_write(b, buffer_u8, i < 2000 ? i mod 7 : (i * i * 31 + i div 3) mod 251);
    md5 = buffer_md5(b, 0, 5000);
    z = buffer_compress(b, 0, 5000);
    r = __tiled_inflate(z, 2, buffer_get_size(z) - 6, 5000);
    if (test_ok(is_numeric(r), "unpacks by itself: " + string(r))) {
        test_same(buffer_md5(r, 0, 5000), md5, "the same after unpacking");
        buffer_delete(r);
    }
    buffer_delete(z);
    buffer_delete(b);
}

/// Damaged data gives an error or tiles, never a crash.
function test_damage() {
    var kinds = ["zlib", "gzip", "zstd"], i, j, t, a, e, m, c, at, errors = 0, g = __tiled_global(), alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    g.quiet = true;
    random_set_seed(5);
    for (i = 0; i < 3; i++) {
        t = __tiled_text("test/save_" + kinds[i] + ".tmx");
        a = string_pos("compression=", t);
        a += string_pos(">", string_delete(t, 1, a)) + 5;
        e = string_pos("</data>", t) - 4;
        for (j = 0; j < 60; j++) {
            at = a + irandom(e - a);
            if (j < 45) c = string_copy(t, 1, at - 1) + string_char_at(alphabet, 1 + irandom(63)) + string_delete(t, 1, at);
            else c = string_copy(t, 1, at) + string_delete(t, 1, e);
            m = tiled_load_text(c, "test/");
            if (m == undefined) {
                errors++;
                test_ok(tiled_error() != "", "an error text");
            }
            else tiled_free(m);
        }
    }
    g.quiet = false;
    test_ok(errors > 100, "most damage is found: " + string(errors) + " of 180");
}

function test_broken() {
    var g = __tiled_global(), list, i, m, map = "<map orientation=\"orthogonal\" width=\"2\" height=\"1\" tilewidth=\"8\" tileheight=\"8\">";
    g.quiet = true;
    list = [
        ["no file", "nowhere.tmx", ""], ["empty", "", ""], ["not xml", "hello", ""], ["not json", "{\"a\":", ""], ["another json", "{\"a\": 1}", ""], ["a list", "[1, 2]", ""],
        ["another xml", "<html></html>", ""], ["a tileset", "<tileset name=\"a\" tilewidth=\"8\" tileheight=\"8\"/>", ""], ["open tag", map + "<layer", ""], ["never closed", map + "<layer>", ""],
        ["unknown kind", "<map orientation=\"round\" width=\"2\" height=\"1\" tilewidth=\"8\" tileheight=\"8\"></map>", "round"], ["no tile size", "<map orientation=\"orthogonal\" width=\"2\" height=\"1\"></map>", ""],
        ["tileset not there", map + "<tileset firstgid=\"1\" source=\"gone.tsx\"/></map>", "gone.tsx"], ["tileset is a map", map + "<tileset firstgid=\"1\" source=\"flips.tmx\"/></map>", "flips.tmx"],
        ["template not there", map + "<objectgroup><object id=\"1\" template=\"gone.tx\" x=\"1\" y=\"1\"/></objectgroup></map>", "gone.tx"],
        ["too few tiles", map + "<layer name=\"L\" width=\"2\" height=\"1\"><data encoding=\"csv\">1</data></layer></map>", "L"], ["unknown compression", map + "<layer name=\"L\" width=\"2\" height=\"1\"><data encoding=\"base64\" compression=\"rar\">AAAA</data></layer></map>", "rar"]
    ];
    for (i = 0; i < array_length(list); i++) {
        m = i == 0 ? tiled_load(list[i][1]) : tiled_load_text(list[i][1], "test/");
        if (!test_ok(m == undefined, "refused: " + list[i][0])) {
            tiled_free(m);
            continue;
        }
        test_ok(tiled_error() != "" && string_pos(list[i][2], tiled_error()) > 0, "the error names it: " + list[i][0] + ": " + tiled_error());
    }
    // what a map can do without
    m = tiled_load_text(map + "</map>", "");
    if (test_ok(m != undefined, "an empty map: " + tiled_error())) {
        test_same(array_length(m.layers), 0, "no layers");
        test_same(tiled_layer(m, "a"), undefined, "no such layer");
        test_same(tiled_tile_get(m, "a", 0, 0), 0, "no tile without a layer");
        test_same(tiled_tile_set(m, "a", 0, 0, 1), false, "can't set a tile without a layer");
        test_same(tiled_object(m, "a"), undefined, "no such object");
        test_same(tiled_object(m, 5), undefined, "no such object number");
        test_same(tiled_property(m, "a", 7), 7, "the normal value");
        test_same(tiled_tile_info(m, 3), undefined, "no such tile");
        test_same(array_length(tiled_objects(m, "a", "b")), 0, "no objects");
        test_same(tiled_draw(m), 0, "nothing to draw");
        tiled_free(m);
        tiled_free(m);
        test_same(tiled_draw(m), 0, "a freed map draws nothing");
    }
    tiled_free(undefined);
    test_same(tiled_world_load("nowhere.world"), undefined, "no world");
    test_same(tiled_world_load("test/refs.json"), undefined, "not a world");
    g.quiet = false;
}

function test_things(file) {
    var m = global.test.named[$ file], p = m.properties, o, v, xml = file == "things.tmx", i, b;
    test_same(m.class_name, "Level", "class of the map");
    test_same(p[$ "title"], "Café <one> \"two\" '3' &", "text with signs");
    test_same(p[$ "count"], -12, "a whole number");
    test_near(p[$ "ratio"], 0.375, "a number");
    test_ok(p[$ "on"] == true && p[$ "off"] == false, "yes and no");
    test_same(p[$ "paint"], make_colour_rgb(255, 128, 0), "a colour");
    test_same(p[$ "music"], "music/song.ogg", "a file, from the game's folder");
    test_same(p[$ "lines"], "first\nsecond", "text in two lines");
    test_ok(is_struct(p[$ "hero"]) && p[$ "hero"] == tiled_object(m, "Hero"), "an object");
    test_ok(p[$ "nobody"] == undefined, "no object");
    v = p[$ "stats"];
    if (test_ok(is_struct(v), "a class")) {
        test_same(v[$ "power"], 7, "a member of it");
        if (test_ok(is_struct(v[$ "inner"]), "a class in it")) test_same(v[$ "inner"][$ "deep"], "yes", "its member");
        if (xml) test_ok(v[$ "friend"] == tiled_object(m, 2), "an object in it");
    }
    v = p[$ "list"];
    if (test_ok(is_array(v), "a list")) test_ok(array_length(v) == 3 && v[0] == 4 && v[1] == "four" && v[2] == tiled_object(m, 3), "what is in it");
    test_same(m.background, make_colour_rgb(16, 32, 48), "background");
    test_near(m.background_alpha, 128 / 255, "its alpha");
    test_same(m.tilesets[0].properties[$ "author"], "me & nobody else", "property of a tileset");
    test_same(m.tilesets[0].class_name, "Set", "class of a tileset");
    // shapes
    o = tiled_object(m, "Hero");
    test_ok(o.shape == "point" && o.class_name == "Player" && o.x == 30.5 && o.y == 40, "a point");
    o = tiled_object(m, "Box");
    test_ok(o.shape == "rectangle" && o.angle == 90, "a rectangle");
    b = [10, 20, 10, 60, -20, 60, -20, 20];
    for (i = 0; i < 8; i++) test_near(o.points[i], b[i], "its corner " + string(i));
    o = tiled_object(m, "Egg");
    test_ok(o.shape == "ellipse" && o.class_name == "Old", "an ellipse");
    test_ok(tiled_object_holds(o, 120, 35) && !tiled_object_holds(o, 102, 22), "its corners are outside");
    o = tiled_object(m, "Pill");
    test_same(o.shape, "capsule", "a capsule");
    test_ok(tiled_object_holds(o, 152, 30) && tiled_object_holds(o, 180, 21) && !tiled_object_holds(o, 151, 21), "it is round");
    o = tiled_object(m, "Poly");
    test_ok(o.shape == "polygon" && array_length(o.points) == 10, "a polygon");
    test_ok(tiled_object_holds(o, 25, 110) && !tiled_object_holds(o, 40, 135), "it has a dent");
    o = tiled_object(m, "Line");
    test_ok(o.shape == "polyline" && array_length(o.points) == 6 && !tiled_object_holds(o, 110, 109), "a line");
    test_near(o.points[5], 100.5, "its last point");
    o = tiled_object(m, "Words");
    if (test_ok(o.shape == "text" && is_struct(o.text), "a text")) {
        v = o.text;
        test_same(v.text, "Hello & good\nmorning", "its words");
        test_ok(v.size == 12 && v.colour == make_colour_rgb(255, 128, 0) && v.wrap && v.bold && !v.italic && v.halign == "center" && v.valign == "bottom" && v.font == "Arial", "its looks");
    }
    o = tiled_object(m, "Tree");
    test_ok(o.shape == "tile" && o.class_name == "Tree" && tiled_tile_info(m, o.gid).tile_id == 2, "a tile, with its tile's class");
    // templates
    o = tiled_object(m, "Slime");
    test_ok(o.class_name == "Enemy" && o.properties[$ "hp"] == 3 && o.width == 24 && o.height == 40, "from a template");
    v = tiled_tile_info(m, o.gid);
    test_ok(v != undefined && v.tileset.name == "tall" && v.tile_id == 2, "its tileset came along");
    o = tiled_object(m, "Boss");
    test_ok(o.properties[$ "hp"] == 50 && o.properties[$ "loot"] == "gel" && o.width == 48 && o.height == 80, "what it changed");
    o = tiled_object(m, "Zone");
    test_ok(o.width == 40 && o.properties[$ "wind"] == 1.5 && o.class_name == "Zone", "from a .tj template");
    o = tiled_object(m, "Wall");
    test_ok(o.class_name == "Wall" && o.properties[$ "strength"] == 9 && o.properties[$ "solid"] == true, "with its tile's properties");
}

// ---- finding ---------------------------------------------------------------------------------------

function test_objects() {
    var m = global.test.named[$ "things.tmx"], l = tiled_layer(m, "Shapes"), o;
    test_same(array_length(m.objects), 13, "all objects");
    test_same(array_length(tiled_objects(m, "Enemy")), 2, "enemies");
    test_same(array_length(tiled_objects(m, "Enemy", "Shapes")), 2, "enemies on the layer");
    test_same(array_length(tiled_objects(m, undefined, l)), 13, "on the layer");
    test_same(tiled_layer(m, 1), l, "layer by number");
    o = tiled_object_at(m, 50 + 5, 72 + 7);
    test_ok(o == undefined, "nothing there");
    o = tiled_object_at(m, 0 + 5, 40 + 7);
    test_ok(o != undefined, "something there");
    if (o != undefined) test_same(o.name, "Box", "with the layer's offset");
    test_same(tiled_object_at(m, 5, 47, "Zone"), undefined, "nothing of that class there");
    // a cell of an isometric map
    m = global.test.named[$ "things_iso.tmx"];
    o = tiled_object(m, "Cell");
    var c = tiled_to_pixel(m, 2, 1);
    test_near((o.points[0] + o.points[4]) / 2, c.x, "isometric object x");
    test_near((o.points[1] + o.points[5]) / 2, c.y, "isometric object y");
    // names of layers in groups
    m = global.test.named[$ "layers.tmx"];
    test_ok(tiled_layer(m, "Group/Inner/Deep") != undefined && tiled_layer(m, "Group/Inner/Deep") == tiled_layer(m, "Deep"), "a layer in groups");
    test_same(tiled_layer(m, "Group/Deep"), undefined, "not that way");
}

function test_tiles() {
    var m = global.test.named[$ "flips.tmx"], g, f, i, _x;
    test_same(tiled_gid(m, "boxes", 3), 4, "a tile number");
    test_same(tiled_gid(m, 1, 0), 40, "by place");
    test_same(tiled_gid(m, "nothing", 0), 0, "no such tileset");
    for (i = 0; i < 8; i++) {
        g = tiled_gid(m, "boxes", 5, i >= 4, (i div 2) mod 2 == 1, i mod 2 == 1);
        f = tiled_tile_flips(g);
        test_ok(f.flip_x == (i >= 4) && f.flip_y == ((i div 2) mod 2 == 1) && f.diagonal == (i mod 2 == 1) && !f.turn_120, "flips " + string(i));
        test_same(tiled_tile_info(m, g).tile_id, 5, "the tile without flips");
    }
    f = tiled_tile_info(m, 2);
    test_ok(f.class_name == "Wall" && f.properties[$ "strength"] == 5 && f.width == 24, "what a tile knows");
    test_same(array_length(tiled_tile_info(m, 4).shapes), 2, "its shapes");
    test_ok(tiled_tile_info(m, 7).animated && !tiled_tile_info(m, 8).animated, "whether it moves");
    test_same(tiled_tile_info(m, 30), undefined, "a number between two tilesets");
    _x = tiled_tile_at(m, "Flips", 24 * 3 + 5, 24 * 2 + 5);
    test_same(_x, tiled_tile_get(m, "Flips", 3, 2), "the tile at a point");
    test_same(tiled_tile_at(m, "Flips", -1, 5), 0, "nothing outside");
    m = global.test.named[$ "layers.tmx"];
    test_same(tiled_tile_at(m, "Back", 24 * 3 - 4 + 1, 24 * 2 + 2 + 1), tiled_tile_get(m, "Back", 3, 2), "with an offset");
}

/// Cells to pixels and back, on every kind of map.
function test_places() {
    var list = ["flips", "iso", "stagger_x_odd", "stagger_x_even", "stagger_y_odd", "stagger_y_even", "hex_x_odd", "hex_x_even", "hex_y_odd", "hex_y_even", "oblique", "oblique_both"], i, _x, _y, m, p, c, bad, k, q, e, s;
    random_set_seed(3);
    for (i = 0; i < array_length(list); i++) {
        m = global.test.named[$ list[i] + ".tmx"];
        bad = 0;
        s = __tiled_cell_shape(m);
        for (_y = -4; _y < 6; _y++) for (_x = -4; _x < 6; _x++) {
            p = tiled_to_pixel(m, _x, _y);
            c = tiled_to_cell(m, p.x, p.y);
            if (c.x != _x || c.y != _y) bad++;
            // points between the middle and the corners belong to the cell too
            q = __tiled_cell_corner(m, _x, _y);
            for (k = 0; k < array_length(s); k += 2) {
                e = random(0.95);
                c = tiled_to_cell(m, lerp(p.x, q[0] + s[k], e), lerp(p.y, q[1] + s[k + 1], e));
                if (c.x != _x || c.y != _y) bad++;
            }
        }
        test_same(bad, 0, list[i] + ": cells and pixels");
    }
}

function test_changing() {
    var a = tiled_load("test/save_csv.tmx"), b = global.test.named[$ "flips.tmx"], _x, _y, l, m, g;
    if (!test_ok(a != undefined, "loads")) return;
    a.time = 0;
    if (!tiled_ready(a)) return;
    l = tiled_layer(a, "Ground");
    // turn it into the layer of another map, tile by tile, with drawing in between
    for (_y = 0; _y < 9; _y++) {
        for (_x = 0; _x < 13; _x++) tiled_tile_set(a, l, _x, _y, _x < 8 && _y < 5 ? tiled_tile_get(b, "Flips", _x, _y) : 0);
        m = test_canvas(0, 0, 40, 40);
        tiled_draw(a);
        test_canvas_end();
        surface_free(m);
    }
    global.test.pair = [a, b];
    test_twice("after_changes", 192, 120, function() { tiled_draw(global.test.pair[0]); }, function() { tiled_draw_layer(global.test.pair[1], "Flips"); });
    // far outside, also at negative places
    g = tiled_gid(a, "boxes", 1);
    test_ok(tiled_tile_set(a, "Ground", -100, -70, g) && tiled_tile_set(a, "Ground", 200, 90, g), "outside");
    test_same(tiled_tile_get(a, l, -100, -70), g, "it is there");
    test_same(tiled_tile_get(a, l, 200, 90), g, "it is there too");
    test_same(tiled_tile_get(a, l, 3, 2), tiled_tile_get(b, "Flips", 3, 2), "the others stay");
    test_twice("after_growing", 192, 120, function() { tiled_draw(global.test.pair[0]); }, function() { tiled_draw_layer(global.test.pair[1], "Flips"); });
    tiled_free(a);
    // on a map where tiles overlap
    a = tiled_load("test/iso.tmx");
    b = global.test.named[$ "iso.tmx"];
    a.time = 0;
    if (tiled_ready(a)) {
        m = test_canvas(0, 0, 40, 40);
        tiled_draw(a);
        test_canvas_end();
        surface_free(m);
        g = tiled_tile_get(a, "Ground", 4, 3);
        tiled_tile_set(a, "Ground", 4, 3, g == 3 ? 4 : 3);
        global.test.pair = [a, b];
        tiled_tile_set(a, "Ground", 4, 3, g);
        test_twice("iso_changed_back", 384, 192, function() { tiled_draw(global.test.pair[0]); }, function() { tiled_draw(global.test.pair[1]); });
    }
    tiled_free(a);
}

// ---- drawing ---------------------------------------------------------------------------------------

/// A part of a map looks like that part of the whole map: nothing is left out at the edges, zoomed or not.
function test_view() {
    var list = ["order_right-down", "iso", "hex_y_odd", "stagger_x_even", "oblique_both", "layers", "objects_index"], i, j, m, whole, part, cut, _x, _y, w, h, n, far;
    random_set_seed(9);
    for (i = 0; i < array_length(list); i++) {
        m = global.test.named[$ list[i] + ".tmx"];
        whole = test_canvas(-60, -60, 420, 360);
        tiled_draw(m);
        test_canvas_end();
        for (j = 0; j < 4; j++) {
            w = 50 + irandom(60);
            h = 40 + irandom(60);
            _x = irandom(400 - w);
            _y = irandom(340 - h);
            part = test_canvas(_x - 60, _y - 60, w, h);
            tiled_draw(m);
            test_canvas_end();
            cut = surface_create(w, h);
            gpu_set_blendenable(false);   // browsers would mix it with what is there
            surface_copy_part(cut, 0, 0, whole, _x, _y, w, h);
            gpu_set_blendenable(true);
            n = test_compare(cut, part);
            if (!test_ok(n == 0, list[i] + ": " + string(n) + " pixels differ in a part of it")) test_save_surface(part, "part_" + list[i]);
            surface_free(part);
            surface_free(cut);
        }
        surface_free(whole);
        far = test_canvas(90000, 90000, 100, 100);
        if (list[i] != "layers") test_same(tiled_draw(m), 0, list[i] + " far away costs nothing");
        test_canvas_end();
        surface_free(far);
    }
    // drawn at another place, with a world matrix too
    global.test.pair = [global.test.named[$ "order_right-down.tmx"]];
    test_twice("moved", 300, 260, function() { tiled_draw(global.test.pair[0], 30, 40); }, function() {
        var w = matrix_get(matrix_world);
        matrix_set(matrix_world, matrix_build(20, 30, 0, 0, 0, 0, 1, 1, 1));
        tiled_draw(global.test.pair[0], 10, 10);
        test_same(matrix_get(matrix_world)[12], 20, "the world matrix is put back");
        matrix_set(matrix_world, w);
    });
    // layer by layer
    test_twice("layer_by_layer", 216, 168, function() { tiled_draw(global.test.pair[0]); }, function() {
        var m = global.test.pair[0], i;
        for (i = 0; i < array_length(m.layers); i++) tiled_draw_layer(m, m.layers[i]);
    });
    global.test.pair = [global.test.named[$ "layers.tmx"]];
    test_twice("groups", 288, 192, function() { tiled_draw(global.test.pair[0]); }, function() {
        var m = global.test.pair[0], i;
        for (i = 0; i < array_length(m.layers); i++) if (m.layers[i].parent == undefined && m.layers[i].shown) tiled_draw_layer(m, m.layers[i]);
    });
    // the background fills the view
    m = global.test.named[$ "layers.tmx"];
    m.draw_background = true;
    whole = test_canvas(5000, 5000, 20, 20);
    tiled_draw_background(m);
    test_canvas_end();
    m.draw_background = false;
    test_same(surface_getpixel(whole, 10, 10), make_colour_rgb(32, 48, 64), "the background");
    surface_free(whole);
}

/// With parallax a layer lies where the formula in Tiled's manual says.
function test_parallax() {
    global.test.pair = [global.test.named[$ "parallax.tmx"]];
    test_twice("parallax", 200, 160, function() { tiled_draw(global.test.pair[0]); }, function() {
        // the view's middle is (100, 80), the map's point is (40, 30), the factors are 0.5 * 0.5 and 1.5
        var l = tiled_layer(global.test.pair[0], "Ground"), g = l.parent;
        l.parallax_x = 1;
        l.parallax_y = 1;
        g.parallax_x = 1;
        tiled_draw(global.test.pair[0], (1 - 0.25) * (100 - 40), (1 - 1.5) * (80 - 30));
        l.parallax_x = 0.5;
        l.parallax_y = 1.5;
        g.parallax_x = 0.5;
    });
}

function test_sorted() {
    var m = tiled_load("test/order_right-down.tmx"), things = [], i, seen = [], s;
    m.time = 0;
    if (!tiled_ready(m)) return;
    global.test.pair = [m, []];
    test_twice("sorted_nobody", 216, 168, function() { tiled_draw_layer(global.test.pair[0], "Tall"); }, function() { tiled_draw_sorted(global.test.pair[0], "Tall", []); });
    for (i = 0; i < 6; i++) array_push(things, { x: 10, y: (i * 77) mod 160, number: i });
    s = test_canvas(0, 0, 216, 168);
    tiled_draw_sorted(m, "Tall", things, function(t) { array_push(global.test.pair[1], t.y); });
    test_canvas_end();
    surface_free(s);
    seen = global.test.pair[1];
    test_same(array_length(seen), 6, "everybody is drawn");
    for (i = 1; i < array_length(seen); i++) test_ok(seen[i - 1] <= seen[i], "from top to bottom");
    tiled_free(m);
}

// ---- solid -----------------------------------------------------------------------------------------

function test_solid() {
    var m = global.test.named[$ "solid.tmx"], c = new TiledCollider(m), r, i, a, n;
    // 2: a full tile. 3: a slope. 4: a circle and a bar. 5: one way. 6: an L
    r = c.point(12, 12);
    if (test_ok(r != undefined, "a wall")) test_ok(r.cell_x == 0 && r.cell_y == 0 && r.gid == 2, "which one");
    test_same(c.point(60, 60), undefined, "nothing");
    test_ok(c.point(9 * 24 + 20, 4 * 24 + 20) != undefined && c.point(9 * 24 + 4, 4 * 24 + 4) == undefined, "a slope is half solid");
    test_ok(c.point(2 * 24 + 12, 5 * 24 + 12) != undefined && c.point(2 * 24 + 1, 5 * 24 + 1) == undefined, "a circle");
    test_ok(c.point(24 + 2, 6 * 24 + 20) != undefined && c.point(24 + 20, 6 * 24 + 20) == undefined && c.point(24 + 20, 6 * 24 + 3) != undefined, "a shape with a dent");
    test_ok(c.rectangle(24, 24, 100, 40) == undefined && c.rectangle(23, 24, 100, 40) != undefined, "a rectangle lies against the wall");
    test_ok(c.circle(34, 34, 9.9) == undefined && c.circle(34, 34, 10.5) != undefined, "a circle near walls");
    test_ok(c.circle(9 * 24 + 2, 4 * 24 + 2, 10) == undefined && c.circle(9 * 24 + 2, 4 * 24 + 2, 16) != undefined, "a circle over the slope");
    r = c.ray(60, 60, 60, 1000);
    if (test_ok(r != undefined, "a ray down")) test_ok(r.normal_y < -0.9 && r.what.gid > 0, "its normal");
    r = c.ray(40, 40, 240, 40);
    if (test_ok(r == undefined, "a short ray hits nothing") == false) test_log(string(r.x));
    r = c.ray(40, 40, 5000, 40);
    test_ok(r != undefined, "a long ray");
    if (r != undefined) test_near(r.x, 264, "where it hits", 0.01);
    r = c.ray(8 * 24 + 12, 24, 8 * 24 + 12 + 72, 24 + 72);
    if (test_ok(r != undefined, "a ray to the slope")) test_near(r.normal_x, -r.normal_y * -1, "the slope's normal is slanted", 1);
    // a changed tile counts at once
    tiled_tile_set(m, "Walls", 2, 2, 2);
    test_ok(c.point(60, 60) != undefined, "a new wall");
    tiled_tile_set(m, "Walls", 2, 2, 0);
    test_same(c.point(60, 60), undefined, "it is gone");
    // isometric, with a solid layer
    m = global.test.named[$ "solid_iso.tmx"];
    c = new TiledCollider(m);
    a = tiled_to_pixel(m, 3, 3);
    n = tiled_to_pixel(m, 2, 2);
    test_ok(c.point(a.x, a.y) != undefined && c.point(n.x, n.y) == undefined, "isometric cells");
    r = c.move(n.x - 3, n.y - 3, 6, 6, 200, 0);
    test_ok(r.x > n.x + 10 && r.x < n.x + 120 && c.rectangle(r.x, r.y, 6, 6) == undefined, "slides along a slanted wall");
    // objects
    m = global.test.named[$ "things.tmx"];
    c = new TiledCollider(m);
    r = c.point(50 + 5, 191 + 7);
    if (test_ok(r != undefined, "a solid object")) test_same(r.object.name, "Solid", "which one");
    test_ok(c.point(250 + 5, 170 + 7) != undefined, "an object with a solid tile");
    test_same(c.point(120 + 5, 35 + 7), undefined, "others aren't solid");
    c = new TiledCollider(m, { layers: ["Shapes"] });
    test_ok(c.point(120 + 5, 35 + 7) != undefined, "all on a named layer are");
    test_ok(c.point(20 + 5, 138 + 7) != undefined && c.point(40 + 5, 135 + 7) == undefined, "a polygon with a dent");
}

function test_moving() {
    var c = new TiledCollider(global.test.named[$ "solid.tmx"]), r, i, _x, _y, last;
    r = c.move(100, 30, 10, 14, 20, 3);
    test_ok(r.x == 120 && r.y == 33 && !r.on_floor && !r.on_wall, "free");
    r = c.move(200, 40, 10, 14, 500, 0);
    test_near(r.x + 10, 264, "to the wall", 0.02);
    test_ok(r.on_wall && r.normal_x == -1 && r.what.cell_x == 11, "it says so");
    r = c.move(200, 40, 10, 14, 90000, 7);
    test_near(r.x + 10, 264, "very fast, and slides", 0.02);
    test_ok(r.y > 40, "down along it");
    r = c.move(150, 40, 10, 14, 0, 900);
    test_near(r.y + 14, 168, "falls to the floor", 0.02);
    test_ok(r.on_floor, "on the floor");
    r = c.move(150, 40, 10, 14, 0, -900);
    test_near(r.y, 24, "to the ceiling", 0.02);
    test_ok(r.on_ceiling, "at the ceiling");
    // one way: from above, not from below
    r = c.move(80, 40, 10, 14, 0, 900);
    test_near(r.y + 14, 72, "lands on the platform", 0.02);
    r = c.move(80, 90, 10, 14, 0, -60);
    test_near(r.y, 30, "jumps through it from below", 0.02);
    r = c.move(80, 65, 10, 14, 0, 30);
    test_near(r.y, 95, "falls out when it is inside", 0.02);
    // the slope goes up to the right from (168, 168) to (240, 96): a walker keeps its speed
    _x = 150;
    _y = 168 - 14 - 1 / 128;
    for (i = 0; i < 40; i++) {
        r = c.move(_x, _y, 10, 14, 2, 1, 4);
        test_ok(r.on_floor, "on the floor, step " + string(i));
        if (r.x + 10 < 240) test_near(r.x, _x + 2, "full speed, step " + string(i), 0.05);
        _x = r.x;
        _y = r.y;
    }
    test_near(_y + 14, 168 - (_x + 10 - 168), "up the slope", 0.1);
    last = _y;
    r = c.move(_x, _y, 10, 14, 0, 6, 4);
    test_ok(abs(r.y - last) < 0.05 && abs(r.x - _x) < 0.05, "doesn't slide down when it stands");
    for (i = 0; i < 30; i++) {
        r = c.move(_x, _y, 10, 14, -2, 0.5, 4);
        test_ok(r.on_floor, "sticks to the slope going down, step " + string(i));
        _x = r.x;
        _y = r.y;
    }
    // out of a wall that was built around it
    r = c.move(20, 60, 10, 14, 0, 0);
    test_near(r.x, 24, "pushed out", 0.02);
}

/// A box that walks at random never ends up inside something.
function test_walks() {
    var names = ["solid", "solid_iso"], i, j, m, c, _x, _y, r, bad = 0, p, side;
    random_set_seed(21);
    for (i = 0; i < 2; i++) {
        m = global.test.named[$ names[i] + ".tmx"];
        c = new TiledCollider(m);
        p = tiled_to_pixel(m, 2, 2);
        _x = p.x - 4;
        _y = p.y - 5;
        for (j = 0; j < 700; j++) {
            side = j mod 3 == 0 ? undefined : (j mod 3) * 2;
            r = c.move(_x, _y, 8, 10, random_range(-40, 40), random_range(-40, 40), side);
            _x = r.x;
            _y = r.y;
            r = c.rectangle(_x, _y, 8, 10);
            if (r != undefined) if (r.gid != 5) bad++;
            r = tiled_to_cell(m, _x + 4, _y + 5);
            if (r.x < 0 || r.y < 0 || r.x > 11 || r.y > 7) bad++;
        }
        test_same(bad, 0, names[i] + ": always in the free");
    }
}

// ---- the rest --------------------------------------------------------------------------------------

function test_own_sprites() {
    var t = global.test, s = test_canvas(0, 0, 163, 109), own, a;
    // a sprite made here in the place of boxes.png
    draw_clear_alpha(c_white, 1);
    own = sprite_create_from_surface(s, 0, 0, 163, 109, false, false, 0, 0);
    test_canvas_end();
    surface_free(s);
    a = tiled_load("test/save_csv.tmx", { images: { "boxes.png": own } });
    if (test_ok(a != undefined, "with a sprite of the game")) {
        test_same(a.tilesets[0].image.sprite, own, "it is used");
        s = test_canvas(0, 0, 312, 216);
        tiled_draw(a);
        test_canvas_end();
        surface_free(s);
        tiled_free(a);
        test_ok(sprite_exists(own), "and isn't deleted with the map");
    }
    t.own = own;
    a = tiled_load("test/save_csv.tmx", { images: function(path) { return path == "test/boxes.png" ? global.test.own : undefined; } });
    if (test_ok(a != undefined, "from a function")) {
        test_same(a.tilesets[0].image.sprite, own, "it is used too");
        tiled_free(a);
    }
    sprite_delete(own);
}

function test_worlds() {
    var w = tiled_world_load("test/all.world"), m, i, n, s;
    if (!test_ok(w != undefined, "a world: " + tiled_error())) return;
    test_same(array_length(w.maps), 3, "its maps");
    test_same(w.properties[$ "planet"], "Moon", "its properties");
    m = tiled_world_update(w, 0, 0, 100, 100, 50);
    if (test_ok(m != undefined, "loads the map in view")) test_same(m.file, "test/save_csv.tmx", "which one");
    test_same(tiled_world_update(w, 0, 0, 100, 100, 50), undefined, "nothing more to load");
    m = tiled_world_update(w, 250, 0, 100, 100, 50);
    if (test_ok(m != undefined, "loads the next one")) test_same(m.x, 312, "where it lies");
    s = test_canvas(250, 0, 100, 100);
    tiled_world_draw(w);
    test_canvas_end();
    surface_free(s);
    tiled_world_update(w, 2000, -400, 100, 100, 50);
    test_ok(w.maps[0].map == undefined && w.maps[2].map != undefined, "frees what is far away");
    test_ok(w.maps[2].width > 0, "knows its size now");
    tiled_world_free(w);
    // by pattern
    w = tiled_world_load("test/pattern.world", { files: ["room-0-0.tmx", "room-1-0.tmx", "room--1-2.tmx", "room-1.tmx", "iso.tmx", "room-1-0.tmj"] });
    test_same(array_length(w.maps), 3, "maps by pattern");
    n = 0;
    for (i = 0; i < array_length(w.maps); i++) if (w.maps[i].file == "test/room--1-2.tmx" && w.maps[i].x == -302 && w.maps[i].y == 452) n++;
    test_same(n, 1, "where they lie");
    if (!test_web()) {
        w = tiled_world_load("test/pattern.world");
        test_same(array_length(w.maps), 3, "finds the files itself");
    }
    tiled_world_free(w);
}

function test_instances() {
    var m = tiled_load("test/things.tmx"), list, o, i, _x, _y, n, spr = object_get_sprite(obj_test_thing), p, a, c, q;
    m.time = 0;
    list = tiled_place(m, { objects: { "Enemy": obj_test_thing, "Tree": obj_test_thing, "Box": obj_test_thing, "Hero": obj_test_thing, "Wall": obj_test_thing }, x: 100, y: 50 });
    test_same(array_length(list), 6, "how many instances");
    o = tiled_object(m, "Slime").instance;
    if (test_ok(instance_exists(o), "an instance for the slime")) {
        test_same(o.hp, 3, "a property as a variable");
        test_same(o.in_create, 3, "it was there in the Create event");
        test_same(o.tiled.name, "Slime", "its object");
        test_near(o.bbox_left, 60 + 5 + 100, "its place", 1);
        test_near(o.sprite_height, 40, "its size", 0.01);
        test_same(o.called, 1, "on_tiled_ready was called");
        test_same(o.layer, tiled_place_layer(m, "Shapes"), "on the object layer's layer");
    }
    // every way an object can lie: the sprite covers the object's outline
    test_same(tiled_property(m, "hero").instance.object_index, obj_test_thing, "an object that a property names has an instance");
    tiled_free(m);
    test_same(instance_number(obj_test_thing), 0, "the instances go with the map");
    test_same(instance_number(obj_tiled_layer), 0, "the layers too");
    m = tiled_load("test/objects_index.tmx");
    list = tiled_spawn(m, { objects: function(o) { return obj_test_thing; }, layer: "Instances" });
    n = 0;
    for (i = 0; i < array_length(list); i++) {
        a = list[i];
        q = a.tiled.points;
        // the sprite's corner (0, 0) and its right end, through its scale and angle
        for (c = 0; c < 4; c++) {
            _x = ((c == 1 || c == 2 ? sprite_get_width(spr) : 0) - sprite_get_xoffset(spr)) * a.image_xscale;
            _y = ((c > 1 ? sprite_get_height(spr) : 0) - sprite_get_yoffset(spr)) * a.image_yscale;
            p = [a.x + _x * dcos(a.image_angle) + _y * dsin(a.image_angle), a.y - _x * dsin(a.image_angle) + _y * dcos(a.image_angle)];
            // it must be the outline's corner that shows this corner of the tile
            o = [c == 1 || c == 2 ? 1 : 0, c > 1 ? 1 : 0];
            var f = tiled_tile_flips(a.tiled.gid);
            if (f.diagonal) o = [o[1], o[0]];
            if (f.flip_x) o[0] = 1 - o[0];
            if (f.flip_y) o[1] = 1 - o[1];
            o = o[1] == 0 ? (o[0] == 0 ? 0 : 2) : (o[0] == 0 ? 6 : 4);
            if (abs(p[0] - q[o]) > 0.01 || abs(p[1] - q[o + 1]) > 0.01) n++;
        }
    }
    test_same(n, 0, "sprites cover their objects, turned and flipped");
    test_ok(array_length(list) > 20, "many of them");
    tiled_free(m);
}

/// The GameMaker layers of tiled_place draw the same picture as tiled_draw.
function test_placed() {
    var m = tiled_load("test/layers.tmx"), list_all = [], i;
    m.time = 0;
    tiled_place(m, { x: 7, y: 9, depth: 50 });
    with (obj_tiled_layer) if (map == m) array_push(list_all, id);
    array_sort(list_all, function(a, b) { return layer_get_depth(b.layer) - layer_get_depth(a.layer); });
    test_ok(array_length(list_all) > 3, "a GameMaker layer for each layer");
    test_same(layer_get_depth(list_all[0].layer), 50, "the depth of the backmost one");
    global.test.pair = [m, list_all];
    test_twice("placed", 300, 220, function() { tiled_draw(global.test.pair[0], 7, 9); }, function() {
        var i, list_all = global.test.pair[1];
        for (i = 0; i < array_length(list_all); i++) with (list_all[i]) event_perform(ev_draw, 0);
    });
    tiled_free(m);
    test_same(instance_number(obj_tiled_layer), 0, "they go with the map");
}

function test_speed() {
    var t = get_timer(), m = tiled_load("test/large_zstd.tmx"), a, b, i, s, steps = 0;
    a = (get_timer() - t) / 1000;
    if (!tiled_ready(m)) return;
    s = test_canvas(0, 0, 1280, 720);
    t = get_timer();
    tiled_draw(m);
    b = (get_timer() - t) / 1000;
    t = get_timer();
    for (i = 0; i < 100; i++) steps = tiled_draw(m, -i, 0);
    t = (get_timer() - t) / 100000;
    test_canvas_end();
    surface_free(s);
    test_log("     18000 tiles: loads in " + string(a) + " ms, first draw " + string(b) + " ms, then " + string(t) + " ms with " + string(steps) + " drawing steps");
    test_ok(steps <= 20, "few drawing steps: " + string(steps));
    tiled_free(m);
}

function test_freeing() {
    var t = global.test, i, names = struct_get_names(t.pics);
    for (i = 0; i < array_length(t.maps); i++) tiled_free(t.maps[i]);
    for (i = 0; i < array_length(names); i++) sprite_delete(t.pics[$ names[i]]);
    t.maps = [];
    t.pics = {};
    test_same(array_length(struct_get_names(__tiled_global().images)), 0, "no picture is left");
}
