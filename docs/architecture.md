<!--
SPDX-FileCopyrightText: 2026 Lone Asset contributors
SPDX-License-Identifier: CC-BY-4.0
-->

# Lone Asset: core architecture and guardrails

This is the short version of `docs/superpowers/specs/2026-12-01-sandbox-character-rehost-design.md` (the rehost spec; binding). Read it first. If a change conflicts with it, change this document in the same pull request and say why, or do not make the change. The pre-rehost M1 design (`docs/design/m1-technical-design.md`) is history: it mandates the player/weapon/audio/inventory systems the rehost retired.

## What the project is

An open-source tactical stealth FPS for **Windows and Linux desktop**, built with **Godot 4.7.2** (typed GDScript, Jolt physics at the default 60 ticks with no frame cap, Forward+ renderer with OpenGL fallback). One person plays and tests it. Zero budget: MIT code, CC BY 4.0 original docs/assets, REUSE-compliant, third-party assets under any licence, each recorded in the ledger (§17.4 of the design doc).

Hard rules about identity and content:

- Never use the name of any existing game in the game, UI or marketing. Assets taken from another game's files are allowed for the developer's own use; record each in the ledger with what is known of its origin. Fan-made 3D art (made by a community artist, inspired by another game, with changes) is allowed when it is recorded in the ledger with its author, source and licence. The public name is **Lone Asset**.
- No browser or WebAssembly target. Desktop only (decided 2026-11-02).
- Every asset needs a licence entry (`content/LICENSES.md`, `REUSE.toml`). CI runs `reuse lint`. Any licence is accepted; record the author, source and terms as far as they are known. The sandbox character stack (scripts, scenes, rigs, audio, materials, shaders, textures, its test suite) is recorded as unknown origin on probation, same as the earlier RTV art: replace before any public release.

## Why the rehost (read this before touching the character stack)

The earlier port approximated the sandbox feel and could never reach it: our class-default hip depth (32 cm) and ADS depth (24 cm) against the sandbox's measured poses (14 cm hip, 12 cm aim), plus our FOV 80 against its 70, render every gun ~2.5x smaller and off-axis. Tuning offsets per gun narrows it but never reaches exact, because the gap is structural: different pose numbers, different FOV, different motion code.

So the rule flipped. Everything character-related comes from `rtv_sandbox/` verbatim at commit `15ffe8c` — Controller/camera chain, all 29 WeaponRigs with motion layers and AnimationTrees, GameData/SlotData, AudioInstance2D + mixer + library, Tab loadout, character materials — then owned in place (autoload, input-map, layer and physics-setting fixes). From lone-asset come only the arena (graybox course + compound art), the guard AI, and props, plus the mission essentials rewired onto the new stack. One brain only: the sandbox character stack is the sole player/weapon/audio authority; no parallel lone-asset player/weapon/audio system survives beside it.

## Design principles

1. **One character brain.** `WeaponRig` / `Controller` / `GameData` are the only player/weapon authority. The six seams (damage in, perception out, noise out, HUD in, saves-new, player damage/death) are thin bridges; guard rules are never rewritten to fit the rig.
2. **Systemic stealth.** Guards react to light, stance, movement, sound and line of sight. No scripted detection. Guard guns keep their stats and guard fire logic; only the player's shooting uses the sandbox raycast.
3. **Data-driven.** Tunable numbers live in `data/**/*.tres` resources and in the sandbox `WeaponData` files, not in code. Changing a value must change behaviour without a code edit.
4. **Logic is separate from nodes.** Rules are pure classes (`*_rules.gd`, `mission_state.gd`, `save_rules.gd`, `benchmark_stats.gd`) with no scene access, so they are unit-tested. Nodes call rules and apply the result. Sandbox motion code is owned verbatim, not re-abstracted.
5. **Fixed budgets.** Perception uses a scheduled ray budget; audio uses the sandbox mixer buses; builds have size and texture limits (`tools/ci/check_budgets.sh`: 2048 px max texture side, 250 MB max zip).
6. **Everything is tested.** New behaviour ships with a unit test (rules) or a scenario test (real nodes on the movement course). Pose/size parity against the sandbox is pinned structurally (`tests/scenarios/test_rehost_parity.gd`); pixel-vs-capture judgment is the developer's playtest, not a metric.
7. **Explainable detection.** Every time a guard detects the player, the cause must be visible from the HUD or audible. An unexplained detection is a bug.

## Layers

```
scripts/           Sandbox character stack: player, rig, data, audio, range (gun list)
weapons/           29 sandbox WeaponRigs (rig scene + stats + audio + materials each; 13 are in the game,
                   the list is `Loadout.GUNS`, the others are left out of the exports)
attachments/       24 sandbox optics/muzzles/lasers
audio/             Sandbox audio tree + Mixer.tres (bus layout owner)
character/         Sandbox sleeve/glove materials
resources/         Sandbox GameData.tres, AudioLibrary.tres, AudioInstance2D.tscn, CameraAttributes.tres
shaders/           9 sandbox shaders + Lighting include
textures/          Sandbox global textures
scenes/            core.tscn (player/camera chain) + loadout_menu.tscn (gun list of the weapon rack) only
arena/             Graybox movement course, compound art, navmesh, bake script
ai/                Guard brain and states, perception, suspicion, navigation routes, profiles
game/core          Game state machine, shared helpers
game/autoload      Global services (below)
game/damage        Health, hit zones, damage rules, player damage/death bridge
game/ai            Guard scene wiring (brain lives in ai/)
game/noise         Noise events and emitters
game/interaction   Interactables: doors, terminals, trigger zones
game/mission       Objective and mission definitions and state
game/targets       Range target dummies (also the 25 m parity backstop)
game/save          Save rules (checkpoint schema) + sandbox checkpoint build/apply
game/settings      Settings rules and panel, quality presets
game/audio         Audio rules and sound bank (bus layout itself is audio/Mixer.tres)
game/benchmark     In-game benchmark
game/debug         Debug console (F1) and debug views
game/ui            Theme, palette, shared UI helpers (screens live in ui-min/)
game/weapons       WeaponDefinition/SlotData-adjacent data classes, attachment + slide rules
ui-min/            Title, pause, death, in-game HUD (`MinHud`; rules in `game/ui/hud/hud_rules.gd`, numbers in `data/ui/hud.tres`)
data/              What the kept systems read: missions, guard profiles, surfaces,
                   damage numbers, interaction, audio bank, UI theme. Weapon/ammo/magazine/
                   inventory .tres retired with their systems (see the cut list)
tests/unit         Pure-logic tests
tests/scenarios    Tests on real scenes, incl. test_rehost_*.gd seam/parity suites
tests/retired      Parked retired-subject tests, excluded from the runner (never silently deleted)
tools/ci           CI scripts (tests, export, budgets)
```

### Autoloads (order matters, see `project.godot`)

| Name | Role |
|---|---|
| Log | Logging |
| Platform | Desktop helpers |
| EventBus | Global signals only, no logic (AI/arena/mission only — see below) |
| Settings | Options, quality presets, render scale, graphics apply |
| Mission | Mission progress, objective signals, summary stats |
| Saves | Checkpoint read/write/apply, save export/import |
| Game | Top-level flow: title, loading, playing, paused, mission end, benchmark. Its `LevelLoader` (`game/core/level_loader.gd`) reads the level in the background while the title is shown; a new file the level loads when it starts belongs in `LevelLoader.files()` |
| NoiseSystem | Noise events and propagation |
| Audio | Sound playback through the sandbox mixer buses |
| PerceptionScheduler | Spreads guard sight checks within the ray budget |
| DebugViews | Debug overlays |
| DebugConsole | F1 developer console (debug builds only) |

### Communication rules

- AI, arena and mission talk through **`EventBus`** signals (`damage_applied`, `noise_emitted`, `player_died`, `guard_alert_band_changed`, `guard_state_changed`, `trigger_entered`, `interaction_completed`, `checkpoint_requested`). The sandbox character stack does NOT use the EventBus: it communicates through `resources/GameData.tres` flags (stance, aim, fire, reload, jam), the equipped rig's `SlotData`, and the `NoiseSystem.emit_noise` bridge at `AudioInstance2D` spawn. Do not add direct cross-system node references on either side.
- Seams are one-way adapters, not rewrites: the guard `take_hit(damage, hit_point, hit_distance)` shim converts to `HealthComponent.apply_damage`; `SandboxExposureBridge` translates GameData flags into the existing exposure/perception inputs; the player's footsteps and landings become guard-audible noise in `NoiseEmitterComponent` (from the Controller's `stepped` / `landed` signals); the noise intercept maps fitted-suppressor shots to 14–18 m and everything else to 80 m; the HUD polls SlotData read-only each frame; checkpoints build/apply `SlotData` + `GameData` + mission/guard state through `SandboxCheckpoint`.
- Guards use a **state machine** (`guard_brain.gd` plus `guard_*_state.gd`) and a blackboard. New behaviour is a new state or a rule change, not an `if` in `guard.gd`.
- Anything saved implements `save_state()` / `load_state()` and is written by `SaveService` at checkpoint schema version 6.

## Key behaviours and constants

- Physics layers: 1 world, 2 characters, bit 4 interactables.
- Sandbox capsule: r0.3, stand h1.85, crouch h1.2. Doorways must be at least 2.0 m wide and 2.6 m high or the navmesh bake closes them. Rebake with `godot --headless --path . -s res://arena/bake_navmesh.gd` after geometry changes. Added geometry that is not guard-walkable (validation plates, sensors) stays out of the `navigation_geometry` group so the bake is unaffected.
- Use key is G (`interact_use`) — E is already sandbox `lean_R` (physical keycode 69) and must stay the only E consumer. F1 opens the debug console (debug builds). No 1/2/3 weapon slots: single rig, changed at the weapon rack. Tab is the inventory.
- Camera FOV is the sandbox `baseFOV` 70 (Godot vertical; about 102 horizontal at 16:9). The start gun's high pose is `(0.05, -0.06, -0.14)`; the settled `Handling` pose mirrors it under the 180-degree mount. Both are pinned by `test_rehost_parity.gd`.
- Two validation plates flank `Dummy25m` at 25 m from the firing line (`arena/movement_course.tscn`, `ValidationPlates/`). They are screenshot-parity targets, NOT gameplay: no script, no mission wiring, no navmesh membership. Do not give them gameplay behaviour; the parity test fails if they gain any.
- Checkpoints: JSON at `user://saves/checkpoint.json`, written atomically (temp then rename), `schema_version` 6 (player SlotData, the ammunition carried, GameData stance flags, guard states, world doors/terminals). Schema < 6 is rejected explicitly naming the schema, never migrated or half-loaded. Bump the version and record the policy if the schema changes.
- Terminal download: hold G for 4 s (`data/interaction/terminal_download.tres`); loud noise 6 m. Suppressed shots carry 14–18 m, unsuppressed 80 m.
- `AnimatableBody3D` with `sync_to_physics`: set `transform` once, not position and rotation separately.
- Read live state (`GameData`) through a `var`, never a `const` preload: GDScript evaluates the properties of a const resource once, at compile time.
- After adding a script with `class_name`, run `godot --headless --path . --import` to refresh the class cache.
- gdUnit: `get_tree().current_scene` is null; free scenes in `after_test` or CI fails with exit code 101 (orphans). New test files need no `.uid` handcrafting: `--import` generates them.
- Scene-file quirk (2026-12-01, cost a day): `#` comment lines adjacent to `[node ...]` headers in `movement_course.tscn` break child instantiation in this Godot build (children warn "parent path has vanished", resolve to null). Keep that file's node section comment-free; document nodes in `arena/movement_course.gd`.

## Explicit cuts (stated, not discovered)

Impact flipbooks left this list on 2026-12-26: shots had no visible result. `ImpactEffects` (one per level, called by group from `Bullets`) only shows the hit.

Flying bullets left this list on 2026-12-29 (developer decision). The `Bullets` autoload (`game/autoload/bullets.gd`) moves every bullet, the player's and the guards', by one ray per physics tick; the first tick is flown inside `fire()`, so near hits are immediate. Do not add a second shooting path beside it. Bullets test layer 3 (`hit_shapes`), never layer 2 (`characters`), which is for walking and triggers. A soldier's hit shapes (`SoldierHitShapes`, 16 `HitPart` bodies) follow the bones as last drawn; they are made from the model by `arena/guard_post/build_hit_shapes.tscn`, to be run again after every change of model or clothes. A hit collider can be null: ProtonScatter's rocks are bodies in the physics server without a node.

Carried magazines and bullets left this list on 2026-12-30 (developer decision). `CarriedAmmo` holds them and the rig in hand reloads from it (`WeaponRig.supply`); `Loadout.equip` gives a gun with a full new supply (weapon rack, debug console). It extends the one weapon system: do not add a second ammunition store. `InventoryScreen` (Tab) only shows and changes that supply; what it allows is in `InventoryRules` and `MagazineWork`. A full-screen window over the running game extends `GlassScreen` (freeze, mouse, Tab and Esc). Body search and gun swap follow, see `docs/superpowers/specs/2026-12-30-magazines-loot-gun-swap-design.md`.

Retired with the old systems and must not be reintroduced beside the sandbox stack: old `game/player`, old `game/weapons` framework (`Weapon`, `WeaponLogic`, spread/sway/recoil/rules, the old `BallisticsSystem` class, tracers), old `game/audio` service buses, `FpsArms`, old viewmodels, the inventory system + its UI (screens, containers, pickups, magazine filling/unloading, ammo craft, pouch/backpack/loose-ammo classes), ammo-box labels pipeline, loadout switching as built, per-round-chamber ballistics, `InputIntent`, schema ≤ 4 saves, binoculars + tagging, guard loot drops (no receiver system). The six RTV-port rule modules (manual/pellet/jam/inspect/optic/pip/laser) retired with the framework they extended — their behaviours already exist natively in `WeaponRig`. The training range scene and its HUD/status stay in the sandbox; only `core.tscn` and the Tab loadout menu were kept.

## Performance pitfalls

- Never add, remove or reparent children of a `CSG*` node at runtime (impact marks, decals, effects). Any child change makes it rebuild its mesh and collision, about 20 ms. Found via the Linux benchmark (impact marks under the level geometry). Prefer `MeshInstance3D` + `StaticBody3D` for static validation geometry.
- Measure on wall-clock frame times with the in-game benchmark, windowed. Headless runs do not show real frame pacing.

## Workflow guardrails

- One work package (WP) per branch and pull request; related small changes can share one branch and PR. Branch from `dev`; names `feat/wpN-...`, `fix/...`, `perf/...`, `docs/...`. See `CONTRIBUTING.md`.
- `dev` is the development track and `main` the release line (merged from `dev` only). Both are protected: pull request required, CI check "Lint, test and export desktop builds" must pass, no force-push. Feature PRs are squash-merged.
- Never commit or push until the developer says so and approves. Leave changes in the working tree, run the tests, report, wait.
- Run `tools/ci/run_tests.sh` before pushing. Run `tools/ci/smoke_test.sh` after scene changes.
- Commit style: Conventional Commits (`feat:`, `fix:`, `docs:`, `build:`).
- Do not merge a PR until the developer has played the build and approved.
- Out of scope: multiplayer, vehicles, multiple levels, procedural content, mod tools, browser build, macOS build, code signing.

## UI and picture standard

Everything on screen is designed for **1920x1080** (16:9): `display/window/size` 1920x1080, stretch `canvas_items`, aspect `expand`. All pixel sizes, paddings, offsets and font sizes (HUD, crosshair, menus, inventory) are in 1080p pixels, and every panel stays inside a 67 px margin (`tests/scenarios/test_ui_scale.gd` was retired with the old UI; re-pin the margin if the HUD is restyled). The camera FOV is Godot's vertical one: 70 vertical is about 102 horizontal at 16:9. Text in a slot or row is trimmed with an ellipsis rather than widening it; long lists scroll. New UI needs a test that it fits 1920x1080 at its fullest.

## Where things are decided

- Folder structure and asset intake: `docs/folder-structure.md`
- Rehost design (binding): `docs/superpowers/specs/2026-12-01-sandbox-character-rehost-design.md`
- Rehost plan and task reports: `docs/superpowers/plans/2026-12-01-sandbox-character-rehost.md`, `.superpowers/sdd/2026-12-01-sandbox-character-rehost/`
- Copy baseline (pinned commit, SHA list, failure baselines): `.superpowers/sdd/2026-12-01-sandbox-character-rehost/BASELINE.md`
- Overview, vision, platform decision: `docs/design/overview.md`
- Acceptance status: `docs/acceptance/m1-acceptance.md`
- Benchmarks: `docs/benchmarks/README.md`
- Progress and next steps: `docs/handoff.md`
