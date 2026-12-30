<!--
SPDX-FileCopyrightText: 2026 Lone Asset contributors
SPDX-License-Identifier: CC-BY-4.0
-->

# Magazines, bullets, body search and gun swap: design

Date: 2026-12-30. Status: draft, waiting for the developer's review. No code written yet.

## Goal

Ammunition is something the player carries, finds and has to manage. Magazines and bullets fit some guns and not others. Dead guards leave what they really had, and the player can take a dead guard's gun in exchange for their own.

The behaviour is inspired by how other survival shooters handle magazines. All code is written for this project; none is copied.

## Words

- **Magazine**: the box that goes into the gun. Has a family (which guns take it), a calibre and a round count.
- **Bullets**: loose rounds of one calibre.

## 1. Guns

13 of the 29 guns stay.

| Calibre | Guns | Magazine family |
|---|---|---|
| 7.62x39 | AKM, RK-95 | `ak_762`, 30 rounds |
| 5.45x39 | AK-12, AKS-74U | `ak_545`, 30 rounds |
| .223 | M4A1, MK18 | `stanag`, 30 rounds |
| 9x19 | MP5SD, MP5 | `mp5`, 30 rounds |
| 9x19 | Glock 17 | `glock_9`, 17 rounds |
| 7.62x54R | SVD | `svd`, 10 rounds |
| 7.62x54R | Mosin | none, loads single bullets |
| 9x39 | VSS | `vss`, 20 rounds |
| 12/70 | Remington 870 | none, loads single shells |

Removed: HK416, KAR-21 (.223 and .308), M78, RK-62, RK-62M, M28, M28 MOD, MP5K, MP7, KP-31, Jatimatic, Colt 1911, HP-DA, Makarov, P320.

- "Removed" means: out of `Loadout.GUNS`, and out of both export presets through `exclude_filter`. The files stay in the repository, so a gun can come back. No kept gun uses a file from a removed gun's folder.
- `WeaponData` gets a `magazineFamily` field; empty means the gun loads single rounds. The calibre text is made consistent (`9×19` becomes `9x19`).
- Tests that use a removed gun move to a kept one.

## 2. Carried ammunition

`CarriedAmmo` (pure class, `game/weapons/`) holds the player's supply:

- up to 8 spare magazines, each `{family, rounds}`;
- bullets per calibre, up to 300 each.

It belongs to `Loadout`, not to the gun, so it survives a gun swap. `WeaponRig` asks it for a magazine or a bullet instead of using its own `magazines` and `reserveAmmo`. This extends the one existing ammunition path; there is no second one.

Rules (`AmmoRules`, unit-tested):

- A reload takes the fullest magazine whose family fits, and only if it has more rounds than the one in the gun.
- The old magazine goes back to the supply, also when it is empty. Today empty ones are lost.
- Filling moves one bullet at a time from the supply into a magazine of the same calibre, 0.2 s each. Emptying is the reverse. Stopping keeps what is already moved.
- Bolt guns and the shotgun use bullets directly.
- No action ever creates or loses rounds. A test checks the total before and after every action.

Limits, times and the starting supply are in `data/weapons/`. The start stays as today: 3 full spare magazines, or 60 bullets for guns that load single rounds.

The HUD shows only magazines and bullets that fit the gun in hand.

## 3. Inventory screen

Tab opens it. The game keeps running, as today.

- Left: the gun in hand, its attachments, magazine and rounds.
- Right: the 8 magazine slots, and the bullets by calibre.
- Actions: fill a magazine, empty it, drop it, put it into the gun. Magazines that do not fit the gun are dimmed.
- Closing the screen, being hit or dying stops filling.

The list of all guns leaves the Tab screen. It opens from a weapon rack at the start of the training course, which hands out a gun with a full starting supply. The F1 console can still give any gun in debug builds.

## 4. Guards' supply and searching bodies

- A guard starts with 30 rounds in the rifle and 3 full spare magazines (`GuardProfile`). A reload uses one; a partly used magazine goes back to the spares.
- A guard with nothing left stays in the fight and moves between positions, but cannot fire.
- Looking at a dead guard shows "Search". F takes the spare magazines, as many as fit. The rest stays on the body, and the HUD says what was taken or that the slots are full.
- A body is searchable once it lies still, at the place where it came to rest.

## 5. Swapping guns

- The player carries one gun. F on a gun on the ground swaps it with the one in hand.
- The gun on the ground keeps its rounds, chamber, condition, jam and attachments. The player's old gun lands where the other one lay. Spare magazines and bullets stay with the player.
- A dead guard's rifle is an AKM with exactly the rounds the guard had left. If the guard died while reloading an empty rifle, it is empty.
- Swapping is not possible while reloading or clearing a jam.
- `DroppedGun` is one scene for every gun. It needs a still model of each of the 13 guns without arms; the step in `build_soldier.gd` that makes the guard's AKM is extended to make them.

## 6. Saves

The checkpoint schema goes from 5 to 6. It adds the carried supply, each guard's rounds and spares, what is left on each body, and guns on the ground. Older checkpoints are rejected, as the project already does. A carry-over profile that names a removed gun starts with the start gun.

Known fault that touches this: the forest loads after a save is applied, so guards killed at the post come back alive. Their loot would come back too, which would give endless ammunition. This fault is therefore fixed in step 4.

## 7. Steps

Each step can be played and approved on its own.

1. Gun list, magazine families, calibre names, export filter.
2. `CarriedAmmo`, reloading from it, HUD, saves for the player's supply.
3. Inventory screen and weapon rack.
4. Guards' supply, body search, gun swap, saves for guards and guns on the ground, forest save fix.

## 8. Tests

- Unit: fit by family and calibre, best magazine, filling and emptying, limits, round totals.
- Scenario: reload with a shared magazine (AKM to RK-95) and refusal of a wrong one; bullets shared between Glock and MP5; searching a body with free and with full slots; swapping there and back keeps both guns' state; save and load of all of it; the screen fits 1920x1080.

## 9. Documents to change

`docs/architecture.md` lists the inventory, pickups and guard loot as retired. Steps 2 to 4 change that entry: they return as an extension of the one weapon system, not beside it. Also `docs/handoff.md`, and `content/LICENSES.md` and `REUSE.toml` for the new still models.

## Not included

Two guns at once, weight or a grid, several bullet types per calibre, random loot, guards with guns other than the AKM, guards picking up guns, medical items.
