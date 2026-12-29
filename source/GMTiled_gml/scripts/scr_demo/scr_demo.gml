// The demo: three maps made with Tiled to walk around in, and the first of them as a model (scr_model). Nothing in here is needed to use GMTiled.

/// How the game was started: GMTILED_AUTOTEST=1, the argument -autotest, ?autotest=1 in a browser, or the file demo_switches.txt on phones.
function demo_switch(name) {
    var i, t, f;
    if (os_browser == browser_not_a_browser) if (environment_get_variable("GMTILED_" + string_upper(name)) != "") return true;
    for (i = 0; i <= parameter_count(); i++) {
        t = parameter_string(i);
        if (t == "-" + name || string_pos(name + "=", t) > 0) return true;
    }
    if (os_browser == browser_not_a_browser && file_exists("demo_switches.txt")) {
        f = file_text_open_read("demo_switches.txt");
        t = file_text_read_string(f);
        file_text_close(f);
        return string_pos(name, t) > 0;
    }
    return false;
}

function demo_begin(shots) {
    global.demo = { map: undefined, solid: undefined, names: ["model", "village", "garden", "island"], now: 0, hero: { x: 0, y: 0, face: 1, walk: 0 }, view: camera_create(), zoom: 3, x: 0, y: 0, coins: 0, words: "", shapes: false, info: false,
        placed: false, picture: -1, steps: 0, load_ms: 0, shots: shots, wait: 0, pointer: false };
    view_enabled = true;
    view_visible[0] = true;
    view_xport[0] = 0;
    view_yport[0] = 0;
    view_wport[0] = 1280;
    view_hport[0] = 720;
    view_camera[0] = global.demo.view;
    demo_open(0);
}

function demo_open(which) {
    var d = global.demo, t = get_timer(), start;
    tiled_free(d.map);   // its instances and layers go too
    d.map = undefined;
    model_end();
    d.now = which;
    d.words = "";
    if (which == 0) {
        if (model_begin().map == undefined) d.words = tiled_error();
        return;
    }
    d.map = tiled_load("maps/" + d.names[which] + ".tmx");
    d.load_ms = (get_timer() - t) / 1000;
    if (d.map == undefined) {
        d.words = tiled_error();
        return;
    }
    // "Tall" holds what stands upright; "Water" is solid where the tiles' collision shapes say so
    d.solid = new TiledCollider(d.map);
    d.placed = d.names[which] == "island";
    // the island is put into GameMaker layers, which draw themselves. The other two are drawn below, with the hero among the trees
    if (d.placed) tiled_place(d.map, { objects: { "Coin": obj_coin }, scale: false });
    else {
        tiled_spawn(d.map, { objects: { "Coin": obj_coin } });
        with (obj_coin) visible = false;
    }
    start = tiled_object(d.map, "Start");
    d.hero.x = start.x;
    d.hero.y = start.y;
    d.coins = 0;
    d.words = "";
    demo_camera(1);
}

function demo_camera(amount) {
    var d = global.demo, w = 1280 / d.zoom, h = 720 / d.zoom, _x, _y;
    _x = d.hero.x - w / 2;
    _y = d.hero.y - 8 - h / 2;
    if (d.map != undefined) if (d.map.orientation == "orthogonal") {
        _x = clamp(_x, 0, max(0, d.map.pixel_width - w));
        _y = clamp(_y, 0, max(0, d.map.pixel_height - h));
    }
    d.x = lerp(d.x, _x, amount);
    d.y = lerp(d.y, _y, amount);
    // whole screen pixels: no gaps between tiles
    camera_set_view_pos(d.view, round(d.x * d.zoom) / d.zoom, round(d.y * d.zoom) / d.zoom);
    camera_set_view_size(d.view, w, h);
}

function demo_step() {
    var d = global.demo, dt = min(0.05, delta_time / 1000000), dx = 0, dy = 0, n, r, i, sign_at, p;
    if (d.map == undefined && d.now > 0) return;
    dx = (keyboard_check(vk_right) || keyboard_check(ord("D"))) - (keyboard_check(vk_left) || keyboard_check(ord("A")));
    dy = (keyboard_check(vk_down) || keyboard_check(ord("S"))) - (keyboard_check(vk_up) || keyboard_check(ord("W")));
    for (i = 0; i < 4; i++) if (gamepad_is_connected(i)) {
        gamepad_set_axis_deadzone(i, 0.2);
        dx += gamepad_axis_value(i, gp_axislh) + gamepad_button_check(i, gp_padr) - gamepad_button_check(i, gp_padl);
        dy += gamepad_axis_value(i, gp_axislv) + gamepad_button_check(i, gp_padd) - gamepad_button_check(i, gp_padu);
    }
    if (mouse_check_button_pressed(mb_left)) d.pointer = device_mouse_y_to_gui(0) > 80;
    if (!mouse_check_button(mb_left)) d.pointer = false;
    if (d.pointer) {
        // the finger or mouse button held down: walk there
        dx = d.now == 0 ? (device_mouse_x_to_gui(0) - 640) / 12 : d.x + device_mouse_x_to_gui(0) / d.zoom - d.hero.x;
        dy = d.now == 0 ? (device_mouse_y_to_gui(0) - 390) / 8 : d.y + device_mouse_y_to_gui(0) / d.zoom - d.hero.y;
        if (point_distance(0, 0, dx, dy) < 3) {
            dx = 0;
            dy = 0;
        }
    }
    if (d.now == 0) {
        global.model.zoom = clamp(global.model.zoom + (mouse_wheel_down() - mouse_wheel_up()) * 40, 150, 700);
        model_step(dt, dx, dy);
        return;
    }
    if (mouse_wheel_up()) d.zoom = min(6, d.zoom + 1);
    if (mouse_wheel_down()) d.zoom = max(1, d.zoom - 1);
    n = point_distance(0, 0, dx, dy);
    if (n > 0) {
        n = 84 * dt / max(1, n);
        if (d.map.orientation == "isometric") dy *= 0.7;
        r = d.solid.move(d.hero.x - 4, d.hero.y - 5, 8, 5, dx * n, dy * n);
        d.hero.x = r.x + 4;
        d.hero.y = r.y + 5;
        d.hero.walk += dt * 7;
        if (dx != 0) d.hero.face = dx > 0 ? 1 : -1;
    }
    else d.hero.walk = 0;
    with (obj_coin) if (point_distance(x, y, d.hero.x, d.hero.y - 5) < 11) {
        d.coins += worth;
        instance_destroy();
    }
    sign_at = tiled_object_at(d.map, d.hero.x, d.hero.y, "Sign");
    d.words = sign_at == undefined ? "" : tiled_property(sign_at, "words", "");
    demo_camera(1 - exp(-dt * 8));
}

function demo_draw_hero() {
    var h = global.demo.hero;
    draw_sprite_ext(spr_hero, floor(h.walk) mod 2, round(h.x * 3) / 3, round(h.y * 3) / 3, h.face, 1, 0, c_white, 1);
}

function demo_draw() {
    var d = global.demo, things = [d.hero], m = d.map, i;
    if (d.now == 0) {
        d.picture = model_draw(1280, 720);
        return;
    }
    if (m == undefined) return;
    gpu_set_texfilter(false);
    if (d.placed) {
        d.steps = 0;
        demo_draw_hero();
    }
    else {
        with (obj_coin) array_push(things, id);
        tiled_draw_background(m);
        d.steps = 0;
        for (i = 0; i < array_length(m.layers); i++) {
            if (m.layers[i].name == "Tall") d.steps += tiled_draw_sorted(m, "Tall", things, function(thing) {
                if (thing == global.demo.hero) demo_draw_hero();
                else with (thing) event_perform(ev_draw, 0);
            });
            else if (m.layers[i].kind != "objects") d.steps += tiled_draw_layer(m, m.layers[i]);
        }
    }
    if (d.shapes) {
        draw_set_colour(c_yellow);
        tiled_draw_shapes(m);
        draw_set_colour(c_aqua);
        draw_rectangle(d.hero.x - 4, d.hero.y - 5, d.hero.x + 4, d.hero.y, true);
        draw_set_colour(c_white);
    }
}

function demo_text(x, y, text, scale = 2, colour = c_white, align = fa_left, width = 100000) {
    draw_set_halign(align);
    draw_text_ext_transformed_colour(x + 2, y + 2, text, -1, width, scale, scale, 0, c_black, c_black, c_black, c_black, 0.7);
    draw_text_ext_transformed_colour(x, y, text, -1, width, scale, scale, 0, colour, colour, colour, colour, 1);
    draw_set_halign(fa_left);
}

function demo_button(x, y, w, text, on) {
    var mx = device_mouse_x_to_gui(0), my = device_mouse_y_to_gui(0);
    draw_set_alpha(0.8);
    draw_set_colour(on ? make_colour_rgb(60, 110, 170) : make_colour_rgb(30, 34, 52));
    draw_roundrect(x, y, x + w, y + 48, false);
    draw_set_alpha(1);
    draw_set_colour(c_white);
    demo_text(x + w / 2, y + 8, text, 2, c_white, fa_center);
    return mouse_check_button_pressed(mb_left) && mx >= x && mx < x + w && my >= y && my < y + 48;
}

function demo_gui() {
    var d = global.demo, names = ["Model", "Village", "Garden", "Island"], i, open = -1;
    display_set_gui_size(1280, 720);
    if (d.now == 0 && d.picture != -1) if (surface_exists(d.picture)) {
        gpu_set_blendenable(false);
        draw_surface_stretched(d.picture, 0, 0, 1280, 720);
        gpu_set_blendenable(true);
    }
    if (d.shots) {
        demo_shots();
        return;
    }
    for (i = 0; i < 4; i++) if (demo_button(16 + i * 136, 14, 126, names[i], d.now == i) || keyboard_check_pressed(ord(string(i + 1)))) open = i;
    if (d.now == 0) {
        if (demo_button(576, 14, 246, "Next season", false) || keyboard_check_pressed(ord("T"))) global.model.wanted = floor(max(global.model.wanted, global.model.mood) + 1.001);
    }
    else {
        if (demo_button(576, 14, 126, "Shapes", d.shapes)) d.shapes = !d.shapes;
        if (demo_button(712, 14, 110, "Info", d.info)) d.info = !d.info;
    }
    demo_text(1256, 20, "Coins " + string(d.now == 0 ? global.model.taken : d.coins), 2.4, make_colour_rgb(255, 220, 100), fa_right);
    if (d.words != "") {
        draw_set_alpha(0.75);
        draw_set_colour(c_black);
        draw_roundrect(140, 560, 1140, 680, false);
        draw_set_alpha(1);
        draw_set_colour(c_white);
        demo_text(640, 576, d.words, 2, c_white, fa_center, 480);
    }
    else if (current_time < 15000) demo_text(640, 670, "Arrows, W A S D, a gamepad, or hold the mouse or a finger where you want to go", 2, c_white, fa_center);
    if (d.info && d.map != undefined) demo_text(20, 80, "maps/" + d.names[d.now] + ".tmx, " + d.map.orientation + ", " + string(d.map.width) + " x " + string(d.map.height) + " cells\nloaded in " + string(round(d.load_ms)) + " ms\n"
        + (d.placed ? "drawn by the GameMaker layers of tiled_place" : string(d.steps) + " drawing steps") + "\n" + string(fps) + " frames a second", 1.6);
    if (open >= 0) demo_open(open);
}

/// -shots: a picture of each map in the save folder.
function demo_shots() {
    var d = global.demo;
    d.wait++;
    if (d.wait < (d.now == 0 ? 420 : 40)) return;
    d.wait = 0;
    surface_save(d.now == 0 ? d.picture : application_surface, "gmtiled_shot_" + d.names[d.now] + ".png");
    show_debug_message("[gmtiled] shot " + d.names[d.now] + ", " + string(d.steps) + " drawing steps, " + string(fps_real) + " frames a second possible");
    if (d.now < 3) demo_open(d.now + 1);
    else game_end();
}
