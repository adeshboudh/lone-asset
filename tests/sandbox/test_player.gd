extends "res://tests/sandbox/test_base.gd"
# PLAYER TEST. Drives scenes/core.tscn (the original game's player: scripts/player/Controller.gd and the
# camera chain) on a flat floor and checks movement, crouch, jump, lean, camera follow, recoil rise, field of
# view, surface footsteps, movement sounds, the mixer's SFX bus, a missing sound, fall damage, mouse look and
# respawn.
# Points to: scenes/core.tscn, scripts/range/Surface.gd, resources/GameData.tres, resources/AudioLibrary.tres,
# resources/AudioInstance2D.tscn.

var gd: GameData = preload("res://resources/GameData.tres")
var core: PlayerCore
var player: Controller
var lib: AudioLibrary = load("res://resources/AudioLibrary.tres")

const ACTIONS := ["forward", "backward", "left", "right", "sprint", "jump", "crouch", "lean_L", "lean_R"]

# Wait n physics ticks.
func ticks(n: int) -> void:
	for i in n:
		await physics_frame

# Horizontal speed of the body in m/s.
func speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()

# Tap an action for two physics ticks.
func tap(action: String) -> void:
	Input.action_press(action)
	await ticks(2)
	Input.action_release(action)

# Everything released, standing at the spawn point, at rest.
func reset_player() -> void:
	for a in ACTIONS:
		Input.action_release(a)
	gd.freeze = false
	core.respawn()
	await ticks(60)

func make_box(size: Vector3, at: Vector3, surface: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	if surface != "":
		body.set_script(load("res://scripts/range/Surface.gd"))
		body.set("surface", surface)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	root.add_child(body)
	return body

func _initialize() -> void:
	listen()
	make_box(Vector3(200, 1, 200), Vector3(0, -0.5, 0), "Grass")
	core = load("res://scenes/core.tscn").instantiate()
	core.position = Vector3(0, 0.05, 0)
	root.add_child(core)
	run()

func run() -> void:
	await ticks(30)
	player = core.controller  # set once the scene is ready

	# structure: like the game's Core.tscn, the gun's mount hangs under a camera outside the controller
	var mount := core.get_mount()
	check(mount.name == "Manager" and mount.get_parent() == core.get_camera() and core.get_camera().get_parent() == core,
		"core_mount_is_under_follow_camera")
	check(core.get_camera().current and not player.camera.current, "core_follow_camera_is_current")
	check(absf(core.get_camera().global_position.y - 1.7) < 0.05, "stand_eye_height %.3f" % core.get_camera().global_position.y)
	check(gd.isGrounded and gd.isIdle, "starts_grounded_and_idle")
	check(AudioServer.get_bus_index("SFX") >= 0, "mixer_has_sfx_bus")

	# walk: eases toward walkSpeed 2.5
	heard.clear()
	Input.action_press("forward")
	await ticks(180)
	check(gd.isMoving and gd.isWalking and not gd.isRunning, "walk_flags")
	check(absf(speed() - 2.5) < 0.15, "walk_speed %.2f" % speed())
	check(player.global_position.z < -4.0, "walk_goes_forward z=%.2f" % player.global_position.z)
	# the follow camera stays close to the controller's camera while moving
	check(core.get_camera().global_position.distance_to(player.camera.global_position) < 0.15, "follow_camera_keeps_up")
	# headbob moves the Bob node, and footsteps use the surface under the feet
	var bobbed := 0.0
	for i in 60:
		await physics_frame
		bobbed = maxf(bobbed, absf(player.bob.position.y))
	check(bobbed > 0.005, "headbob_moves %.4f" % bobbed)
	check(gd.surface == "Grass", "surface_detected %s" % gd.surface)
	check(played(lib.footstepGrass), "grass_footstep_played")

	# sprint: eases toward sprintSpeed 5
	Input.action_press("sprint")
	await ticks(300)
	check(gd.isRunning and not gd.isWalking, "sprint_flags")
	check(speed() > 4.5 and speed() <= 5.05, "sprint_speed %.2f" % speed())

	# sprint works while strafing: Controller.gd runs for any movement direction, not only forward
	await reset_player()
	Input.action_press("right")
	Input.action_press("sprint")
	await ticks(10)
	check(gd.isRunning and not gd.isWalking, "player_sprints_while_strafing")

	# walking backwards is slower: inertia 0.6
	await reset_player()
	Input.action_press("backward")
	await ticks(240)
	check(absf(speed() - 1.5) < 0.15, "backward_speed %.2f" % speed())

	# crouch is a toggle in the original
	await reset_player()
	heard.clear()
	await tap("crouch")
	await ticks(90)
	# Controller.gd plays nothing for crouching (only jumping and landing rustle the clothes)
	check(heard.is_empty(), "crouch_is_silent %d" % heard.size())
	check(gd.isCrouching and player.get_node("Stand").disabled and not player.get_node("Crouch").disabled, "crouch_toggles_on")
	check(absf(core.get_camera().global_position.y - 1.2) < 0.05, "crouch_eye_height %.3f" % core.get_camera().global_position.y)
	Input.action_press("forward")
	await ticks(180)
	check(absf(speed() - 1.0) < 0.1, "crouch_speed %.2f" % speed())
	Input.action_release("forward")
	await ticks(30)
	await tap("crouch")
	await ticks(90)
	check(not gd.isCrouching and not player.get_node("Stand").disabled, "crouch_toggles_off")

	# jump: the trigger stays true for about 0.1 s, then landing raises its own
	await reset_player()
	var start_y := player.global_position.y
	var jump_ticks := 0
	var land_ticks := 0
	var highest := start_y
	var cloth_in_air := false
	heard.clear()
	Input.action_press("jump")
	for i in 120:
		await physics_frame
		if i == 1: Input.action_release("jump")
		if gd.jump: jump_ticks += 1
		if gd.land: land_ticks += 1
		highest = maxf(highest, player.global_position.y)
		# The landing rustles the clothes too, so the take-off's rustle is looked for while still in the air.
		if i == 10: cloth_in_air = played(lib.movementCloth) and land_ticks == 0
	check(jump_ticks >= 5 and jump_ticks <= 8, "jump_trigger_ticks %d" % jump_ticks)
	check(highest - start_y > 0.8, "jump_height %.2f" % (highest - start_y))
	check(land_ticks >= 5 and gd.isGrounded and not gd.land, "land_trigger_ticks %d" % land_ticks)
	check(played(lib.footstepGrass), "jump_takeoff_played")
	check(cloth_in_air, "jump_cloth_played")
	check(played(lib.footstepGrassLand), "landing_played")

	# lean left and right, then back
	await reset_player()
	var centre_x := core.get_camera().global_position.x
	Input.action_press("lean_L")
	await ticks(90)
	check(player.pelvis.rotation_degrees.z > 13.0 and core.get_camera().global_position.x < centre_x - 0.2, "lean_left")
	Input.action_release("lean_L")
	Input.action_press("lean_R")
	await ticks(90)
	check(player.pelvis.rotation_degrees.z < -13.0 and core.get_camera().global_position.x > centre_x + 0.2, "lean_right")
	Input.action_release("lean_R")
	await ticks(90)
	check(absf(player.pelvis.rotation_degrees.z) < 1.0, "lean_returns")
	# a wall on the left blocks leaning that way
	var wall := make_box(Vector3(0.2, 3, 2), Vector3(-0.5, 1.5, 0))
	await ticks(30)
	Input.action_press("lean_L")
	await ticks(60)
	check(gd.leanLBlocked and absf(player.pelvis.rotation_degrees.z) < 1.0, "lean_blocked_by_wall")
	Input.action_release("lean_L")
	wall.queue_free()

	# firing lifts the view (Riser.gd), and it comes back
	await reset_player()
	var riser: Node3D = player.get_node("Pelvis/Riser")
	gd.isFiring = true
	await ticks(30)
	check(riser.rotation_degrees.x > 1.0, "view_rises_when_firing %.2f" % riser.rotation_degrees.x)
	gd.isFiring = false
	await ticks(90)
	check(absf(riser.rotation_degrees.x) < 0.1, "view_recovers")

	# Camera.gd eases the field of view to the aim value and back
	gd.aimFOV = 40.0
	gd.isAiming = true
	await ticks(60)
	check(absf(core.get_camera().fov - 40.0) < 1.0, "aim_fov %.1f" % core.get_camera().fov)
	gd.isAiming = false
	await ticks(60)
	check(absf(core.get_camera().fov - gd.baseFOV) < 1.0, "base_fov %.1f" % core.get_camera().fov)

	# mouse look: sensitivity 1.0 is 0.1 degree per pixel
	await reset_player()
	player.requireCapture = false
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100, 50)
	Input.parse_input_event(motion)
	await process_frame
	await ticks(2)
	check(absf(player.rotation_degrees.y + 10.0) < 0.1, "mouse_turns_body %.2f" % player.rotation_degrees.y)
	check(absf(player.head.rotation_degrees.x + 5.0) < 0.1, "mouse_tilts_head %.2f" % player.head.rotation_degrees.x)
	player.requireCapture = true

	# frozen (menu open): input is ignored and the player does not move
	await reset_player()
	gd.freeze = true
	Input.action_press("forward")
	Input.action_press("jump")
	await ticks(60)
	check(speed() < 0.05 and player.global_position.y < 0.1, "freeze_stops_player")

	# a long fall hurts (stand-in Character.gd) and shakes the view
	await reset_player()
	var health_before: float = gd.health
	player.global_position.y = 8.0
	var shook := false
	for i in 150:
		await physics_frame
		if gd.damage: shook = true
	check(gd.health < health_before and shook, "fall_damage health %.0f" % gd.health)
	check(not gd.damage, "damage_flag_clears")

	# falling off the world returns to the start
	await reset_player()
	var spawn := player.global_position
	var health_at_spawn: float = gd.health
	await tap("crouch")
	await ticks(10)
	player.global_position.y = -60.0
	await ticks(60)
	check(player.global_position.distance_to(spawn) < 0.6, "respawn_position %s" % player.global_position)
	check(not gd.isCrouching and player.get_node("Crouch").disabled and gd.health == health_at_spawn, "respawn_standing_unhurt")

	# a sound that was never imported (an empty library entry) is silence: no script error (run_all.sh fails on
	# one) and the player node still goes away
	var silent: Node = load("res://resources/AudioInstance2D.tscn").instantiate()
	root.add_child(silent)
	silent.PlayInstance(null)
	await process_frame
	await process_frame
	check(not is_instance_valid(silent), "missing_sound_is_silent")
	finish()
