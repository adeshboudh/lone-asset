# RTV Behaviours Port Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Port sandbox gun behaviours (manual cycling, pellets, jam, inspect/check, attachments, PIP, lasers, feel) as pure rules + data into lone-asset, range excluded.

**Architecture:** Keep `Weapon` / `WeaponLogic` / `BallisticsSystem` / `Player`+`InputIntent` / `Audio`+`sound_bank`. Add `*_rules.gd` pure classes, extend `WeaponDefinition` / `AttachmentDefinition` `.tres` fields, thin `Weapon` / `ArmsViewmodel` wiring. No `WeaponRig` / `GameData` / `Controller` / `AudioInstance2D` copies.

**Tech Stack:** Godot 4.7.2, typed GDScript, Jolt, gdUnit4, `tools/weapons/import_rtv.py`, `tools/audio/make_muffled_copies.py`.

**Spec:** `docs/superpowers/specs/2026-11-30-rtv-behaviours-port-design.md`

## Global Constraints

- Godot 4.7.2, desktop only (Windows, Linux). No browser/WebAssembly target.
- Never use another game's name in game, UI or marketing. Licence rows stay "Unknown (rebuilt from another game's item files by the RTV sandbox)".
- Tunable numbers live in `data/**/*.tres`. Logic lives in pure `*_rules.gd` with unit tests; scene behaviour gets scenario tests.
- Systems talk through `EventBus` signals. No direct cross-system node references. No `Input` reads outside `player_input.gd`.
- Saved nodes implement `save_state()` / `load_state()`. Schema bump needs migration.
- No commits or pushes until the developer approves. Leave changes in the working tree, run tests, report. (`tools/ci/run_tests.sh`; `reuse lint` must pass.)
- M1 slots keep `rifle_muzzle` + `glock_17` until the playtest pass. ADS/hip offsets stay first-guess until played.

## Review Focus

- Wheel overloaded (stance vs zoom vs rail) while aiming with a variable scope and binoculars open: wheel must never change stance mid-aim nor break `B` zoom.
- Ctrl+wheel rail slide at rail ends + save/load round-trip: position must clamp to `[rail_min_m, rail_max_m]` and survive checkpoint restore.
- Jammed gun saved mid-jam then loaded: gun must restore jammed with `condition` intact, never bricked nor silently cleared.
- PIP scope aimed with gun hidden layers: viewmodel/arm layers must stay out of the scope camera or the lens draws the gun inside itself.
- 870 fired at max tube with empty loose reserve: insert must refuse with toast, never create ammo, never soft-lock the pump cycle.

---
### Task 1: Manual action + pellets + jam

**Files:**
- Create: `game/weapons/manual_action_rules.gd`, `game/weapons/pellet_rules.gd`, `game/weapons/jam_rules.gd`
- Create: `tests/unit/test_manual_action_rules.gd`, `tests/unit/test_pellet_rules.gd`, `tests/unit/test_jam_rules.gd`
- Modify: `game/weapons/weapon_definition.gd` (add fields below), `game/weapons/weapon_logic.gd`, `game/weapons/weapon.gd`, `tests/scenarios/test_rtv_viewmodels.gd`

**Interfaces:**
- Consumes: `WeaponDefinition` fields (existing `fire_modes`, `reload_time`), `Magazine.count()`, `AmmoInventory` loose rounds, `BallisticsSystem.fire(origin, direction, weapon, shooter, profile)`.
- Produces:
  - `ManualActionRules.next_chamber(chambered: StringName, tube: Array, action: StringName) -> Dictionary` (`{"chambered": StringName, "tube": Array}`)
  - `ManualActionRules.insert_one(tube: Array, reserve: int, max_amount: int) -> Dictionary` (`{"tube": Array, "reserve": int, "accepted": bool}`)
  - `PelletRules.directions(base: Vector3, count: int, spread_deg: float, rng: RandomNumberGenerator) -> Array[Vector3]`
  - `JamRules.is_jammed(condition: float, threshold: float) -> bool`
  - `JamRules.roll(condition: float, rng: RandomNumberGenerator) -> bool`
  - `JamRules.on_shot(condition: float, rng: RandomNumberGenerator) -> float`
  - `WeaponDefinition` new exports: `weapon_action: StringName` (`&"semi"`, `&"auto"`, `&"manual"`, `&"bolt"`), `max_amount: int` (8 tube / 5 internal, 0 = magazine gun), `pellet_count: int` (6 on 870 else 1), `pellet_spread_deg: float` (1.0), `condition: float` (100.0), `jam_threshold: float` (50.0).

- [ ] **Step 1: Write failing unit tests for the three rules**

```gdscript
func test_manual_chamber_from_tube() -> void:
    var r: Dictionary = ManualActionRules.next_chamber(&"", [&"rtv_12ga"], &"manual")
    assert_str(String(r["chambered"])).is_equal("rtv_12ga")
func test_insert_refuses_at_max_tube() -> void:
    var r: Dictionary = ManualActionRules.insert_one([&"a", &"b"], 5, 2)
    assert_bool(r["accepted"]).is_false()
func test_pellet_six_rays() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 1
    var dirs: Array = PelletRules.directions(Vector3.FORWARD, 6, 1.0, rng)
    assert_int(dirs.size()).is_equal(6)
func test_jam_blocks_below_threshold() -> void:
    assert_bool(JamRules.is_jammed(49.9, 50.0)).is_true()
```

- [ ] **Step 2: Run them to verify they fail**

Run: `tools/ci/run_tests.sh res://tests/unit/test_manual_action_rules.gd`
Expected: FAIL (classes not defined).

- [ ] **Step 3: Implement the three rules classes with the exact signatures above**

`manual_action_rules.gd`: pure array/StringName math only, no nodes. `pellet_rules.gd`: cone offsets around `base`, deterministic per passed `rng`. `jam_rules.gd`: `is_jammed(condition, threshold)`, `roll` ~1/10 when condition < 100, `on_shot` returns `maxf(0, condition - 1)` on a failed roll else unchanged.

- [ ] **Step 4: Run unit tests**

Run: `tools/ci/run_tests.sh res://tests/unit/test_manual_action_rules.gd`
Expected: PASS. Repeat for pellet + jam suites.

- [ ] **Step 5: Wire `WeaponLogic` (tube/chamber/condition) + `Weapon` pellet loop**

`WeaponLogic`: `tube: Array[StringName]` + `condition: float` init 100; `_fire_one` empties chamber (manual/bolt) instead of auto-chambering; `pump()` moves one round tube→chamber; `insert_from_loose()` consumes one loose round up to `max_amount`; `is_jammed()` gates `update()` (returns 0 shots, sets `reload_block=&"jammed"`); `to_dict`/`load_dict` add `condition` + `tube`. `Weapon._physics_process`: after `logic.update`, loop `shots * definition.pellet_count` times calling `_ballistics.fire` with `PelletRules.directions` offsets and one `fired_ammo` entry per pellet. Manual guns draw from `AmmoInventory` loose store, never fabricate.

- [ ] **Step 6: Extend `test_rtv_viewmodels.gd` (870 pellets, Mosin bolt, jam + save round-trip)**

Assert 870 `pellet_count==6`, fires 6 `fired_ammo` on one pull; 870 at max tube with 0 loose reserve refuses insert (toast path, no ammo created, pump still cycles); Mosin: fire empties chamber, second pull fires 0 until `pump()`; force `condition=0` → `is_jammed()` true, `start_reload()` clears to 50 with `reload_is_empty` timing; `to_dict`/`load_dict` round-trips `condition` + `tube` (jammed gun saved mid-jam reloads jammed).

- [ ] **Step 7: Run full weapon suites + import changed `.tres` defaults**

Run: `godot --headless --path . --import`
Run: `tools/ci/run_tests.sh res://tests/unit`
Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rtv_viewmodels.gd`
Expected: all PASS, 29 guns still load.

### Task 2: Inspect / ammo-check / firemode + casing / tail / magazine sounds

**Files:**
- Create: `game/weapons/inspect_rules.gd`, `tests/unit/test_inspect_rules.gd`
- Modify: `tools/weapons/import_rtv.py` (`AUDIO_ROLES`), `game/weapons/weapon_definition.gd` (audio ids + `anim_inspect`, `anim_check`), `game/player/input_intent.gd` + `game/player/player_input.gd` (intents), `game/weapons/weapon.gd` (X/V/F handling, casing delay, tail), `data/audio/sound_bank.tres` (regenerated), `tests/scenarios/test_rtv_viewmodels.gd`

**Interfaces:**
- Consumes: Task 1 `WeaponLogic` (reload gate), `Audio.play_2d(id, bus)`, `EventBus.toast_requested` for insert-refuse.
- Produces:
  - `InspectRules.can_start(reloading: bool, inspecting: bool, swapping: bool) -> bool`
  - `InspectRules.duration(action: StringName) -> float` (`inspect` 2.5, `check` 1.2, `clear` 1.2)
  - `WeaponDefinition` new exports: `inspect_sound`, `check_sound`, `firemode_sound`, `malfunction_sound`, `malfunction_clear_sound`, `tail_sound`, `casing_sound`, `insert_start_sound`, `insert_sound`, `insert_end_sound`, `magazine_attach_sound`, `anim_inspect`, `anim_check: StringName`.

- [ ] **Step 1: Extend `AUDIO_ROLES` and re-run the importer to copy the new roles**

In `import_rtv.py`, extend `AUDIO_ROLES` with `("Inspect_Start","inspect_start")`, `("Inspect_Rotate","inspect_rotate")`, `("Inspect_End","inspect_end")`, `("Magazine_Check","magazine_check")`, `("Magazine_Attach_Empty","magazine_attach_empty")`, `("Magazine_Attach_Tactical","magazine_attach_tactical")`, `("Insert_Start","insert_start")`, `("Insert","insert")`, `("Insert_End","insert_end")`, `("AmmoCheck","ammo_check")`, `("Firemode","firemode")`, `("RailMove","rail_move")`, `("Malfunction","malfunction")`, `("Malfunction_Clear","malfunction_clear")`, `("Tail_Outdoor","tail_outdoor")`, `("Casing","casing_drop")`. Run `py tools/weapons/import_rtv.py --force`, then `py tools/audio/make_muffled_copies.py`, then `godot --headless --path . --import`. Verify new `content/audio/weapons/rtv/*/` files exist.

- [ ] **Step 2: Write failing tests for `InspectRules` + sound-bank presence**

```gdscript
func test_inspect_blocked_while_reloading() -> void:
    assert_bool(InspectRules.can_start(true, false, false)).is_false()
func test_inspect_durations() -> void:
    assert_float(InspectRules.duration(&"inspect")).is_equal(2.5)
    assert_float(InspectRules.duration(&"check")).is_equal(1.2)
func test_every_rtv_gun_names_a_casing_and_tail() -> void:
    assert_bool(BANK.sounds.has(definition.casing_sound)).is_true()
```

- [ ] **Step 3: Run to verify failure**

Run: `tools/ci/run_tests.sh res://tests/unit/test_inspect_rules.gd`
Expected: FAIL.

- [ ] **Step 4: Implement `InspectRules` + `Weapon` X/V/F wiring**

Pure timers in `Weapon` (`_inspect_t`, `_check_t`): X starts `anim_inspect` + `inspect_start`, V starts `anim_check` + `ammo_check`, F calls `logic.toggle_fire_mode()` + `firemode_sound` where `fire_modes.size() > 1`. All cancellable by fire/reload/swap, emit no `noise_emitted` (silent to AI per spec). Casing: 0.5 s after each shot `Audio.play_2d(casing_sound)`. Tail: `Audio.play_2d(tail_sound)` with every shot (no indoor gate).

- [ ] **Step 5: Run suites**

Run: `tools/ci/run_tests.sh res://tests/unit/test_inspect_rules.gd`
Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rtv_viewmodels.gd`
Expected: PASS, bank contains every new id.

### Task 3: Dots, suppressors, rail, folding sights

**Files:**
- Create: `game/weapons/optic_rules.gd`, `tests/unit/test_optic_rules.gd`
- Modify: `game/weapons/attachment_definition.gd` (rail fields), `content/weapons/common/arms_viewmodel.gd` (mount/fold/rail/suppressor), `game/weapons/weapon.gd` (aim offset + muzzle shift + T/Alt/wheel), each `content/weapons/rtv/guns/*/rtv_*_viewmodel.gd` (mount tables already present — verify), `tests/scenarios/test_rtv_viewmodels.gd`

**Interfaces:**
- Consumes: `AttachmentDefinition` (`scope`, `reticle_size`, `has_pip_view`, new `rail_min_m`, `rail_max_m`), gun `MOUNT_TABLE`, `InputIntent` (`laser_pressed`, `sight_flip_pressed`, `rail_delta`).
- Produces:
  - `OpticRules.aim_offset(reticle_height_m: float, iron_height_m: float, optic_fitted: bool) -> float`
  - `OpticRules.clamp_rail(pos: float, rail_min_m: float, rail_max_m: float) -> float`
  - `ArmsViewmodel.set_fitted(optic: AttachmentDefinition, muzzle: AttachmentDefinition, laser: AttachmentDefinition) -> void`
  - Suppressor rule: muzzle `+ Vector3(0,0,-0.2)` when a muzzle attachment is fitted (sandbox convention: forward is -z).

- [ ] **Step 1: Write failing optic tests**

```gdscript
func test_rail_clamps() -> void:
    assert_float(OpticRules.clamp_rail(9.0, 0.11, 0.24)).is_equal(0.24)
func test_rail_round_trip_clamps() -> void:
    assert_float(OpticRules.clamp_rail(-1.0, 0.11, 0.24)).is_equal(0.11)
func test_suppressor_pushes_muzzle() -> void:
    var got: Vector3 = viewmodel.muzzle_position
    assert_float(got.z).is_equal(base.z - 0.2)
func test_aim_offset_uses_optic_height() -> void:
    assert_float(OpticRules.aim_offset(0.077, 0.05, true)).is_equal(0.077)
```

- [ ] **Step 2: Run to verify failure**

Run: `tools/ci/run_tests.sh res://tests/unit/test_optic_rules.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `OpticRules` + viewmodel mount/fold/rail**

`attachment_definition.gd`: add `rail_min_m`, `rail_max_m: float`, `needs_rail_adapter: bool`. `arms_viewmodel.gd`: `set_fitted` shows the fitted optic/muzzle/laser nodes, hides the rest, folds `back_sight_bone`/`front_sight_bone` when a scope is fitted, slides the optic node on Ctrl+wheel within limits (persist per gun like `variant_index`). `Weapon`: `aim_offset` from fitted optic height (`reticle_size` path), Alt flips secondary sight where `secondary_sight=true`.

- [ ] **Step 4: Run suites**

Run: `tools/ci/run_tests.sh res://tests/unit/test_optic_rules.gd`
Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rtv_viewmodels.gd`
Expected: PASS; every gun with a mount table instantiates with sights folded correctly.

### Task 4: PIP scopes + variable zoom + secondary sight

**Files:**
- Create: `game/weapons/pip_rules.gd`, `tests/unit/test_pip_rules.gd`
- Modify: `content/weapons/common/arms_viewmodel.gd` (SubViewport camera), `game/weapons/weapon.gd` (ads_fov path), `game/weapons/scope_rules.gd` (extend, do not replace), `tests/scenarios/test_rtv_viewmodels.gd`

**Interfaces:**
- Consumes: Task 3 fitted optic, `AttachmentDefinition` (`scope`, `variable_zoom`, `secondary_sight`, `has_pip_view`, `reticle_size_pip`), `ArmsViewmodel.VIEWMODEL_LAYER`.
- Produces:
  - `PipRules.fov_for_step(step: int) -> float` (wheel steps 1/2/3 → sandbox zooms)
  - `PipRules.lens_material(pip_on: bool) -> StringName` (`&"pip"` vs `&"mask"`)
  - `PipRules.wheel_zoom_step(current: int, variable_zoom: bool) -> int` (plain optics ignore wheel while aiming)
  - `ArmsViewmodel.set_pip(active: bool, zoom_step: int) -> void`

- [ ] **Step 1: Write failing PIP tests (structure only — headless cannot compile shaders)**

```gdscript
func test_pip_fov_steps() -> void:
    assert_float(PipRules.fov_for_step(1)).is_greater(0.0)
func test_pip_lens_material() -> void:
    assert_str(String(PipRules.lens_material(true))).is_equal("pip")
    assert_str(String(PipRules.lens_material(false))).is_equal("mask")
func test_pip_camera_excludes_viewmodel_layer() -> void:
    assert_bool((camera.cull_mask & ArmsViewmodel.VIEWMODEL_LAYER) == 0).is_true()
func test_plain_optic_has_no_viewport() -> void:
    assert_object(viewmodel.get_node_or_null(^"PIPViewport")).is_null()
func test_plain_wheel_does_nothing_while_aiming() -> void:
    assert_float(PipRules.wheel_zoom_step(0, false)).is_equal(0.0)
```

- [ ] **Step 2: Run to verify failure**

Run: `tools/ci/run_tests.sh res://tests/unit/test_pip_rules.gd`
Expected: FAIL.

- [ ] **Step 3: Implement PIP viewport + zoom steps**

One `SubViewport`+`Camera3D` per fitted PIP scope, created on equip, enabled only while `visual_aim > 0.9` and PIP on; camera copies the optic transform each physics frame, cull mask excludes `VIEWMODEL_LAYER` (layer 18); lens swaps `pip`/`mask` material; variable zoom wheel steps change `fov` + reticle `reticle_size_pip`; non-variable scopes ignore plain wheel while aiming; Alt toggles `secondary_sight` where present.

- [ ] **Step 4: Run suites + budgets**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rtv_viewmodels.gd`
Run: `tools/ci/check_budgets.sh`
Expected: PASS; no new budget violation.

### Task 5: Lasers

**Files:**
- Create: `game/weapons/laser_rules.gd`, `tests/unit/test_laser_rules.gd`
- Modify: `content/weapons/common/arms_viewmodel.gd` (beam node), `game/weapons/weapon.gd` (T toggle), `tests/scenarios/test_rtv_viewmodels.gd`

**Interfaces:**
- Consumes: fitted laser `AttachmentDefinition` (`is_laser`, `beam_mesh`), `InputIntent.laser_pressed`.
- Produces:
  - `LaserRules.toggled(on: bool, pressed: bool) -> bool`
  - `ArmsViewmodel.set_laser(on: bool) -> void` (beam visible + `gadget_click` sound id reused as `firemode_sound` fallback — no new bus).

- [ ] **Step 1: Write failing laser tests**

```gdscript
func test_laser_toggles_on_press() -> void:
    assert_bool(LaserRules.toggled(false, true)).is_true()
```

- [ ] **Step 2: Run to verify failure**

Run: `tools/ci/run_tests.sh res://tests/unit/test_laser_rules.gd`
Expected: FAIL.

- [ ] **Step 3: Implement toggle + beam**

T flips beam visibility on the fitted laser only; plays `firemode_sound` as the gadget click (sandbox `PlayGadget` equivalent); state persists per gun like `variant_index`; no ballistics effect (design leaves damage/aim assist out).

- [ ] **Step 4: Run suites**

Run: `tools/ci/run_tests.sh res://tests/unit/test_laser_rules.gd`
Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rtv_viewmodels.gd`
Expected: PASS.

### Task 6: Feel pass + ADS/hip offsets + debug spawn + docs

**Files:**
- Modify: `game/weapons/weapon_sway_rules.gd`, `game/weapons/viewmodel_recoil_rules.gd`, `game/weapons/ads_rules.gd` (extend with Handling-group mappings), `data/weapons/rtv_*.tres` (offsets), `game/player/player_body.gd` (landing dip passthrough), `tools/weapons/measure_muzzle.py` (new), `docs/handoff.md`
- Test: `tests/unit/test_handling_rules.gd` (new, only if a new `handling_rules.gd` is justified; else extend existing rule tests), `tests/scenarios/test_rtv_viewmodels.gd` (offset sanity)

**Interfaces:**
- Consumes: all Tasks 1–5, sandbox kick/recoil scaling from `import_rtv.py` (`kick_ref`/`vrec_ref` pattern), `SwitchMotionRules`, `AdsRules.spring_step`.
- Produces: per-gun `viewmodel_hip_position`, `viewmodel_ads_position`, `viewmodel_pivot` measured from the idle muzzle (spec method: instance viewmodel, play Idle at 0, read `Muzzle.global_position`; sight tops 2.95 cm above muzzle for pistols).

- [ ] **Step 1: Write the muzzle-measure tool**

`tools/weapons/measure_muzzle.py` prints per-gun idle muzzle + proposed `viewmodel_ads_position` (no writes). Run: `py tools/weapons/measure_muzzle.py --gun rtv_ak12`. Expected: prints a `Vector3` matching the in-editor readout within 1 mm.

- [ ] **Step 2: Apply feel mappings + offsets gun by gun**

Extend sway/bob/tilt/impulse curves from WeaponData numbers (no verbatim `Handling.gd` copy); keep `AdsRules` spring + `IdleSteadyModifier` path; write measured offsets into each `rtv_*.tres`; add debug-only spawn (`debug_give_rtv <id>`) for the playtest — no loadout UI.

- [ ] **Step 3: Run everything + budgets + lint**

Run: `godot --headless --path . --import`
Run: `tools/ci/run_tests.sh`
Run: `tools/ci/check_budgets.sh`
Run: `reuse lint`
Expected: 70+ suites green, budgets pass, lint passes.

- [ ] **Step 4: Update `docs/handoff.md` (RTV section + status) and report for playtest**

Record what wired, what measured, what needs eyes (slide direction/sign, suppressor visuals, red-dot mounting). Leave all changes uncommitted for developer review.
