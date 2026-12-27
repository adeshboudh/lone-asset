class_name PlayerDamageBridge
extends Node
## Task 4 seam 6 (player damage/death): one HP pool for the sandbox body.
## The sandbox fall path (Controller/Character.FallDamage) only lowers the
## shared GameData.health number; guard bullets only lower this node's
## HealthComponent. This bridge reconciles the two every physics frame so fall
## and bullets stack on a single pool without double-count:
## - GameData.health dropped below the component (a fall): the delta is applied
##   once as a &"fall" DamageInfo, then GameData.health is rewritten from the
##   component, so the same fall can never be converted twice.
## - GameData.health rose above the component (Core reset / Task 7 checkpoint
##   load): the component adopts it (a restore, not damage).
## - otherwise the component is authoritative (bullets) and GameData follows it.
## Death emits EventBus.player_died exactly once; the kept Game flow
## (game.gd) and mission fail handling already listen to it.
## Produces the HP/death contract Task 7 saves consume: save_state/load_state.

## Display-only for now: nothing in game/ui reads it yet (verified Task 4 fix
## round 1 — zero references under game/ui). Task 6 wires the HUD readout.
var condition: OperativeCondition = OperativeCondition.new()
var _health: HealthComponent
var _game_data: Resource = preload("res://resources/GameData.tres")
var _dead_announced: bool = false


## Attaches the whole Task 4 player-health stack to a sandbox Controller:
## HealthComponent + ExposureComponent + NoiseEmitterComponent + this bridge, and the "player" group
## the PerceptionScheduler and save flow look up. Idempotent. Called at runtime
## (arena spawn, scenario tests) so scenes/core.tscn stays verbatim and
## scripts run with -s (no autoload singletons) never see these nodes.
static func ensure_on(controller: Controller) -> PlayerDamageBridge:
	if not controller.is_in_group(&"player"):
		controller.add_to_group(&"player")
	var health: HealthComponent = controller.get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		health = HealthComponent.new()
		health.name = HealthComponent.NODE_NAME
		health.unique_name_in_owner = true
		controller.add_child(health)
		health.max_health = 100.0
		health.reset()
	controller.health = health
	if controller.get_node_or_null("ExposureComponent") == null:
		var exposure_node: ExposureComponent = ExposureComponent.new()
		exposure_node.name = "ExposureComponent"
		exposure_node.unique_name_in_owner = true
		controller.add_child(exposure_node)
		controller.exposure = exposure_node
	if controller.get_node_or_null("NoiseEmitter") == null:
		var emitter: NoiseEmitterComponent = NoiseEmitterComponent.new()
		emitter.name = "NoiseEmitter"
		controller.add_child(emitter)
		emitter.setup(controller)
	var bridge: PlayerDamageBridge = controller.get_node_or_null("PlayerDamage") as PlayerDamageBridge
	if bridge == null:
		bridge = PlayerDamageBridge.new()
		bridge.name = "PlayerDamage"
		controller.add_child(bridge)
	return bridge


func _ready() -> void:
	_health = get_parent().get_node("HealthComponent") as HealthComponent
	_health.died.connect(_on_died)
	# Bullets (and anything else applied straight to the component) move the
	# shared pool the same tick, so a later poll can never mistake the drop
	# for an external restore and undo it.
	_health.damaged.connect(_on_damaged)
	_game_data.set("health", _health.health)


func _physics_process(_delta: float) -> void:
	var pool: float = float(_game_data.get("health"))
	if pool < _health.health and not _health.is_dead:
		var info: DamageInfo = DamageInfo.new()
		info.type = &"fall"
		info.amount = _health.health - pool
		info.hit_position = (get_parent() as Node3D).global_position
		_health.apply_damage(info)
	elif pool > _health.health:
		_health.health = pool
	_game_data.set("health", _health.health)


func save_state() -> Dictionary:
	return {"health": _health.health, "condition": condition.to_dict()}


func load_state(data: Dictionary) -> void:
	_health.health = float(data.get("health", _health.max_health))
	condition = OperativeCondition.from_dict(data.get("condition", {}))
	_dead_announced = _health.is_dead
	_game_data.set("health", _health.health)


func _on_damaged(_info: DamageInfo, _amount: float) -> void:
	_game_data.set("health", _health.health)


func _on_died(info: DamageInfo) -> void:
	if _dead_announced:
		return
	_dead_announced = true
	Log.info(&"player", "Died (%s)" % info.type)
	EventBus.player_died.emit()
