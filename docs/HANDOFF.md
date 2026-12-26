# For whoever works on this next

## How it is put together

| Where | What |
|---|---|
| `scripts/GMTiled` | maps, layers, objects, tiles, cells and pixels |
| `..._read` | JSON and XML into one form, properties, helpers to read parsed data safely |
| `..._unpack` | Base64, zlib, gzip, Zstandard |
| `..._draw` | pictures, blocks of tiles, animation, layers |
| `..._solid` | `TiledCollider` |
| `..._place` | GameMaker layers and instances |
| `..._world` | .world files |
| `scr_demo`, `obj_app`, `obj_coin` | the demo |
| `scr_tests`, `obj_test_thing` | the self-test |

The project files (.yyp, .yy) are written by `tools/gen_project.py`: run it after adding an included file or a resource. `tools/make_test_maps.py` and `make_demo_maps.py` write maps and pictures, `make_api_docs.py` writes `docs/API.md`. The first one needs Tiled's `tmxrasterizer` for the pictures to compare with.

## Running the self-test

Environment variable `GMTILED_AUTOTEST=1`, the argument `-autotest`, `?autotest=1` in a browser, or an included file `demo_switches.txt` with `autotest=1`. The log ends with `RESULT=PASS` or `RESULT=FAIL`. `-shots` saves pictures of the demo.

- `tools/windows/run_windows.ps1 -Work <folder>` builds a copy with Igor and runs it. `run_task.ps1` does the same as a scheduled task, for a computer reached over SSH.
- `tools/web/run_web.ps1 -Work <folder>` builds for HTML5 and runs it in a hidden Edge.
- `tools/mac/run_mac.sh`, `tools/mac/run_ios_sim.sh`, `tools/linux/run_linux.sh`, `tools/windows/apk.ps1`.
- The speed test: `scripts/scr_bench`, started with `-bench` (`run_windows.ps1 -Bench`). It measures against GameMaker's own tilemap on the tileset `ts_bench` (made from the test tiles by `tools/gen_project.py`) and writes `gmtiled_bench.txt`.

## What was learned

- **Phones need `precision highp float;` in the shader.** Without it a real iPhone 13 works out texture places with 16-bit numbers, and dots on tile edges came from the neighbouring tile (25-52 dots in each hexagon picture). Simulators and computers didn't show it.
- **Browsers drop some struct fields without a word.** `struct[$ "id"] = v` does nothing when the name belongs to a read-only built-in variable (`id`, `object_index`, `bbox_left`, `sprite_width`, `image_number`, ...). `__tiled_keep` stores these under `"_" + name`, `__tiled_get` looks there. `json_parse` has the same trouble with names such as `x` or `layer`: never read parsed data with a dot.
- **`buffer_decompress` can hang for ever in browsers** on damaged data, so browsers use the unpacker in GML.
- JSON's `null` is a pointer on computers and `undefined` in browsers.
- Copying a see-through surface with `surface_copy_part` mixes colours in browsers; switch blending off first.
- `tmxrasterizer` ignores parallax and leaves out the background colour. Those two are checked against numbers.
- At the exact millisecond where a frame of an animation ends, Tiled still shows the old one.
- On hexagonal maps the diagonal flag is a turn of 60 degrees and bit 0x10000000 one of 120.
