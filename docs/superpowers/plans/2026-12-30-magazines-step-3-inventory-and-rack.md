<!--
SPDX-FileCopyrightText: 2026 Lone Asset contributors
SPDX-License-Identifier: CC-BY-4.0
-->

# Magazines step 3 (inventory screen and weapon rack) Implementation Plan

> **For agentic workers:** execute inline with superpowers:executing-plans. Steps use checkbox syntax.

**Goal:** Tab shows the magazines and bullets the player carries and lets them work on them; guns come from a weapon rack at the start of the course.

**Architecture:** `MagazineWork` (pure) moves one bullet at a time between a magazine and the bullets of `CarriedAmmo`. `InventoryScreen` shows the supply of the rig in hand and holds no ammunition itself. The old gun list (`LoadoutMenu`) stays as it is, but the `WeaponRack` opens it. Both screens share `GlassScreen` (open, close, freeze, mouse).

**Tech Stack:** Godot 4.7.2, typed GDScript, gdUnit4.

**Spec:** `docs/superpowers/specs/2026-12-30-magazines-loot-gun-swap-design.md`, section 3 and the filling rules of section 2.

## Global Constraints

- 0.2 s per bullet (`bullet_move_s` in `data/weapons/reload.tres`). Stopping keeps what is already moved.
- Closing the screen, being hit or dying stops the work. The game keeps running.
- No action creates or loses rounds, except dropping a magazine, which is gone for good.
- The rack hands out a gun with a full starting supply; it replaces the ammunition carried.
- The screen fits 1920x1080 inside the 67 px margin.
- No commit until the developer approves.

### Task 1: Ammunition work

**Files:** `game/weapons/carried_ammo.gd`, `game/weapons/magazine_work.gd`, `game/weapons/reload_settings.gd`, `data/weapons/reload.tres`, `game/ui/inventory/inventory_rules.gd`; tests `test_carried_ammo.gd`, `test_magazine_work.gd`.

**Produces:** `CarriedAmmo.fill_one(m) -> bool`, `empty_one(m) -> bool`, `drop(m)`, `swap(data, in_gun, keep_old, chosen = null) -> int`; `MagazineWork.start(supply, m, filling)`, `advance(delta) -> int`, `is_done() -> bool`; `InventoryRules.fill_hint/empty_hint/load_hint -> String` ("" = allowed).

- [ ] Tests, then code.

### Task 2: The rig

**Files:** `scripts/rig/WeaponRig.gd`, `scripts/range/Loadout.gd`, `game/weapons/ammo_rules.gd`; test `test_auto_reload.gd`.

- [ ] `CanLoadMagazine()` and `LoadMagazine(m)`: reload with one chosen magazine.
- [ ] An empty reload takes the chambered round out of the magazine (it used to create one).
- [ ] `Loadout.equip` always gives a full kit; the "share of the kit" rule of 2026-12-27 goes.

### Task 3: Screens and rack

**Files:** `game/ui/theme/glass_screen.gd`, `scripts/range/LoadoutMenu.gd`, `game/ui/inventory/*.gd`, `game/interaction/weapon_rack.{gd,tscn}`, `data/interaction/weapon_rack.tres`, `game/interaction/interactor.gd` (no use key behind an open screen), `arena/movement_course.{gd,tscn}`; tests `test_loadout_screen.gd`, `test_inventory_screen.gd`.

- [ ] Tests, then code, then look at both screens and the rack in the running game.

### Task 4: Texts, documents, full check

**Files:** `controls_text.gd`, `title_screen.gd`, `docs/architecture.md`, `docs/handoff.md`.

- [ ] All unit and scenario suites, smoke test, `reuse lint`. Report and wait.
