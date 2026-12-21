if (map == undefined) exit;
if (map.freed) exit;
if (first && map.draw_background) tiled_draw_background(map, x, y);
if (__tiled_seen(which)) tiled_draw_layer(map, which, x, y);
