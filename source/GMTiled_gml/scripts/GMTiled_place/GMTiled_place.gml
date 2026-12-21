// Putting a map into the room: layers that draw themselves, and instances for its objects.

/// @func tiled_place(map, [options])
/// @desc Puts a map into the current room: a GameMaker layer for each of its layers, which draws it, and instances for its objects (see
/// `tiled_spawn`) on the layer of their object layer. Without this function you call `tiled_draw` yourself.
/// @param {Struct.TiledMap} map
/// @param {Struct} [options] `x`, `y`: where the map goes in the room. `depth`: of its backmost layer, 90 if not given. `step`: how much
/// nearer each layer is than the one before, 1 if not given. `spawn`: false makes no instances. The options of `tiled_spawn` too
/// @returns {Array<Id.Instance>} the instances that were made for objects
function tiled_place(map, options = {}) {
    var i, l, d = options[$ "depth"] ?? 90, step = options[$ "step"] ?? 1, _x = options[$ "x"] ?? 0, _y = options[$ "y"] ?? 0, id_of, drawer, p;
    __tiled_unplace(map);
    p = { room_id: room, layers: [], by_id: {}, instances: [] };
    map.__placed = p;
    for (i = 0; i < array_length(map.layers); i++) {
        l = map.layers[i];
        if (l.kind == "group") continue;
        id_of = layer_create(d - array_length(p.layers) * step);
        array_push(p.layers, id_of);
        p.by_id[$ string(l.layer_id)] = id_of;
        drawer = instance_create_layer(_x, _y, id_of, obj_tiled_layer);
        drawer.map = map;
        drawer.which = l;
        drawer.first = array_length(p.layers) == 1;
        array_push(p.instances, drawer);
    }
    if (options[$ "spawn"] ?? true) return tiled_spawn(map, options);
    return [];
}

/// @func tiled_place_layer(map, which)
/// @desc The GameMaker layer that `tiled_place` made for a layer of the map: to create your own instances on it, for example.
/// @param {Struct.TiledMap} map
/// @param {String|Real|Struct.TiledLayer} which
/// @returns {Id.Layer} -1 when there is none
function tiled_place_layer(map, which) {
    var l = tiled_layer(map, which), r;
    if (l == undefined || map.__placed == undefined) return -1;
    r = map.__placed.by_id[$ string(l.layer_id)];
    return is_undefined(r) ? -1 : r;
}

/// @ignore Takes away what `tiled_place` and `tiled_spawn` made, when its room is still there.
function __tiled_unplace(map) {
    var p = map.__placed, i;
    if (p == undefined) return;
    map.__placed = undefined;
    for (i = 0; i < array_length(map.objects); i++) map.objects[i].instance = noone;
    if (p.room_id != room) return;
    for (i = 0; i < array_length(p.instances); i++) if (instance_exists(p.instances[i])) instance_destroy(p.instances[i]);
    for (i = 0; i < array_length(p.layers); i++) if (layer_exists(p.layers[i])) layer_destroy(p.layers[i]);
}

/// @func tiled_spawn(map, [options])
/// @desc Creates an instance for each object of the map that has a GameMaker object: the one `objects` names for its class or its name,
/// or else the one that is called like its class. The instance's variables are set from the object's properties before its Create event
/// runs, and `tiled` holds the TiledObject. Its place, angle and flips are those of the object, whatever the sprite's origin is, and it
/// is scaled to the object's size. Properties that name another object hold its instance (noone when it has none) once all are made:
/// a method `on_tiled_ready` of the instance is called then.
/// @param {Struct.TiledMap} map
/// @param {Struct} [options] `objects`: { "Coin": obj_coin, ... }, or a function(object) that returns a GameMaker object, or undefined for
/// none. `same_name`: false switches the second way off. `scale`: false keeps the size of the sprites. `x`, `y`: where the map lies.
/// `layer`: the GameMaker layer (or its name) to create them on; else the ones of `tiled_place`, or a new one at `depth`
/// @returns {Array<Id.Instance>}
function tiled_spawn(map, options = {}) {
    var made = [], i, j, k, o, asset, hook = options[$ "objects"], _x = options[$ "x"] ?? 0, _y = options[$ "y"] ?? 0, same = options[$ "same_name"] ?? true, scale = options[$ "scale"] ?? true, on = options[$ "layer"], vars, names, s, at, n, v, refs = [], own = undefined, l;
    if (map.__placed == undefined) map.__placed = { room_id: room, layers: [], by_id: {}, instances: [] };
    for (i = 0; i < array_length(map.objects); i++) {
        o = map.objects[i];
        if (o.instance != noone) continue;
        asset = undefined;
        if (is_struct(hook) && !is_method(hook)) {
            if (o.class_name != "") asset = hook[$ o.class_name];
            if (is_undefined(asset) && o.name != "") asset = hook[$ o.name];
        }
        else if (hook != undefined) asset = hook(o);
        if (is_undefined(asset) && same && o.class_name != "") {
            asset = asset_get_index(o.class_name);
            if (asset_get_type(o.class_name) != asset_object) asset = undefined;
        }
        if (is_undefined(asset)) continue;
        if (!object_exists(asset)) continue;
        l = on;
        if (l == undefined) l = map.__placed.by_id[$ string(o.layer.layer_id)];
        if (is_undefined(l)) {
            if (own == undefined) {
                own = layer_create(options[$ "depth"] ?? 0);
                array_push(map.__placed.layers, own);
            }
            l = own;
        }
        // its variables
        vars = { tiled: o };
        names = struct_get_names(o.properties);
        for (j = 0; j < array_length(names); j++) {
            n = names[j];
            if (__tiled_reserved(n)) continue;
            v = o.properties[$ n];
            if (__tiled_has_object(v)) {
                array_push(refs, i, n);
                v = noone;
            }
            vars[$ n] = v;
        }
        at = __tiled_object_place(map, o, object_get_sprite(asset), scale);
        s = __tiled_offset(o.layer);
        if (at[4] != 0) vars.image_angle = at[4];
        if (at[2] != 1) vars.image_xscale = at[2];
        if (at[3] != 1) vars.image_yscale = at[3];
        if (o.opacity != 1) vars.image_alpha = o.opacity;
        if (!o.shown) vars.visible = false;
        k = instance_create_layer(at[0] + s[0] + _x, at[1] + s[1] + _y, l, asset, vars);
        o.instance = k;
        array_push(made, k);
        array_push(map.__placed.instances, k);
        o.layer.__pieces = __tiled_pieces_free(o.layer);
    }
    for (i = 0; i < array_length(refs); i += 2) {
        o = map.objects[refs[i]];
        if (instance_exists(o.instance)) variable_instance_set(o.instance, refs[i + 1], __tiled_instances(o.properties[$ refs[i + 1]]));
    }
    for (i = 0; i < array_length(made); i++) if (instance_exists(made[i])) {
        v = variable_instance_get(made[i], "on_tiled_ready");
        if (is_method(v)) with (made[i]) on_tiled_ready();
    }
    return made;
}

/// @ignore
function __tiled_pieces_free(l) {
    if (l.__pieces != undefined) __tiled_layer_drop(l);
    return undefined;
}

/// @ignore Variables of an instance that can't be written.
function __tiled_reserved(n) {
    static list = ["id", "object_index", "layer", "tiled", "sprite_width", "sprite_height", "sprite_xoffset", "sprite_yoffset", "image_number", "bbox_left", "bbox_right", "bbox_top", "bbox_bottom", "in_sequence", "sequence_instance", "drawn_by_sequence"];
    return array_contains(list, n);
}

/// @ignore
function __tiled_has_object(v) {
    if (is_struct(v)) return is_instanceof(v, TiledObject);
    if (!is_array(v)) return false;
    for (var i = 0; i < array_length(v); i++) if (is_struct(v[i])) if (is_instanceof(v[i], TiledObject)) return true;
    return false;
}

/// @ignore Puts instances in the place of objects.
function __tiled_instances(v) {
    var out, i;
    if (is_struct(v)) return is_instanceof(v, TiledObject) ? v.instance : v;
    if (!is_array(v)) return v;
    out = [];
    for (i = 0; i < array_length(v); i++) array_push(out, __tiled_instances(v[i]));
    return out;
}

/// @ignore Where a sprite goes so that it covers an object: [x, y, xscale, yscale, angle].
function __tiled_object_place(map, o, sprite, scale) {
    var p = o.points, sx = 1, sy = 1, w, h, f = 0, turn = -o.angle, a, b, _x, _y, n = array_length(p), ox, oy;
    if (n == 0 || o.shape == "polygon" || o.shape == "polyline") return [o.x, o.y, 1, 1, turn];
    if (o.gid == 0 && (map.orientation == "isometric" || map.orientation == "oblique")) {
        // the outline is slanted there: its middle
        _x = 0;
        _y = 0;
        for (w = 0; w < n; w += 2) {
            _x += p[w];
            _y += p[w + 1];
        }
        return [_x * 2 / n, _y * 2 / n, 1, 1, turn];
    }
    // the middle of its box
    if (o.gid > 0) {
        _x = (p[0] + p[4]) / 2;
        _y = (p[1] + p[5]) / 2;
        f = floor(o.gid / __TILED_FLAGS);
    }
    else {
        a = dcos(o.angle);
        b = dsin(o.angle);
        _x = o.x + o.width / 2 * a - o.height / 2 * b;
        _y = o.y + o.width / 2 * b + o.height / 2 * a;
    }
    if (!sprite_exists(sprite)) return [_x, _y, 1, 1, turn];
    w = max(1, sprite_get_width(sprite));
    h = max(1, sprite_get_height(sprite));
    if (scale && o.width > 0 && o.height > 0) {
        sx = o.width / w;
        sy = o.height / h;
    }
    if ((f div 2) mod 2 == 1) {
        // swapping x and y is a quarter turn and a flip
        turn += (f div 4) mod 2 == 1 ? 90 : -90;
        if ((f >= 8) == ((f div 4) mod 2 == 1)) sy = -sy;
    }
    else {
        if (f >= 8) sx = -sx;
        if ((f div 4) mod 2 == 1) sy = -sy;
    }
    ox = (sprite_get_xoffset(sprite) - w / 2) * sx;
    oy = (sprite_get_yoffset(sprite) - h / 2) * sy;
    a = dcos(turn);
    b = dsin(turn);
    return [_x + ox * a + oy * b, _y - ox * b + oy * a, sx, sy, turn];
}

/// @ignore Whether a layer and all its groups are switched on.
function __tiled_seen(l) {
    while (l != undefined) {
        if (!l.shown) return false;
        l = l.parent;
    }
    return true;
}
