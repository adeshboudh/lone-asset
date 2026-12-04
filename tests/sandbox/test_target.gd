extends "res://tests/sandbox/test_base.gd"
# TARGET TEST. Instances scenes/target_plate.tscn and target_silhouette.tscn and checks hit counting,
# the hit_registered signal, hit markers and reset().
# Points to: scenes/target_plate.tscn, scenes/target_silhouette.tscn, scripts/range/Target.gd.

var got: Array = []

func _initialize() -> void:
	run()

func _markers(t: Node) -> Array:
	return t.get_children().filter(func(c: Node) -> bool: return c.is_in_group("hit_markers"))

func _make(path: String, d: int) -> Target:
	var t: Target = load(path).instantiate()
	t.distance = d
	root.add_child(t)
	return t

func run() -> void:
	var p := Vector3(1.0, 2.0, -3.0)
	await process_frame  # let the SceneTree finish starting before nodes are added
	var t := _make("res://scenes/target_plate.tscn", 100)
	check(t.is_in_group("targets") and t.collision_layer == 4 and t.kind == "plate", "plate_group_layer_kind")
	var s := _make("res://scenes/target_silhouette.tscn", 50)
	check(s.is_in_group("targets") and s.collision_layer == 4 and s.kind == "silhouette", "silhouette_group_layer_kind")

	t.hit_registered.connect(func(l: String, d: float, dmg: float, n: int) -> void: got.append([l, d, dmg, n]))
	t.take_hit(40.0, p, 100.0)
	check(t.hits == 1 and is_equal_approx(t.total_damage, 40.0), "take_hit_counts")
	check(got.size() == 1 and got[0][0] == "plate 100 m" and got[0][1] == 100.0 and got[0][2] == 40.0 and got[0][3] == 1,
		"take_hit_emits_signal")
	var m := _markers(t)
	check(m.size() == 1 and (m[0] as Node3D).global_position.distance_to(p) < 0.001, "marker_is_spawned_at_hit_point")

	t.take_hit(25.0, p + Vector3(0.1, 0, 0), 99.0)
	check(t.hits == 2 and is_equal_approx(t.total_damage, 65.0) and got[1][3] == 2 and _markers(t).size() == 2,
		"two_hits_accumulate")

	t.reset()
	await process_frame
	check(t.hits == 0 and t.total_damage == 0.0 and _markers(t).size() == 0, "reset_clears_everything")

	# Regression: a reset() with a marker timer pending must not log "Lambda capture ... was freed"
	# when the timer fires (run_all.sh fails the test if that text appears in the output).
	var r := _make("res://scenes/target_plate.tscn", 10)
	r.marker_seconds = 0.2
	r.take_hit(10.0, p, 10.0)
	r.reset()
	await create_timer(0.5).timeout
	check(r.hits == 0 and _markers(r).size() == 0, "reset_with_pending_marker_timer_is_quiet")
	finish()
