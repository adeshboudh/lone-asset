# Weapon viewmodels

Original work for this project, CC BY 4.0 (see `REUSE.toml`), except the third-party pieces named below and in `../LICENSES.md`.

## `knife/` (not in the loadout now)

"M9 Bayonet knife" by Michael Karel (CC BY 4.0, https://skfb.ly/6BY6P): model and textures kept for when the knife gets a new arms rig. Its viewmodel script and the old M4 arm pack it rode in are deleted; `data/weapons/knife.tres` (numbers) and `MeleeRules` stay.

## `m4a1_ms/` (the rifle the player uses)

`m4a1_ms_viewmodel.glb`: the developer's arms, M4A1 and rig in one armature with the Idle, Reload and Reload_Empty clips, untextured (plain colours in `m4a1_ms_viewmodel.gd`). Built by `tools/blender/ms_viewmodel_export.py`; origin and licence unknown (`../LICENSES.md`).

## `glock_17/` (slot 2)

`glock_17_viewmodel.tscn` on `Files/MS_Glock_17_Animated.glb` (developer-supplied arms, pistol and rig; origin and licence unknown, `../LICENSES.md`). Shared arms build: `common/arms_viewmodel.gd`; sleeve and glove textures: `common/textures/`.

## `rtv/` (imported arsenal, 29 weapons)

First-person arms-and-weapon rigs rebuilt from another game's item files by the RTV sandbox project (`rtv_sandbox/` beside this repo; origin and licence unknown, see `../LICENSES.md`), normalized into this repo's layout by `tools/weapons/import_rtv.py` (re-runnable, regenerates everything below):

- `guns/<id>/`: `viewmodel.glb`, `albedo.png`/`normal.png` (per-part for multi-surface guns), `icon.png`, ported Standard-shader `material.tres` (or `materials/`), and `rtv_<id>_viewmodel.gd` (Muzzle, slide bone/travel/rate/lock, mount bone, per-gun attachment-mount table) on the shared `ArmsViewmodel` build.
- `attachments/<name>/`: `attachment.tres` (`AttachmentDefinition`: subtype, scope/laser flags, reticle sizes, mesh with per-surface materials, PIP/beam data), meshes, ported materials, textures, icon. `common/` holds the shared lens/laser files.
- `shaders/` (all 9 sandbox shaders, backed by `project.godot` shader globals) and `textures/global/`.

Numbers in `data/weapons/rtv_*.tres` blend sandbox stats (damage, fire rate, magazine, measured reload times, slide travel, kick/recoil scaled from the sandbox values) with class defaults; ADS and hip offsets are first guesses. Sounds in `content/audio/weapons/rtv/<id>/` (fire/reload roles renamed) and `content/audio/rtv/` (leftovers).

Wired: procedural slide with slide-lock (`ViewmodelSlideRules` + `Weapon`), ported materials on every gun mesh. Not wired yet: optic/muzzle/laser mounting (data ready: `MOUNT_TABLE`, `AttachmentDefinition`), manual pump/bolt cycling (those guns fire as slow semi), shotgun pellets (single slug for now), inspection/magazine/tail/casing sounds, loadout selection beyond the M1 slots.

## `source/` (not used by the game)

The old M416-based rifle (`build_rifle.py`, `m416_blendswap_cc0.blend` by natholas, CC0, licence text beside it, `rifle_suppressed.blend`). Its `.glb` and `.tscn` are deleted; the files stay for a possible second rifle. `source/` is ignored by Godot through `.gdignore`.
