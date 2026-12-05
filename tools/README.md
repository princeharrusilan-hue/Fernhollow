# Asset build scripts

These Python scripts assemble maps, character sheets, portraits, props and UI boxes from [Sunnyside World](https://danieldiggle.itch.io/sunnyside) by Daniel Diggle. The game already includes their output in `assets/generated/`. Run them only if you want to edit a map or rebuild the art.

## Rebuild the farm and town

With Python 3 and Pillow installed, run `python tools/build_maps.py farm town` from the
project folder. The project already contains the atlases and props used by these maps.
The script regenerates the map images and logic JSON, then saves overview and
collision previews in `tools/.cache/`. For the town, edit `town_streets.py` to change the
cobblestone network and `town_terraces.py` to change plateau contours, cliff height and
stair access. The build checks reachability and exports the Map tab overview from the same
layout as the playable scene. The town's east bank and the farm orchard share the red-capped
stone tower from the upper-right corner of Sunnyside World's example room. Its tile layers
and arched entrance are in `build_props.py`. The nine sail frames also drive each mill's
ground shadow.

Tobin's cottage and the blacksmith's street front are assembled in
`town_frontages.py` from the project's Sunnyside gables. The house placements, forge
fire, chimney smoke and outdoor workstations are in `build_maps.py`.

## Setup for rebuilding art from the source pack

1. Install Python 3 and run `python -m pip install pillow`.
2. Set the following environment variables to the paths on your computer.

   ```
   SUNNYSIDE_PACK = path to Sunnyside_World_ASSET_PACK_V2.1   (the unzipped pack)
   SUNNYSIDE_ASE  = path to sunnyside_world_chatacter_anim_human_v1.0.aseprite
   ```

## Run, from the `tools` folder, in this order

```
python gm_room.py "%SUNNYSIDE_PACK%/Sunnyside_World_Gamemaker" .cache   # reads the pack's example room
python build_chars.py    # character sheets + small portraits from the .aseprite file
python build_props.py    # copies pack art, cuts props/houses, UI boxes, placeholders
python build_extras.py   # cobblestone road tiles, pink blossom trees, lamp post
python build_maps.py     # composes the 7 maps -> assets/generated/maps + data/maps/*.json
```

`build_maps.py` also writes preview pictures of every map to `tools/.cache/`
(`map_town_logic.png` shows collision in red, doors in cyan, exits in blue and NPC spots in orange).

## What each file does

| File | Purpose |
|---|---|
| `build_common.py` | Paths and small helpers |
| `ase.py` | Reads .aseprite files (layers, tags, frames) |
| `gm_parse.py`, `gm_room.py` | Read the GameMaker tileset and example room in the pack |
| `build_chars.py` | Villager outfits/hair colours are in the `CHARS` table at the top |
| `build_props.py` | Which tileset cells become props (`PROPS`) and houses (`HOUSES`) |
| `build_extras.py` | Cobblestone road autotile (`cobble_autotile.png`), blossom trees, lamp post |
| `build_title_art.py` | Rebuild the sunrise valley, fern lettering and wooden menu buttons. The title scene adds the original Sunnyside windmill sails, smoke and animals. |
| `mapkit.py` | Terrain autotiling, forest borders, collision, export |
| `build_maps.py` | One function per map: edit these to change layouts, doors and NPC spots. Decoration helpers (hedges, flower beds, fenced yards, gardens, bridges, lamps, chimney smoke, animals) are at the top. It also checks every spot, door and exit can still be reached on foot. |
| `character_sheet_layout.json` | Row/frame layout of the character sheets |
| `props_layout.json` | Sizes and door positions of the generated buildings |

After rebuilding, open the project in Godot so it re-imports the changed pictures.
