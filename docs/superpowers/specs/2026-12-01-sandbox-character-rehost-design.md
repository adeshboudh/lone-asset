<!--
SPDX-FileCopyrightText: 2026 Lone Asset contributors
SPDX-License-Identifier: CC-BY-4.0
-->

# Sandbox-character rehost — design

## Intent and why

The RTV port approximated the sandbox: our class-default hip depth (32 cm) and
ADS depth (24 cm) against the sandbox's measured poses (14 cm hip, 12 cm aim),
plus our FOV 80 against its 70, render every gun ~2.5× smaller and off-axis.
Tuning offsets per gun narrows it but never reaches exact, because the gap is
structural: different pose numbers, different FOV, different motion code.

So the rule flips. Everything character-related comes from `rtv_sandbox/`
verbatim — Controller/camera chain, all 29 WeaponRigs with motion layers and
AnimationTrees, GameData/SlotData, AudioInstance2D + mixer + library, Tab
loadout, character materials. From lone-asset come only the arena (graybox
course + compound art), the guard AI, and props. The lone-asset folder is
restructured around that (explicitly authorized 2026-12-01).

## Goals

- Gun position, scale and motion match the sandbox pixel-close: same poses,
  same FOV behavior, same clips, same sounds, verified by side-by-side
  screenshots (hip, ADS, aimed through Kobra and ACOG at a 25 m plate).
- Playable loop in the arena: spawn with loadout, guard bots patrol/react/
  shoot back, terminal download, extraction, death and restart.
- Guards keep their brains (states, suspicion, patrols, search) and kill the
  player; the player kills them through the sandbox raycast.
- One brain only: the sandbox character stack. No parallel lone-asset
  player/weapon/audio systems beside it.
- Green means: sandbox `tests/run_all.sh` green in-repo AND full
  `tools/ci/run_tests.sh` green except a recorded pre-existing list. Plan
  step 0 records that baseline on the rehost branch (run once, file the
  failures) so new vs old is never argued again. Screenshot parity needs two
  plates at 25 m in the graybox (plan step — the range plates stay behind);
  tolerance is judged by the developer at playtest, not by a pixel metric.

## Non-goals

- Training range: `scenes/range.tscn`, target plates and their HUD/status text
  stay in the sandbox. (Its `core.tscn` player/camera chain is the kept part.)
  The Tab menu is ONE menu — the sandbox loadout menu (gun list +
  optic/muzzle/laser dropdowns + Apply) — and it is kept, not cut; earlier
  "gun-list" wording meant this same menu.
- Sandbox scaffolding: `tools/` importers, `code_map`, `docs/`, Makefile.
- Inventory UI, pouch/backpack screens, magazine filling/unloading, ammo
  crafting: cut. Ammo is the sandbox reserve model (magazines + loose rounds
  counters). The data files (`data/ammo`, `data/magazines`) may feed reserve
  tuning later but no UI is built for them in this work.
- Old projectile ballistics, tracers, penetration, ricochet, flipbook impact
  puffs, muzzle-light exposure: cut with the old Weapon. Sandbox Raycast +
  its marker/impact sound is the shot model.
- `FpsArms`, old viewmodels, `clip_builder`, `ArmsViewmodel` gun-driving role
  (a display-only body copy may survive for shadows — builder decides).
- Web export, macOS build, code signing (unchanged policy).

## Anti-goals

- Two character brains. `WeaponRig`/`Controller`/`GameData` are the only
  player/weapon authority; lone-asset `game/player`, `game/weapons`
  (framework), `game/audio` service and `sound_bank` do not survive beside
  them. (EventBus survives for AI/arena/mission only — see seams.)
- Another game's name anywhere in game, UI or marketing (unchanged hard rule).
- Silent behavior loss: every cut above is listed here, not discovered.

## Constraints

- Desktop only (Windows, Linux). Godot 4.7.2, typed GDScript.
- MIT code, CC BY 4.0 original docs/assets, REUSE-compliant. The RTV ledger
  rows (`content/LICENSES.md`, `REUSE.toml`) extend from art-only to
  scripts/scenes/audio: same unknown origin, same probation-then-replace
  status. No new licence burden (same source).
- Branch from `dev`, PR into `dev`; no commit/push without developer
  approval; `tools/ci/run_tests.sh` + `reuse lint` before push.
- `docs/architecture.md` is rewritten in the same work (it currently mandates
  the systems being retired) with the why stated; `docs/handoff.md` updated.
- Sandbox runs physics at Godot default 60 ticks and sets no frame cap; that
  ships as-is (exact config). AI tick assumptions are re-verified, not
  retuned, in this work.

## Approaches considered

1. **Sandbox brain, restructured folder (chosen).** Verbatim character stack;
   arena/AI/props/mission-essentials adapted onto it; old character systems
   retired. Exact feel, biggest diff, matches the authorization.
2. **Shell-preserving transplant (rejected).** Keep Game flow/EventBus/saves/
   HUD/inventory, swap player/weapon guts behind current interfaces. Keeps M1
   features but every adapter dilutes "exact" — and the gun pose would still
   pass through our Weapon layer, which is the complained-about part.
3. **Spike first (rejected).** Throwaway arena+bots integration to prove the
   combination, then plan. Cheapest learning, but the developer already
   approved the full restructure twice; a spike only delays it.

## Target layout (top level after restructure)

Sandbox files land at sandbox-relative paths so future diffs against
`rtv_sandbox/` stay trivial (`scripts/`, `weapons/`, `attachments/`,
`audio/`, `character/`, `resources/`, `shaders/`, `textures/`, `scenes/`
for `core.tscn` only). Lone-asset keeps: `arena/` (graybox course, compound
art, navmesh, bake script), `ai/` (guard brain/states/perception/navigation/
profiles), `props/` (kits, materials), `mission/` (terminal, objectives,
extraction, checkpoints-rebuilt, saves-new), `ui-min/` (title, pause, death,
minimal HUD), `game-shell/` (flow, settings, benchmark). `data/` keeps only
what the kept systems read (missions, guard profiles, surfaces for footstep
mapping, damage numbers); weapon/ammo/magazine/inventory `.tres` retire with
their systems. `tools/` keeps export/CI/budget scripts; the RTV importer
retires (nothing left to import — art already normalized under
`content/weapons/rtv/`, and rigs reference it by the copied layout).

## Verbatim-copy list (sandbox → repo, byte-identical at copy, then owned)

Baseline: `rtv_sandbox/` at commit `15ffe8c` (re-pin at plan start if it moved).
"Byte-identical" is enforced once, at copy time, by diffing each file against
the baseline (my call — this keeps future sandbox diffs trivial). After that
the copies are owned: path, autoload, input and layer fixes land in place,
each recorded in the handoff. Plan step 0 scans every `res://` reference in
the verbatim files for anything pointing at cut content (range scene, Tab
menu assets aside — the menu is kept, see below — tools, inventory UI) and
rules stub/cut/vendor per reference. Nothing on the cut list may be
referenced silently.

`scripts/player/` (Controller, Camera, Lean, Riser, Damage, CameraNoise,
Core, stand_ins), `scripts/rig/` (WeaponRig, Handling/Sway/Noise/Tilt/
Impulse/Recoil, Optic, PIPCamera, Laser, gun_materials), `scripts/data/`
(ItemData, WeaponData, AttachmentData, SlotData, GameData, AudioEvent;
Knife/Grenade/FishingData only as Handling type-check deps),
`scripts/audio/` (AudioInstance2D, AudioLibrary), `resources/`
(GameData.tres, AudioLibrary.tres, AudioInstance2D.tscn,
CameraAttributes.tres), `audio/Mixer.tres` + `audio/` tree.
`project.godot` merge rule: sandbox wins [input] character actions, [audio]
mixer, [shader_globals] and the physics default (no section — 60 ticks);
lone-asset wins [display]/[window], [rendering], physics layers
(1 world, 2 characters, bit 4 interactables), [autoload] including order,
[debug]. Terminal/use key is G — E is already sandbox lean_R (verified physical_keycode 69 in the sandbox input map), and F is firemode; hold-to-use timing
unchanged. No 1/2/3 weapon slots: single rig + Tab menu only (my call —
sandbox has no slot concept; M1 slot behavior is superseded). The full
action-by-action merge table is a plan step; conflicts resolve by the rule
above. Sandbox action names win for character verbs (`lean_L/R`,
`left/right/forward/backward`, `rail_movement`, `prepare`/`insert`,
`secondary_optic`, `laser`, `canted`, `weapon_high/low`); shell actions
(pause, debug console, Esc menus) keep lone-asset names.
`scenes/core.tscn`, `weapons/*/` (29 rigs + stats + audio + materials),
`attachments/*/`, `character/` (sleeve/glove), `shaders/` (all 9) +
`textures/global/`, `tests/` (sandbox suite, run under its runner).

## Adapted-kept list (lone-asset, rehomed)

Arena geometry + navmesh + bake tooling (sandbox capsule is r0.3, h1.85 stand /
h1.2 crouch — fits the 2.0 m doorways with room; plan verifies, no geometry
rework expected); guard AI stack (brain, states, blackboard, scan/suspicion
rules, patrol routes, guard profiles; guard guns keep their stats AND their
`guard_weapon.gd` fire logic — only the player's shooting uses the sandbox
raycast); props/kit/materials; terminal + objective + extraction
interactables with existing values (`data/interaction/terminal_download.tres`:
4 s hold, 6 m noise; `data/missions/m1_prototype.tres` sequence; use key E);
a new minimal HUD (ammo/chamber/mode/condition from SlotData, health,
objective text, detection indicator); a new checkpoint/save schema over
SlotData/GameData/mission state (old schema retired with the old player);
footstep-surface mapping onto sandbox audio names.

## Integration seams (the actual work; each gets seam tests)

1. **Damage in (sandbox raycast → guards).** Sandbox `Raycast` calls
   `hit_collider.take_hit(data.damage, hit_point, hit_distance)` when the
   method exists. Adapter: exactly that 3-arg `take_hit` shim on the guard,
   converting to `HealthComponent.apply_damage` (hit zones kept).
   WeaponRig stays verbatim.
2. **Perception out (sandbox player → guard senses).** Guards read stance/
   movement/light/sound. Bridge: a `SandboxExposureBridge` (lone-asset side)
   translating GameData flags (weaponPosition, isFiring, isAiming, movement,
   crouch) + range disposition into the existing exposure/perception inputs;
   no changes to guard rules.
3. **Noise out (sandbox shots → guard hearing).** Sandbox sounds are
   non-positional one-shots. Bridge: at the `AudioInstance2D` spawn for a
   `PlayFire` (shot+tail pair) event, call
   `NoiseSystem.emit_noise(&"shot", muzzle_world, radius_m, body)` where the
   muzzle node is the rig-uniform `References/Muzzle` and radius is 14–18 m
   when a suppressor is fitted (`activeMuzzle != null`) else 80 m (existing
   loud/quiet bargain). Tails ride with the pair; no separate tail event.
4. **HUD in (SlotData → minimal HUD).** Amount/chamber/mode/condition read
   directly from the equipped rig's SlotData each frame; jam/malfunction and
   reload states from WeaponRig flags. No inventory model behind it.
5. **Saves (new schema).** Checkpoint = mission id + player SlotDatas +
   reserve counters + GameData stance-relevant flags + guard states + world
   pickups/containers. Old saves do not migrate (schema line is cut, stated
   here, not discovered).
6. **Player damage/death (guards → sandbox player).** Sandbox `Damage.gd` is
   fall-only. Reuse lone-asset `HealthComponent` + `OperativeCondition`
   (display) on the player body; death routes to the kept Game flow. Guard
   guns keep their stats; their projectiles stay hitscan via guard_weapon.

## Explicit cuts (stated, not discovered)

Old `game/player`, `game/weapons` framework (`Weapon`, `WeaponLogic`,
spread/sway/recoil/rules, `BallisticsSystem`, tracers), `game/audio`
service + `sound_bank`, `FpsArms`, old viewmodels, inventory system + its UI,
ammo-box labels pipeline, loadout switching as built (Tab loadout menu is
sandbox's), per-round-chamber ballistics, impact flipbooks, `InputIntent`
(plain sandbox actions), schema-4 saves. The six RTV-port rule modules
(manual/pellet/jam/inspect/optic/pip/laser) retire with the framework they
extended — their BEHAVIORS already exist natively in WeaponRig.

## Acceptance

- Side-by-side screenshots sandbox-vs-rehost (same GPU, 1280×720 window):
  hip, ADS, Kobra aim, ACOG PIP aim at 25 m — pose and apparent size match
  within playtest tolerance (exact pixels not required; FOV paths equal by
  construction).
- Sandbox headless suite green in-repo; seam tests green for all six seams;
  full `tools/ci/run_tests.sh` green except pre-existing failures, which must
  be re-attributed (they live in retired systems — most should disappear
  with the cut; any survivor is a fresh bug).
- Playtest: spawn → traverse → terminal hold → extraction, once stealthy and
  once loud; guard reactions, player death/restart, checkpoint resume.
- Docs: architecture rewrite, handoff update, ledger rows extended.

## Open for the builder

File-by-file move mapping; the exposure-bridge field table; new save schema
fields and version line; minimal-HUD element list; which `data/` rows survive;
guard_weapon vs WeaponRig sharing (stats only, no code); order of work
(character first, then seams, then shell, then acceptance).
