// Several maps that lie side by side (.world files), and loading a map again while you work on it.

/// @func tiled_world_load(file, [options])
/// @desc Loads a .world file: which maps there are and where they lie. The maps themselves are loaded by `tiled_world_update`.
/// @param {String} file
/// @param {Struct} [options] as in `tiled_load`, used for its maps. `files`: an array with file names to compare with the world's
/// patterns, needed in browsers, where a game can't list files
/// @returns {Struct} { file, maps, properties, options }, or undefined. Each of `maps` is { file, x, y, width, height, map }
function tiled_world_load(file, options = {}) {
    var g = __tiled_global();
    g.error = "";
    var root = __tiled_document(file), w, list, i, s, folder = __tiled_folder(file), j, files, f, m, v;
    if (root == undefined) return undefined;
    if (!is_array(root[$ "maps"]) && !is_array(root[$ "patterns"])) {
        __tiled_fail(file + " is not a world");
        return undefined;
    }
    w = { file: file, maps: [], properties: __tiled_properties(root[$ "properties"], folder), options: options };
    list = __tiled_arr(root, "maps");
    for (i = 0; i < array_length(list); i++) {
        s = list[i];
        array_push(w.maps, { file: __tiled_path(folder, __tiled_str(s, "fileName")), x: __tiled_num(s, "x"), y: __tiled_num(s, "y"), width: __tiled_num(s, "width"), height: __tiled_num(s, "height"), map: undefined, failed: false });
    }
    list = __tiled_arr(root, "patterns");
    if (array_length(list) > 0) {
        files = options[$ "files"];
        if (!is_array(files)) {
            files = [];
            f = file_find_first(folder + "*", 0);
            while (f != "" && array_length(files) < 100000) {
                array_push(files, f);
                f = file_find_next();
            }
            file_find_close();
            array_sort(files, true);
        }
        for (i = 0; i < array_length(list); i++) {
            s = list[i];
            m = [__tiled_num(s, "multiplierX", 1), __tiled_num(s, "multiplierY", 1)];
            for (j = 0; j < array_length(files); j++) {
                v = __tiled_match(__tiled_str(s, "regexp"), files[j]);
                if (array_length(v) < 2) continue;
                array_push(w.maps, { file: __tiled_path(folder, files[j]), x: v[0] * m[0] + __tiled_num(s, "offsetX"), y: v[1] * m[1] + __tiled_num(s, "offsetY"), width: __tiled_num(s, "mapWidth", abs(m[0])), height: __tiled_num(s, "mapHeight", abs(m[1])), map: undefined, failed: false });
            }
        }
    }
    return w;
}

/// @ignore The numbers that a pattern such as "map-(\d+)-(\d+)\.tmx" finds in a name; none when it doesn't fit. Knows plain letters,
/// "\." and groups of digits.
function __tiled_match(pattern, name) {
    var i = 1, at = 1, out = [], c, e, d, n = string_length(pattern), size = string_length(name);
    while (i <= n) {
        c = string_char_at(pattern, i);
        if (c == "^" || c == "$") { i++; continue; }
        if (c == "(") {
            e = i;
            while (e <= n && string_char_at(pattern, e) != ")") e++;
            c = string_copy(pattern, i + 1, e - i - 1);
            i = e + 1;
            if (string_pos("\\d", c) == 0 && string_pos("[0-9]", c) == 0) return [];
            d = "";
            if (string_char_at(name, at) == "-" && string_char_at(c, 1) == "-") {
                d = "-";
                at++;
            }
            while (at <= size && string_pos(string_char_at(name, at), "0123456789") > 0) {
                d += string_char_at(name, at);
                at++;
            }
            if (d == "" || d == "-") return [];
            array_push(out, real(d));
            continue;
        }
        if (at > size) return [];
        if (c == "\\") {
            i++;
            c = string_char_at(pattern, i);
        }
        else if (c == ".") c = string_char_at(name, at);
        if (string_char_at(name, at) != c) return [];
        at++;
        i++;
    }
    return at == size + 1 ? out : [];
}

/// @func tiled_world_update(world, x, y, width, height, [margin])
/// @desc Loads the maps that touch a rectangle (the camera's, say) and frees those that are far from it. Call it every step or now
/// and then: at most one map is loaded per call, the nearest first.
/// @param {Struct} world
/// @param {Real} x
/// @param {Real} y
/// @param {Real} width
/// @param {Real} height
/// @param {Real} [margin] how much further around to load, in pixels. Maps are freed at twice that distance
/// @returns {Struct} the entry of `world.maps` that was loaded in this call, or undefined. Use it to spawn its objects
function tiled_world_update(world, x, y, width, height, margin = 256) {
    var i, m, near = undefined, best = infinity, d;
    for (i = 0; i < array_length(world.maps); i++) {
        m = world.maps[i];
        d = max(m.x - (x + width), x - (m.x + m.width), m.y - (y + height), y - (m.y + m.height), 0);
        if (m.map == undefined) {
            if (d <= margin && d < best && !m.failed) {
                best = d;
                near = m;
            }
        }
        else if (d > margin * 2 + 1) {
            tiled_free(m.map);
            m.map = undefined;
        }
    }
    if (near == undefined) return undefined;
    near.map = tiled_load(near.file, world.options);
    if (near.map == undefined) {
        near.failed = true;
        return undefined;
    }
    if (near.width <= 0) near.width = near.map.pixel_width;
    if (near.height <= 0) near.height = near.map.pixel_height;
    return near;
}

/// @func tiled_world_draw(world)
/// @desc Draws the maps of a world that are loaded, each at its place.
/// @param {Struct} world
function tiled_world_draw(world) {
    for (var i = 0; i < array_length(world.maps); i++) if (world.maps[i].map != undefined) tiled_draw(world.maps[i].map, world.maps[i].x, world.maps[i].y);
}

/// @func tiled_world_free(world)
/// @desc Frees all maps of a world.
/// @param {Struct} world
function tiled_world_free(world) {
    for (var i = 0; i < array_length(world.maps); i++) if (world.maps[i].map != undefined) {
        tiled_free(world.maps[i].map);
        world.maps[i].map = undefined;
    }
}

/// @func tiled_changed(map, [seconds])
/// @desc For development: whether the map's file was saved again since it was loaded. Then free it, load it once more and go on
/// playing. To watch the file in your project's folder, switch on "Disable file system sandbox" and load it with its full path.
/// @param {Struct.TiledMap} map
/// @param {Real} [seconds] looks at the file only this often. Always false in browsers
/// @returns {Bool}
function tiled_changed(map, seconds = 1) {
    if (os_browser != browser_not_a_browser) return false;
    var w = map.__watch, b, h;
    if (w == undefined) {
        w = { at: current_time, hash: "" };
        map.__watch = w;
    }
    else if (current_time - w.at < seconds * 1000) return false;
    w.at = current_time;
    b = buffer_load(map.file);
    if (b < 0) return false;
    h = buffer_md5(b, 0, buffer_get_size(b));
    buffer_delete(b);
    if (w.hash == "" || h == w.hash) {
        w.hash = h;
        return false;
    }
    w.hash = h;
    return true;
}
