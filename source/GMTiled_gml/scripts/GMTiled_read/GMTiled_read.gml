// Reading of files: XML, JSON, properties, tile numbers. Nothing in here is needed from outside.
// An XML file becomes the same shape as Tiled's JSON files, so everything behind it knows one form only.

/// @ignore Loads a whole text file, or undefined.
function __tiled_text(file) {
    var b = buffer_load(file), t;
    if (b < 0) return undefined;
    var size = buffer_get_size(b);
    if (size < 1) {
        buffer_delete(b);
        return undefined;
    }
    // a mark at the start that some editors write
    var from = 0;
    if (size > 3 && buffer_peek(b, 0, buffer_u8) == 239 && buffer_peek(b, 1, buffer_u8) == 187) from = 3;
    var z = buffer_create(size - from + 1, buffer_fixed, 1);
    buffer_copy(b, from, size - from, z, 0);
    buffer_poke(z, size - from, buffer_u8, 0);
    buffer_seek(z, buffer_seek_start, 0);
    t = buffer_read(z, buffer_string);
    buffer_delete(b);
    buffer_delete(z);
    return t;
}

/// @ignore Reads a .tmx/.tsx/.tx or .tmj/.tsj/.tj/.json/.world file: undefined when it can't.
function __tiled_document(file) {
    var t = __tiled_text(file);
    if (t == undefined) {
        __tiled_fail("can't read " + file);
        return undefined;
    }
    return __tiled_document_text(t, file);
}

/// @ignore
function __tiled_document_text(t, file) {
    var i = 1, n = min(string_length(t), 200), c = "";
    while (i <= n) {
        c = string_char_at(t, i);
        if (c != " " && c != "\n" && c != "\r" && c != "\t") break;
        i++;
    }
    var r = undefined;
    if (c == "<") {
        r = __tiled_xml(t, file);
        if (r != undefined) r = __tiled_from_xml(r);
    }
    else if (c == "{") {
        r = __tiled_json(t);
        if (r == undefined) __tiled_fail(file + " is damaged JSON");
    }
    else __tiled_fail(file + " is neither XML nor JSON");
    return r;
}

/// @ignore
function __tiled_json(text) {
    static hides = undefined;
    var root = undefined, i;
    try {
        root = json_parse(text);
    }
    catch (_bad) {
        return undefined;
    }
    if (!is_struct(root)) return undefined;
    if (hides == undefined) {
        // in browsers json_parse can hide fields that are called like built-in variables
        hides = false;
        var names = ["x", "y", "id", "visible", "name", "type", "width", "height", "layers", "image", "opacity", "version", "value", "text"];
        for (i = 0; i < array_length(names); i++) {
            var one = json_parse("{\"" + names[i] + "\":7}");
            if (one[$ names[i]] != 7) hides = true;
        }
    }
    if (hides) __tiled_repair(root);
    return root;
}

/// @ignore Sets a field under any name. Browsers silently drop one that is called like a built-in variable that can't be written, as "id"
/// or "sprite_width": that one gets a "_" in front, and __tiled_get finds it.
function __tiled_keep(s, name, value) {
    if (name == "") return;
    s[$ name] = value;
    if (os_browser == browser_not_a_browser || is_undefined(value)) return;
    if (is_undefined(s[$ name])) s[$ "_" + name] = value;
}

/// @ignore
function __tiled_get(s, name) {
    var v = s[$ name];
    if (is_undefined(v) && os_browser != browser_not_a_browser) return s[$ "_" + name];
    return v;
}

/// @ignore Stores hidden fields again, under their names.
function __tiled_repair(v) {
    var i, n, f, names;
    if (is_array(v)) {
        n = array_length(v);
        for (i = 0; i < n; i++) if (is_struct(v[i]) || is_array(v[i])) __tiled_repair(v[i]);
        return;
    }
    if (!is_struct(v)) return;
    names = struct_get_names(v);
    n = array_length(names);
    for (i = 0; i < n; i++) {
        f = v[$ names[i]];
        if (f == undefined) {
            var search = { wanted: names[i], got: undefined };
            struct_foreach(v, method(search, function(_n, _v) { if (_n == wanted) got = _v; }));
            f = search.got;
            if (f != undefined) {
                struct_remove(v, names[i]);
                __tiled_keep(v, names[i], f);
            }
        }
        if (is_struct(f) || is_array(f)) __tiled_repair(f);
    }
}

// ---- fields ---------------------------------------------------------------------------------------

/// @ignore A number from a field that may hold text (XML) or a number (JSON).
function __tiled_num(s, key, normal = 0) {
    var v = __tiled_get(s, key);
    if (is_undefined(v) || is_struct(v) || is_array(v)) return normal;
    if (is_string(v)) return __tiled_real(v, normal);
    if (!is_numeric(v)) return normal;
    return real(v);
}

/// @ignore Text into a number, without stopping the game when it is none.
function __tiled_real(t, normal = 0) {
    if (t == "") return normal;
    if (t == "true") return 1;
    if (t == "false") return 0;
    try {
        return real(t);
    }
    catch (_bad) {
        return normal;
    }
}

/// @ignore
function __tiled_str(s, key, normal = "") {
    var v = __tiled_get(s, key);
    return is_string(v) ? v : normal;
}

/// @ignore
function __tiled_arr(s, key) {
    var v = __tiled_get(s, key);
    return is_array(v) ? v : [];
}

/// @ignore "#RRGGBB" or "#AARRGGBB" into [colour, alpha], or undefined.
function __tiled_colour(t) {
    static digits = "0123456789abcdef";
    if (!is_string(t)) return undefined;
    t = string_lower(string_replace_all(t, "#", ""));
    var n = string_length(t), v = [], i, a, b;
    if (n != 6 && n != 8) return undefined;
    for (i = 1; i < n; i += 2) {
        a = string_pos(string_char_at(t, i), digits) - 1;
        b = string_pos(string_char_at(t, i + 1), digits) - 1;
        if (a < 0 || b < 0) return undefined;
        array_push(v, a * 16 + b);
    }
    if (n == 6) return [make_colour_rgb(v[0], v[1], v[2]), 1];
    return [make_colour_rgb(v[1], v[2], v[3]), v[0] / 255];
}

/// @ignore Joins a folder and a relative path, and takes "../" out of it.
function __tiled_path(folder, file) {
    file = string_replace_all(file, "\\", "/");
    if (string_char_at(file, 1) == "/" || string_pos(":", file) > 0) return file;
    folder = string_replace_all(folder, "\\", "/");
    var parts = string_split(folder + file, "/"), out = [], i, n = array_length(parts), p;
    for (i = 0; i < n; i++) {
        p = parts[i];
        if (p == ".") continue;
        if (p == ".." && array_length(out) > 0) {
            if (out[array_length(out) - 1] != ".." && out[array_length(out) - 1] != "") {
                array_pop(out);
                continue;
            }
        }
        array_push(out, p);
    }
    return string_join_ext("/", out);
}

/// @ignore The folder of a file, with the last slash.
function __tiled_folder(file) {
    file = string_replace_all(file, "\\", "/");
    var i = string_length(file);
    while (i > 0 && string_char_at(file, i) != "/") i--;
    return string_copy(file, 1, i);
}

/// @ignore Tiled's list of properties into a struct with the values. Files stay relative to `folder`.
function __tiled_properties(list, folder) {
    var r = {}, i, p, v;
    if (!is_array(list)) return r;
    for (i = 0; i < array_length(list); i++) {
        p = list[i];
        if (!is_struct(p)) continue;
        v = p[$ "value"];
        __tiled_keep(r, __tiled_str(p, "name"), __tiled_value(v, __tiled_str(p, "type", "string"), folder));
    }
    return r;
}

/// @ignore One value: XML has only text, JSON has most of them right already.
function __tiled_value(v, kind, folder) {
    var i, out, c;
    switch (kind) {
        case "bool":
            if (is_string(v)) return v == "true" || v == "1";
            return is_numeric(v) ? bool(v) : false;
        case "int": case "float":
            if (is_string(v)) return __tiled_real(v);
            return is_numeric(v) ? real(v) : 0;
        case "object":
            return { __tiled_ref: is_string(v) ? __tiled_real(v) : (is_numeric(v) ? real(v) : 0) };   // becomes the object itself at the end of the loading
        case "color":
            c = __tiled_colour(v);
            return c == undefined ? c_black : c[0];
        case "file":
            if (!is_string(v) || v == "" || v == ".") return "";
            return __tiled_path(folder, v);
        case "class":
            // XML: a list of properties with types. JSON: a struct with the bare values.
            if (is_array(v)) return __tiled_properties(v, folder);
            return is_struct(v) ? v : {};
        case "list":
            out = [];
            if (is_array(v)) for (i = 0; i < array_length(v); i++) {
                c = v[i];
                if (is_struct(c) && !is_undefined(c[$ "type"])) array_push(out, __tiled_value(c[$ "value"], __tiled_str(c, "type"), folder));
                else array_push(out, c);
            }
            return out;
    }
    if (is_undefined(v)) return "";
    return v;
}

// ---- XML ------------------------------------------------------------------------------------------

/// @ignore Text into { tag, attr, kids, text }. Undefined (and an error) when the file is damaged.
function __tiled_xml(t, file) {
    var size = string_byte_length(t), b = buffer_create(size + 8, buffer_fixed, 1);
    buffer_fill(b, 0, buffer_u8, 0, size + 8);
    buffer_write(b, buffer_text, t);
    var root = undefined, stack = [], top = undefined, at = 0, c, from, stop, node, key, q, bad = "", closed, s;
    while (at < size && bad == "") {
        // text up to the next tag
        from = at;
        while (at < size && buffer_peek(b, at, buffer_u8) != 60) at++;
        if (at > from && top != undefined) {
            buffer_poke(b, at, buffer_u8, 0);
            buffer_seek(b, buffer_seek_start, from);
            s = buffer_read(b, buffer_string);
            top.text += __tiled_entities(s);
        }
        if (at >= size) break;
        at++;
        c = buffer_peek(b, at, buffer_u8);
        if (c == 63) {   // <? ... ?>
            while (at < size && buffer_peek(b, at, buffer_u8) != 62) at++;
            at++;
            continue;
        }
        if (c == 33) {   // <! : a comment, plain text, or a document type
            if (buffer_peek(b, at + 1, buffer_u8) == 45) {
                at += 3;
                while (at < size && !(buffer_peek(b, at, buffer_u8) == 45 && buffer_peek(b, at + 1, buffer_u8) == 45 && buffer_peek(b, at + 2, buffer_u8) == 62)) at++;
                at += 3;
            }
            else if (buffer_peek(b, at + 1, buffer_u8) == 91) {   // <![CDATA[ ... ]]>
                at += 8;
                from = at;
                while (at < size && !(buffer_peek(b, at, buffer_u8) == 93 && buffer_peek(b, at + 1, buffer_u8) == 93 && buffer_peek(b, at + 2, buffer_u8) == 62)) at++;
                if (at > from && top != undefined) {
                    buffer_poke(b, at, buffer_u8, 0);
                    buffer_seek(b, buffer_seek_start, from);
                    s = buffer_read(b, buffer_string);
                    top.text += s;
                }
                at += 3;
            }
            else {
                while (at < size && buffer_peek(b, at, buffer_u8) != 62) at++;
                at++;
            }
            continue;
        }
        if (c == 47) {   // </tag>
            at++;
            from = at;
            while (at < size && buffer_peek(b, at, buffer_u8) != 62) at++;
            if (at >= size || top == undefined) { bad = "a tag is closed that was never opened"; break; }
            buffer_poke(b, at, buffer_u8, 0);
            buffer_seek(b, buffer_seek_start, from);
            s = buffer_read(b, buffer_string);
            if (string_trim(s) != top.tag) { bad = "</" + s + "> where </" + top.tag + "> belongs"; break; }
            at++;
            array_pop(stack);
            top = array_length(stack) > 0 ? stack[array_length(stack) - 1] : undefined;
            continue;
        }
        // <tag key="value" ...>
        from = at;
        while (at < size) {
            c = buffer_peek(b, at, buffer_u8);
            if (c <= 32 || c == 62 || c == 47) break;
            at++;
        }
        if (at >= size || at == from) { bad = "it ends inside a tag"; break; }
        buffer_poke(b, at, buffer_u8, 0);
        buffer_seek(b, buffer_seek_start, from);
        s = buffer_read(b, buffer_string);
        node = { tag: s, attr: {}, kids: [], text: "" };
        closed = 0;
        while (at < size) {
            if (c <= 32) {
                at++;
                c = buffer_peek(b, at, buffer_u8);
                continue;
            }
            if (c == 62) { at++; closed = 1; break; }
            if (c == 47) {
                at++;
                while (at < size && buffer_peek(b, at, buffer_u8) != 62) at++;
                if (at < size) { at++; closed = 2; }
                break;
            }
            from = at;
            while (at < size && c > 32 && c != 61 && c != 62) {
                at++;
                c = buffer_peek(b, at, buffer_u8);
            }
            stop = at;
            while (at < size && c != 61 && c <= 32) {
                at++;
                c = buffer_peek(b, at, buffer_u8);
            }
            if (c != 61) { bad = "a value is missing"; break; }
            at++;
            c = buffer_peek(b, at, buffer_u8);
            while (at < size && c <= 32) {
                at++;
                c = buffer_peek(b, at, buffer_u8);
            }
            if (c != 34 && c != 39) { bad = "a value has no quotes"; break; }
            q = c;
            buffer_poke(b, stop, buffer_u8, 0);
            buffer_seek(b, buffer_seek_start, from);
            key = buffer_read(b, buffer_string);
            at++;
            from = at;
            while (at < size && buffer_peek(b, at, buffer_u8) != q) at++;
            if (at >= size) break;
            buffer_poke(b, at, buffer_u8, 0);
            buffer_seek(b, buffer_seek_start, from);
            s = buffer_read(b, buffer_string);
            __tiled_keep(node.attr, key, __tiled_entities(s));
            at++;
            c = buffer_peek(b, at, buffer_u8);
        }
        if (bad != "") break;
        if (closed == 0) { bad = "it ends inside a tag"; break; }
        if (top != undefined) array_push(top.kids, node);
        else if (root == undefined) root = node;
        if (closed == 1) {
            array_push(stack, node);
            top = node;
        }
    }
    buffer_delete(b);
    if (bad == "" && (root == undefined || top != undefined)) bad = "it ends too early";
    if (bad != "") {
        __tiled_fail(file + " is damaged: " + bad);
        return undefined;
    }
    return root;
}

/// @ignore &amp; and the like back into characters.
function __tiled_entities(s) {
    if (string_pos("&", s) == 0) return s;
    var parts = string_split(s, "&"), out = parts[0], j, e, code, n, i, base;
    for (j = 1; j < array_length(parts); j++) {
        s = parts[j];
        e = string_pos(";", s);
        code = string_copy(s, 1, e - 1);
        s = string_delete(s, 1, e);
        if (e == 0) out += "&";
        else switch (code) {
            case "amp": out += "&"; break;
            case "lt": out += "<"; break;
            case "gt": out += ">"; break;
            case "quot": out += "\""; break;
            case "apos": out += "'"; break;
            default:
                if (string_char_at(code, 1) == "#" && string_length(code) < 10) {
                    base = 10;
                    code = string_lower(string_delete(code, 1, 1));
                    if (string_char_at(code, 1) == "x") {
                        base = 16;
                        code = string_delete(code, 1, 1);
                    }
                    n = 0;
                    for (i = 1; i <= string_length(code); i++) n = n * base + max(0, string_pos(string_char_at(code, i), "0123456789abcdef") - 1);
                    if (n > 0 && n < 1114112) out += chr(n);
                }
                else out += "&" + code + ";";
        }
        out += s;
    }
    return out;
}

// ---- XML into the shape of the JSON files -----------------------------------------------------------

/// @ignore
function __tiled_from_xml(node) {
    var s = node.attr, i, k, n = array_length(node.kids), layers = [], sets = [];
    switch (node.tag) {
        case "map":
            for (i = 0; i < n; i++) {
                k = node.kids[i];
                if (k.tag == "tileset") array_push(sets, __tiled_from_xml_tileset(k));
                else if (k.tag == "properties") s[$ "properties"] = __tiled_from_xml_properties(k);
                else {
                    k = __tiled_from_xml_layer(k);
                    if (k != undefined) array_push(layers, k);
                }
            }
            s[$ "layers"] = layers;
            s[$ "tilesets"] = sets;
            s[$ "type"] = "map";
            return s;
        case "tileset":
            s = __tiled_from_xml_tileset(node);
            s[$ "type"] = "tileset";
            return s;
        case "template":
            for (i = 0; i < n; i++) {
                k = node.kids[i];
                if (k.tag == "tileset") s[$ "tileset"] = __tiled_from_xml_tileset(k);
                else if (k.tag == "object") s[$ "object"] = __tiled_from_xml_object(k);
            }
            s[$ "type"] = "template";
            return s;
    }
    s[$ "type"] = node.tag;
    return s;
}

/// @ignore
function __tiled_from_xml_properties(node) {
    var out = [], i, k, s, kid, j;
    for (i = 0; i < array_length(node.kids); i++) {
        k = node.kids[i];
        if (k.tag != "property") continue;
        s = k.attr;
        if (__tiled_str(s, "type") == "class") {
            s[$ "value"] = [];
            for (j = 0; j < array_length(k.kids); j++) if (k.kids[j].tag == "properties") s[$ "value"] = __tiled_from_xml_properties(k.kids[j]);
        }
        else if (__tiled_str(s, "type") == "list") s[$ "value"] = __tiled_from_xml_items(k);
        else if (is_undefined(s[$ "value"])) s[$ "value"] = k.text;
        array_push(out, s);
    }
    return out;
}

/// @ignore The members of a list property.
function __tiled_from_xml_items(node) {
    var out = [], i, j, k, s;
    for (i = 0; i < array_length(node.kids); i++) {
        k = node.kids[i];
        if (k.tag != "item") continue;
        s = k.attr;
        if (is_undefined(s[$ "type"])) s[$ "type"] = "string";
        if (s[$ "type"] == "class") {
            s[$ "value"] = [];
            for (j = 0; j < array_length(k.kids); j++) if (k.kids[j].tag == "properties") s[$ "value"] = __tiled_from_xml_properties(k.kids[j]);
        }
        else if (s[$ "type"] == "list") s[$ "value"] = __tiled_from_xml_items(k);
        else if (is_undefined(s[$ "value"])) s[$ "value"] = k.text;
        array_push(out, s);
    }
    return out;
}

/// @ignore An <image>, written into the struct that holds it.
function __tiled_from_xml_image(node, s) {
    var i, k;
    s[$ "image"] = __tiled_str(node.attr, "source");
    s[$ "imagewidth"] = __tiled_num(node.attr, "width");
    s[$ "imageheight"] = __tiled_num(node.attr, "height");
    if (!is_undefined(node.attr[$ "trans"])) s[$ "transparentcolor"] = node.attr[$ "trans"];
    for (i = 0; i < array_length(node.kids); i++) {
        k = node.kids[i];
        if (k.tag == "data") {
            s[$ "imagedata"] = string_trim(k.text);
            s[$ "imageformat"] = __tiled_str(node.attr, "format", "png");
        }
    }
}

/// @ignore
function __tiled_from_xml_tileset(node) {
    var s = node.attr, i, j, m, k, t, f, tiles = [], frames;
    for (i = 0; i < array_length(node.kids); i++) {
        k = node.kids[i];
        switch (k.tag) {
            case "image": __tiled_from_xml_image(k, s); break;
            case "tileoffset": s[$ "tileoffset"] = k.attr; break;
            case "grid": s[$ "grid"] = k.attr; break;
            case "properties": s[$ "properties"] = __tiled_from_xml_properties(k); break;
            case "tile":
                t = k.attr;
                for (j = 0; j < array_length(k.kids); j++) {
                    m = k.kids[j];
                    switch (m.tag) {
                        case "image": __tiled_from_xml_image(m, t); break;
                        case "properties": t[$ "properties"] = __tiled_from_xml_properties(m); break;
                        case "objectgroup": t[$ "objectgroup"] = __tiled_from_xml_layer(m); break;
                        case "animation":
                            frames = [];
                            for (f = 0; f < array_length(m.kids); f++) if (m.kids[f].tag == "frame") array_push(frames, m.kids[f].attr);
                            t[$ "animation"] = frames;
                            break;
                    }
                }
                array_push(tiles, t);
                break;
        }
    }
    s[$ "tiles"] = tiles;
    return s;
}

/// @ignore
function __tiled_from_xml_cells(node, s) {
    // plain <tile gid="..."/> elements, an old way of writing cells
    var cells = [], i, n = array_length(node.kids);
    for (i = 0; i < n; i++) if (node.kids[i].tag == "tile") array_push(cells, __tiled_num(node.kids[i].attr, "gid"));
    s[$ "data"] = array_length(cells) > 0 ? cells : node.text;
}

/// @ignore
function __tiled_from_xml_layer(node) {
    var s = node.attr, i, j, k, list;
    switch (node.tag) {
        case "layer": s[$ "type"] = "tilelayer"; break;
        case "objectgroup": s[$ "type"] = "objectgroup"; s[$ "objects"] = []; break;
        case "imagelayer": s[$ "type"] = "imagelayer"; break;
        case "group": s[$ "type"] = "group"; s[$ "layers"] = []; break;
        default: return undefined;
    }
    for (i = 0; i < array_length(node.kids); i++) {
        k = node.kids[i];
        switch (k.tag) {
            case "properties": s[$ "properties"] = __tiled_from_xml_properties(k); break;
            case "image": __tiled_from_xml_image(k, s); break;
            case "object": if (node.tag == "objectgroup") array_push(s[$ "objects"], __tiled_from_xml_object(k)); break;
            case "data":
                s[$ "encoding"] = __tiled_str(k.attr, "encoding");
                s[$ "compression"] = __tiled_str(k.attr, "compression");
                list = [];
                for (j = 0; j < array_length(k.kids); j++) if (k.kids[j].tag == "chunk") {
                    __tiled_from_xml_cells(k.kids[j], k.kids[j].attr);
                    array_push(list, k.kids[j].attr);
                }
                if (array_length(list) > 0) s[$ "chunks"] = list;
                else __tiled_from_xml_cells(k, s);
                break;
            default:
                if (node.tag == "group") {
                    k = __tiled_from_xml_layer(k);
                    if (k != undefined) array_push(s[$ "layers"], k);
                }
        }
    }
    return s;
}

/// @ignore
function __tiled_from_xml_object(node) {
    var s = node.attr, i, k;
    for (i = 0; i < array_length(node.kids); i++) {
        k = node.kids[i];
        switch (k.tag) {
            case "properties": s[$ "properties"] = __tiled_from_xml_properties(k); break;
            case "ellipse": case "capsule": case "point": s[$ k.tag] = true; break;
            case "polygon": case "polyline": s[$ k.tag] = __tiled_from_xml_points(__tiled_str(k.attr, "points")); break;
            case "text":
                k.attr[$ "text"] = k.text;
                s[$ "text"] = k.attr;
                break;
        }
    }
    return s;
}

/// @ignore "0,0 32,16" into a list of structs.
function __tiled_from_xml_points(t) {
    var parts = string_split(string_trim(t), " ", true), out = [], i, c, p;
    for (i = 0; i < array_length(parts); i++) {
        c = string_split(parts[i], ",");
        if (array_length(c) != 2) continue;
        p = {};
        p[$ "x"] = c[0];
        p[$ "y"] = c[1];
        array_push(out, p);
    }
    return out;
}

// ---- tile numbers -----------------------------------------------------------------------------------

/// @ignore The cells of a layer or chunk as an array of exactly `count` numbers, or undefined.
function __tiled_cells(data, encoding, compression, count, what) {
    var out, i, n, t, b, p;
    if (is_array(data)) {
        n = array_length(data);
        if (n < count) {
            __tiled_fail(what + ": the tiles end too early");
            return undefined;
        }
        out = array_create(count, 0);
        for (i = 0; i < count; i++) out[i] = real(data[i]);
        return out;
    }
    if (!is_string(data)) return array_create(count, 0);
    if (encoding != "base64") {
        t = string_split(data, ",");
        n = array_length(t);
        if (n < count) {
            __tiled_fail(what + ": the tiles end too early");
            return undefined;
        }
        out = array_create(count, 0);
        for (i = 0; i < count; i++) out[i] = __tiled_real(string_trim(t[i]));
        return out;
    }
    b = __tiled_base64(data);
    if (b < 0) {
        __tiled_fail(what + ": the tiles are damaged");
        return undefined;
    }
    if (compression != "") {
        p = __tiled_unpack(b, compression, count * 4);
        buffer_delete(b);
        if (is_string(p)) {
            __tiled_fail(what + ": " + p);
            return undefined;
        }
        b = p;
    }
    if (buffer_get_size(b) < count * 4) {
        buffer_delete(b);
        __tiled_fail(what + ": the tiles end too early");
        return undefined;
    }
    out = array_create(count, 0);
    buffer_seek(b, buffer_seek_start, 0);
    for (i = 0; i < count; i++) out[i] = buffer_read(b, buffer_u32);
    buffer_delete(b);
    return out;
}

/// @ignore Base64 with spaces and line ends in it. -1 when it is no base64.
function __tiled_base64(t) {
    t = string_replace_all(string_replace_all(string_replace_all(string_replace_all(t, "\n", ""), "\r", ""), " ", ""), "\t", "");
    if (t == "") return -1;
    var size = string_length(t) div 4 * 3;
    if (string_length(t) mod 4 != 0) return -1;
    if (string_char_at(t, string_length(t)) == "=") size--;
    if (string_char_at(t, string_length(t) - 1) == "=") size--;
    var b = -1;
    try {
        b = buffer_base64_decode(t);
    }
    catch (_bad) {
        return -1;
    }
    if (b < 0) return -1;
    // some runners give a buffer with room left over
    if (buffer_get_size(b) > size && size > 0) buffer_resize(b, size);
    return b;
}
