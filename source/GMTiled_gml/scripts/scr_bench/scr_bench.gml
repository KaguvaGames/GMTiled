// The speed test: GMTiled against GameMaker's own tilemap on the same map. Start the game with -bench (GMTILED_BENCH=1,
// ?bench=1 in a browser). The table goes to gmtiled_bench.txt in the save folder, and to the output as "[gmtiled] BENCH".
// Nothing in here is needed to use GMTiled.

#macro BENCH_ROUNDS 9       // each timed case runs this often after 2 rounds to warm up; the middle value counts
#macro BENCH_WINDOW 2       // seconds in each frame-rate window
#macro BENCH_WINDOWS 6      // frame-rate windows, taken in turns: GMTiled, built-in, GMTiled, ...

function bench_median(list) {
    array_sort(list, true);
    return list[floor(array_length(list) / 2)];
}

/// Runs f(i) 2 + BENCH_ROUNDS times and gives the middle time in ms.
function bench_time(f) {
    var list = [], i, t;
    for (i = 0; i < 2 + BENCH_ROUNDS; i++) {
        t = get_timer();
        f(i);
        t = (get_timer() - t) / 1000;
        if (i >= 2) array_push(list, t);
    }
    return bench_median(list);
}

function bench_ms(v) {
    return v < 10 ? string_format(v, 1, 2) + " ms" : string_format(v, 1, 1) + " ms";
}

function bench_row(name, ours, theirs) {
    var b = global.bench;
    array_push(b.rows, [name, ours, theirs]);
    show_debug_message("[gmtiled] BENCH " + name + " | " + ours + " | " + theirs);
}

/// GameMaker's own tilemap with the same tiles as the map's first layer.
function bench_builtin(map) {
    var l = tiled_layer(map, 0), lay = layer_create(50, "bench_tiles"), tm = layer_tilemap_create(lay, 0, 0, ts_bench, map.width, map.height), cx, cy, g, d;
    for (cy = 0; cy < map.height; cy++) for (cx = 0; cx < map.width; cx++) {
        g = tiled_tile_get(map, l, cx, cy);
        if (g == 0) continue;
        d = tile_set_index(0, max(1, (g & 0x0FFFFFFF) - 1));   // GameMaker leaves the first tile of a tileset empty
        d = tile_set_mirror(d, (g & 0x80000000) != 0);
        d = tile_set_flip(d, (g & 0x40000000) != 0);
        d = tile_set_rotate(d, (g & 0x20000000) != 0);
        tilemap_set(tm, d, cx, cy);
    }
    return { layer: lay, map: tm, width: map.width, height: map.height, pixel_width: map.width * map.tile_width, pixel_height: map.height * map.tile_height };
}

function bench_begin() {
    global.bench = { rows: [], stage: 0, window: 0, frames: 0, start: 0, x: 0, y: 0, ours: [], theirs: [], map: undefined, builtin: undefined, done: false };
    var b = global.bench, s = surface_create(1280, 720), m, t, a, n, r;

    // loading: a small map and a large one, each until it has been drawn once
    a = bench_time(function(i) {
        var m = tiled_load("maps/village.tmx");
        var s = surface_create(1280, 720);
        surface_set_target(s); tiled_draw(m); surface_reset_target();
        surface_free(s); tiled_free(m);
    });
    bench_row("Load + first draw, small map (64x44, 4 tile layers)", bench_ms(a), "-");
    a = bench_time(function(i) {
        var m = tiled_load("test/large_zstd.tmx");
        var s = surface_create(1280, 720);
        surface_set_target(s); tiled_draw(m); surface_reset_target();
        surface_free(s); tiled_free(m);
    });
    bench_row("Load + first draw, large map (150x120, zstd)", bench_ms(a), "-");

    m = tiled_load("test/large_zstd.tmx");
    surface_set_target(s); tiled_draw(m); surface_reset_target();
    b.map = m;
    b.builtin = bench_builtin(m);
    b.layer = tiled_layer(m, 0);

    // reading 10,000 cells
    a = bench_time(function(i) {
        var b = global.bench, l = b.layer, k, sum = 0;
        for (k = 0; k < 10000; k++) sum += tiled_tile_get(b.map, l, k mod 150, (k div 150) mod 120);
    });
    r = bench_time(function(i) {
        var b = global.bench, tm = b.builtin.map, k, sum = 0;
        for (k = 0; k < 10000; k++) sum += tilemap_get(tm, k mod 150, (k div 150) mod 120);
    });
    bench_row("Read 10,000 tiles", bench_ms(a), bench_ms(r));

    // changing 1,000 tiles, then drawing once
    a = bench_time(function(i) {
        var b = global.bench, k, s = surface_create(1280, 720);
        for (k = 0; k < 1000; k++) tiled_tile_set(b.map, b.layer, (k * 7) mod 150, (k * 13 + i) mod 120, 1 + (k + i) mod 20);
        surface_set_target(s); tiled_draw(b.map); surface_reset_target();
        surface_free(s);
    });
    r = bench_time(function(i) {
        var b = global.bench, k, s = surface_create(1280, 720);
        for (k = 0; k < 1000; k++) tilemap_set(b.builtin.map, tile_set_index(0, 1 + (k + i) mod 20), (k * 7) mod 150, (k * 13 + i) mod 120);
        surface_set_target(s); draw_tilemap(b.builtin.map, 0, 0); surface_reset_target();
        surface_free(s);
    });
    bench_row("Change 1,000 tiles + draw once", bench_ms(a), bench_ms(r));
    surface_free(s);

    // then frame rates, with the camera moving over the large map (vsync off, no frame cap)
    display_reset(0, false);
    game_set_speed(5000, gamespeed_fps);
    layer_set_visible(b.builtin.layer, false);
    b.stage = 1;
    b.start = get_timer();
}

function bench_step() {
    var b = global.bench, t, ours, lay;
    if (b.done || b.stage == 0) return;
    b.frames++;
    b.x = (get_timer() / 4000) mod (b.builtin.pixel_width - 1280);
    b.y = (get_timer() / 9000) mod (b.builtin.pixel_height - 720);
    layer_x(b.builtin.layer, -b.x);
    layer_y(b.builtin.layer, -b.y);
    t = (get_timer() - b.start) / 1000000;
    if (t < BENCH_WINDOW) return;
    ours = (b.window mod 2) == 0;
    if (b.window > 0) array_push(ours ? b.ours : b.theirs, 1000 * t / b.frames);   // the first window only warms up
    b.window++;
    b.frames = 0;
    layer_set_visible(b.builtin.layer, (b.window mod 2) == 1);
    b.start = get_timer();
    if (b.window > BENCH_WINDOWS + 1) bench_end();
}

function bench_draw() {
    var b = global.bench;
    if (b.done || b.stage == 0) return;
    if ((b.window mod 2) == 0) tiled_draw(b.map, -b.x, -b.y);
}

function bench_end() {
    var b = global.bench, f, i, text = "", ours = bench_median(b.ours), theirs = bench_median(b.theirs);
    bench_row("One frame, camera moving over the large map", bench_ms(ours), bench_ms(theirs));
    b.done = true;
    layer_set_visible(b.builtin.layer, false);
    text = "case | GMTiled | built-in tilemap\n";
    for (i = 0; i < array_length(b.rows); i++) text += b.rows[i][0] + " | " + b.rows[i][1] + " | " + b.rows[i][2] + "\n";
    text += "RESULT=DONE\n";
    if (test_web()) test_save_text("gmtiled_bench.txt", text);
    else {
        f = file_text_open_write("gmtiled_bench.txt");
        file_text_write_string(f, text);
        file_text_close(f);
    }
    show_debug_message("[gmtiled] BENCH RESULT=DONE");
    if (!test_web()) game_end();
}

function bench_gui() {
    var b = global.bench, i;
    draw_set_colour(c_white);
    draw_text(20, 20, b.done ? "Speed test finished" : "Speed test, window " + string(b.window) + " (" + ((b.window mod 2) == 0 ? "GMTiled" : "built-in tilemap") + ")");
    for (i = 0; i < array_length(b.rows); i++) draw_text(20, 50 + i * 24, b.rows[i][0] + ": " + b.rows[i][1] + " / " + b.rows[i][2]);
}
