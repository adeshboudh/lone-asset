<!--
SPDX-FileCopyrightText: 2026 Lone Asset contributors
SPDX-License-Identifier: CC-BY-4.0
-->

# Magazines step 2 (carried ammunition) Implementation Plan

> **For agentic workers:** execute inline with superpowers:executing-plans. Steps use checkbox syntax.

**Goal:** The player carries magazines and bullets that fit some guns and not others, and they stay when the gun changes.

**Architecture:** `CarriedAmmo` (pure) holds the supply. The rig in hand has it as `supply`, and `Loadout.equip` hands the same object to the next rig. `WeaponRig.magazines` and `reserveAmmo` become views of the part that fits this gun, so reload rules and HUD keep working on them.

**Tech Stack:** Godot 4.7.2, typed GDScript, gdUnit4.

**Spec:** `docs/superpowers/specs/2026-12-30-magazines-loot-gun-swap-design.md`, sections 2 and 6 (player part).

## Global Constraints

- 8 magazine slots, 300 bullets per calibre, start 3 full spare magazines or 60 bullets (`data/weapons/reload.tres`).
- No action creates or loses rounds.
- Checkpoint schema 6, older ones rejected.
- No commit until the developer approves.

## Until step 3

The Tab screen still offers every gun. A gun of the same family keeps the supply and the rounds in the gun. Any other gun still gets the share of its kit that is left (rule of 2026-12-27), so Tab never refills. The weapon rack replaces this in step 3.

### Task 1: `Magazine` and `CarriedAmmo`

**Files:** `game/weapons/magazine.gd`, `game/weapons/carried_ammo.gd`, `game/weapons/reload_settings.gd`, `data/weapons/reload.tres`; test `tests/unit/test_carried_ammo.gd`.

**Produces:** `Magazine.of(data, rounds)`, `Magazine.fits(data)`; `CarriedAmmo.add_magazine(m) -> bool`, `rounds_for(data) -> Array[int]`, `swap(data, in_gun, keep_old) -> int` (-1 when nothing fits), `bullets_of(caliber) -> int`, `add_bullets(caliber, count) -> int` (how many fitted), `take_bullet(caliber) -> bool`, `save_state()`, `load_state(data)`.

- [ ] Tests, then code.

### Task 2: Rig, loadout, HUD

**Files:** `scripts/rig/WeaponRig.gd`, `scripts/range/Loadout.gd`, `ui-min/min_hud.gd`; tests `test_auto_reload.gd`, `test_loadout_screen.gd`, `test_hud.gd`.

- [ ] The rig reloads from `supply`; the empty magazine goes back to it. The HUD counts only magazines with rounds.
- [ ] AKM to RK-95 keeps magazines, rounds in the gun and the total.

### Task 3: Saves

**Files:** `game/save/sandbox_checkpoint.gd`, `save_rules.gd`, `profile_rules.gd`; tests `test_rehost_mission.gd`, `test_save_rules.gd`.

- [ ] `player.supply` replaces `reserve_magazines`, `magazines` and `reserve_ammo`; schema 6, profile version 3.

### Task 4: Documents and full check

- [ ] `docs/architecture.md`, `docs/handoff.md`; all suites, smoke test, `reuse lint`.
