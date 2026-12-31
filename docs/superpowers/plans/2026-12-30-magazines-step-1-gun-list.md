<!--
SPDX-FileCopyrightText: 2026 Lone Asset contributors
SPDX-License-Identifier: CC-BY-4.0
-->

# Magazines step 1 (gun list and magazine families) Implementation Plan

> **For agentic workers:** execute inline with superpowers:executing-plans. Steps use checkbox syntax.

**Goal:** Cut the game to 13 guns and give each gun the data that says which magazines and bullets it takes.

**Architecture:** `Loadout.GUNS` stays the only gun registry. `WeaponData` gets `magazineFamily`; `caliber` already exists and is made consistent. Removed guns stay in the repository and are left out of the exports.

**Tech Stack:** Godot 4.7.2, typed GDScript, gdUnit4.

**Spec:** `docs/superpowers/specs/2026-12-30-magazines-loot-gun-swap-design.md`, sections 1 and 7. Steps 2 to 4 get their own plans after the developer has played the step before.

## Global Constraints

- No commit or push until the developer approves; work stays in the working tree on `feat/magazines-and-loot`.
- Rules in pure `*_rules.gd` classes, numbers in `.tres`.
- `reuse lint` and all unit and scenario tests pass.

### Task 1: Gun list and data

**Files:** `scripts/data/WeaponData.gd`, `scripts/range/Loadout.gd`, `weapons/*/<gun>.tres`, `game/weapons/bullet_settings.gd`, `export_presets.cfg`; tests `tests/unit/test_gun_list.gd` (new), `test_auto_reload.gd`, `test_loadout_screen.gd`, `test_rehost_damage.gd`.

**Produces:** `WeaponData.magazineFamily: String` ("" = loads single rounds). Step 2 matches magazines with it and bullets with `WeaponData.caliber`.

- [ ] Write `test_gun_list.gd`: the 13 ids; family, calibre and capacity per gun; guns of one family share calibre and capacity; only manual guns have no family; both export presets leave out exactly the gun folders that are not in the list.
- [ ] Run it, see it fail.
- [ ] Add the field, set the data, cut `GUNS`, extend `exclude_filter`, write `9x19` and `9x18` with an x and drop the replacement in `BulletSettings.caliber`.
- [ ] Move tests from removed guns to kept ones; run them.

### Task 2: Saves that name a removed gun

**Files:** `game/save/sandbox_checkpoint.gd`; test `tests/scenarios/test_rehost_mission.gd`.

Today `equip` refuses an unknown gun, but the saved rounds are then put into the start gun (70 rounds of a KP-31 in an AK-12).

- [ ] Write a test: a checkpoint and a profile naming `kp31` with 70 rounds give the untouched start gun, and health is still restored.
- [ ] Run it, see it fail.
- [ ] One shared `_restore_gun(controller, loadout, rig_data)` for `apply` and `apply_profile`; it leaves the gun alone when `Loadout.GUNS` does not have it.
- [ ] Run it, see it pass.

### Task 3: Documents and full check

- [ ] `docs/architecture.md` (13 guns in the game), `docs/handoff.md`.
- [ ] All suites, smoke test, `reuse lint`; export and compare the build size.
