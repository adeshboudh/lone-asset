# Sandbox-Character Rehost Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace lone-asset's character stack with the verbatim sandbox stack and rehome arena, guard AI, props and mission essentials onto it.

**Architecture:** Copy sandbox character files byte-identical at baseline `15ffe8c`, then own them; adapt only at six named seams (damage in, perception out, noise out, HUD in, saves-new, player HP/death) with thin bridge code; retire the old player/weapon/audio/inventory/ballistics systems; keep EventBus for AI/arena/mission only.

**Tech Stack:** Godot 4.7.2, typed GDScript, default physics at 60 ticks (sandbox sets no `[physics]` section), gdUnit4, sandbox `tests/run_all.sh`.

**Spec:** `docs/superpowers/specs/2026-12-01-sandbox-character-rehost-design.md`

## Global Constraints

- Godot 4.7.2, typed GDScript, desktop only (Windows, Linux). No browser target.
- Never use another game's name in game, UI or marketing.
- MIT code, CC BY 4.0 docs/assets, REUSE-compliant; extend the RTV ledger rows (`content/LICENSES.md`, `REUSE.toml`) from art-only to scripts/scenes/audio, same unknown origin and probation status.
- Branch from `dev`, PR into `dev`; no commit or push without developer approval — leave every task uncommitted in the working tree and report files changed instead of committing.
- `tools/ci/run_tests.sh` green (except the recorded pre-existing list) and `reuse lint` pass before push.
- `docs/architecture.md` rewritten in this work with the why stated; `docs/handoff.md` updated.
- Sandbox runs physics at Godot default 60 ticks with no frame cap — ships as-is.

## Review Focus

- Suppressed shot heard at loud radius: fire an MP5SD/VSS next to a guard, assert the noise event radius is the quiet class, not 80 m — pinned in Task 5 by a scenario test firing both variants past a listener.
- Old checkpoint save loaded into the new schema: assert it is rejected-or-migrated explicitly, never silently half-loaded — pinned in Task 7 by a test loading a schema-3 payload.
- Guard raycast against a leaning/crouched player: assert hits register on the sandbox capsule in both stances — pinned in Task 4 by a scenario test firing at stand and crouch poses.
- Checkpoint saved mid-reload or mid-jam-clear: assert reload re-enters clean and jam restores jammed-but-clearable, never bricked or silently cleared — pinned in Task 7 by a round-trip test at both states.
- PIP scope up while pausing: assert the SubViewport disables with the aim state and no viewport leaks across pause/resume — pinned in Task 6 by a pause-during-ADS test.

---

### Task 1: Baseline, verbatim copy, closure scan

**Files:**
- Create: `scripts/`, `weapons/`, `attachments/`, `audio/`, `character/`, `resources/`, `shaders/`, `textures/`, `scenes/core.tscn` + `scenes/loadout_menu.tscn` copies from `rtv_sandbox/` at `15ffe8c` (plus `scripts/range/Loadout.gd` + `scripts/range/LoadoutMenu.gd` ONLY — the kept Tab menu's code; Hud/Range/Target/Surface stay cut); `tests/sandbox/` copy of sandbox `tests/` + `run_all.sh` (full suite; range-dependent failures are expected and pre-filed, not fixed)
- Create: `docs/superpowers/specs/2026-12-01-sandbox-character-rehost-design.md` already exists (spec, read-only here)
- Test: `tools/ci/run_tests.sh` (existing) and `tests/sandbox/run_all.sh`

**Interfaces:**
- Consumes: `rtv_sandbox/` working tree at pinned commit `15ffe8c`
- Produces: `BASELINE.md` (in plan workspace): pinned rev, per-file SHA list, closure-scan table, first-run failure baselines for both runners

- [ ] **Step 1: Record the baseline and copy byte-identical**

Copy the spec's verbatim-copy list (scripts/player, scripts/rig, scripts/data, scripts/audio, resources 4 files, audio tree + Mixer.tres, scenes/core.tscn, weapons 29, attachments, character, shaders 9 + Lighting include, textures/global, tests + runner) preserving sandbox-relative paths. Write per-file SHA256 list to the workspace `BASELINE.md`.

- [ ] **Step 2: Closure-scan every `res://` reference in the copies**

Grep all `ExtResource`/`preload`/`load(` paths in the copied files; list every reference pointing at cut content (range scene, tools, inventory UI, old `data/*.tres`); rule stub/cut/vendor per reference into `BASELINE.md`. No silent references remain.

- [ ] **Step 3: Run both suites and record the pre-existing list**

Run: `bash tests/sandbox/run_all.sh` — record failures as the sandbox baseline.
Run: `tools/ci/run_tests.sh` — record failures as the repo baseline.
Expected: both run to completion; failures filed verbatim in `BASELINE.md` (these are "pre-existing", never to be re-attributed later).

- [ ] **Step 4: Report (no commit per Global Constraints)**

Report files changed (new copies only) and both baseline failure lists.

### Task 2: project.godot merge, input map, boot to character

**Files:**
- Modify: `project.godot` ([input] merge, [audio] Mixer.tres, [shader_globals], [autoload] order, [display]/[window] + [rendering] kept, G `interact_use` action — E is sandbox lean_R, controller ruling 2026-12-01 — F1 debug console action)
- Test: `tests/sandbox/` boot check + new `tests/scenarios/test_rehost_boot.gd`

**Interfaces:**
- Consumes: Task 1 copies; sandbox `[input]` names win for character verbs, lone-asset names kept for shell verbs (spec rule)
- Produces: final merged input map (documented in handoff); bootable `scenes/core.tscn` in an empty test level

- [ ] **Step 1: Write the failing boot test**

```gdscript
func test_core_boots_with_sandbox_camera_and_mixer() -> void:
    var core := auto_free(preload("res://scenes/core.tscn").instantiate())
    add_child(core)
    assert_object(core.get_node_or_null("Controller")).is_not_null()
    assert_float((core.get_node("Camera") as Camera3D).fov).is_equal_approx(70.0, 0.5)
    assert_bool(InputMap.has_action(&"inspect")).is_true()
    assert_bool(InputMap.has_action(&"interact_use")).is_true()
```

- [ ] **Step 2: Run it to verify it fails**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_boot.gd`
Expected: FAIL (actions/scenes missing).

- [ ] **Step 3: Merge `project.godot` per the spec rule and boot `core.tscn`**

Sandbox wins [input]/[audio]/[shader_globals]/physics-default; lone-asset wins display/rendering/layers/autoloads. Add E `interact_use`, F1 console. No 1/2/3 slots. Verify camera runs at GameData `baseFOV` 70 in game.

- [ ] **Step 3b: Scoped warnings relief (controller ruling — spec's merge rule refined)**

Enumerate the EXACT warning IDs failing on sandbox copies (from real error lines, e.g. untyped/inferred declaration family); set precisely those to warn (`1`) in `[debug]` with a comment block (rehost: sandbox sources are upstream dynamically-typed style; new lone-asset-side code stays typed via review). Every other warning stays error. Never blanket-relax.

- [ ] **Step 4: Retire the old character systems**

Delete `game/player/`, `game/weapons/` framework (`weapon.gd`, `weapon_logic.gd`, spread/sway/recoil/rules, `ballistics_system.gd`, tracers), `game/audio/` service + `sound_bank`, `game/inventory/`, `FpsArms`, old viewmodels, `InputIntent` + `player_input.gd`. Grep the tree for references to the deleted paths and fix or cut each hit (AI/arena/mission hits are rewired in Tasks 3–7; anything else is deleted with its owner).

- [ ] **Step 5: Run boot + sandbox suite**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_boot.gd` — Expected: PASS.
Run: `bash tests/sandbox/run_all.sh` — Expected: same failures as `BASELINE.md`, none new.

- [ ] **Step 6: Report (no commit)**

### Task 3: Arena under the sandbox capsule

**Files:**
- Modify: `arena/` (moved graybox course, compound art, navmesh, bake script from `game/levels` + `content/environment`), `movement_course.tscn` player spawn → sandbox `core.tscn` instance
- Test: extend `tests/scenarios/test_rehost_boot.gd` (walkthrough asserts)

**Interfaces:**
- Consumes: Task 2 bootable core; sandbox capsule r0.3 h1.85/1.2; door rule ≥2.0 m wide, ≥2.6 m high
- Produces: rebaked navmesh valid for the sandbox agent radius; spawn transform

- [ ] **Step 1: Write the failing walkthrough test**

```gdscript
func test_capsule_fits_all_doorways_and_navmesh_bakes() -> void:
    assert_bool(doorway_clearances_min()).is_greater_equal(2.0)
    assert_bool(navmesh_bake_succeeds()).is_true()
```

- [ ] **Step 2: Run it to verify it fails**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_boot.gd`
Expected: FAIL (arena not rehomed / spawn missing).

- [ ] **Step 3: Rehome arena, verify capsule fit, rebake navmesh**

Move arena + props + bake tooling; measure capsule vs every doorway/cover; rebake with the existing bake script; instance sandbox core at the course start; delete old player spawn.

- [ ] **Step 4: Run walkthrough + sandbox suite**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_boot.gd` — Expected: PASS.
Run: `bash tests/sandbox/run_all.sh` — Expected: baseline only.

- [ ] **Step 5: Report (no commit)**

### Task 4: Damage both directions

**Files:**
- Create: `ai/guard_take_hit.gd` (`take_hit(damage: float, hit_point: Vector3, hit_distance: float) -> void` shim → `HealthComponent.apply_damage`)
- Modify: player body to carry `HealthComponent` + `OperativeCondition` (display); guard death path unchanged; death routes to Game flow
- Test: `tests/scenarios/test_rehost_damage.gd`

**Interfaces:**
- Consumes: sandbox `WeaponRig` raycast call shape; `HealthComponent.apply_damage(info: DamageInfo) -> float`
- Produces: `take_hit` shim used by all guards; player HP/death contract for Task 7 saves

- [ ] **Step 1: Write failing damage tests**

```gdscript
func test_sandbox_raycast_damages_guard_through_shim() -> void:
    guard.take_hit(40.0, Vector3.ZERO, 10.0)
    assert_float(guard.health()).is_less(100.0)
func test_guard_fire_kills_player_and_routes_death() -> void:
    assert_bool(player_died_and_flow_saw_death()).is_true()
```

- [ ] **Step 2: Run them to verify they fail**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_damage.gd`
Expected: FAIL (shim/health missing).

- [ ] **Step 3: Implement shim + player health + stand/crouch coverage**

Shim converts to `DamageInfo` (hit zones kept); player gets `HealthComponent`, fall (sandbox `Damage.gd`) and bullets stack without double-count; cover stand and crouch capsule poses in the scenario (Review Focus row 3).

- [ ] **Step 4: Run damage + sandbox suites**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_damage.gd` — Expected: PASS.
Run: `bash tests/sandbox/run_all.sh` — Expected: baseline only.

- [ ] **Step 5: Report (no commit)**

### Task 5: Perception and noise bridges

**Files:**
- Create: `ai/sandbox_exposure_bridge.gd` (GameData flags → exposure/perception inputs; no guard-rule changes), noise intercept at `AudioInstance2D` spawn for `PlayFire` pairs → `NoiseSystem.emit_noise(&"shot", muzzle_world, radius_m, body)` with 14–18 m suppressed (`activeMuzzle != null`) else 80 m
- Test: `tests/unit/test_sandbox_exposure_bridge.gd`, extend `tests/scenarios/test_rehost_damage.gd` (hearing asserts)

**Interfaces:**
- Consumes: `GameData` flags (`weaponPosition`, `isFiring`, `isAiming`, stance); rig `activeMuzzle`; uniform `References/Muzzle`; `NoiseSystem.emit_noise(type: StringName, position: Vector3, radius_m: float, source: Node) -> NoiseEvent`
- Produces: exposure values consumed unchanged by guard rules; noise events with correct class per variant (Review Focus row 1: MP5SD/VSS quiet test lives here)

- [ ] **Step 1: Write failing bridge tests**

```gdscript
func test_suppressed_shot_emits_quiet_radius() -> void:
    assert_float(bridge.shot_radius(fitted_suppressor := true)).is_less_equal(18.0)
func test_firing_stance_maps_to_full_exposure() -> void:
    assert_float(bridge.stance_factor(game_data)).is_equal(1.0)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `tools/ci/run_tests.sh res://tests/unit/test_sandbox_exposure_bridge.gd`
Expected: FAIL (bridge missing).

- [ ] **Step 3: Implement bridge + intercept, guard rules untouched**

Muzzle world position from the firing rig's `References/Muzzle`; tails ride with the pair (no separate event); movement/crouch/aim map onto existing exposure inputs.

- [ ] **Step 4: Run bridge + hearing + sandbox suites**

Run both test files — Expected: PASS, including loud-vs-quiet variant asserts. `bash tests/sandbox/run_all.sh` — Expected: baseline only.

- [ ] **Step 5: Report (no commit)**

### Task 6: HUD-minimal, Tab loadout, PIP/pause

**Files:**
- Create: `ui-min/` (title, pause, death, HUD: ammo/chamber/mode/condition from SlotData, health, objective, detection)
- Modify: `ArmsViewmodel.set_pip` drive already in rigs (no change); pause path disables PIP with aim state
- Test: extend `tests/scenarios/test_rehost_boot.gd` (HUD reads, Tab equip, pause-during-ADS)

**Interfaces:**
- Consumes: equipped rig's `SlotData`; `WeaponRig` reload/jam flags
- Produces: HUD contract for Task 7 (objective/death screens); persist nothing (aim state transient)

- [ ] **Step 1: Write failing HUD/loadout tests**

```gdscript
func test_hud_shows_slotdata_rounds_and_jam() -> void:
    assert_str(hud.ammo_text()).is_equal("29 / 30")
func test_tab_equip_swaps_rig_and_refills() -> void:
    assert_int(rig.slot_data.amount()).is_equal(magazine_size)
func test_pip_disables_across_pause() -> void:
    assert_bool(no_viewport_leaks_after_resume()).is_true()
```

- [ ] **Step 2: Run them to verify they fail**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_boot.gd`
Expected: FAIL.

- [ ] **Step 3: Implement ui-min + Tab wiring + PIP pause handling**

Read-only SlotData polling per frame; Tab menu is the kept sandbox `LoadoutMenu`; PIP enable gated on aim state so pause/resume cannot leak viewports (Review Focus row 5).

- [ ] **Step 4: Run HUD + sandbox suites**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_boot.gd` — Expected: PASS. `bash tests/sandbox/run_all.sh` — Expected: baseline only.

- [ ] **Step 5: Report (no commit)**

### Task 7: Mission loop, saves-new, Game flow

**Files:**
- Modify: `mission/` (terminal 4 s hold on E, objectives from `data/missions/m1_prototype.tres`, extraction), `game-shell/` flow (spawn, death/restart), new checkpoint schema over SlotData/GameData/mission/guard/world state
- Test: `tests/scenarios/test_rehost_mission.gd`

**Interfaces:**
- Consumes: Task 4 HP/death contract; Task 6 HUD/flow screens; existing mission values (terminal 4 s, 6 m noise; door 10 m)
- Produces: save/load round-trip contract (jammed-but-clearable and mid-reload states — Review Focus row 4); explicit rejection of old schema-3 payloads (Review Focus row 2)

- [ ] **Step 1: Write failing mission/save tests**

```gdscript
func test_checkpoint_restores_jammed_but_clearable() -> void:
    assert_bool(loaded.gun_is_jammed_and_clearable()).is_true()
func test_old_schema3_save_is_rejected_explicitly() -> void:
    assert_str(load_result.error()).is_not_empty()
```

- [ ] **Step 2: Run them to verify they fail**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_mission.gd`
Expected: FAIL.

- [ ] **Step 3: Implement mission rewire + new save schema + flow**

Terminal hold on E, extraction, death→flow, checkpoints; old saves rejected with message (never half-loaded).

- [ ] **Step 4: Run mission + full suites**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_mission.gd` — Expected: PASS. Full `tools/ci/run_tests.sh` — Expected: green except recorded pre-existing list.

- [ ] **Step 5: Report (no commit)**

### Task 8: Suites green, screenshot parity, docs, budgets

**Files:**
- Modify: `docs/architecture.md` (rewrite with why), `docs/handoff.md`, `content/LICENSES.md` + `REUSE.toml` (scripts/scenes/audio rows); validation plates at 25 m in graybox (plan step from spec)
- Test: `tests/scenarios/test_rehost_parity.gd` (pose/size structural asserts, not pixels)

**Interfaces:**
- Consumes: all prior tasks; `tools/ci/check_budgets.sh`
- Produces: releasable branch state; playtest checklist entry

- [ ] **Step 1: Write failing parity tests**

```gdscript
func test_hip_pose_matches_sandbox_high_within_tolerance() -> void:
    assert_vector(hip_position()).is_equal_approx(Vector3(0.05, -0.06, -0.14), 0.01)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `tools/ci/run_tests.sh res://tests/scenarios/test_rehost_parity.gd`
Expected: FAIL (until rigs verified in place).

- [ ] **Step 3: Place validation plates, verify structure, write docs**

Two plates at 25 m in the graybox; structural parity asserted by the Task 8 test (poses/FOV numbers, not pixels). Pixel-vs-sandbox-capture judgment is the developer's playtest, not this step — record the capture procedure in the handoff instead. Rewrite architecture (why stated), update handoff + ledger rows; file the final pre-existing list.

- [ ] **Step 4: Run everything**

Run: `tools/ci/run_tests.sh` — Expected: green except recorded pre-existing.
Run: `bash tests/sandbox/run_all.sh` — Expected: baseline only.
Run: `reuse lint` — Expected: pass.
Run: `tools/ci/check_budgets.sh` — Expected: pass (no new art added).

- [ ] **Step 5: Report (no commit) — branch ready for developer playtest + approval to merge**
