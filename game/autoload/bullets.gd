extends Node
## Every bullet in the game, the player's and the guards'. A bullet is a small record moved along by one ray per
## physics tick: it takes time to arrive, drops, slows down, bounces off hard surfaces at shallow angles and goes
## through thin wood and metal. The first tick is flown when the trigger is pulled, so near shots land at once.
##
## The numbers are in data/weapons/bullets.tres (flight) and data/surfaces/surface_table.tres (bounce and passing
## through). What a hit looks and sounds like is ImpactEffects, reached through its group.

const SETTINGS: BulletSettings = preload("res://data/weapons/bullets.tres")
## Surfaces, bounces and walls one bullet can meet within one tick.
const MAX_HITS_PER_TICK: int = 8


class Bullet:
	var position: Vector3
	var velocity: Vector3
	var drag_per_m: float
	var damage: float
	var full_damage: float
	var power: float
	var mask: int
	var source: Node
	var exclude: Array[RID] = []
	var travelled: float = 0.0
	var age: float = 0.0
	var ricochets: int = 0
	var just_fired: bool = true
	var heard: bool = false


var active_count: int:
	get:
		return _bullets.size()

var _bullets: Array[Bullet] = []


func _ready() -> void:
	get_tree().scene_changed.connect(clear)


## `aim` is where the sights point; the bullet starts slightly upwards so that it meets that line at `zero_m`.
func fire(origin: Vector3, aim: Vector3, caliber: CaliberDefinition, zero_m: float, damage: float, power: float,
		mask: int, shooter: Node) -> void:
	var bullet: Bullet = Bullet.new()
	bullet.position = origin
	bullet.velocity = caliber.muzzle_velocity * BulletRules.zeroed(
		aim, zero_m, caliber.muzzle_velocity, SETTINGS.gravity, caliber.drag_per_m)
	bullet.drag_per_m = caliber.drag_per_m
	bullet.damage = damage
	bullet.full_damage = damage
	bullet.power = power
	bullet.mask = mask
	bullet.source = shooter
	bullet.exclude = _bodies_of(shooter)
	if _advance(bullet, get_physics_process_delta_time()):
		_bullets.append(bullet)


## A shot from one of the player's guns, along the line the player aims along. It starts at the eye and not at the
## barrel, which is held lower and to the side: from there it could meet that line at one distance only. It is exact up
## to the calibre's sight distance and drops below the line after that.
func fire_gun(eye: Vector3, aim: Vector3, data: WeaponData, mask: int, shooter: Node) -> void:
	var caliber: CaliberDefinition = SETTINGS.caliber(data.caliber)
	fire(eye, aim, caliber, _seen_distance(eye, aim, caliber.zero_m, mask, shooter), data.damage,
		data.penetration * SETTINGS.power_per_level, mask, shooter)


## Metres to what the player aims at, at most `limit`. Looks through fence wire.
func _seen_distance(eye: Vector3, aim: Vector3, limit: float, mask: int, shooter: Node) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + aim * limit, mask)
	query.exclude = _bodies_of(shooter)
	for i: int in 4:
		var seen: Dictionary = get_viewport().find_world_3d().direct_space_state.intersect_ray(query)
		if seen.is_empty():
			return limit
		if not ImpactEffects.surface_of(seen["collider"]).quiet:
			return eye.distance_to(seen["position"])
		query.exclude = query.exclude + [seen["rid"]]
	return limit


## Nobody shoots themselves.
func _bodies_of(shooter: Node) -> Array[RID]:
	var bodies: Array[RID] = []
	if shooter is CollisionObject3D:
		bodies.append((shooter as CollisionObject3D).get_rid())
	if shooter is Guard:
		bodies.append_array((shooter as Guard).hit_bodies)
	return bodies


func clear() -> void:
	_bullets.clear()


func _physics_process(delta: float) -> void:
	var flying: Array[Bullet] = _bullets
	_bullets = []
	for bullet: Bullet in flying:
		if _advance(bullet, delta):
			_bullets.append(bullet)


## False when the bullet is finished.
func _advance(bullet: Bullet, delta: float) -> bool:
	if not is_instance_valid(bullet.source):
		bullet.source = null
	var space: PhysicsDirectSpaceState3D = get_viewport().find_world_3d().direct_space_state
	var left_s: float = delta
	bullet.age += delta
	for i: int in MAX_HITS_PER_TICK:
		var from: Vector3 = bullet.position
		# Half the change of speed belongs to this step; without it the bullet falls a little late.
		var after: Vector3 = BulletRules.fly(bullet.velocity, SETTINGS.gravity, bullet.drag_per_m, left_s)
		var to: Vector3 = from + (bullet.velocity + after) * 0.5 * left_s
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, bullet.mask, bullet.exclude)
		# The barrel can already be inside a guard at arm's length.
		query.hit_from_inside = bullet.just_fired
		bullet.just_fired = false
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			bullet.travelled += from.distance_to(to)
			bullet.position = to
			bullet.velocity = after
			_pass_by(bullet, from, to)
			return bullet.travelled < SETTINGS.max_distance_m and bullet.age < SETTINGS.max_age_s
		var point: Vector3 = hit["position"]
		bullet.travelled += from.distance_to(point)
		left_s = maxf(left_s - from.distance_to(point) / bullet.velocity.length(), 0.0)
		_pass_by(bullet, from, point)
		if not _hit(bullet, hit, space):
			return false
	return false


## True when the bullet flies on.
func _hit(bullet: Bullet, hit: Dictionary, space: PhysicsDirectSpaceState3D) -> bool:
	var collider: Node = hit["collider"]  # null for a body without a node (made in the physics server)
	var point: Vector3 = hit["position"]
	var direction: Vector3 = bullet.velocity.normalized()
	var normal: Vector3 = hit["normal"]
	if normal.is_zero_approx():  # the ray started inside
		normal = -direction
	_show(collider, point, normal, bullet.source, direction)
	if collider != null and collider.has_method(&"take_hit"):
		collider.call(&"take_hit", bullet.damage, point, bullet.travelled, bullet.source, direction)
		return false
	var health: HealthComponent = HealthComponent.of(collider)
	if health != null:
		var info: DamageInfo = DamageInfo.new()
		info.type = &"ballistic"
		info.amount = bullet.damage
		info.source = bullet.source
		info.hit_position = point
		info.hit_normal = normal
		info.direction = direction
		health.apply_damage(info)
		return false
	if collider is ThinTrees:
		(collider as ThinTrees).take_shot(hit["shape"], bullet.damage, direction)
	var surface: SurfaceDefinition = ImpactEffects.surface_of(collider)
	if ImpactRules.ricochets(surface.ricochet_max_angle_deg, ImpactRules.grazing_angle_deg(direction, normal),
			bullet.ricochets, SETTINGS.max_ricochets):
		_bounce(bullet, surface, point, normal)
	elif not _pass_through(bullet, surface, collider, point, space):
		return false
	return bullet.damage >= bullet.full_damage * SETTINGS.min_damage_share


func _bounce(bullet: Bullet, surface: SurfaceDefinition, point: Vector3, normal: Vector3) -> void:
	var scatter: Vector3 = Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0))
	var away: Vector3 = ImpactRules.reflect(bullet.velocity, normal)
	away = (away + scatter * tan(deg_to_rad(SETTINGS.ricochet_scatter_deg)) * 0.5).normalized()
	if away.dot(normal) < 0.01:  # the scatter must not turn it into the wall
		away = (away + normal * (0.02 - away.dot(normal))).normalized()
	bullet.velocity = away * bullet.velocity.length() * surface.ricochet_speed_keep
	bullet.damage *= surface.ricochet_damage_keep
	bullet.position = point + normal * 0.01
	bullet.ricochets += 1
	bullet.heard = false


## Goes through when the far side is near enough for the power left. The way out leaves a hole of its own.
func _pass_through(bullet: Bullet, surface: SurfaceDefinition, collider: Node, point: Vector3,
		space: PhysicsDirectSpaceState3D) -> bool:
	if not surface.penetrable or bullet.power <= 0.0:
		return false
	var direction: Vector3 = bullet.velocity.normalized()
	var reach: float = bullet.power / surface.penetration_cost_per_m
	# Look back from as deep as the bullet can get: the first face of the same object is where it comes out. Other
	# things standing close behind are skipped.
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		point + direction * reach, point, bullet.mask, bullet.exclude)
	query.hit_back_faces = false
	var exit: Dictionary = {}
	for i: int in 4:
		exit = space.intersect_ray(query)
		if exit.is_empty() or exit["collider"] == collider:
			break
		query.exclude = query.exclude + [exit["rid"]]
	if exit.is_empty() or exit["collider"] != collider:
		return false
	var way_out: Vector3 = exit["position"]
	var left: float = ImpactRules.remaining_power(bullet.power, point.distance_to(way_out), surface.penetration_cost_per_m)
	if left <= 0.0:
		return false
	var kept: float = left / bullet.power
	bullet.damage *= kept
	bullet.velocity *= sqrt(kept)
	bullet.power = left
	bullet.position = way_out + direction * 0.005
	_show(collider, way_out, exit["normal"], bullet.source, Vector3.ZERO)
	return true


func _show(collider: Node, point: Vector3, normal: Vector3, shooter: Node, direction: Vector3) -> void:
	get_tree().call_group(ImpactEffects.GROUP, &"show_hit", collider, point, normal, shooter, direction)


## A bullet flying past the player's head is heard once, and again after a bounce.
func _pass_by(bullet: Bullet, from: Vector3, to: Vector3) -> void:
	if bullet.heard or (bullet.ricochets == 0 and bullet.source != null and bullet.source.is_in_group(&"player")):
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var nearest: Vector3 = BulletRules.passed_at(from, to, camera.global_position, SETTINGS.pass_by_m)
	if nearest == Vector3.INF:
		return
	bullet.heard = true
	get_tree().call_group(ImpactEffects.GROUP, &"show_pass", nearest, bullet.velocity.length() > BulletRules.SPEED_OF_SOUND)
