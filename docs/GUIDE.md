# From Tiled to GameMaker

## 1. Add GMTiled to your project

Copy these from `source/GMTiled_gml` into your project (or import them with **Tools > Import Local Package** if you made a package of them):

- the scripts `GMTiled`, `GMTiled_read`, `GMTiled_unpack`, `GMTiled_draw`, `GMTiled_solid`, `GMTiled_place`, `GMTiled_world`
- the object `obj_tiled_layer` (only `tiled_place` uses it)
- the shader `shd_tiled`

Everything that starts with `scr_`, `spr_` or `obj_` otherwise belongs to the demo and the self-test.

## 2. Put the map into Included Files

Save your maps, tilesets, templates and pictures in one folder and add that folder to **Included Files**, for example as `maps/`. Keep the files where they are in relation to each other: a map names its tileset by a relative path, and the tileset its picture.

Any of Tiled's formats will do: `.tmx` or `.tmj` for maps, `.tsx` or `.tsj` for tilesets, `.tx` or `.tj` for templates, and every setting of *Tile Layer Format* (XML, CSV, Base64, with gzip, zlib or Zstandard). Pictures must be PNG, JPG or GIF.

**Names of files:** phones and Linux tell `Trees.png` from `trees.png`. GameMaker also writes included files with small letters on some of them. Use only small letters and no spaces.

## 3. Load and draw it

```gml
// Create
map = tiled_load("maps/village.tmx");
if (map == undefined) show_message(tiled_error());

// Draw
tiled_draw(map);

// Clean Up
tiled_free(map);
```

`tiled_draw` draws what the current camera sees. The map's corner is at (0, 0) of the room; give `x` and `y` to put it elsewhere.

For pixel art, switch off **Interpolate colours between pixels** (or call `gpu_set_texfilter(false)`), and move the camera in whole screen pixels. Otherwise thin lines can show between tiles.

In a browser, pictures arrive a moment after `tiled_load`. The map appears by itself then; `tiled_ready(map)` tells when.

## 4. Characters between the trees

Give what stands upright (trees, houses, walls) a tile layer of its own, `Tall` for example.

```gml
// Draw
tiled_draw_background(map);
tiled_draw_layer(map, "Ground");
tiled_draw_sorted(map, "Tall", [obj_player.id, obj_dog.id]);   // each after the row its feet stand in
tiled_draw_layer(map, "Roofs");
```

Switch off `visible` of these instances, so that they aren't drawn twice.

## 5. Objects of the map become instances

Give an object in Tiled the class `obj_coin`, and `tiled_spawn(map)` makes an `obj_coin` in its place, with its size, its angle and its flips. Custom properties become variables of the instance *before* its Create event runs:

```gml
// Create event of obj_coin
if (!variable_instance_exists(id, "worth")) worth = 1;   // the property "worth" in Tiled
```

With names of your own:

```gml
tiled_spawn(map, { objects: { "Coin": obj_coin, "Slime": obj_enemy } });
```

- `tiled` in the instance is its object of the map: `tiled.name`, `tiled.points`, `tiled_property(tiled, "speed", 2)`.
- A property of the type *object* holds that object's instance. Give the instance a method `on_tiled_ready`: it is called when all are made.
- A property with the name of a built-in variable, such as `image_blend` or `direction`, sets it. One that GameMaker doesn't let you change, such as `object_index`, is left out.

Objects without an instance are still useful:

```gml
var start = tiled_object(map, "Start");                 // by name
var spots = tiled_objects(map, "Patrol");               // all of a class
var here = tiled_object_at(map, mouse_x, mouse_y);       // whose shape holds a point
```

## 6. Let GameMaker's layers draw it

```gml
// Create, in place of the Draw event
tiled_place(map, { depth: 100, step: 10, objects: { "Coin": obj_coin } });
```

This makes a GameMaker layer for each layer of the map, 10 apart in depth. Your own layers can lie between them. `tiled_place_layer(map, "Roofs")` gives the layer of one of them.

## 7. Walls, floors and slopes

Mark what is solid in Tiled, in any of these ways:

- **Shapes on tiles:** *View > Tile Collision Editor*. Only the drawn shape is solid: half blocks, slopes, trunks of trees.
- **A property `solid`** (bool, on) for a tile, a whole tile layer, an object or an object layer.
- **A property `one_way`** (bool, on) as well: only holds what comes from above.

```gml
// Create
solid_map = new TiledCollider(map);

// Step, seen from above
var r = solid_map.move(bbox_left, bbox_top, 12, 8, dx, dy);
x += r.x - bbox_left;
y += r.y - bbox_top;
```

Seen from the side, give `move` a last number. The box then stands on slopes and follows them down:

```gml
vy += 0.4;
var r = solid_map.move(x - 6, y - 16, 12, 16, vx, vy, on_floor ? 4 : 0);
x = r.x + 6;
y = r.y + 16;
on_floor = r.on_floor && vy >= 0;
if (on_floor || (r.on_ceiling && vy < 0)) vy = 0;
```

`r.what` says what it was: `{ layer, cell_x, cell_y, gid, object }`. There are also `point`, `rectangle`, `circle` and `ray`.

GMTiled's collision knows only the map. For instances use GameMaker's own functions beside it.

## 8. Change the map while playing

```gml
var cell = tiled_to_cell(map, mouse_x, mouse_y);
if (tiled_tile_get(map, "Ground", cell.x, cell.y) == 0) tiled_tile_set(map, "Ground", cell.x, cell.y, tiled_gid(map, "village", 12));
```

`tiled_to_cell` works for every kind of map: orthogonal, isometric, staggered, hexagonal and oblique. Only a part of 32 x 32 tiles is built again.

A tile knows its class, its properties and its shapes:

```gml
var info = tiled_tile_info(map, tiled_tile_at(map, "Ground", x, y));
if (info != undefined) speed = tiled_property(info, "slow", false) ? 1 : 2;
```

## 9. Many maps: worlds

```gml
// Create
world = tiled_world_load("maps/land.world");

// Step
var came = tiled_world_update(world, camera_x, camera_y, 640, 360, 200);
if (came != undefined) tiled_spawn(came.map, { x: came.x, y: came.y });

// Draw
tiled_world_draw(world);
```

At most one map is loaded per step, the nearest first; maps far away are freed with their instances.

## 10. See changes at once

While you build the game on a computer, switch on **Disable file system sandbox** in the options of Windows, macOS or Linux and load the file from your project's folder:

```gml
if (tiled_changed(map, 1)) {
    tiled_free(map);
    map = tiled_load(file);
}
```

Save in Tiled, and the running game shows it.

## Good to know

- **Speed:** each layer is cut into blocks of 32 x 32 tiles, kept on the graphics card. Animated tiles are drawn apart, so that nothing else is built again.
- **Zstandard** is unpacked in GML, which is slow for very large maps. CSV, zlib or gzip load faster.
- **Parallax** follows Tiled's rules: a layer moves by its factor, measured from the map's *Parallax Origin* to the middle of the camera. Groups multiply.
- **Blend modes:** normal, add, multiply, screen and exclusion are drawn; GameMaker has no way to do the others without reading the screen, so they are drawn as normal. *Add* on a half see-through layer comes out brighter than in Tiled where the colours run over.
- **Text objects** are written in the font that is set (`draw_set_font` before `tiled_draw`). Size, colour, wrapping and alignment come from Tiled.
- **Not used:** Tiled's terrain sets (they only help while you draw in the editor). GameMaker can't load pictures in the SVG format.
