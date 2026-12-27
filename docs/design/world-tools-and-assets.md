# World building: tools and assets

Researched 2026-12-27 for Godot 4.7.2, from the whole Godot Asset Store list (1,885 assets, filtered by keyword; the likely ones were read), GitHub and Poly Haven. Terrain3D, ProtonScatter and Cosmo Tree Gen are installed and tried in the training course's forest test area (section 7); nothing else here is. The world they serve is described in [game-vision.md](game-vision.md).

## 1. What limits the choice

- **Weak graphics.** The development laptop has Intel UHD graphics. Grass, trees and long views are the main risk.
- **Zero budget.** Free tools and assets only.
- **Guards need a navigation mesh**, so terrain must support baking one.
- **Size limits:** textures up to 2048 px and a 250 MB zip (`tools/ci/check_budgets.sh`).
- **One look.** Realistic, worn and cold. Cartoon or low-poly packs would clash with the guns.

## 2. The four tools the developer suggested

| Tool | Licence | State | Verdict |
|---|---|---|---|
| [Terrain3D](https://store.godotengine.org/asset/tokisangames/terrain3d/) | MIT | v1.1.0, Oct 2026, builds for 4.7; very active | **Use.** Hills, holes, texture painting, grass, and navigation baking. **Only with the lighter settings in section 6**; the defaults are too slow for the laptop |
| [ProtonScatter](https://store.godotengine.org/asset/hungryproton/protonscatter/) | MIT | v4.2.0, July 2026 | **Use for props:** rocks, debris, fence posts, trees along an edge. Terrain3D places the grass |
| [TerraBrush](https://store.godotengine.org/asset/spimort/terrabrush/) | MIT | 0.16.1 beta, Dec 2026; active | **Skip.** Does the same job as Terrain3D, is still beta, and one store review reports it not working in 4.7. Its snow and water tools are nice; look again if Terrain3D fails our test |
| [Starter Kit City Builder](https://store.godotengine.org/asset/kenney/starter-kit-city-builder/) | MIT, models CC0 | March 2026, for 4.6 | **Skip.** It is a small city-building game, not a level tool, and its toy-like models do not match our look |

Use one terrain tool only. Changing later means sculpting again.

## 3. Other tools worth using

| Need | Tool | Licence | State | Verdict |
|---|---|---|---|---|
| Greybox buildings | [CSG Blockout](https://store.godotengine.org/asset/qwqzhanqwq/csg-blockout/) | MIT | Oct 2026 | **Try first.** Draw rooms and cut doors with Godot's own CSG, check jump and door sizes, walk it at once, then freeze to normal meshes. Always freeze: live CSG has caused stutter here before |
| Greybox buildings | [Cyclops Level Builder](https://github.com/blackears/cyclopsLevelBuilder) | MIT | v1.5.4, Dec 2026 | Second choice |
| Greybox buildings | [Hewn](https://store.godotengine.org/asset/haker2377/hewn/) | MIT | Nov 2026, made for 4.7 | Third choice: also cuts doors and windows and edits UVs. Newer, fewer users |
| Pine trees | [Cosmo Tree Gen](https://store.godotengine.org/asset/cosmonaut-frog/cosmo-tree-gen/) | MIT | Nov 2026 | **Test next.** Makes trees in the editor and exports them with levels of detail, collision and wind |
| Getting Poly Haven and ambientCG files | [Assets2Godot](https://store.godotengine.org/asset/ikonnow/assets2godot/) | GPLv2 | Dec 2026 | Handy, but editor only: keep it out of the repository and the export because of its licence. Its BlendKit tab has other licences; use the two CC0 tabs |
| Ground textures | [Terrain3D texture browser](https://store.godotengine.org/asset/yoge/terrain3d-texture-browser/) | MIT | not checked further | Optional: packs textures for Terrain3D |
| Placing props by hand | [Godot Asset Placer](https://store.godotengine.org/asset/levinzonr/godot-asset-placer/) | MIT | Dec 2026 | **Use** once we have many props |
| Breakable wall | [GAMS mesh shatterer](https://store.godotengine.org/asset/demideitydevelopment/gams-godot-advanced-mesh-shatterer/) | MIT | Dec 2026 | **Test.** Has a concrete wall preset. For a few chosen walls only. The hole itself should be our own prepared mesh, so it can be saved |
| Roads | [Road Generator](https://github.com/TheDuckCow/godot-road-generator) | MIT | v0.9.5, Oct 2026 | Later, only if the base needs long roads |
| Sky and time of day | [Sky3D](https://github.com/TokisanGames/Sky3D) | MIT | v2.1.0, May 2026; notes name 4.3 to 4.6 | Later. A fixed night sky picture is cheaper and enough for one base |
| HQ radio talks | [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) | MIT | v4.3.0, Dec 2026 | **Use** when HQ advice is built; it handles choices |
| Guard animations | [Universal Animation Library](https://store.godotengine.org/asset/quaternius/universal-animation-library/) | CC0 | June 2026 | **Test.** Over 120 humanoid moves with guns, crawling and deaths; can be moved to our guard skeleton |
| Falling bodies | [Auto Ragdoll](https://store.godotengine.org/asset/manik/auto-ragdoll/) | MIT | Sept 2026 | Later: sets up a ragdoll from the guard skeleton |
| Sound through walls | [Nexus Resonance](https://store.godotengine.org/asset/movec/nexus-resonance/) (Steam Audio) | MIT | v1.2.0, Dec 2026 | Later, worth a test: hearing guards behind walls is important for stealth. Cost on the laptop unknown |
| Radio subtitles | [Subtitles Importer](https://store.godotengine.org/asset/rubonnek/subtitles-importer/) | MIT | Aug 2026 | Only if HQ gets recorded voices |
| Seeing what guards think | [Debug Draw 3D](https://github.com/DmitriySalnikov/godot_debug_draw_3d) | MIT | v1.7.3, Apr 2026 | Optional; the project already has debug views |

**Not needed:** LimboAI and Beehave (guards already have a tested brain), Cogito (a whole player template; we have ours), Godot Voxel (fully diggable ground is slow and not part of the design), Godot Steam Audio (archived).

## 4. Assets

### Main source: [Poly Haven](https://polyhaven.com/) (CC0)

Free for any use without credit; we record it anyway. We already use its textures. Triangle counts below cover everything in the file, which is often a set of several pieces.

| For | Assets | Triangles | Note |
|---|---|---|---|
| Fence and gate | `modular_chainlink_fence`, `large_iron_gate` | 89k, 38k | We already have a chain-link pack with unknown terms; this could replace it |
| Buildings | `modular_factory_facade`, `modular_fire_escape` | 175k, 11k | Facade is a set; use pieces |
| Pipes and ducts | `modular_industrial_pipes_01`, `modular_airduct_rectangular_01`, `modular_electric_cables` | 12k, 45k, 42k | Routes and cover |
| Power | `modular_electricity_poles`, `power_box_01`, `utility_box_01`, `utility_box_02`, `portable_generator` | 201k, 21k, 4k, 6k, 26k | Generator and power objective |
| Lights | `security_light`, `industrial_wall_lamp`, `hanging_industrial_lamp`, `flood_lights` | 5k, 4k, 10k, 77k | Reduce the flood lights |
| Cameras | `security_camera_01`, `security_camera_02` | 14k, 12k | Needed for "more cameras" on a second raid |
| Cover | `concrete_road_barrier_02`, `barrel_03`, `wooden_crate_01`, `wooden_crate_02` | 43k, 1k, 7k, 5k | Reduce the barrier |
| Small props | `ammo_box`, `metal_jerrycan_green`, `metal_office_desk`, `covered_car` | 4k, 10k, 7k, 13k | |
| Rocks | `rock_moss_set_01`, `rock_moss_set_02`, `rock_face_01` | 63k, 58k, 20k | |
| Bushes | `shrub_03`, `fern_02` | 17k, 6k | |
| Ground | `forest_ground_04`, `gravel_floor_02`, `brown_mud_leaves_01`, `snow_02`, `rock_face_03`, `asphalt_02` | textures | 1k or 2k, for Terrain3D |
| Walls | `concrete_wall_007` (in use), `cracked_concrete_wall`, `corrugated_iron_02`, `rusty_painted_metal` | textures | |
| Sky | `qwantani_night_puresky`, `qwantani_moonrise_puresky`, `kloofendal_overcast_puresky` | sky pictures | Night, moonrise, grey day |

**Do not use its trees directly.** `fir_tree_01` has 7.9 million triangles and `pine_tree_01` 17.4 million; even `grass_medium_01` has 1.6 million. They would stop the laptop.

### The gap: pine trees

A forest needs trees of about 2,000 triangles near the player, and a few flat pictures far away. Ways to get them:

1. **Cosmo Tree Gen (try first):** makes them in the editor with levels of detail. We must check that its pines look realistic enough.
2. **Blender:** a simple trunk with branch cards, using branch pictures rendered from the Poly Haven fir.

### Other sources

- [ambientCG](https://ambientcg.com/) (CC0): more ground, concrete and metal textures.
- [Military ammunition crate](https://store.godotengine.org/asset/marquiz04/military-amunition-crate/) (MIT, about 3,500 triangles, 1k textures): fits as it is.
- [Kamikaze Drones starter pack](https://store.godotengine.org/asset/alstrainfinite/kamikaze-drones/) (Free Asset License): only if drones enter the design.
- [Assault music sample pack](https://store.godotengine.org/asset/luca-baradel/assault-free-modern-warfare-sample-pack/) and [Ovani sound starter pack](https://store.godotengine.org/asset/ovani-sound/sound-fx-starter-pack-vol/): custom royalty-free licences. Our repository is public, so check that they allow the files to be shared there before adding them.
- [Real Foley SFX](https://store.godotengine.org/asset/dailysounds/real-foley-sfx/) (CC BY 4.0, credit needed): 20 recorded sounds with gun handling and shell casings.
- [Lattice electricity pylon](https://store.godotengine.org/asset/smalltown2kt/electricity-pylon/) (BSD 3-clause): for the skyline; look not checked.
- [Visibility ranges demo](https://store.godotengine.org/asset/godot-foundation/visibility-ranges-hlod-demo/) (MIT): example of hiding and swapping far objects, which our forest needs.
- **The store has almost no realistic military or industrial models.** Poly Haven stays the main source.
- **Skip:** Kenney, EmaceArt, Quaternius nature packs and other cartoon or low-poly packs, which do not match our look.

## 5. How to bring them in

1. **Greybox first.** No terrain or art until the base is fun to walk through.
2. **Test tools outside the game.** Done for Terrain3D and ProtonScatter (section 6). Next: Cosmo Tree Gen with levels of detail.
3. **Set the speed target.** The developer chooses the weakest computer the game must run well on. The first idea, 60 frames per second at 1920x1080 on the laptop, was not reached in the test.
4. **Add only what passed**, one tool per commit, with a fixed version in `addons/` and its licence in `REUSE.toml`.
5. **Every asset:** reduce to game size, 1k or 2k textures, simple collision, then a line in `content/LICENSES.md`.
6. **Run the in-game benchmark** after each large addition.

Terrain3D is a compiled library. The Windows and Linux files must both be in the export, and the 250 MB limit must still hold.

## 6. Test results on the laptop (2026-12-27)

Separate empty project, Godot 4.7.2, Intel UHD Graphics (CML GT2), Forward+, 1920x1080, render scale 0.75, on mains power. A 256 × 256 m hill with 40,000 grass cards, 200 test pines of about 2,000 triangles, 150 rocks and one guard. The camera turned on the spot for 4 seconds per step. There were no buildings, gun, HUD or guard AI, so the real game will be slower.

**Both tools work.** ProtonScatter placed all 350 objects on the ground. The navigation mesh for 100 × 100 m baked in 0.2 s, and a guard walked about 90 m over the hill at run speed without falling through.

**Speed.** The laptop itself was much slower in run 2 (other programs were open), so compare only inside one run.

| Step | Run 1, default terrain | Run 2, lighter terrain |
|---|---|---|
| Plain hill mesh, for comparison | 81 fps (10.8 ms) | 51 fps (19.7 ms) |
| Terrain3D | 38 fps (23.5 ms) | 49 fps (20.3 ms) |
| + 40,000 grass | 41 fps | 48 fps |
| + 200 pines, 150 rocks | 28 fps | 31 fps |
| pines without shadows | | 38 fps |
| no sun shadows at all | 38 fps | 43 fps |

What it means:

- **Terrain3D's defaults cost about twice as much as a plain hill. With lighter settings it costs about the same.** Settings: `cast_shadows` off, `mesh_size` 16, `mesh_lods` 5, and the lightweight shader from its `extras` folder. That shader has no texture rotation or detiling.
- **Grass was cheap** at a 35 m range, but the test used plain cards. Real grass with cut-out pictures will cost more.
- **Trees and their shadows are the real cost.** Far trees must become flat pictures and cast no shadow.
- **The full scene did not reach 60 fps.** For context, the game's own benchmark on this laptop gave 69 fps in November at about half the pixels, without a landscape.

Ways to get there: swap far trees for pictures, sun shadows only near the player (or a night scene with few shadows), dense forest only at the edge, fog and hills to hide distance, and a lower render scale for weak computers.

## 7. Forest test in the training course (2026-12-27)

`arena/forest/`: 420 firs, 45,000 grass cards, 130 rocks, on the same laptop at render scale 0.75, medium quality. Guards were switched off and other programs were open, so compare only inside one run. The last build ran in a half-width window (960x1054):

| Place | Speed |
|---|---|
| Training course, forest door shut | 46 fps |
| On the path | 35 fps |
| Three other places in the forest | 35 to 37 fps |

An earlier build at 1920x1054 gave 27 fps in the course and 22 to 24 fps in the forest. So the forest costs about a fifth to a quarter more than the training course, which is itself below 60 fps on this laptop.

- **Cosmo Tree Gen works for firs.** It has no fir preset, so the shape is set in `build_forest.gd` with a branch picture drawn by `forest_textures.gd`. A fir is about 1,900 triangles near, 780 from 26 m and 2 from 60 m.
- **Terrain3D 1.1.0 trap:** setting `data_directory` on the node that made the land crashes Godot. The builder writes the folder into the saved scene instead.
- **Looks:** the drawn ground pictures are plain. Poly Haven ground photos are the next improvement.
