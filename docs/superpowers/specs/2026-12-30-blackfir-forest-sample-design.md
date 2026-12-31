# Blackfir Forest sample: design

2026-12-30. Status: approved by the developer. Look and strengths come from mission 2 in [world-map.md](../../design/world-map.md): trees 5, tree size 5, fog 5, bushes 4, water 4, cloud 4, boulders 2.

## Goal

One finished-looking piece of the game world, to judge the look and measure the speed before nine more biomes are built. The tools made for it are the ones the other biomes will use.

## Where

The forest behind the training course's west door is upgraded in place (`arena/forest/`, 256 x 256 m). The path from the door to the guard post, about 100 m, gets the full detail. Door, guard post, guards, night, saves and tests stay. This is not a new level.

## Parts

| Part | Now | After |
|---|---|---|
| Fir branches | Drawn by a script | Scanned fir twigs (Poly Haven `fir_tree_01`, picture and cut-out mask), several put together on one card |
| Tree kinds | One shape, 11 and 15 m | Giant 25 to 30 m, grown 15 m, young 3 to 6 m, dead without needles |
| Density | 420 trees, even | Dense groups and clearings, close to the path; the number follows from the speed test |
| Undergrowth | Grass cards | Ferns (`fern_02`), young firs, moss, thinner grass under dense trees |
| Forest floor | Drawn pictures | Scanned ground (`forest_ground_04`, `brown_mud_leaves_01`), rock (`mossy_rock`), fallen trunks, stumps, roots |
| Rocks | 130 small blobs | Mossy sets, and boulders of 2 to 8 m made from the same scans with a fine stone picture on top, usable as cover |
| Horizon | The land ends | A ring of far mountains with the Warden, one simple mesh that nobody can reach |
| Sky | One colour | Sky3D: moving clouds by day, stars and moon by night, driven by `NightMood` |

Scans are reduced to game size: about 2,000 triangles for the nearest tree and at most 3,000 for a boulder (the nearest giant fir has 3,600), textures 1k (2k for the ground).

## Trees and physics

| Size | When touched | When shot | When something explodes |
|---|---|---|---|
| Bush, fern, young fir up to 2 m | Bends away and rustles; guards hear it | Bullet passes | Flattened |
| Thin tree, trunk under 15 cm | Solid | After enough hits it breaks and falls | Breaks and falls |
| Big tree | Solid cover | Mark and splinters, as now | Shakes |

- Trees are drawn as thousands of copies. Only a breaking tree becomes its own physics body, falls, and is then put to rest. At most four fall at once.
- A fallen tree is saved in the checkpoint and is a loud noise for guards.
- Godot's own physics is used. The game has no explosives yet, so that column waits; the code only offers the function.

## Settings and tools

- `build_forest.gd` is split into land, trees, ground cover and rocks. Biome numbers (0 to 5) are read from `data/world/biomes/blackfir.tres`; the next biome is a new file, not new code.
- Hand-placed things live in their own scene, `arena/forest/forest_by_hand.tscn`, which a rebuild never touches.
- Logic such as placing, tree strength and falling goes into pure rules classes with unit tests.

## Speed

Measured in each step with `arena/forest/measure_forest.tscn` at four fixed places, against the forest as it was before. The 35 to 37 fps of 2026-12-27 came from the older i5-10210U laptop; this work is measured on an i7-13620H (also Intel UHD), so only numbers from one computer may be compared.

- Low must stay at least as fast as the forest is now. It uses fewer trees and a still cloud picture.
- Medium and up may cost more; the numbers are reported with every step.

## Steps, each playable and approved on its own

1. **Trees:** new branches, four kinds, density.
2. **Ground:** floor, ferns, trunks, rocks, boulders.
3. **Sky:** Sky3D, clouds, far mountains, night connected. If Sky3D is too slow or does not work in Godot 4.7.2, Simple Sky is tried.
4. **Physics:** bending bushes with noise, breaking thin trees, saving them.

## Not part of this

Other biomes, snow, new missions, walking on the far mountains, water you can swim in, clothing.

## Risks

- **Speed** is the main one: many see-through branch cards are the most expensive thing in a forest.
- **Sky3D** promises Godot 4.3 and up; it has been read, not run. Its star picture needs a credit line.
- **Free disk space** on the development computer was 5.7 GB on 2026-12-30. The scanned tree models (up to 1 GB each) are not downloaded, only their pictures.
