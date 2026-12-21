// What is solid on a map, and moving through it without touching a room or an instance.

/// What is solid on a map. Tiles are looked up when they are needed, so `tiled_tile_set` counts at once.
///
/// Solid are:
/// - tiles with collision shapes (Tiled's Tile Collision Editor): just the shapes;
/// - tiles, tile layers, objects and object layers with the custom property `solid` switched on. A tile without shapes fills its cell;
/// - everything on the layers named in `layers`.
/// The property `solid` switched off makes a tile or an object not solid. With `one_way` switched on, a tile or object only holds what
/// comes from above. Layer offsets count, parallax doesn't.
/// @param {Struct.TiledMap} map
/// @param {Struct} [options] `layers`: an array of layer names; only these are looked at then. `property`, `one_way`: other names for
/// the two properties
function TiledCollider(map, options = {}) constructor {
    self.map = map;
    self.layers = options[$ "layers"];
    self.property = options[$ "property"] ?? "solid";
    self.one_way = options[$ "one_way"] ?? "one_way";
    __list = [];       // the tile layers: { l, all }
    __fixed = [];      // shapes of objects: { poly, x, y, l, object }
    __kinds = {};      // shapes by tile number
    __found = [];

    /// @func refresh()
    /// @desc Call it after objects of the map were changed.
    static refresh = function() {
        var i, j, k, l, all_of, named, p, o, v, list, s;
        __list = [];
        __fixed = [];
        __kinds = {};
        for (i = 0; i < array_length(map.layers); i++) {
            l = map.layers[i];
            named = false;
            if (layers != undefined) {
                p = l;
                while (p != undefined && !named) {
                    for (j = 0; j < array_length(layers); j++) {
                        k = tiled_layer(map, layers[j]);
                        if (k != undefined) if (k.layer_id == p.layer_id) named = true;
                    }
                    p = p.parent;
                }
                if (!named) continue;
            }
            v = l.properties[$ property];
            all_of = named || (is_undefined(v) ? false : bool(v));
            if (!is_undefined(v)) if (!v) continue;
            if (l.kind == "tiles") array_push(__list, { l: l, whole: all_of });
            if (l.kind != "objects") continue;
            s = __tiled_offset(l);
            for (j = 0; j < array_length(l.objects); j++) {
                o = l.objects[j];
                v = o.properties[$ property];
                if (is_undefined(v) ? !all_of : !v) continue;
                v = o.properties[$ one_way];
                list = __tiled_object_polys(map, o, is_undefined(v) ? false : bool(v));
                for (k = 0; k < array_length(list); k++) array_push(__fixed, { poly: list[k], x: s[0], y: s[1], l: l, object: o });
            }
        }
    };

    /// @ignore The shapes of a tile number, measured from the bottom left corner of its cell.
    static __polys = function(gid, whole) {
        var key = whole ? gid : -gid, r = __kinds[$ string(key)], t, v, s, i, j, p, m, one, q;
        if (!is_undefined(r)) return r;
        r = [];
        t = tiled_tile_info(map, gid);
        if (t != undefined) {
            v = t.properties[$ property];
            one = t.properties[$ one_way];
            one = is_undefined(one) ? false : bool(one);
            if (is_undefined(v) || v) {
                if (array_length(t.shapes) > 0) {
                    s = __tiled_stamp(map, gid);
                    if (s != undefined) {
                        m = s.m;
                        for (i = 0; i < array_length(t.shapes); i++) {
                            p = t.shapes[i].points;
                            q = [];
                            for (j = 0; j < array_length(p); j += 2) array_push(q, m[0] * p[j] + m[2] * p[j + 1] + m[4], m[1] * p[j] + m[3] * p[j + 1] + m[5]);
                            __tiled_polys(r, q, t.shapes[i].shape == "polyline", one);
                        }
                    }
                }
                else if (whole || !is_undefined(v)) {
                    p = __tiled_cell_shape(map);
                    q = [];
                    for (j = 0; j < array_length(p); j += 2) array_push(q, p[j], p[j + 1] - map.tile_height);
                    __tiled_polys(r, q, false, one);
                }
            }
        }
        __kinds[$ string(key)] = r;
        return r;
    };

    /// @ignore Collects the shapes near a rectangle into __found: poly, x, y, layer, cell x, cell y, tile number or object.
    static __near = function(x0, y0, x1, y1) {
        var out = [], i, j, k, e, f, o, r = __tiled_reach(map), l, g, p, c, cx, cy, a, b, u, v, th = map.tile_height, flat = map.orientation == "orthogonal", list;
        for (i = 0; i < array_length(__fixed); i++) {
            f = __fixed[i];
            p = f.poly;
            if (x1 < p.left + f.x || x0 > p.right + f.x || y1 < p.top + f.y || y0 > p.bottom + f.y) continue;
            array_push(out, p, f.x, f.y, f.l, 0, 0, f.object);
        }
        for (i = 0; i < array_length(__list); i++) {
            l = __list[i].l;
            if (array_length(l.__rows) == 0) continue;
            o = __tiled_offset(l);
            a = [x0 - o[0] - r[2], x1 - o[0] + r[0]];
            b = [y0 - o[1] - r[3], y1 - o[1] + r[1]];
            // the cells that the rectangle can touch
            if (flat) {
                u = [floor(a[0] / map.tile_width), floor(a[1] / map.tile_width)];
                v = [floor(b[0] / th), floor(b[1] / th)];
            }
            else {
                u = [infinity, -infinity];
                v = [infinity, -infinity];
                for (k = 0; k < 4; k++) {
                    c = tiled_to_cell(map, a[k mod 2], b[k div 2]);
                    u[0] = min(u[0], c.x - 1);
                    u[1] = max(u[1], c.x + 1);
                    v[0] = min(v[0], c.y - 1);
                    v[1] = max(v[1], c.y + 1);
                }
            }
            v[0] = max(v[0], l.__by * __TILED_BLOCK);
            v[1] = min(v[1], (l.__by + array_length(l.__rows)) * __TILED_BLOCK - 1);
            for (cy = v[0]; cy <= v[1]; cy++) {
                k = l.__rows[floor(cy / __TILED_BLOCK) - l.__by];
                if (k == undefined) continue;
                e = min(u[1], (k.from + array_length(k.list)) * __TILED_BLOCK - 1);
                for (cx = max(u[0], k.from * __TILED_BLOCK); cx <= e; cx++) {
                    g = tiled_tile_get(map, l, cx, cy);
                    if (g == 0) continue;
                    list = __polys(g, __list[i].whole);
                    if (array_length(list) == 0) continue;
                    c = flat ? [cx * map.tile_width, cy * th] : __tiled_cell_corner(map, cx, cy);
                    c[0] += o[0];
                    c[1] += o[1] + th;
                    for (j = 0; j < array_length(list); j++) {
                        p = list[j];
                        if (x1 < p.left + c[0] || x0 > p.right + c[0] || y1 < p.top + c[1] || y0 > p.bottom + c[1]) continue;
                        array_push(out, p, c[0], c[1], l, cx, cy, g);
                    }
                }
            }
        }
        __found = out;
        return array_length(out);
    };

    /// @ignore What the caller is told about a shape.
    static __what = function(i) {
        var o = __found[i + 6];
        if (is_struct(o)) return { layer: __found[i + 3], cell_x: 0, cell_y: 0, gid: o.gid, object: o };
        return { layer: __found[i + 3], cell_x: __found[i + 4], cell_y: __found[i + 5], gid: o, object: undefined };
    };

    /// @func point(x, y)
    /// @desc What is solid at a point: { layer, cell_x, cell_y, gid, object }, or undefined.
    static point = function(x, y) {
        var n = __near(x, y, x, y), i, p, j, m, inside;
        for (i = 0; i < n; i += 7) {
            p = __found[i];
            inside = p.solid;
            m = array_length(p.axes);
            for (j = 0; j < m && inside; j += 4) if ((x - __found[i + 1]) * p.axes[j] + (y - __found[i + 2]) * p.axes[j + 1] > p.axes[j + 3]) inside = false;
            if (inside) return __what(i);
        }
        return undefined;
    };

    /// @func rectangle(x, y, width, height)
    /// @desc What solid thing a rectangle overlaps, or undefined. Lying against it doesn't count.
    static rectangle = function(x, y, width, height) {
        var n = __near(x, y, x + width, y + height), i, p, bx, by, j, a, b, c, r, out;
        for (i = 0; i < n; i += 7) {
            p = __found[i];
            bx = x - __found[i + 1] + width / 2;
            by = y - __found[i + 2] + height / 2;
            out = bx + width / 2 <= p.left || bx - width / 2 >= p.right || by + height / 2 <= p.top || by - height / 2 >= p.bottom;
            for (j = 0; j < array_length(p.axes) && !out; j += 4) {
                a = p.axes[j];
                b = p.axes[j + 1];
                c = bx * a + by * b;
                r = abs(a) * width / 2 + abs(b) * height / 2;
                out = c + r <= p.axes[j + 2] || c - r >= p.axes[j + 3];
            }
            if (!out) return __what(i);
        }
        return undefined;
    };

    /// @func circle(x, y, radius)
    /// @desc What solid thing a circle overlaps, or undefined.
    static circle = function(x, y, radius) {
        var n = __near(x - radius, y - radius, x + radius, y + radius), i, p, q, px, py, j, m, inside, ax, ay, bx, by, t, d;
        for (i = 0; i < n; i += 7) {
            p = __found[i];
            px = x - __found[i + 1];
            py = y - __found[i + 2];
            inside = p.solid;
            for (j = 0; j < array_length(p.axes) && inside; j += 4) if (px * p.axes[j] + py * p.axes[j + 1] > p.axes[j + 3]) inside = false;
            if (inside) return __what(i);
            q = p.points;
            m = array_length(q);
            for (j = 0; j < m; j += 2) {
                ax = q[j];
                ay = q[j + 1];
                bx = q[(j + 2) mod m] - ax;
                by = q[(j + 3) mod m] - ay;
                d = bx * bx + by * by;
                t = d == 0 ? 0 : clamp(((px - ax) * bx + (py - ay) * by) / d, 0, 1);
                if (sqr(ax + bx * t - px) + sqr(ay + by * t - py) < radius * radius) return __what(i);
            }
        }
        return undefined;
    };

    /// @func ray(x1, y1, x2, y2)
    /// @desc The first solid thing on a line: { x, y, distance, normal_x, normal_y, what }, or undefined. A line that starts inside
    /// something hits it at once.
    static ray = function(x1, y1, x2, y2) {
        var dx = x2 - x1, dy = y2 - y1, n, i, p, j, a, b, c, d, t0, t1, nx, ny, best = undefined, first = 1, len = point_distance(x1, y1, x2, y2), m, steps, s, _x, _y, k;
        // long lines look at one part after the other
        steps = clamp(ceil(len / (max(map.tile_width, map.tile_height) * 8)), 1, 4096);
        for (s = 0; s < steps; s++) {
            _x = x1 + dx * s / steps;
            _y = y1 + dy * s / steps;
            c = x1 + dx * (s + 1) / steps;
            d = y1 + dy * (s + 1) / steps;
            n = __near(min(_x, c), min(_y, d), max(_x, c), max(_y, d));
            for (i = 0; i < n; i += 7) {
                p = __found[i];
                t0 = 0;
                t1 = 1;
                nx = 0;
                ny = 0;
                m = array_length(p.axes);
                for (j = 0; j < m; j += 4) for (k = 0; k < 2; k++) {
                    // both sides of each direction
                    a = p.axes[j] * (k == 0 ? 1 : -1);
                    b = p.axes[j + 1] * (k == 0 ? 1 : -1);
                    c = (k == 0 ? p.axes[j + 3] : -p.axes[j + 2]) - ((x1 - __found[i + 1]) * a + (y1 - __found[i + 2]) * b);
                    d = dx * a + dy * b;
                    if (d == 0) {
                        if (c < 0) t1 = -1;
                    }
                    else {
                        c /= d;
                        if (d < 0) {
                            if (c > t0 || (c == t0 && nx == 0 && ny == 0)) {
                                t0 = c;
                                nx = a;
                                ny = b;
                            }
                        }
                        else t1 = min(t1, c);
                    }
                }
                if (t0 > t1) continue;
                if (best != undefined && t0 >= first) continue;
                first = t0;
                best = { x: x1 + dx * t0, y: y1 + dy * t0, distance: len * t0, normal_x: nx, normal_y: ny, what: __what(i) };
            }
            if (best != undefined) if (first <= (s + 1) / steps) return best;
        }
        return best;
    };

    /// @func move(x, y, width, height, move_x, move_y, [stick])
    /// @desc Moves a box through the map and stops or slides it along what is solid, however fast it is.
    /// @param {Real} x its left edge
    /// @param {Real} y its top edge
    /// @param {Real} width
    /// @param {Real} height
    /// @param {Real} move_x how far it wants to go
    /// @param {Real} move_y
    /// @param {Real} [stick] undefined: seen from above, the box slides along every wall. A number: seen from the side; floors and
    /// slopes carry the box without letting it slide down, and it follows a floor that goes down by up to this many pixels. Give a
    /// few pixels while it stands on the floor, and 0 in the air
    /// @returns {Struct} { x, y, on_floor, on_ceiling, on_wall, normal_x, normal_y, what }: the new place, what was touched and the
    /// direction in which that pushes
    static move = function(x, y, width, height, move_x, move_y, stick = undefined) {
        var r = { x: x, y: y, on_floor: false, on_ceiling: false, on_wall: false, normal_x: 0, normal_y: 0, what: undefined }, pass, hit, k, side = stick != undefined, skin = 1 / 128, n;
        __free(r, width, height);
        for (pass = 0; pass < 5; pass++) {
            if (move_x == 0 && move_y == 0) break;
            hit = __sweep(r.x, r.y, width, height, move_x, move_y);
            if (hit == undefined) {
                r.x += move_x;
                r.y += move_y;
                break;
            }
            r.x += move_x * hit.t + hit.nx * skin;
            r.y += move_y * hit.t + hit.ny * skin;
            move_x *= 1 - hit.t;
            move_y *= 1 - hit.t;
            __touched(r, hit);
            if (side && hit.ny < -0.6) {
                // a floor: go on along it at full width
                move_y = -hit.nx / hit.ny * move_x;
            }
            else {
                if (side && r.on_floor && hit.ny < 0) hit.nx = sign(hit.nx);   // too steep: a wall
                if (side && r.on_floor && hit.ny < 0) hit.ny = 0;
                k = move_x * hit.nx + move_y * hit.ny;
                move_x -= k * hit.nx;
                move_y -= k * hit.ny;
            }
        }
        if (side && !r.on_floor) if (stick > 0) {
            hit = __sweep(r.x, r.y, width, height, 0, stick);
            if (hit != undefined) if (hit.ny < -0.6) {
                r.y += stick * hit.t + hit.ny * skin;
                __touched(r, hit);
            }
        }
        return r;
    };

    /// @ignore
    static __touched = function(r, hit) {
        if (hit.ny < -0.6) r.on_floor = true;
        else if (hit.ny > 0.6) r.on_ceiling = true;
        else r.on_wall = true;
        r.normal_x = hit.nx;
        r.normal_y = hit.ny;
        r.what = hit.what;
    };

    /// @ignore Pushes a box out of what it is in: something may have been built around it.
    static __free = function(r, width, height) {
        var pass, n, i, j, p, bx, by, a, b, c, e, best, nx, ny, out, u, v, m;
        for (pass = 0; pass < 4; pass++) {
            n = __near(r.x, r.y, r.x + width, r.y + height);
            m = false;
            for (i = 0; i < n; i += 7) {
                p = __found[i];
                if (p.one_way) continue;
                bx = r.x - __found[i + 1] + width / 2;
                by = r.y - __found[i + 2] + height / 2;
                best = infinity;
                nx = 0;
                ny = 0;
                out = false;
                for (j = -8; j < array_length(p.axes) && !out; j += 4) {
                    if (j < 0) {
                        a = j == -8 ? 1 : 0;
                        b = 1 - a;
                        u = j == -8 ? p.left : p.top;
                        v = j == -8 ? p.right : p.bottom;
                    }
                    else {
                        a = p.axes[j];
                        b = p.axes[j + 1];
                        u = p.axes[j + 2];
                        v = p.axes[j + 3];
                    }
                    c = bx * a + by * b;
                    e = abs(a) * width / 2 + abs(b) * height / 2;
                    if (c + e - u <= 0.0001 || v - c + e <= 0.0001) out = true;
                    else {
                        if (c + e - u < best) { best = c + e - u; nx = -a; ny = -b; }
                        if (v - c + e < best) { best = v - c + e; nx = a; ny = b; }
                    }
                }
                if (out) continue;
                r.x += nx * (best + 1 / 128);
                r.y += ny * (best + 1 / 128);
                m = true;
            }
            if (!m) return;
        }
    };

    /// @ignore The first thing a moving box meets: { t, nx, ny, what }, or undefined.
    static __sweep = function(x, y, width, height, dx, dy) {
        var n = __near(min(x, x + dx), min(y, y + dy), max(x, x + dx) + width, max(y, y + dy) + height), i, j, p, bx, by, a, b, c, e, u, v, s, t0, t1, i0, i1, nx, ny, first = infinity, at = 0, bnx = 0, bny = 0, deep, dnx, dny;
        for (i = 0; i < n; i += 7) {
            p = __found[i];
            bx = x - __found[i + 1] + width / 2;
            by = y - __found[i + 2] + height / 2;
            t0 = -infinity;
            t1 = infinity;
            nx = 0;
            ny = 0;
            deep = infinity;
            dnx = 0;
            dny = 0;
            for (j = -8; j < array_length(p.axes); j += 4) {
                // left and right, up and down, then the shape's own directions
                if (j < 0) {
                    a = j == -8 ? 1 : 0;
                    b = 1 - a;
                    u = j == -8 ? p.left : p.top;
                    v = j == -8 ? p.right : p.bottom;
                }
                else {
                    a = p.axes[j];
                    b = p.axes[j + 1];
                    u = p.axes[j + 2];
                    v = p.axes[j + 3];
                }
                c = bx * a + by * b;
                e = abs(a) * width / 2 + abs(b) * height / 2;
                s = dx * a + dy * b;
                // how far it is in, and which way is out
                if (c + e - u < deep) { deep = c + e - u; dnx = -a; dny = -b; }
                if (v - c + e < deep) { deep = v - c + e; dnx = a; dny = b; }
                if (abs(s) * 1000000 < 1) {
                    if (c + e <= u || c - e >= v) { t1 = -infinity; break; }
                    continue;
                }
                i0 = (s > 0 ? u - (c + e) : v - (c - e)) / s;
                i1 = (s > 0 ? v - (c - e) : u - (c + e)) / s;
                if (i0 > t0) {
                    t0 = i0;
                    nx = s > 0 ? -a : a;
                    ny = s > 0 ? -b : b;
                }
                t1 = min(t1, i1);
                if (t0 >= t1) break;
            }
            if (t0 >= t1 || t0 > 1 || t0 >= first) continue;
            if (t0 < 0) {
                if (t1 <= 0) continue;
                // it touches already: a hair inside, as between two walls, it may only leave. Deeper inside it may go anywhere
                if (deep > 0.1 || dx * dnx + dy * dny >= 0) continue;
                t0 = 0;
                if (t0 >= first) continue;
                nx = dnx;
                ny = dny;
            }
            if (p.one_way && ny > -0.6) continue;
            first = t0;
            at = i;
            bnx = nx;
            bny = ny;
        }
        if (first > 1) return undefined;
        return { t: first, nx: bnx, ny: bny, what: __what(at) };
    };

    refresh();
}

/// @ignore The solid shapes of an object, on the map.
function __tiled_object_polys(map, o, one) {
    var out = [], t, i, j, p, q, c = o.points, u, v, f;
    if (o.gid > 0) {
        t = tiled_tile_info(map, o.gid);
        if (t != undefined) if (array_length(t.shapes) > 0 && t.width > 0 && t.height > 0) {
            f = tiled_tile_flips(o.gid);
            for (i = 0; i < array_length(t.shapes); i++) {
                p = t.shapes[i].points;
                q = [];
                for (j = 0; j < array_length(p); j += 2) {
                    u = p[j] / t.width;
                    v = p[j + 1] / t.height;
                    if (f.flip_x) u = 1 - u;
                    if (f.flip_y) v = 1 - v;
                    array_push(q, c[0] + (c[2] - c[0]) * u + (c[6] - c[0]) * v, c[1] + (c[3] - c[1]) * u + (c[7] - c[1]) * v);
                }
                __tiled_polys(out, q, t.shapes[i].shape == "polyline", one);
            }
            return out;
        }
    }
    if (array_length(c) >= 4) __tiled_polys(out, c, o.shape == "polyline", one);
    return out;
}

/// @ignore Turns an outline into shapes without dents and adds them to a list.
function __tiled_polys(out, p, open, one) {
    var n = array_length(p), i, j, k, area = 0, q, bent = false, s, a, b, c, ear, guard;
    if (open) {
        for (i = 0; i + 3 < n; i += 2) __tiled_poly(out, [p[i], p[i + 1], p[i + 2], p[i + 3]], one);
        return;
    }
    if (n < 6) {
        if (n == 4) __tiled_poly(out, [p[0], p[1], p[2], p[3]], one);
        return;
    }
    for (i = 0; i < n; i += 2) {
        j = (i + 2) mod n;
        area += p[i] * p[j + 1] - p[j] * p[i + 1];
    }
    if (area == 0) return;
    // all outlines go round the same way
    q = [];
    for (i = 0; i < n; i += 2) {
        k = area > 0 ? i : n - 2 - i;
        array_push(q, p[k], p[k + 1]);
    }
    for (i = 0; i < n && !bent; i += 2) if (__tiled_corner(q, i, (i + 2) mod n, (i + 4) mod n) < -0.001) bent = true;
    if (!bent) {
        __tiled_poly(out, q, one);
        return;
    }
    // dented: cut off triangles
    guard = n;
    while (array_length(q) > 6 && guard > 0) {
        guard--;
        s = array_length(q);
        for (i = 0; i < s; i += 2) {
            a = i;
            b = (i + 2) mod s;
            c = (i + 4) mod s;
            if (__tiled_corner(q, a, b, c) <= 0.00001) continue;
            ear = true;
            for (k = 0; k < s && ear; k += 2) {
                if (k == a || k == b || k == c) continue;
                if (__tiled_cross(q, a, b, k) >= 0 && __tiled_cross(q, b, c, k) >= 0 && __tiled_cross(q, c, a, k) >= 0) {
                    // a corner in the same place isn't in the way
                    if (!((q[k] == q[a] && q[k + 1] == q[a + 1]) || (q[k] == q[b] && q[k + 1] == q[b + 1]) || (q[k] == q[c] && q[k + 1] == q[c + 1]))) ear = false;
                }
            }
            if (!ear) continue;
            __tiled_poly(out, [q[a], q[a + 1], q[b], q[b + 1], q[c], q[c + 1]], one);
            array_delete(q, b, 2);
            break;
        }
        // nothing to cut: corners on a straight line go
        if (i >= s) for (i = 0; i < s; i += 2) if (abs(__tiled_corner(q, i, (i + 2) mod s, (i + 4) mod s)) <= 0.00001) {
            array_delete(q, (i + 2) mod s, 2);
            break;
        }
    }
    if (array_length(q) == 6) if (abs(__tiled_corner(q, 0, 2, 4)) > 0.00001) __tiled_poly(out, q, one);
}

/// @ignore Which way an outline turns at b: more than 0 is a normal corner.
function __tiled_corner(q, a, b, c) {
    return (q[b] - q[a]) * (q[c + 1] - q[b + 1]) - (q[b + 1] - q[a + 1]) * (q[c] - q[b]);
}

/// @ignore On which side of a to b a corner lies.
function __tiled_cross(q, a, b, k) {
    return (q[b] - q[a]) * (q[k + 1] - q[a + 1]) - (q[b + 1] - q[a + 1]) * (q[k] - q[a]);
}

/// @ignore A shape without dents: its corners, box, and for each edge its direction outwards with the shape's extent along it.
function __tiled_poly(out, q, one) {
    var n = array_length(q), i, j, k, a, b, d, u, v, m, axes = [], r = { points: q, left: q[0], right: q[0], top: q[1], bottom: q[1], axes: axes, solid: n > 4, one_way: one };
    for (i = 2; i < n; i += 2) {
        r.left = min(r.left, q[i]);
        r.right = max(r.right, q[i]);
        r.top = min(r.top, q[i + 1]);
        r.bottom = max(r.bottom, q[i + 1]);
    }
    for (i = 0; i < n; i += 2) {
        j = (i + 2) mod n;
        a = q[j + 1] - q[i + 1];
        b = q[i] - q[j];
        d = sqrt(a * a + b * b);
        if (d * 1000 < 1) continue;
        a /= d;
        b /= d;
        u = infinity;
        v = -infinity;
        for (k = 0; k < n; k += 2) {
            m = q[k] * a + q[k + 1] * b;
            u = min(u, m);
            v = max(v, m);
        }
        array_push(axes, a, b, u, v);
        if (n == 4) {
            // a line: also along itself, so that it ends somewhere
            u = min(-q[0] * b + q[1] * a, -q[2] * b + q[3] * a);
            v = max(-q[0] * b + q[1] * a, -q[2] * b + q[3] * a);
            array_push(axes, -b, a, u, v);
            break;
        }
    }
    array_push(out, r);
}
