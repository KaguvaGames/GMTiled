# GMTiled

Maps made with the free editor [Tiled](https://www.mapeditor.org), loaded while your GameMaker game runs. Draw them in Tiled, save, and the game shows them: no rooms to convert, no tilesets to set up twice. Every function starts with `tiled_`.

![The demo: a village made in Tiled](docs/picture.png)

- **Reads Tiled's files as they are:** `.tmx` and `.tmj` maps, `.tsx` and `.tsj` tilesets, templates, `.world` files. Tile data as XML, CSV or Base64, with gzip, zlib or Zstandard.
- **Every kind of map:** orthogonal, isometric, staggered, hexagonal and oblique, of a fixed size or infinite, with all flips and turns, tiles of any size, animated tiles, and tilesets made of single pictures.
- **Every kind of layer:** tiles, objects, pictures and groups, with offset, tint, opacity, parallax and blend modes.
- **Fast:** layers lie on the graphics card in blocks. A map of 18000 tiles is drawn in 4 steps.
- **Objects become instances** of your GameMaker objects, with the properties you gave them in Tiled as variables, before their Create event runs.
- **Solid:** a mover for games seen from above or from the side, with slopes, half blocks and ledges to jump through, from the shapes in Tiled's Tile Collision Editor. Also rays, circles, points.
- **Change tiles while playing**, stream many maps as one world, draw characters between the trees, and see a map change in the running game as soon as you save it.

It is all GML and one small shader: nothing to build for each platform.

```gml
// Create
map = tiled_load("maps/village.tmx");
tiled_spawn(map, { objects: { "Coin": obj_coin } });
walls = new TiledCollider(map);

// Step
var r = walls.move(x - 5, y - 6, 10, 6, dx, dy);
x = r.x + 5;
y = r.y + 6;

// Draw
tiled_draw(map);

// Clean Up
tiled_free(map);
```

**Start here:** [from Tiled to GameMaker](docs/GUIDE.md). All functions: [docs/API.md](docs/API.md).

## The demo

Open `source/GMTiled_gml/GMTiled.yyp` and run it: a village, an isometric garden and a hexagonal island. Walk with the arrow keys, W A S D, a gamepad or a finger, and collect the coins. The buttons at the top change the map and show the solid shapes.

## Tested

The self-test compares 42 pictures with what Tiled's own renderer (`tmxrasterizer` 1.12.2) draws from the same files, dot by dot, and checks loading, properties, objects, collision, changing tiles, worlds, streaming, damaged files and instances.

| Platform | Passed | Failed | |
|---|---|---|---|
| Windows 11 | 861 | 0 |  |
| macOS (Apple silicon) | 861 | 0 |  |
| Linux (Ubuntu, virtual machine) | 861 | 0 |  |
| HTML5 (Edge, drawing in software) | 858 | 0 | fewer checks: a browser can't list the game's files |
| iOS (simulator) | 861 | 0 |  |
| Android (emulator) | 861 | 0 |  |
| iPhone 13 (real phone) | 861 | 0 | demo started and kept running |
| Pixel 9 (real phone, Android 17) | 861 | 0 | demo started and kept running |

Colours differ from Tiled's by at most 2 of 255. Two kinds of pictures may differ in a few dots at edges, because each program rounds in its own way: tiles that are stretched, and in the browser tiles turned by 60 degrees.

The demo was played on Windows by a small program that presses keys. On both real phones it was started and checked to keep running; nobody touched it.

**Never tried:** other phones and tablets, gamepads, touch by a person, a person playing the demo, YYC builds, Firefox and Safari, large maps made by other people, Tiled versions before 1.10.

## How it compares

Checked on 20 December 2026.

- **GameMaker itself:** the IDE can't open Tiled maps, and YoYo Games publishes no extension for them.
- **Tiled's own GameMaker export** (*File > Export As*, formats `yy` and `gmx`) writes a room file into your project. GameMaker then draws it with its own layers. The sprites, tilesets and objects must already exist in the project under the same names, tiles that don't fit the grid become single sprites, you export again after every change, and it can't load a map while the game runs. If your game has a few fixed orthogonal maps, that may be all you need.
- **GMTiled by lazyeye** (itch.io): an older tool with the same name, not related to this one. It turns one map in JSON into a room for GameMaker versions before 2.3, tile layers only.
- **GMTiled2** (GameMaker Marketplace): reads maps at runtime and creates GameMaker layers from them. We couldn't read its page in full, so we don't compare features.

## Support

GMTiled is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

Free for any purpose, also in games you sell, with one line in the credits: "Uses GMTiled by Kaguva Games". See [LICENSE](LICENSE).

GMTiled isn't made or endorsed by Thorbjørn Lindeijer or the other makers of Tiled, or by YoYo Games. Tiled is a program of its own. No part of it is in here: see [LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt).
