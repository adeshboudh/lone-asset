class_name SandboxExposureBridge
extends RefCounted
## Task 5 seams 2+3 (perception/noise out): translates the sandbox player side
## (GameData flags, WeaponRig suppressor state, References/Muzzle) into the
## existing guard perception/hearing inputs. Guard rules are unchanged:
## SuspicionRules/SuspicionModel/PerceptionComponent read the same values as
## before; this bridge only produces them from sandbox state.
##
## Perception: firing exposes fully (muzzle flash dominates stance and cover);
## otherwise the stance factor mirrors SuspicionRules.stance_factor so the two
## agree; motion maps 1:1 onto PerceptionRules.Motion (the guard still reads
## speed itself — this table pins that the flags and the Controller getters
## agree). Applied per shot, not polled: emit_shot() flashes the shooter's
## ExposureComponent (0.1 s, its own timer) and emits exactly one NoiseSystem
## event. Tails ride with the pair: PlayTail() emits nothing.
## -s safety: pure statics naming no autoload singletons; the NoiseSystem
## lookup is dynamic and skipped when absent (scripts run with -s).

## Quiet bargain, inside the existing 14–18 m suppressed band.
const SUPPRESSED_RADIUS_M: float = 16.0
## Loud bargain, unchanged.
const LOUD_RADIUS_M: float = 80.0
## Crouch factor, kept equal to SuspicionRules.stance_factor(true) by test.
const CROUCH_FACTOR: float = 0.6


## Noise radius for one shot: quiet class when suppressed, loud otherwise.
static func shot_radius(suppressed: bool) -> float:
	return SUPPRESSED_RADIUS_M if suppressed else LOUD_RADIUS_M


## Noise type for one shot: the guard hearing path keys suspicion off this.
static func shot_type(suppressed: bool) -> StringName:
	return NoiseEvent.SHOT_SUPPRESSED if suppressed else NoiseEvent.SHOT


## True when the shot must use the quiet class: a fitted suppressor
## (activeMuzzle != null) or an integrally-suppressed gun (MP5SD/VSS carry
## WeaponData.nativeSuppressor and take no muzzle attachment).
static func is_suppressed(rig: WeaponRig) -> bool:
	if rig.activeMuzzle != null:
		return true
	var data: Resource = rig.data
	return data != null and bool(data.get("nativeSuppressor"))


## Where the shot is heard from: the firing rig's uniform References/Muzzle
## node (fitting a suppressor pushes that node 0.2 m forward, so the quiet
## origin already includes it); the rig origin when the node is missing.
static func muzzle_world(rig: WeaponRig) -> Vector3:
	if rig.muzzle != null and is_instance_valid(rig.muzzle):
		return (rig.muzzle as Node3D).global_position
	return (rig as Node3D).global_position


## Exposure the stance contributes to guard vision inputs. Firing is fully
## exposed (flash + upright shooting stance dominate); otherwise crouching
## halves it exactly like the unchanged guard rule, standing is full.
static func stance_factor(game_data: GameData) -> float:
	if game_data.isFiring:
		return 1.0
	if game_data.isCrouching:
		return CROUCH_FACTOR
	return 1.0


## GameData flags onto the guard's Motion input (mirrors
## PerceptionRules.motion_of over the flags the Controller getters read).
static func motion_of(game_data: GameData) -> PerceptionRules.Motion:
	if game_data.isRunning:
		return PerceptionRules.Motion.SPRINT
	if game_data.isMoving or game_data.isWalking:
		return PerceptionRules.Motion.WALK
	return PerceptionRules.Motion.STILL


## Who fired: the sandbox body (Controller, in group "player" at runtime via PlayerDamageBridge). In core.tscn the
## rig hangs under the camera, a sibling of the body, so the shared PlayerCore root is asked for it. Falls back to
## the rig itself so the event still carries a source in bare-rig tests.
static func shooter_of(rig: Node) -> Node:
	var node: Node = rig
	while node != null:
		if node is Controller:
			return node
		if node is PlayerCore:
			return (node as PlayerCore).controller
		node = node.get_parent()
	return rig


## One shot's perception + hearing output. Called once per shot from
## WeaponRig.PlayFire (the tail rides with the pair and calls nothing here).
## Outside a tree with singletons (unit tests, -s suites) the dynamic
## NoiseSystem lookup is absent and this only resolves the class/position.
static func emit_shot(rig: WeaponRig) -> void:
	var suppressed: bool = is_suppressed(rig)
	var from: Vector3 = muzzle_world(rig)
	var body: Node = shooter_of(rig)
	var exposure: Object = null
	if "exposure" in body:
		exposure = body.get("exposure")
	if exposure != null and exposure.has_method("flash"):
		exposure.call("flash", 1.0)
	var tree: SceneTree = rig.get_tree()
	if tree == null:
		return
	var root: Window = tree.get_root()
	if root == null or not root.has_node("NoiseSystem"):
		return
	root.get_node("NoiseSystem").call("emit_noise",
		shot_type(suppressed), from, shot_radius(suppressed), body)
