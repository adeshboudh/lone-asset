extends "res://tests/sandbox/test_base.gd"
# SHOOTING TEST. Loads scenes/range.tscn, aims the player's barrel at each target and fires the AK-12
# with the real "fire" action; checks the rig's Raycast() reaches Target.take_hit (hits, damage 40),
# the shot_hit signal distance, and that firing at the sky is harmless.
# AIMING HELPER (aim_at): the gun has no crosshair, the barrel decides where the shot goes. We read the
# ray's own direction (its local +Z, the way target_position points) and its origin, compute the yaw/pitch
# difference to the wanted point, add it to the player body yaw / head pitch (and snap the follow camera
# onto it), and repeat a few physics frames because sway/handling animation moves the gun slightly. After
# the last correction it presses "fire" in the same frame (weaponPosition = 2, high stance, so the shot
# rule allows it) and releases it.
# Points to: scenes/range.tscn, scripts/rig/WeaponRig.gd, scripts/range/Target.gd.

var gd: GameData = preload("res://resources/GameData.tres")
var player: Controller
var rig: WeaponRig
var view: Camera3D   # the follow camera; the gun hangs under it
var shot_log: Array = []
const RECOVER_TICKS := 120
var aim_err_deg := 999.0   # set by aim_at(); must stay tiny (a plate at 200 m is +-0.17 deg)

func _initialize() -> void:
	timeout_sec = 100.0  # twelve aimed shots, each after a two second wait: about half the default 60 s
	run()

func _yaw(v: Vector3) -> float:
	return atan2(-v.x, -v.z)

func _pitch(v: Vector3) -> float:
	return asin(v.normalized().y)

func aim_at(point: Vector3) -> void:
	# The last shot lifted the view (scripts/player/Riser.gd); let it come back down before aiming.
	for i in RECOVER_TICKS:
		await physics_frame
	for i in 8:
		var ray: RayCast3D = rig.raycast
		var cur: Vector3 = ray.global_basis.z
		var want: Vector3 = point - ray.global_position
		player.rotation.y += _yaw(want) - _yaw(cur)
		player.head.rotation.x += _pitch(want) - _pitch(cur)
		# Put the follow camera straight on its target (Camera.gd would take a few ticks to get there),
		# so the gun shows the correction at once.
		view.global_transform = player.camera.global_transform
		if i < 7:
			await physics_frame
	# aim_err_deg: angle between the barrel and the wanted direction after the last correction.
	aim_err_deg = rad_to_deg(rig.raycast.global_basis.z.angle_to(point - rig.raycast.global_position))
	# Determinism: a fresh gun so Malfunction() cannot jam (condition >= 50 gives 0% jam chance).
	rig.slotData.condition = 100
	# the last correction is NOT followed by a wait: the trigger is pressed in the same frame
	gd.weaponPosition = 2
	Input.action_press("fire")
	await physics_frame
	Input.action_release("fire")

# settle(): wait out the shot timer so the next trigger pull is accepted.
func settle() -> void:
	for i in 12:
		await physics_frame

func total_hits(range_scene: Node) -> int:
	var n := 0
	for t in root.get_tree().get_nodes_in_group("targets"):
		n += (t as Target).hits
	return n

func run() -> void:
	var range_scene: Node3D = load("res://scenes/range.tscn").instantiate()
	root.add_child(range_scene)
	for i in 90:
		await physics_frame
	seed(12345)  # Malfunction() and spread use randi/randf; sway noise is the only unseeded part
	player = range_scene.get_node("Core/Controller")
	view = (range_scene.get_node("Core") as PlayerCore).get_camera()
	rig = range_scene.get_node("Loadout").current_rig
	rig.shot_hit.connect(func(c: Object, p: Vector3, d: float) -> void: shot_log.append(d))
	check(rig.raycast != null and rig.muzzle != null and rig.raycast.collision_mask == 93, "rig_has_raycast_and_muzzle")

	for d: int in range_scene.DISTANCES:
		for kind in ["plate", "silhouette"]:
			var t: Target = range_scene.get_target(d, kind)
			var aim_point := t.global_position
			if kind == "silhouette":
				aim_point.y = 1.0   # chest of the silhouette
			var before := t.hits
			var dmg_before := t.total_damage
			shot_log.clear()
			var ammo_before: int = rig.slotData.amount
			await aim_at(aim_point)
			await settle()
			check(aim_err_deg < 0.05 and rig.slotData.amount == ammo_before - 1, "aimed_and_fired_%s_%dm" % [kind, d])
			check(t.hits == before + 1 and is_equal_approx(t.total_damage - dmg_before, 40.0), "hit_%s_%dm" % [kind, d])
			check(shot_log.size() == 1 and absf(shot_log[0] - float(d)) < 0.7, "shot_hit_signal_distance_%s_%dm" % [kind, d])

	# Sky: pitch the head up 80 degrees, fire, nothing is hit and nothing errors.
	var hits_before := total_hits(range_scene)
	player.head.rotation.x = deg_to_rad(80.0)
	shot_log.clear()
	rig.slotData.condition = 100
	var sky_ammo: int = rig.slotData.amount
	await physics_frame
	gd.weaponPosition = 2
	Input.action_press("fire")
	await physics_frame
	Input.action_release("fire")
	await settle()
	check(rig.slotData.amount == sky_ammo - 1, "sky_shot_was_actually_fired")
	check(not rig.raycast.is_colliding(), "sky_ray_hits_nothing")
	check(total_hits(range_scene) == hits_before and shot_log.is_empty(), "firing_at_sky_does_not_error")
	finish()
