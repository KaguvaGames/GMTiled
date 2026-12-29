// The demo's first page: maps/village.tmx as a model. The ground is the map as tiled_draw_layer draws it; every tree, house, fence and stone
// is a tile of the map that stands up. All of it is read from the map: change the village in Tiled, and the model changes too.

#macro MODEL_W 1024 // the village in pixels
#macro MODEL_H 704

/// Loads the village and makes the model. Its pictures may still be on their way in a browser: model_draw waits for them.
function model_begin() {
    var m = { map: tiled_load("maps/village.tmx"), solid: undefined, hero: { x: 400, y: 324, face: 1, walk: 0 }, coins: [], taken: 0, time: 0, rise: -0.6, from_x: 400, from_y: 324,
        pictures: [sprite_add("maps/village.png", 1, false, false, 0, 0), sprite_add("maps/tree.png", 1, false, false, 0, 0), sprite_add("maps/pine.png", 1, false, false, 0, 0), sprite_add("maps/house.png", 1, false, false, 0, 0)],
        atlas: -1, form: -1, ground: -1, shadow: -1, mirror: -1, scene: -1, soft: [-1, -1], glow: [-1, -1], picture: -1, things: -1, moving: -1, land: -1, dust: [], lamps: [], smoke: [], standing: 0,
        look: { x: 400, y: 300, z: 0, high: 576, yaw: 0, pitch: 90, fov: 5 }, mood: 0, wanted: -1, zoom: 270, sharp: 1, places: {}, objects: undefined, coins_all: 0 };
    vertex_format_begin();
    vertex_format_add_position_3d();
    vertex_format_add_colour();
    vertex_format_add_texcoord();
    vertex_format_add_texcoord();
    vertex_format_add_texcoord();
    m.format = vertex_format_end();
    vertex_format_begin();
    vertex_format_add_position_3d();
    m.land_format = vertex_format_end();
    vertex_format_begin();
    vertex_format_add_position_3d();
    vertex_format_add_colour();
    vertex_format_add_texcoord();
    m.dust_format = vertex_format_end();
    global.model = m;
    if (m.map == undefined) return m;
    m.solid = new TiledCollider(m.map);
    m.objects = m.map.objects;
    var start = tiled_object(m.map, "Start"), i, o;
    if (start != undefined) { m.hero.x = start.x; m.hero.y = start.y; }
    for (i = 0; i < array_length(m.map.objects); i++) {
        o = m.map.objects[i];
        if (o.class_name == "Coin") array_push(m.coins, { x: o.x + 8, y: o.y - 2, worth: tiled_property(o, "worth", 1), gone: false });
    }
    // where each picture lies in the atlas: x, y, width, height, the row it stands on, what it is, how thick, the wind, slices from and to
    m.places = { Tree: [2, 116, 32, 44, 40, 0, 11, 1, -7, 11, 0.7], Pine: [38, 116, 24, 38, 34, 1, 9, 0.8, -6, 9, 0.7], House: [66, 116, 80, 74, 70, 2, 40, 0, -40, 0], hero0: [150, 116, 16, 20, 17, 5, 2, 0, -2, 2], hero1: [170, 116, 16, 20, 17, 5, 2, 0, -2, 2] };
    // small things of the tileset "village": rock, bush, fence, its end, sign, barrel. The bridge (101) stays on the ground
    m.small = [[96, 14, 3, 6, 0, -5, 6], [97, 14, 3, 7, 0.5, -6, 7], [98, 14, 4, 1, 0, -1, 1], [99, 14, 4, 1, 0, -1, 1], [100, 15, 4, 1, 0, -1, 1], [102, 14, 3, 6, 0, -6, 6]];
    // small tiles lie with a gap around them, so that one's edge isn't the next one's
    for (i = 0; i < array_length(m.small); i++) m.places[$ "small" + string(m.small[i][0])] = [2 + i * 20, 194, 16, 16, m.small[i][1], m.small[i][2], m.small[i][3], m.small[i][4], m.small[i][5], m.small[i][6]];
    m.places[$ "coin"] = [122, 194, 16, 16, 14, 6, 1, 0, -1, 1];
    model_build();
    return m;
}

/// One thing: slices of its picture. Its place is where it touches the ground
function model_thing(b, place, x, y, seed, wide = 1, lift = 0) {
    var p = place, d, c = make_colour_rgb(frac(seed * 0.618034) * 255, frac(seed * 0.754878 + 0.3) * 255, p[7] * 255), u0 = p[0] / 256, u1 = (p[0] + p[2]) / 256, v0 = p[1] / 256, v1 = (p[1] + p[3]) / 256;
    var l = -p[2] / 2 * wide, r = p[2] / 2 * wide, top = p[4] + 1 + lift, low = p[4] + 1 - p[3] + lift;
    for (d = p[8]; d <= p[9]; d += array_length(p) > 10 && d != 0 ? p[10] : 1) {
        vertex_position_3d(b, x, y, p[6]); vertex_colour(b, c, 1); vertex_texcoord(b, u0, v0); vertex_texcoord(b, l, top); vertex_texcoord(b, d, p[5]);
        vertex_position_3d(b, x, y, p[6]); vertex_colour(b, c, 1); vertex_texcoord(b, u1, v0); vertex_texcoord(b, r, top); vertex_texcoord(b, d, p[5]);
        vertex_position_3d(b, x, y, p[6]); vertex_colour(b, c, 1); vertex_texcoord(b, u1, v1); vertex_texcoord(b, r, low); vertex_texcoord(b, d, p[5]);
        vertex_position_3d(b, x, y, p[6]); vertex_colour(b, c, 1); vertex_texcoord(b, u0, v0); vertex_texcoord(b, l, top); vertex_texcoord(b, d, p[5]);
        vertex_position_3d(b, x, y, p[6]); vertex_colour(b, c, 1); vertex_texcoord(b, u1, v1); vertex_texcoord(b, r, low); vertex_texcoord(b, d, p[5]);
        vertex_position_3d(b, x, y, p[6]); vertex_colour(b, c, 1); vertex_texcoord(b, u0, v1); vertex_texcoord(b, l, low); vertex_texcoord(b, d, p[5]);
    }
}

/// Reads the map's layers and builds what stands up
function model_build() {
    var m = global.model, map = m.map, b, i, j, k, gid, info, p, top, t, s;
    m.standing = 0;
    m.lamps = [];
    m.smoke = [];
    b = vertex_create_buffer();
    vertex_begin(b, m.format);
    for (j = 0; j < map.height; j++) for (k = 0; k < 2; k++) for (i = 0; i < map.width; i++) {
        gid = tiled_tile_get(map, k ? "Tall" : "Details", i, j);
        if (gid == 0) continue;
        info = tiled_tile_info(map, gid);
        p = m.places[$ k ? info.class_name : "small" + string(info.tile_id)];
        if (p == undefined) continue;   // it stays on the ground
        top = (j + 1) * map.tile_height - p[3] + p[4] + 1;
        t = i * map.tile_width + p[2] / 2;
        model_thing(b, p, t, top, i * 7 + j * 131);
        m.standing++;
        if (info.class_name == "House") {
            array_push(m.lamps, [t, top + 9, 13, 74]);
            array_push(m.smoke, [t + 24, top - 16, 68, 1]);
        }
        if (!k && info.tile_id == 100) array_push(m.lamps, [t, top + 7, 17, 58]);
        // on the ground layer nothing is left of it
        if (!k) tiled_tile_set(map, "Details", i, j, 0);
    }
    array_push(m.lamps, [642, 292, 16, 60], [746, 316, 16, 60]);
    vertex_end(b);
    vertex_freeze(b);
    m.things = b;

    // the ground, and the sides of the piece: in the south, west and east
    b = vertex_create_buffer();
    vertex_begin(b, m.land_format);
    for (i = 0; i < 16; i++) for (j = 0; j < 11; j++) model_quad(b, [i * 64, j * 64, 0], [i * 64 + 64, j * 64, 0], [i * 64 + 64, j * 64 + 64, 0], [i * 64, j * 64 + 64, 0]);
    vertex_end(b);
    vertex_freeze(b);
    m.land = b;
    m.sides = [vertex_create_buffer(), vertex_create_buffer()];
    vertex_begin(m.sides[0], m.land_format);
    model_quad(m.sides[0], [0, MODEL_H, 0], [MODEL_W, MODEL_H, 0], [MODEL_W, MODEL_H, -100], [0, MODEL_H, -100]);
    vertex_end(m.sides[0]);
    vertex_begin(m.sides[1], m.land_format);
    model_quad(m.sides[1], [0, 0, 0], [0, MODEL_H, 0], [0, MODEL_H, -100], [0, 0, -100]);
    model_quad(m.sides[1], [MODEL_W, MODEL_H, 0], [MODEL_W, 0, 0], [MODEL_W, 0, -100], [MODEL_W, MODEL_H, -100]);
    vertex_end(m.sides[1]);

    // snow, leaves, fireflies, smoke, lamps: the shader moves them
    var many = [2600, 420, 260, 130, 12], r = 1;
    static corner = [-1, -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, 1];
    for (s = 0; s < 5; s++) {
        b = vertex_create_buffer();
        vertex_begin(b, m.dust_format);
        for (i = 0; i < many[s]; i++) {
            var q = [];
            for (k = 0; k < 7; k++) { r = (r * 16807) mod 2147483647; q[k] = r / 2147483647; }
            if (s == 4) q = [(i + 0.5) / 12, 0, 0, 0, 0, 0, 0];
            if (s == 3) q[0] = ((i mod 4) + 0.5) / 12;
            for (k = 0; k < 6; k++) {
                vertex_position_3d(b, q[0], q[1], q[2]);
                vertex_colour(b, make_colour_rgb(q[3] * 255, q[4] * 255, q[5] * 255), q[6]);
                vertex_texcoord(b, corner[k * 2], corner[k * 2 + 1]);
            }
        }
        vertex_end(b);
        vertex_freeze(b);
        m.dust[s] = b;
    }
}

function model_quad(b, p, q, r, s) {
    vertex_position_3d(b, p[0], p[1], p[2]); vertex_position_3d(b, q[0], q[1], q[2]); vertex_position_3d(b, r[0], r[1], r[2]);
    vertex_position_3d(b, p[0], p[1], p[2]); vertex_position_3d(b, r[0], r[1], r[2]); vertex_position_3d(b, s[0], s[1], s[2]);
}

function model_end() {
    if (!variable_global_exists("model")) return;
    var m = global.model, i;
    if (m == undefined) return;
    for (i = 0; i < 4; i++) if (m.pictures[i] >= 0) sprite_delete(m.pictures[i]);
    var all_of = [m.atlas, m.form, m.ground, m.shadow, m.mirror, m.scene, m.soft[0], m.soft[1], m.glow[0], m.glow[1], m.picture];
    for (i = 0; i < array_length(all_of); i++) if (all_of[i] != -1) if (surface_exists(all_of[i])) surface_free(all_of[i]);
    if (m.things != -1) { vertex_delete_buffer(m.things); vertex_delete_buffer(m.land); vertex_delete_buffer(m.sides[0]); vertex_delete_buffer(m.sides[1]); }
    if (m.moving != -1) vertex_delete_buffer(m.moving);
    for (i = 0; i < array_length(m.dust); i++) vertex_delete_buffer(m.dust[i]);
    vertex_format_delete(m.format);
    vertex_format_delete(m.land_format);
    vertex_format_delete(m.dust_format);
    tiled_free(m.map);
    global.model = undefined;
}

/// The light of a time: 0 a summer day, 1 an autumn evening, 2 night, 3 a winter morning, and all between
function model_light(mood) {
    static list = [
        { sun: [-0.50, 0.42, 0.76], sun_colour: [0.74, 0.66, 0.48], ambient: [0.36, 0.41, 0.50], top: [0.30, 0.55, 0.86], low: [0.66, 0.82, 0.94], lamp: 0, snow: 0, autumn: 0, dark: 0 },
        { sun: [-0.80, 0.34, 0.36], sun_colour: [1.65, 0.78, 0.30], ambient: [0.40, 0.33, 0.42], top: [0.32, 0.28, 0.52], low: [1.0, 0.62, 0.38], lamp: 0.45, snow: 0, autumn: 1, dark: 0.35 },
        { sun: [0.46, 0.46, 0.70], sun_colour: [0.17, 0.25, 0.46], ambient: [0.13, 0.18, 0.34], top: [0.02, 0.03, 0.10], low: [0.10, 0.14, 0.32], lamp: 1, snow: 0, autumn: 0.35, dark: 1 },
        { sun: [0.62, 0.44, 0.50], sun_colour: [0.80, 0.56, 0.42], ambient: [0.36, 0.43, 0.60], top: [0.42, 0.56, 0.82], low: [0.88, 0.76, 0.80], lamp: 0.25, snow: 1, autumn: 0, dark: 0.25 }];
    var w = ((mood mod 4) + 4) mod 4, a = list[floor(w)], b = list[(floor(w) + 1) mod 4], t = frac(w), o = {}, names = variable_struct_get_names(a), i, j, n, p, q, r;
    t = t * t * (3 - 2 * t);
    for (i = 0; i < array_length(names); i++) {
        n = names[i];
        p = variable_struct_get(a, n);
        q = variable_struct_get(b, n);
        if (is_array(p)) {
            r = [0, 0, 0];
            for (j = 0; j < 3; j++) r[j] = lerp(p[j], q[j], t);
        }
        else r = lerp(p, q, t);
        variable_struct_set(o, n, r);
    }
    n = sqrt(sqr(o.sun[0]) + sqr(o.sun[1]) + sqr(o.sun[2]));
    for (j = 0; j < 3; j++) o.sun[j] /= n;
    return o;
}

function model_surface(name, w, h, index = -1) {
    var m = global.model, old = variable_struct_get(m, name), s = index < 0 ? old : old[index];
    if (s != -1) if (surface_exists(s)) {
        if (surface_get_width(s) == w && surface_get_height(s) == h) return s;
        surface_free(s);
    }
    s = surface_create(w, h);
    if (index < 0) variable_struct_set(m, name, s);
    else old[@ index] = s;
    return s;
}

/// Sets the camera of a shader
function model_camera(shader, c) {
    shader_set_uniform_f(shader_get_uniform(shader, "u_eye"), c.eye[0], c.eye[1], c.eye[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_right"), c.right_way[0], c.right_way[1], c.right_way[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_up"), c.up_way[0], c.up_way[1], c.up_way[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_ahead"), c.ahead[0], c.ahead[1], c.ahead[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_lens"), c.lens[0], c.lens[1], c.lens[2], c.lens[3]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_flip"), c.flip);
}

function model_sampler(shader, name, surface, smooth) {
    var s = shader_get_sampler_index(shader, name);
    texture_set_stage(s, surface_get_texture(surface));
    gpu_set_texfilter_ext(s, smooth);
    gpu_set_texrepeat_ext(s, false);
}

/// Draws the model into the surface it returns, or -1 while pictures are on their way
function model_draw(w, h) {
    var m = global.model, i, j, p, l = m.look, light = model_light(m.mood), map = m.map;
    if (map == undefined) return -1;
    if (!tiled_ready(map)) return -1;
    for (i = 0; i < 4; i++) if (sprite_get_width(m.pictures[i]) < 20) return -1;
    var w2 = round(w * m.sharp), h2 = round(h * m.sharp), back = gpu_get_state(), lamps = array_create(48, 0), n;
    for (i = 0; i < 12; i++) lamps[i * 4 + 3] = 1;
    for (i = 0; i < min(11, array_length(m.lamps)); i++) for (j = 0; j < 4; j++) lamps[i * 4 + j] = m.lamps[i][j];
    lamps[44] = m.hero.x + m.hero.face * 6; lamps[45] = m.hero.y + 5; lamps[46] = 9; lamps[47] = 66;

    // the camera
    var c = { flip: os_type == os_windows && os_browser == browser_not_a_browser ? 1 : -1 }, far = l.high / 2 / dtan(l.fov / 2);
    c.ahead = [dsin(l.yaw) * dcos(l.pitch), -dcos(l.yaw) * dcos(l.pitch), -dsin(l.pitch)];
    c.up_way = [dsin(l.yaw) * dsin(l.pitch), -dcos(l.yaw) * dsin(l.pitch), dcos(l.pitch)];
    c.right_way = [dcos(l.yaw), dsin(l.yaw), 0];
    c.eye = [l.x - c.ahead[0] * far, l.y - c.ahead[1] * far, l.z - c.ahead[2] * far];
    c.lens = [h / w / dtan(l.fov / 2), 1 / dtan(l.fov / 2), max(8, far - 900), far + 2200];

    gpu_set_cullmode(cull_noculling);
    gpu_set_ztestenable(false);
    gpu_set_zwriteenable(false);
    gpu_set_blendenable(true);

    // once: the pictures of all that stands up on one surface, and the way to their edges
    if (m.atlas == -1 || !surface_exists(m.atlas) || m.form == -1 || !surface_exists(m.form)) {
        var a = model_surface("atlas", 256, 256);
        surface_set_target(a);
        draw_clear_alpha(c_black, 0);
        gpu_set_blendmode_ext(bm_one, bm_zero);
        gpu_set_texfilter(false);
        draw_sprite(m.pictures[1], 0, 2, 116);
        draw_sprite(m.pictures[2], 0, 38, 116);
        draw_sprite(m.pictures[3], 0, 66, 116);
        for (i = 0; i < 2; i++) draw_sprite(spr_hero, i, 150 + i * 20 + sprite_get_xoffset(spr_hero), 116 + sprite_get_yoffset(spr_hero));
        for (i = 0; i < 7; i++) {
            n = i < 6 ? m.small[i][0] : 103;
            draw_sprite_part(m.pictures[0], 0, (n mod 16) * 16, (n div 16) * 16, 16, 16, 2 + i * 20, 194);
        }
        surface_reset_target();
        a = model_surface("form", 256, 256);
        surface_set_target(a);
        draw_clear_alpha(c_black, 0);
        shader_set(shd_model_form);
        shader_set_uniform_f(shader_get_uniform(shd_model_form, "u_size"), 256, 256, 0, 0);
        draw_surface(m.atlas, 0, 0);
        shader_reset();
        surface_reset_target();
        gpu_set_blendmode(bm_normal);
    }

    // the ground: what Tiled's layers show, without what stands up
    var ground = model_surface("ground", MODEL_W, MODEL_H), camera = global.demo.view;
    surface_set_target(ground);
    draw_clear(c_black);
    camera_set_view_pos(camera, 0, 0);
    camera_set_view_size(camera, MODEL_W, MODEL_H);
    camera_apply(camera);
    gpu_set_texfilter(false);
    tiled_draw_layer(map, "Ground");
    tiled_draw_layer(map, "Water");
    tiled_draw_layer(map, "Details");
    surface_reset_target();

    // what moves: the hero and the coins
    if (m.moving != -1) vertex_delete_buffer(m.moving);
    m.moving = vertex_create_buffer();
    vertex_begin(m.moving, m.format);
    model_thing(m.moving, m.places[$ floor(m.hero.walk) mod 2 ? "hero1" : "hero0"], m.hero.x, m.hero.y, 0, m.hero.face);
    for (i = 0; i < array_length(m.coins); i++) {
        p = m.coins[i];
        if (!p.gone) model_thing(m.moving, m.places.coin, p.x, p.y, i, m.rise > 2 ? dcos(m.time * 140 + i * 40) : 1, m.rise > 2 ? 3 + 1.5 * dsin(m.time * 150 + i * 50) : 0);
    }
    vertex_end(m.moving);

    // shadows on the map, the mirror in the water, and the picture
    for (i = 0; i < 3; i++) {
        var target = i == 0 ? model_surface("shadow", MODEL_W, MODEL_H) : (i == 1 ? model_surface("mirror", ceil(w / 2), ceil(h / 2)) : model_surface("scene", w2, h2));
        surface_set_target(target);
        if (i == 0) draw_clear(c_white);
        else draw_clear_alpha(c_black, 0);
        gpu_set_blendenable(i > 0);
        if (i == 2) {
            gpu_set_ztestenable(false);
            gpu_set_zwriteenable(false);
            shader_set(shd_model_sky);
            shader_set_uniform_f(shader_get_uniform(shd_model_sky, "u_view"), w2, h2, m.time, light.dark);
            shader_set_uniform_f(shader_get_uniform(shd_model_sky, "u_turn"), l.yaw / 90, l.pitch / 200, 0, 0);
            shader_set_uniform_f(shader_get_uniform(shd_model_sky, "u_top"), light.top[0], light.top[1], light.top[2]);
            shader_set_uniform_f(shader_get_uniform(shd_model_sky, "u_low"), light.low[0], light.low[1], light.low[2]);
            draw_sprite_stretched(__tiled_white(), 0, 0, 0, w2, h2);
            shader_reset();
            gpu_set_ztestenable(true);
            gpu_set_zwriteenable(true);
            shader_set(shd_model_ground);
            model_camera(shd_model_ground, c);
            model_sampler(shd_model_ground, "u_shadow", m.shadow, true);
            model_sampler(shd_model_ground, "u_mirror", m.mirror, true);
            gpu_set_texfilter_ext(0, true);
            gpu_set_texrepeat_ext(0, false);
            shader_set_uniform_f(shader_get_uniform(shd_model_ground, "u_time"), m.time, clamp((m.rise - 0.2) / 1.8, 0, 1), light.snow, light.autumn);
            shader_set_uniform_f(shader_get_uniform(shd_model_ground, "u_sky"), lerp(light.top[0], light.low[0], 0.55), lerp(light.top[1], light.low[1], 0.55), lerp(light.top[2], light.low[2], 0.55));
            shader_set_uniform_f(shader_get_uniform(shd_model_ground, "u_eye_at"), c.eye[0], c.eye[1], c.eye[2]);
            model_shine(shd_model_ground, light, lamps);
            for (j = 0; j < 3; j++) {
                shader_set_uniform_f(shader_get_uniform(shd_model_ground, "u_map"), MODEL_W, MODEL_H, 2 * dtan(l.fov / 2) / h2, j);
                vertex_submit(j == 0 ? m.land : m.sides[j - 1], pr_trianglelist, surface_get_texture(ground));
            }
            shader_reset();
        }
        gpu_set_ztestenable(i > 0);
        gpu_set_zwriteenable(i > 0);
        shader_set(shd_model_thing);
        model_camera(shd_model_thing, c);
        model_sampler(shd_model_thing, "u_form", m.form, false);
        gpu_set_texfilter_ext(0, false);
        shader_set_uniform_f(shader_get_uniform(shd_model_thing, "u_way"), i == 0, i == 1 ? -1 : 1, MODEL_W, MODEL_H);
        shader_set_uniform_f(shader_get_uniform(shd_model_thing, "u_rise"), m.rise, m.from_x, m.from_y, m.time);
        shader_set_uniform_f(shader_get_uniform(shd_model_thing, "u_sun_way"), light.sun[0], light.sun[1], light.sun[2]);
        shader_set_uniform_f(shader_get_uniform(shd_model_thing, "u_atlas"), 256, 256, i == 0, 0);
        shader_set_uniform_f(shader_get_uniform(shd_model_thing, "u_season"), light.snow, light.autumn, light.dark, m.time);
        model_shine(shd_model_thing, light, lamps);
        vertex_submit(m.things, pr_trianglelist, surface_get_texture(m.atlas));
        vertex_submit(m.moving, pr_trianglelist, surface_get_texture(m.atlas));
        shader_reset();
        if (i == 2 && m.rise > 1) model_dust(c, light, lamps);
        surface_reset_target();
    }
    gpu_set_ztestenable(false);
    gpu_set_zwriteenable(false);
    gpu_set_blendenable(false);

    // like a photo of a small model: soft in front and behind, and light that spills over
    var jobs = [["soft", 0, m.scene, 2, 0], ["soft", 1, -1, 2, 0], ["glow", 0, m.scene, 4, 1], ["glow", 1, -1, 4, 0]], u = shader_get_uniform(shd_model_lens, "u_job");
    for (i = 0; i < 4; i++) {
        p = jobs[i];
        var sw = ceil(w / p[3]), sh = ceil(h / p[3]), to = model_surface(p[0], sw, sh, p[1]), from = p[2] == -1 ? variable_struct_get(m, p[0])[0] : p[2];
        surface_set_target(to);
        gpu_set_texfilter(true);
        shader_set(shd_model_lens);
        shader_set_uniform_f(u, p[4], p[1] ? 0 : 1.3 / sw, p[1] ? 1.3 / sh : 0, 0);
        draw_surface_stretched(from, 0, 0, sw, sh);
        shader_reset();
        surface_reset_target();
    }
    var picture = model_surface("picture", w, h), strong = clamp((m.rise - 0.6) / 2, 0, 1);
    surface_set_target(picture);
    shader_set(shd_model_lens);
    model_sampler(shd_model_lens, "u_soft", m.soft[1], true);
    model_sampler(shd_model_lens, "u_glow", m.glow[1], true);
    shader_set_uniform_f(u, 2, 0, 0, strong);
    shader_set_uniform_f(shader_get_uniform(shd_model_lens, "u_focus"), 0.54, 0.20, 0, 0.55 * strong);
    draw_surface_stretched(m.scene, 0, 0, w, h);
    shader_reset();
    surface_reset_target();
    gpu_set_state(back);
    ds_map_destroy(back);
    return picture;
}

function model_shine(shader, light, lamps) {
    var k = light.lamp * 1.15;
    shader_set_uniform_f(shader_get_uniform(shader, "u_sun"), light.sun[0], light.sun[1], light.sun[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_sun_colour"), light.sun_colour[0], light.sun_colour[1], light.sun_colour[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_ambient"), light.ambient[0], light.ambient[1], light.ambient[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_lamp_colour"), 1.5 * k, 0.92 * k, 0.42 * k);
    shader_set_uniform_f_array(shader_get_uniform(shader, "u_lamps"), lamps);
}

function model_dust(c, light, lamps) {
    var m = global.model, l = m.look, wide = clamp(l.high * 0.9, 220, 560), s = shd_model_dust, i, smoke = array_create(48, 0), halo = array_create(48, 0);
    for (i = 0; i < min(12, array_length(m.smoke)); i++) { smoke[i * 4] = m.smoke[i][0]; smoke[i * 4 + 1] = m.smoke[i][1]; smoke[i * 4 + 2] = m.smoke[i][2]; smoke[i * 4 + 3] = 1; }
    for (i = 0; i < 12; i++) { halo[i * 4] = lamps[i * 4]; halo[i * 4 + 1] = lamps[i * 4 + 1] + 1; halo[i * 4 + 2] = lamps[i * 4 + 2]; halo[i * 4 + 3] = lamps[i * 4 + 3] > 2; }
    gpu_set_zwriteenable(false);
    shader_set(s);
    model_camera(s, c);
    shader_set_uniform_f(shader_get_uniform(s, "u_middle"), l.x, l.y - l.high * 0.12, 0, wide);
    // what, how many of them, size, colour, brightness
    var a = light.ambient, d = light.sun_colour, list = [
        [3, 1, 7, [0.9 * (a[0] + d[0] * 0.5), 0.9 * (a[1] + d[1] * 0.5), 0.95 * (a[2] + d[2] * 0.5)], 0.5 - 0.35 * light.dark],
        [1, light.autumn * (1 - light.dark * 0.6), 2, [a[0] + d[0] * 0.6, a[1] + d[1] * 0.6, a[2] + d[2] * 0.6], 1],
        [0, light.snow, 1.5, [1, 1, 1], 0.92],
        [2, max(0, light.dark * 1.6 - 0.6) * (1 - light.snow), 3.2, [0.75, 1.0, 0.35], 0.9],
        [4, 1, 17, [1.0, 0.62, 0.26], light.lamp * 0.85]];
    for (i = 0; i < 5; i++) {
        var p = list[i];
        if (p[1] <= 0.01 || p[4] <= 0.01) continue;
        if (i > 2) gpu_set_blendmode_ext(bm_one, bm_one);
        shader_set_uniform_f(shader_get_uniform(s, "u_what"), p[0], m.time, p[1], p[2]);
        shader_set_uniform_f(shader_get_uniform(s, "u_kind"), p[0], p[4], 0, 0);
        shader_set_uniform_f(shader_get_uniform(s, "u_colour"), p[3][0], p[3][1], p[3][2]);
        shader_set_uniform_f_array(shader_get_uniform(s, "u_spots"), p[0] == 3 ? smoke : halo);
        vertex_submit(m.dust[p[0]], pr_trianglelist, -1);
    }
    shader_reset();
    gpu_set_blendmode(bm_normal);
}

/// Between two numbers, slow at both ends
function model_ease(from, to, start, stop, t) {
    var k = clamp((t - start) / (stop - start), 0, 1);
    return lerp(from, to, k * k * k * (k * (k * 6 - 15) + 10));
}

/// The film: GMTILED_FILM=1 writes 30 pictures a second to the folder "show" in the save folder. GMTILED_FILM=quick: a few
function model_film_begin(what) {
    global.model_film = { frame: 0, step: what == "quick" ? 60 : 1, frames: 960, number: 0 };
    if (directory_exists("show")) directory_destroy("show");
    directory_create("show");
    model_begin();
    global.model.sharp = 1.5;
}

function model_film_step() {
    var f = global.model_film, m = global.model, t = f.frame / 30, l = m.look, i, k, a, b, e = model_ease;
    static way = [[400, 324], [470, 312], [560, 308], [640, 304], [740, 304], [815, 290], [866, 300], [872, 380], [874, 440], [880, 520]];
    static when = [4.5, 6.2, 8.4, 10.4, 13.2, 15.4, 16.8, 18.8, 20.4, 21.4];
    m.time = t;
    m.rise = t - 2.0;
    // the hero's walk
    for (i = 0; i < 8; i++) if (t < when[i + 1]) break;
    i = min(i, 8);
    k = clamp((t - when[i]) / (when[i + 1] - when[i]), 0, 1);
    a = way[i];
    b = way[min(i + 1, 9)];
    if (i >= 8) { a = way[8]; b = a; }
    m.hero.x = lerp(a[0], b[0], k);
    m.hero.y = lerp(a[1], b[1], k);
    m.hero.walk = k > 0 && k < 1 && a != b ? t * 7 : 0;
    m.hero.face = b[0] >= a[0] ? 1 : -1;
    model_coins();
    // the camera: from above, down to the road, along with the hero, and away
    var follow = e(0, 1, 2.6, 6.5, t) - e(0, 1, 22.5, 27, t);
    l.fov = e(3, 30, 2.4, 6.2, t);
    l.pitch = e(90, 33, 2.4, 6.2, t) - e(0, 5, 9, 13, t) + e(0, 5, 14, 18, t) + e(0, 9, 23, 28, t);
    l.high = e(560, 215, 2.4, 6.4, t) + e(0, 25, 9, 13, t) - e(0, 40, 15, 18.5, t) + e(0, 780, 22.5, 28.5, t);
    l.yaw = e(0, -22, 3, 8, t) + e(0, 40, 8.5, 15, t) - e(0, 30, 16, 21, t) + e(0, 34, 22.5, 30, t) + (t - 22) * 0.8 * (t > 22);
    var home_x = lerp(400, 512, clamp((t - 10) / 10, 0, 1)), home_y = lerp(300, 372, clamp((t - 10) / 10, 0, 1));
    l.x = lerp(home_x, clamp(m.hero.x, 150, 890), follow);
    l.y = lerp(home_y, m.hero.y - 14, follow);
    l.z = 10 * follow;
    m.mood = e(0, 1, 8.2, 11.6, t) + e(0, 1, 14, 17, t) + e(0, 1, 21.2, 24.4, t) + e(0, 1, 27.6, 30.4, t);
    var s = model_draw(1280, 720);
    if (s != -1) {
        surface_save(s, "show/" + string_replace_all(string_format(f.number, 4, 0), " ", "0") + ".png");
        f.number++;
        f.frame += f.step;
    }
    if (f.frame >= f.frames) { show_debug_message("[gmtiled] film done"); game_end(); }
}

function model_coins() {
    var m = global.model, i, c, n = 0;
    for (i = 0; i < array_length(m.coins); i++) {
        c = m.coins[i];
        if (c.gone || point_distance(c.x, c.y, m.hero.x, m.hero.y) > 11) continue;
        c.gone = true;
        m.taken += c.worth;
        n++;
    }
    return n;
}

/// The page: walk the hero (dx, dy: where to), the camera behind
function model_step(dt, dx, dy) {
    var m = global.model, l = m.look, n = point_distance(0, 0, dx, dy), r, k;
    if (m.map == undefined || m.atlas == -1) return;   // the first picture isn't drawn yet
    m.time += dt;
    m.rise += dt;
    if (n > 0 && m.rise > 1.5) {
        n = 84 * dt / max(1, n);
        r = m.solid.move(m.hero.x - 4, m.hero.y - 5, 8, 5, dx * n, dy * n);
        m.hero.x = r.x + 4;
        m.hero.y = r.y + 5;
        m.hero.walk += dt * 7;
        if (dx != 0) m.hero.face = dx > 0 ? 1 : -1;
    }
    else m.hero.walk = 0;
    model_coins();
    k = m.rise;
    l.fov = model_ease(3, 30, 0, 3, k);
    l.pitch = model_ease(90, 34, 0, 3, k);
    l.high = model_ease(560, m.zoom, 0, 3.2, k);
    l.yaw = 10 * dsin(m.time * 9) * clamp((k - 2) / 4, 0, 1);
    n = 1 - exp(-dt * 5);
    l.x = lerp(l.x, clamp(m.hero.x, 120, MODEL_W - 120), n);
    l.y = lerp(l.y, m.hero.y - 14, n);
    // four times in a row, or the one that was picked
    if (m.wanted < 0) { if (k > 6) m.mood += dt / 11; }
    else m.mood += clamp(m.wanted - m.mood, 0, dt / 1.6);
}
