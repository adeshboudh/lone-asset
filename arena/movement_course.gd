extends Node3D
## Movement and gunplay test course: stairs, steps too high to climb, walkable and too-steep ramps,
## crouch tunnel, low cover, a corner for leaning, jump boxes and a shooting range with
## targets at 10, 25 and 40 m on the right (plus two Task-8 validation plates at 25 m,
## flanking Dummy25m — screenshot-parity targets, not gameplay), and stealth test spots: light zones
## (tunnel, shadow behind the low cover, floodlit range), noise sensors either side of a wall,
## and metal / grass floor patches.
## Task 7: the sandbox core is the player. The Interactor drives use/hold
## (G `interact_use`) from the sandbox view camera, the Loadout is grouped for
## the checkpoint flow, and Mission/Game wiring runs live (M1 objectives from
## data/missions/m1_prototype.tres, 4 s terminal hold, extraction end).
## The player starts behind the south-west wall, out of sight of every patrol: a start in the open got the
## player shot before the first input (test_combat_feedback.gd checks it).

const MISSION: MissionDefinition = preload("res://data/missions/m1_prototype.tres")

@onready var _core: PlayerCore = $Core

var _loadout: Loadout
var _menu: LoadoutMenu
var _inventory: InventoryScreen
var _hud: MinHud
var _interactor: Interactor


func _ready() -> void:
	add_child(ImpactEffects.new())
	# Task 4: the sandbox core carries no health; attach one HP pool
	# (HealthComponent + fall/bullet bridge) before mission/save wiring runs.
	var controller: Controller = _core.get_node_or_null("Controller") as Controller
	if controller != null:
		PlayerDamageBridge.ensure_on(controller)
	# Task 7: use/hold driver on the sandbox body (G `interact_use`).
	_interactor = Interactor.new()
	_interactor.name = "Interactor"
	add_child(_interactor)
	if controller != null:
		_interactor.setup(controller)
	# The weapon rack opens the gun list (a gun comes with a full kit), Tab the inventory;
	# plus the minimal HUD reading the equipped rig's SlotData live.
	_loadout = Loadout.new()
	_loadout.player = _core
	_loadout.add_to_group(&"loadout")
	add_child(_loadout)
	var menu_packed: PackedScene = load("res://scenes/loadout_menu.tscn")
	if menu_packed != null:
		_menu = menu_packed.instantiate() as LoadoutMenu
		_menu.loadout = _loadout
		add_child(_menu)
		($WeaponRack as WeaponRack).opened.connect(_menu.open)
	_inventory = InventoryScreen.new()
	_inventory.loadout = _loadout
	add_child(_inventory)
	var hud_packed: PackedScene = load("res://ui-min/min_hud.tscn")
	if hud_packed != null:
		_hud = hud_packed.instantiate() as MinHud
		add_child(_hud)
		_hud.bind(_core, _interactor)
	var mission_node: Node = get_node_or_null("/root/Mission")
	if mission_node != null:
		mission_node.call("start", MISSION)
	var game_node: Node = get_node_or_null("/root/Game")
	if game_node != null and game_node.has_method("level_ready"):
		game_node.call("level_ready")


func _physics_process(delta: float) -> void:
	if is_instance_valid(_core) and _interactor != null:
		_interactor.physics_update(_core.get_camera(), delta)
