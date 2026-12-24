# Asset credits

| Folder | What | Source | Licence |
| --- | --- | --- | --- |
| `people/` | Character bodies and hair | Universal Base Characters (Standard) by Quaternius, https://quaternius.com | CC0 1.0 |
| `people/animations.glb` | Character animations | Universal Animation Library (Standard) by Quaternius | CC0 1.0 |
| `downtown/` | Building walls, windows, cornices, roofs, streets, crossings, pavement textures, planters, bollards | Downtown City MegaKit (Standard) by Quaternius | CC0 1.0 |
| `weapons/` | Gun models | Asimov Weapon Pack, supplied by Jacob | Not stated in the pack. Check before publishing. |
| `sounds/*.wav` | Punch, coins, weapon handling, muffled shot, keys, lock, door break | "400 Sounds Pack" and "96 Extra SFX", supplied by Jacob | Not stated in the packs. Check before publishing. |
| `city/` | Cars, street lamps, benches and bins | KayKit City Builder Bits 1.0 by Kay Lousberg, https://github.com/KayKit-Game-Assets/KayKit-City-Builder-Bits-1.0 | CC0 1.0 |
| `furniture/` | Beds, sofas, tables, chairs, cabinets, shelves, lamps, rugs, pictures | KayKit Furniture Bits 1.0 by Kay Lousberg, https://github.com/KayKit-Game-Assets/KayKit-Furniture-Bits-1.0 | CC0 1.0 |
| `sounds/*.ogg` | Gunshots, footsteps, hurt, jump, click | Kenney Starter Kit FPS, https://github.com/KenneyNL/Starter-Kit-FPS | CC0 1.0 |
| `sounds/*.ogg` | Engine, crash | Kenney Starter Kit Racing, https://github.com/KenneyNL/Starter-Kit-Racing | CC0 1.0 |
| `sounds/*.ogg` | Smash | Kenney Starter Kit 3D Platformer, https://github.com/KenneyNL/Starter-Kit-3D-Platformer | CC0 1.0 |

The police siren and the burglar alarm are generated in `scripts/core/sfx.gd`.

To keep the repository small, only the pieces the game uses are here, with
textures shrunk to 1024 pixels and normal and roughness maps left out. The
full packs are in the `From Jacob` folder, which is not committed.

- `tools/make_clothes_masks.py` builds the masks that paint clothes onto the bodies.
- `tools/extract_weapons.gd` cuts single guns out of the weapon pack.

## Terrain

`chongqing/height.png` is derived from Mapzen Terrain Tiles hosted on AWS Open Data (Terrarium format), which for this area come from NASA SRTM. Terrain Tiles attribution: Mapzen, with data from the sources listed at https://github.com/tilezen/joerd/blob/master/docs/attribution.md.

## Streets

`chongqing/roads.bin`, `chongqing/roads.png` and `tools/data/chongqing_streets.json.gz` are derived from OpenStreetMap data, taken from the Overture Maps 2026-12-16 release.

© OpenStreetMap contributors, Overture Maps Foundation. https://www.openstreetmap.org/copyright

The data is under the Open Database License (ODbL) 1.0. A database derived from these files and distributed must stay under the ODbL. The game needs this credit in its own credits screen once it has one.

## Buildings

`chongqing/buildings.bin` and `tools/data/chongqing_buildings.json.gz` are building footprints from the Overture Maps 2026-12-16 release. About nine in ten come from the dataset at https://doi.org/10.5281/zenodo.8174931 and the rest from OpenStreetMap (© OpenStreetMap contributors, ODbL 1.0). The licence of the first dataset should be confirmed at its DOI before the game is distributed.
