<!--
SPDX-FileCopyrightText: 2026 Lone Asset contributors
SPDX-License-Identifier: CC-BY-4.0
-->

# RTV behaviours port (port-as-rules) — design

Intent: bring everything the sandbox knows about character guns, animations,
attachments and audio into lone-asset **without** the training range and
without the sandbox brain. The 29 guns, 9 shaders, materials, mounts and base
sounds are already normalized under `content/weapons/rtv/` + `data/` and driven
by our `Weapon` (`tools/weapons/import_rtv.py`, `tests/scenarios/test_rtv_viewmodels.gd`).
What remains is behaviour: manual cycling, pellets, jam, optics/PIP/laser,
inspect/check, casing/tail sounds and the gun-feel layers. Port each as pure
rules + data + thin node wiring, the way `ViewmodelSlideRules` already does
for the slide.

Why: exact sandbox feel, but inside our architecture (data-driven,
`EventBus`, `Ballistics`, `Saves`, tested). A verbatim script copy would add a
second player/weapon/audio brain (`WeaponRig` + `GameData` blackboard +
`Controller` + `AudioInstance2D`) that bypasses perception, noise, saves and
tests — the thing the importer was written to avoid.

## Goals

- Every RTV gun fires, reloads, jams, pumps/bolts, checks and inspects like
  the sandbox, with its own clips, sounds and numbers from its `.tres`.
- Every attachment fits and does something: dots aim, scopes zoom (PIP where
  the sandbox has it), suppressors quieten + push the muzzle, lasers toggle.
- Shared audio (footsteps, movement, handling variants + UI click) is audible
  through our `Audio` service with wall-muffled copies for shots. Water/swim
  stays silent (no water in M1; builder-check fix).
- Gun feel (Handling/Sway/Noise/Tilt/Impulse/Recoil + view lift/settle,
  lean/bob) is reproduced as viewmodel/camera rules, tunable in `.tres`.
- Character arms stay our shared sleeve/glove set; no new skin per gun.
- Each work package ships with unit (rules) + scenario (real viewmodel) tests.

## Non-goals

- Training range: `scenes/range.tscn`, `core.tscn`, `scripts/range/`
  (`Range`, `Loadout`, `LoadoutMenu`, `Hud`, `Target`, `Surface`), range signs,
  stations, status text, Tab gun-list menu.
- Sandbox scaffolding: `tools/` (`copy_gun`, `make_rig`, `copy_audio`,
  `code_map`), `tests/`, `docs/`, code-map page, `Makefile`, range HUD/target
  scripts.
- Verbatim system copies: `GameData.tres`/`.gd`, `AudioLibrary.tres`,
  `AudioInstance2D.tscn`, `Mixer.tres`, `CameraAttributes.tres`,
  `project.godot` input/physics/mixer/shader-global blocks.
- Water/swimming, Detector/Interactor/Placer/Flashlight, NPC voices, music,
  ambient loops, bullet-impact sounds (we have our own flipbook system).
- Inventory tetris scenes, `UpdateBullets` counters, `cartridge` single-action
  branch (no shipped gun uses it).
- Loadout selection UI for the 29 guns (follow-up; M1 slots keep rifle+Glock
  until the port is playtested).

## Anti-goals

- No other game's name in game, UI or marketing (architecture hard rule).
- No second brain: no `WeaponRig`/`Controller`/`GameData` preloads beside our
  `Weapon`/`Player`/`EventBus`.
- No untunable magic numbers in code; no bypass of `Ballistics`/`Saves`.
- No re-import of the 800 MB `weapons/` + 90 MB `attachments/` sources; reuse
  the normalized `guns/<id>/viewmodel.glb` art.

## Constraints

- `docs/architecture.md`: pure `*_rules.gd`, numbers in `data/**/*.tres`,
  systems talk via `EventBus`, saved nodes do `save_state()`/`load_state()`.
- Branch from `dev`, PR into `dev`, no commit/push until developer approves;
  `tools/ci/run_tests.sh` + `reuse lint` before push.
- `content/LICENSES.md` + `REUSE.toml` rows for anything new; origin stays
  "Unknown (rebuilt from another game's item files by the RTV sandbox)".
- Desktop only; 1920x1080 UI standard where UI is touched.
- ADS/hip offsets stay first-guess until the playtest pass (handoff).

## Approaches considered

1. **Port behaviours as rules (chosen).** Keep `Weapon`, `WeaponLogic`,
   `BallisticsSystem`, `Player`+`InputIntent`, `Audio`+`sound_bank`,
   `ArmsViewmodel`, `AttachmentDefinition`. Add fields to `WeaponDefinition`
   / `AttachmentDefinition`, new pure rules (`ManualActionRules`,
   `PelletRules`, `JamRules`, `OpticRules`/`PipRules`, `LaserRules`,
   `InspectRules`, `HandlingRules` etc.), thin `Weapon`/`ArmsViewmodel` wiring,
   sounds via bank ids. Matches how slide already landed
   (`ViewmodelSlideRules`, driven by `Weapon`). Testable, tunable, shippable.
2. **Compat copy alongside.** Vendor `scripts/rig`, `scripts/player`,
   `scripts/data`, `scripts/audio` + `resources/` under
   `game/weapons/rtv_compat/`, fix preloads, let `WeaponRig` drive RTV guns.
   Fastest to exact feel, but carries two players/weapons/audios, blackboard
   vs `EventBus`, bypassed ballistics/saves/noise/perception, duplicated
   inputs/physics/mixer, failing budgets and tests. Rejected for the reason
   the importer docstring states.
3. **Full replacement (ruled out).** Drop our systems for sandbox
   `Controller`/`WeaponRig`/`AudioInstance2D`/`GameData`. Would delete M1
   (stealth, missions, inventory, checkpoints, benchmarks). Not considered
   further.

## What ports (and where it lands)

Data extensions (`WeaponDefinition`, `AttachmentDefinition`, all tunable):
weaponType/weaponAction (`semi`/`auto`/`manual`/`bolt`), `max_amount`
(tube/internal), `condition`/`jam_chance`, slide/selector/hammer bones +
`dynamic_*` + `slide_optic` + folding `back/front_sight_bone`,
`hidden_meshes`, `mesh_materials` (done), handling pose group
(hip/low/high/aim/canted/inspect/collision + `aim_offset`), recoil group
(kick/vertical/horizontal + `ads_mult`), optic (scope/variable/secondary,
`reticle_size`/`_pip`, rail min/max, `needs_rail_adapter`), suppressor
(muzzle +0.2 m, suppressed shot/tail), laser (beam mesh, toggle).

Logic (pure rules, unit-tested): `ManualActionRules` (prepare/insert/insert_end,
chamber from tube, R pumps/bolts; bolt chambers on close), `PelletRules`
(6 x 1° rays, per-pellet damage through `Ballistics`), `JamRules` (condition
loss ~1/10 shots, jam < 50, malfunction/clear), `SelectorRules`/`HammerRules`,
`OpticRules` (equip, `aim_offset`, reticle size/opacity, flip sight Alt,
variable zoom steps, rail slide), `PipRules` (SubViewport camera, cull layer 2
like `ArmsViewmodel.VIEWMODEL_LAYER`, `Mask` when off), `LaserRules` (T toggle
+ gadget click), `InspectRules` (X inspect, V ammo check, F firemode with
sounds), `CasingRules`/`TailRules` (0.5 s delayed casing, outdoor tail;
indoor silent until a room system exists), `HandlingRules`+`SwayRules` etc.
as viewmodel/camera curves from WeaponData numbers (already have
`ViewmodelRecoilRules`, `SwitchMotionRules`, `AdsRules`; extend, don't copy
`Handling.gd` transforms verbatim).

Wiring (thin, in `Weapon`/`ArmsViewmodel` only): clip-event method tracks
(`SlideLock`, `CasingEject`) re-added at runtime like the sandbox; new
`anim_inspect`/`anim_check` names in `WeaponDefinition`; muzzle follows
suppressor offset; optic/laser nodes under the viewmodel hidden until fitted;
iron sights fold when scoped; slide-optic dots ride the slide bone.
`Player` keeps `InputIntent` (add X/V/F/Alt/T/Ctrl+wheel intents, no direct
`Input` in weapon code). Sounds: extend `import_rtv.py` `AUDIO_ROLES` to the
new roles, keep lowercase leftovers in `content/audio/rtv/`; every shot keeps
its `_muffled` copy; shared `AudioLibrary` names become bank ids played via
the `Audio` pool (no `AudioInstance2D` copy).

Character: reuse `content/weapons/common/textures/` sleeves/gloves; arms mesh
stays in `first_person_arms` group with wrist-bone fallback
(`PlayerBody.attach_guns`); no per-gun skin.

## Work packages (builder order)

1. Manual + pellets + jam (guns fire correctly first).
2. Inspect/check/firemode + casing/tail/magazine sounds.
3. Dots + suppressors + rail + folding sights.
4. PIP scopes + variable zoom + secondary sight.
5. Lasers.
6. Feel pass (handling/sway/noise/tilt/impulse/view-lift) + ADS/hip offsets
   measured per gun for the playtest.

Each WP: rules + `.tres` fields + wiring + `test_*_rules.gd` +
`test_rtv_viewmodels.gd` extension + playtest note in `docs/handoff.md`.

## Builder-check resolutions (our calls unless noted)

- Suppressors: same `alt_variant` pattern as current guns. Suppressed variant
  = quiet noise (14–18 m), small flash + low `flash_exposure`, slightly wider
  spread + more kick, same damage/velocity. Loud/brake variant = 45–80 m
  noise, full flash. No `Ballistics` change. Stealth balance retuned in
  playtest, not in this port.
- Pellets (Remington 870): `pellet_count` 6, `pellet_spread_deg` 1.0, full gun
  damage per pellet, fired as 6 rays through `BallisticsSystem` in one
  `WeaponLogic.update` tick (one trigger pull, 6 `fired_ammo` entries).
  Per-gun tunable in `WeaponDefinition`; only the 870 uses it now.
- Jam/condition: `condition` 0–100, starts 100, −1 on a ~1-in-10 roll per shot
  (uses the weapon RNG, seeded like spread). Jam when < 50: trigger plays
  `malfunction` sound and blocks fire until cleared; clear = automatic short
  `malfunction_clear` action on next reload press (plays clip/sound, 1.2 s,
  uninterruptible, restores to 50). `condition` persists in checkpoint
  (schema 3→4 with migration; old saves start at 100). Guards never jam
  (null inventory path unchanged).
- Manual action: Remington 870 (tube 8), Mosin / M28 / M28 MOD (internal 5).
  States: fire empties chamber, tube count unchanged; R = pump/bolt (moves one
  shell from tube/internal to chamber, plays `reload` clip); Ctrl = prepare
  (`insert_start` → `insert_idle`), left-click = `insert` (+1 shell from
  `AmmoInventory` loose rounds, stops at `max_amount`), Ctrl again = close
  (`insert_end`; bolt type chambers a round on close if chamber empty).
  No `cartridge`/single-action branch. Interrupt: fire/swap/sprint cancel
  insert and resume `insert_idle` (same as sandbox poll).
- Attachments: compatibility comes from the per-gun `MOUNT_TABLE` already in
  each `rtv_*_viewmodel.gd` (ported from the sandbox rig). Equip is
  loadout-time data (fitted attachment id in the definition used by tests);
  no runtime shop UI in this port. Runtime keys act on the fitted set only:
  T = laser toggle, Alt = flip/secondary sight, Ctrl+wheel = rail slide
  within the attachment's min/max (saved in `slot position`, persists per gun
  like `variant_index`).
- PIP: attachments with `scope=true` and `has_pip_view=true` (ACOG family,
  POSP, PU, Vudu/Leopard where the sandbox ships a PIP lens) render PIP while
  aiming; all other optics are plain glass with `scope_zoom` fake zoom
  (current `ads_fov` path). Variable zoom = wheel steps 1/2/3 only when aiming
  with a `variable_zoom=true` scope fitted; otherwise wheel does nothing while
  aiming (stance system unchanged). Fallback when PIP off: clear lens
  (`Mask` shader), world visible at `ads_fov` 15-equivalent, reticle on top.
- Selector/hammer/X/V/F: F cycles `fire_modes` where the gun lists more than
  one (sandbox `weaponAction` Semi-Auto rifles + SMGs); selector bone rotates
  procedurally, visual only, never blocks fire. Hammer: no shipped rig sets
  `dynamicHammer`, so no `HammerRules` (skip). X = inspect (plays
  `inspect_*` clips/sounds, 2.5 s, cancellable by fire/reload, silent to AI).
  V = ammo check (plays `ammo_check`, 1.2 s, cancellable, silent to AI).
  F/V/X emit no `NoiseSystem` event (our call; playtest can add a 3 m handling
  blip if guards feel deaf).
- Audio roles (closed list): `fire_semi`, `fire_auto`, `fire_suppressed`,
  `reload`, `reload_tactical`, `reload_empty`, `magazine_attach_empty`,
  `magazine_attach_tactical`, `magazine_check`, `insert_start`, `insert`,
  `insert_end`, `ammo_check`, `inspect_start`, `inspect_rotate`,
  `inspect_end`, `firemode`, `rail_move`, `malfunction`, `malfunction_clear`,
  `tail_outdoor`, `casing_drop`, `dry`. Every `fire_*` gets a `_muffled` copy
  via `tools/audio/make_muffled_copies.py`. `tail_outdoor` always plays (no
  indoor system; indoor tails stay silent). Casing plays 0.5 s after the shot
  via the existing voice pool (no timer node copy). Sandbox `AudioLibrary`
  names map 1:1 to these bank ids.
- Feel mapping: sandbox `Handling`→`viewmodel_hip/ads_position`+`hold_*`,
  `Sway`→`sway_*`, `Noise`→`bob_*`+idle breath rate, `Tilt`→`sway_roll`,
  `Impulse`→landing dip in `PlayerBody`/viewmodel, `Recoil`→`recoil_kick_*`+
  `recoil_pitch/yaw_deg`. Numbers scale from sandbox kick/recoil like the
  importer already does for kick; curves stay ours (`AdsRules`,
  `ViewmodelRecoilRules`, `SwitchMotionRules`). No verbatim transform copy.
- M1 defaults + harness: M1 slots keep `rifle_muzzle` + `glock_17` (handoff).
  All 29 RTV guns are exercised headless via `test_rtv_viewmodels.gd`
  (instantiate + clips + muzzle + sounds), plus a debug-only spawn console
  command for the playtest (no loadout UI). New `.tres` fields get defaults
  so old saves load (migration only for `condition`/rail `position`).

## Open questions for the builder

- Wheel while aiming with a plain (non-variable) scope: keep sandbox rail
  slide on Ctrl+wheel only, plain wheel does nothing (no stance change while
  aiming) — propose in plan.
- Middle-mouse canted aim: cut (M1 has Q/E lean; `CrosshairRules` assume
  hip/ads only). Revisit only if playtest asks.
- PIP budget: one SubViewport per fitted PIP scope, created on equip, enabled
  only while aiming with PIP on; verify with `tools/ci/check_budgets.sh`
  + in-game benchmark.

## Builder check (2026-11-30)

Ran the builder-check prompt via subagent: 10 questions. Resolved above as
our calls (suppressor pattern, pellet model, jam loop, manual machine,
mount-table equip, PIP list, selector/XVF, audio roles, feel map, M1
defaults). No open schema or file-home gaps left for planning.
