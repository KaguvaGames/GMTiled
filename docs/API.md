# GMTiled API

Written by `tools/make_api_docs.py` from the comments in the scripts; edit those, not this file.

Parameters in [brackets] can be left out.

## Maps, layers, objects and tiles

Script `GMTiled`.

### tiled_error

`tiled_error()`

What went wrong last, or "" when nothing did. `tiled_load` empties it at its start.

Returns `String`

### tiled_load

`tiled_load(file, [options])`

Loads a map (.tmx, or .tmj/.json) with its tilesets, templates and pictures. Tilesets (.tsx, .tsj), templates (.tx, .tj) and pictures are looked for relative to the file that names them, as Tiled saves them. Nothing is drawn or created yet.

- `file` (String) an included file, such as "maps/village.tmx"
- `[options]` (Struct) `images`: a struct { "tiles.png": spr_tiles } or a function(path) that returns a sprite of your project (or undefined), to use sprites instead of picture files. `unzstd`: a function(buffer, size) that returns an unpacked buffer, to use a faster Zstandard than the one in here.

Returns `Struct.TiledMap` the map, or undefined: `tiled_error` says why

### tiled_load_text

`tiled_load_text(text, folder, [options])`

The same from text that you already have, for example from a server.

- `text` (String) what a .tmx or .tmj file holds
- `folder` (String) where its tilesets and pictures are, with a slash at the end, or ""
- `[options]` (Struct) as in `tiled_load`

Returns `Struct.TiledMap` the map, or undefined

### tiled_free

`tiled_free(map)`

Frees a map: its vertex buffers, and its pictures when no other map uses them. Instances and layers that `tiled_place` made go too. The struct can't be used afterwards.

- `map` (Struct.TiledMap)

### struct TiledMap

`TiledMap()`

A map that `tiled_load` made. Read its fields, and change them through the functions.

| Field | Starts as | |
|---|---|---|
| `file` | `""` | where it was loaded from |
| `folder` | `""` |  |
| `class_name` | `""` | its class in Tiled |
| `orientation` | `"orthogonal"` | or "isometric", "staggered", "hexagonal", "oblique" |
| `width` | `0` | in tiles, as Tiled saved it |
| `height` | `0` |  |
| `tile_width` | `0` | of the grid, in pixels |
| `tile_height` | `0` |  |
| `infinite` | `false` | true: tiles may lie anywhere, also at negative places |
| `pixel_x` | `0` | the rectangle the tiles are in, in pixels. An infinite map starts where its tiles start |
| `pixel_y` | `0` |  |
| `pixel_width` | `0` |  |
| `pixel_height` | `0` |  |
| `background` | `c_black` | its background colour, and how much of it is seen: 0 when none is set |
| `background_alpha` | `0` |  |
| `draw_background` | `true` | whether `tiled_draw` fills the view with it |
| `parallax_x` | `0` | the point where all layers lie as if there was no parallax |
| `parallax_y` | `0` |  |
| `time` | `undefined` | milliseconds for the animated tiles. undefined: the game's clock |
| `properties` | `{}` | its custom properties |
| `layers` | `[]` | all layers from back to front, also those in groups (see `parent`) |
| `tilesets` | `[]` |  |
| `objects` | `[]` | all objects of all layers |
| `freed` | `false` |  |

### struct TiledLayer

`TiledLayer()`

A layer of a map. `kind` says what it holds.

| Field | Starts as | |
|---|---|---|
| `map` | `undefined` | the map it belongs to |
| `parent` | `undefined` | the group it is in, or undefined |
| `layer_id` | `0` | its number in Tiled |
| `name` | `""` |  |
| `class_name` | `""` |  |
| `kind` | `"tiles"` | or "objects", "image", "group" |
| `shown` | `true` | hidden layers can be collided with, but aren't drawn |
| `opacity` | `1` |  |
| `offset_x` | `0` |  |
| `offset_y` | `0` |  |
| `parallax_x` | `1` |  |
| `parallax_y` | `1` |  |
| `tint` | `c_white` |  |
| `blend` | `"normal"` | "add", "multiply", "screen" and "exclusion" are drawn, others as "normal" |
| `properties` | `{}` |  |
| `objects` | `[]` | of an object layer, in the order in which they are drawn |
| `image` | `undefined` | of an image layer |
| `repeat_x` | `false` |  |
| `repeat_y` | `false` |  |

### struct TiledObject

`TiledObject()`

An object of an object layer.

| Field | Starts as | |
|---|---|---|
| `map` | `undefined` |  |
| `layer` | `undefined` | the layer it is in |
| `object_id` | `0` | its number in Tiled |
| `name` | `""` |  |
| `class_name` | `""` |  |
| `shape` | `"rectangle"` | or "point", "ellipse", "capsule", "polygon", "polyline", "tile", "text" |
| `x` | `0` | where it is on the map in pixels, layer offset not counted |
| `y` | `0` |  |
| `width` | `0` |  |
| `height` | `0` |  |
| `angle` | `0` | in degrees, clockwise as in Tiled. GameMaker's image_angle is the negative |
| `opacity` | `1` |  |
| `shown` | `true` |  |
| `gid` | `0` | of a tile object: its tile, for `tiled_tile_info` |
| `points` | `[]` | its outline: [x, y, x, y, ...] on the map, turned already. A point has none |
| `text` | `undefined` | of a text object: { text, size, colour, alpha, wrap, halign, valign, font, bold, italic } |
| `template` | `""` | the template it was made from |
| `properties` | `{}` | with those of its template and tile |
| `instance` | `noone` | the instance `tiled_spawn` made for it. The map doesn't draw it any more then |

### tiled_layer

`tiled_layer(map, which)`

Finds a layer.

- `map` (Struct.TiledMap)
- `which` (String|Real|Struct.TiledLayer) its name, its name with its groups ("Cave/Walls"), or its number in Tiled

Returns `Struct.TiledLayer` or undefined

### tiled_object

`tiled_object(map, which)`

Finds an object: the first one with this name, or the one with this number in Tiled.

- `map` (Struct.TiledMap)
- `which` (String|Real)

Returns `Struct.TiledObject` or undefined

### tiled_objects

`tiled_objects(map, [class_name], [which])`

All objects of a class, or of a layer, or both.

- `map` (Struct.TiledMap)
- `[class_name]` (String) undefined or "": every class
- `[which]` (String|Real|Struct.TiledLayer) a layer. undefined: every layer. A group: all layers in it

Returns `Array<Struct.TiledObject>`

### tiled_object_at

`tiled_object_at(map, x, y, [class_name])`

The topmost object whose shape holds a point of the map. Layer offsets count, parallax doesn't.

- `map` (Struct.TiledMap)
- `x` (Real)
- `y` (Real)
- `[class_name]` (String) only objects of this class

Returns `Struct.TiledObject` or undefined

### tiled_object_holds

`tiled_object_holds(object, x, y)`

Whether a point lies in an object's shape. Points and open lines hold nothing. Layer offsets don't count.

- `object` (Struct.TiledObject)
- `x` (Real)
- `y` (Real)

Returns `Bool`

### tiled_property

`tiled_property(thing, name, [normal])`

A custom property. Numbers, booleans and text come as such, a colour as a GameMaker colour, a file as its path, an object as its TiledObject, a class as a struct and a list as an array.

- `thing` (Struct) a map, layer, object, tileset, or what `tiled_tile_info` gives
- `name` (String)
- `[normal]` (Any) what comes back when it isn't there. Without it: undefined

Returns `Any`

### tiled_tile_info

`tiled_tile_info(map, gid)`

What is known about a tile number, with or without flips: { tileset, tile_id, gid, width, height, class_name, properties, shapes, animated }. `shapes` are its collision shapes as TiledObjects, measured from its top left corner.

- `map` (Struct.TiledMap)
- `gid` (Real) as from `tiled_tile_get`

Returns `Struct` or undefined for an empty cell or a number that no tileset has

### tiled_tile_flips

`tiled_tile_flips(gid)`

How a tile lies: { flip_x, flip_y, diagonal, turn_120 }. The diagonal swap comes first, then the flips. On hexagonal maps `diagonal` is a turn of 60 degrees and `turn_120` one of 120.

- `gid` (Real)

Returns `Struct`

### tiled_gid

`tiled_gid(map, tileset_name, tile_id, [flip_x], [flip_y], [diagonal])`

Makes a tile number for `tiled_tile_set`.

- `map` (Struct.TiledMap)
- `tileset_name` (String|Real) its name, or its place in `map.tilesets`
- `tile_id` (Real) the tile's number in the tileset, as Tiled shows it
- `[flip_x]` (Bool)
- `[flip_y]` (Bool)
- `[diagonal]` (Bool)

Returns `Real` 0 when there is no such tileset

### tiled_tile_get

`tiled_tile_get(map, which, cell_x, cell_y)`

The tile number in a cell, flips included. 0: empty.

- `map` (Struct.TiledMap)
- `which` (String|Real|Struct.TiledLayer) the layer
- `cell_x` (Real) whole numbers
- `cell_y` (Real)

Returns `Real`

### tiled_tile_set

`tiled_tile_set(map, which, cell_x, cell_y, gid)`

Puts a tile into a cell, also outside the map's size. Only the tiles around it are built again.

- `map` (Struct.TiledMap)
- `which` (String|Real|Struct.TiledLayer) the layer
- `cell_x` (Real) whole numbers
- `cell_y` (Real)
- `gid` (Real) 0 empties the cell. See `tiled_gid`

Returns `Bool` false when there is no such tile layer

### tiled_tile_at

`tiled_tile_at(map, which, x, y)`

The tile number at a point of the map in pixels. The layer's offset counts, parallax doesn't.

- `map` (Struct.TiledMap)
- `which` (String|Real|Struct.TiledLayer) the layer
- `x` (Real)
- `y` (Real)

Returns `Real` 0: empty

### tiled_to_cell

`tiled_to_cell(map, x, y, [which])`

The cell at a point in pixels, for every kind of map.

- `map` (Struct.TiledMap)
- `x` (Real)
- `y` (Real)
- `[which]` (String|Real|Struct.TiledLayer) counts this layer's offset

Returns `Struct` { x, y } in whole numbers, also outside the map

### tiled_to_pixel

`tiled_to_pixel(map, cell_x, cell_y, [which])`

The middle of a cell in pixels.

- `map` (Struct.TiledMap)
- `cell_x` (Real)
- `cell_y` (Real)
- `[which]` (String|Real|Struct.TiledLayer) counts this layer's offset

Returns `Struct` { x, y }

## Drawing

Script `GMTiled_draw`.

### tiled_ready

`tiled_ready(map)`

Whether all pictures of a map have arrived. In browsers they come some time after `tiled_load`, and the map is drawn once they are there; everywhere else this is true at once. A picture that can't be read counts as arrived.

- `map` (Struct.TiledMap)

Returns `Bool`

### tiled_object_changed

`tiled_object_changed(object)`

Call it after changing `x`, `y`, `shown`, `opacity`, `gid` or the like of an object that the map draws. Objects that move all the time are better instances: see `tiled_spawn`.

- `object` (Struct.TiledObject)
- `[x]` (Real) a new place
- `[y]` (Real)

### tiled_draw

`tiled_draw(map, [x], [y])`

Draws a map in a Draw event: its background colour and its layers from back to front, only what the camera sees. Objects are drawn when they have a tile or are text, and no instance was made for them.

- `map` (Struct.TiledMap)
- `[x]` (Real) where the map's corner (0, 0) lies in the room
- `[y]` (Real)

Returns `Real` how many drawing steps (vertex buffers) it took

### tiled_draw_layer

`tiled_draw_layer(map, which, [x], [y])`

Draws one layer, or a group with all its layers, even if it is hidden in Tiled (the layers in a group keep their own setting). So your own drawing can go between the layers.

- `map` (Struct.TiledMap)
- `which` (String|Real|Struct.TiledLayer)
- `[x]` (Real)
- `[y]` (Real)

Returns `Real` how many drawing steps it took

### tiled_draw_sorted

`tiled_draw_sorted(map, which, things, [draw], [x], [y])`

Draws a tile layer with characters in between, so that they walk behind and in front of its trees and walls: each is drawn after the row of tiles it stands in (on isometric maps the line of tiles from left to right). Costs a drawing step per visible row.

- `map` (Struct.TiledMap)
- `which` (String|Real|Struct.TiledLayer) the tile layer with what stands upright
- `things` (Array) instances or structs with `x` and `y`: where their feet are. Switch off `visible` of the instances
- `[draw]` (Function) a function(thing) that draws one. Without it: `draw_self`
- `[x]` (Real)
- `[y]` (Real)

Returns `Real` how many drawing steps it took, the characters not counted

### tiled_draw_background

`tiled_draw_background(map, [x], [y])`

Fills the view with the map's background colour. `tiled_draw` does it by itself.

- `map` (Struct.TiledMap)
- `[x]` (Real)
- `[y]` (Real)

### tiled_draw_shapes

`tiled_draw_shapes(map, [which], [x], [y])`

Draws the outlines of objects in the current colour, to look at what a map holds while you build the game.

- `map` (Struct.TiledMap)
- `[which]` (String|Real|Struct.TiledLayer) a layer. undefined: all
- `[x]` (Real)
- `[y]` (Real)

## GameMaker layers and instances

Script `GMTiled_place`.

### tiled_place

`tiled_place(map, [options])`

Puts a map into the current room: a GameMaker layer for each of its layers, which draws it, and instances for its objects (see `tiled_spawn`) on the layer of their object layer. Without this function you call `tiled_draw` yourself.

- `map` (Struct.TiledMap)
- `[options]` (Struct) `x`, `y`: where the map goes in the room. `depth`: of its backmost layer, 90 if not given. `step`: how much nearer each layer is than the one before, 1 if not given. `spawn`: false makes no instances. The options of `tiled_spawn` too

Returns `Array<Id.Instance>` the instances that were made for objects

### tiled_place_layer

`tiled_place_layer(map, which)`

The GameMaker layer that `tiled_place` made for a layer of the map: to create your own instances on it, for example.

- `map` (Struct.TiledMap)
- `which` (String|Real|Struct.TiledLayer)

Returns `Id.Layer` -1 when there is none

### tiled_spawn

`tiled_spawn(map, [options])`

Creates an instance for each object of the map that has a GameMaker object: the one `objects` names for its class or its name, or else the one that is called like its class. The instance's variables are set from the object's properties before its Create event runs, and `tiled` holds the TiledObject. Its place, angle and flips are those of the object, whatever the sprite's origin is, and it is scaled to the object's size. Properties that name another object hold its instance (noone when it has none) once all are made: a method `on_tiled_ready` of the instance is called then.

- `map` (Struct.TiledMap)
- `[options]` (Struct) `objects`: { "Coin": obj_coin, ... }, or a function(object) that returns a GameMaker object, or undefined for none. `same_name`: false switches the second way off. `scale`: false keeps the size of the sprites. `x`, `y`: where the map lies. `layer`: the GameMaker layer (or its name) to create them on; else the ones of `tiled_place`, or a new one at `depth`

Returns `Array<Id.Instance>`

## What is solid

Script `GMTiled_solid`.

### struct TiledCollider

`new TiledCollider(map, options = {})`

What is solid on a map. Tiles are looked up when they are needed, so `tiled_tile_set` counts at once.  Solid are:
- tiles with collision shapes (Tiled's Tile Collision Editor): just the shapes;
- tiles, tile layers, objects and object layers with the custom property `solid` switched on. A tile without shapes fills its cell;
- everything on the layers named in `layers`. The property `solid` switched off makes a tile or an object not solid. With `one_way` switched on, a tile or object only holds what comes from above. Layer offsets count, parallax doesn't.

- `map` (Struct.TiledMap)
- `[options]` (Struct) `layers`: an array of layer names; only these are looked at then. `property`, `one_way`: other names for the two properties

| Field | Starts as | |
|---|---|---|
| `map` | `map` |  |
| `layers` | `options[$ "layers"]` |  |
| `property` | `options[$ "property"] ?? "solid"` |  |
| `one_way` | `options[$ "one_way"] ?? "one_way"` |  |

### TiledCollider.refresh

`refresh()`

Call it after objects of the map were changed.

### TiledCollider.point

`point(x, y)`

What is solid at a point: { layer, cell_x, cell_y, gid, object }, or undefined.

### TiledCollider.rectangle

`rectangle(x, y, width, height)`

What solid thing a rectangle overlaps, or undefined. Lying against it doesn't count.

### TiledCollider.circle

`circle(x, y, radius)`

What solid thing a circle overlaps, or undefined.

### TiledCollider.ray

`ray(x1, y1, x2, y2)`

The first solid thing on a line: { x, y, distance, normal_x, normal_y, what }, or undefined. A line that starts inside something hits it at once.

### TiledCollider.move

`move(x, y, width, height, move_x, move_y, [stick])`

Moves a box through the map and stops or slides it along what is solid, however fast it is.

- `x` (Real) its left edge
- `y` (Real) its top edge
- `width` (Real)
- `height` (Real)
- `move_x` (Real) how far it wants to go
- `move_y` (Real)
- `[stick]` (Real) undefined: seen from above, the box slides along every wall. A number: seen from the side; floors and slopes carry the box without letting it slide down, and it follows a floor that goes down by up to this many pixels. Give a few pixels while it stands on the floor, and 0 in the air

Returns `Struct` { x, y, on_floor, on_ceiling, on_wall, normal_x, normal_y, what }: the new place, what was touched and the direction in which that pushes

## Worlds of many maps

Script `GMTiled_world`.

### tiled_world_load

`tiled_world_load(file, [options])`

Loads a .world file: which maps there are and where they lie. The maps themselves are loaded by `tiled_world_update`.

- `file` (String)
- `[options]` (Struct) as in `tiled_load`, used for its maps. `files`: an array with file names to compare with the world's patterns, needed in browsers, where a game can't list files

Returns `Struct` { file, maps, properties, options }, or undefined. Each of `maps` is { file, x, y, width, height, map }

### tiled_world_update

`tiled_world_update(world, x, y, width, height, [margin])`

Loads the maps that touch a rectangle (the camera's, say) and frees those that are far from it. Call it every step or now and then: at most one map is loaded per call, the nearest first.

- `world` (Struct)
- `x` (Real)
- `y` (Real)
- `width` (Real)
- `height` (Real)
- `[margin]` (Real) how much further around to load, in pixels. Maps are freed at twice that distance

Returns `Struct` the entry of `world.maps` that was loaded in this call, or undefined. Use it to spawn its objects

### tiled_world_draw

`tiled_world_draw(world)`

Draws the maps of a world that are loaded, each at its place.

- `world` (Struct)

### tiled_world_free

`tiled_world_free(world)`

Frees all maps of a world.

- `world` (Struct)

### tiled_changed

`tiled_changed(map, [seconds])`

For development: whether the map's file was saved again since it was loaded. Then free it, load it once more and go on playing. To watch the file in your project's folder, switch on "Disable file system sandbox" and load it with its full path.

- `map` (Struct.TiledMap)
- `[seconds]` (Real) looks at the file only this often. Always false in browsers

Returns `Bool`
