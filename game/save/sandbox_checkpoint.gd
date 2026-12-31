class_name SandboxCheckpoint
extends RefCounted
## Task 7: checkpoint and profile state for the sandbox body.
## The old schema (<= 4, Player/Weapon/Inventory payloads) is rejected outright
## by SaveRules — nothing below reads it. This builds the new schema-5 player
## section from the live sandbox stack and applies it back:
## - place: world position + yaw (checkpoints only; profiles drop the place,
##   stance with it — a carried operative spawns standing).
## - vitals: shared-pool health + OperativeCondition display state.
## - stance flags: crouch, firemode (transient action flags
##   like isReloading/isClearing/isFiring are deliberately NOT persisted —
##   a load re-enters clean, see the mid-reload round-trip test).
## - gun: equipped gun + attachments (re-equipped through Loadout) with the
##   live SlotData fields (amount/chamber/casing/state/condition/mode/rail
##   position/zoom), so a jam restores
##   jammed-but-clearable instead of bricking or silently clearing.
## - supply: the magazines and bullets carried (CarriedAmmo).

const GAME_DATA: GameData = preload("res://resources/GameData.tres")


## Snapshot of the live stack. loadout may be null (then "rig" is empty and
## apply() restores vitals/stance onto whatever rig is mounted).
static func build(controller: Controller, loadout: Loadout) -> Dictionary:
	var state: Dictionary = {
		"position": SaveRules.vector_to_array(controller.global_position),
		"yaw": snappedf(controller.rotation.y, 0.001),
		"crouching": bool(GAME_DATA.get("isCrouching")),
		"health": _health_of(controller),
		"condition": _condition_of(controller),
		"gamedata": {
			"firemode": int(GAME_DATA.get("firemode")),
		},
		"rig": _rig_of(loadout),
		"supply": _supply_of(loadout),
	}
	return state


## Full restore: place, stance, transient-flag reset, re-equip, gun, vitals.
static func apply(controller: Controller, loadout: Loadout, data: Dictionary) -> void:
	if data.is_empty():
		return
	controller.global_position = SaveRules.array_to_vector(data.get("position"))
	controller.rotation.y = float(data.get("yaw", 0.0))
	controller.velocity = Vector3.ZERO
	controller.fallStartLevel = controller.global_position.y
	controller.hasJumped = false
	controller.hasLanded = true
	_apply_crouch(controller, bool(data.get("crouching", false)))
	_reset_transients(bool(data.get("crouching", false)), data.get("gamedata", {}))
	_restore_gun(controller, loadout, data)
	_apply_vitals(controller, float(data.get("health", 100.0)), data.get("condition", {}))


## Carry-over restore: gun + vitals + stance flags, no place, no stance pose.
static func apply_profile(controller: Controller, loadout: Loadout, profile: Dictionary) -> void:
	if profile.is_empty():
		return
	_reset_transients(false, profile.get("gamedata", {}))
	_restore_gun(controller, loadout, profile)
	_apply_vitals(controller, float(profile.get("health", 100.0)), profile.get("condition", {}))


static func _health_of(controller: Controller) -> float:
	var hp: Variant = controller.get("health")
	if hp != null and hp.get("health") != null:
		return float(hp.get("health"))
	return float(GAME_DATA.get("health"))


static func _condition_of(controller: Controller) -> Dictionary:
	var bridge: Node = controller.get_node_or_null("PlayerDamage")
	if bridge == null:
		return {}
	var condition: Variant = bridge.get("condition")
	if condition != null and condition.has_method("to_dict"):
		return condition.to_dict()
	return {}


static func _rig_of(loadout: Loadout) -> Dictionary:
	if loadout == null or loadout.current_rig == null or loadout.current_gun == "":
		return {}
	var rig: WeaponRig = loadout.current_rig
	var slot: SlotData = rig.slotData
	return {
		"gun": loadout.current_gun,
		"optic": loadout.current_optic,
		"muzzle": loadout.current_muzzle,
		"laser": loadout.current_laser,
		"amount": int(slot.amount),
		"chamber": bool(slot.chamber),
		"casing": bool(slot.casing),
		"state": String(slot.state),
		"condition": int(slot.condition),
		"mode": int(slot.mode),
		"position": float(slot.position),
		"zoom": int(slot.zoom),
	}


## The gun in hand in a saved player section, "" when there is none.
static func gun_of(player: Dictionary) -> String:
	return String(player.get("rig", {}).get("gun", ""))


## The saved gun with its attachments and rounds, and the ammunition carried. A gun that is no longer in the game is
## skipped: the start gun stays as it was handed out, with its own kit.
static func _restore_gun(controller: Controller, loadout: Loadout, player: Dictionary) -> void:
	var rig_data: Dictionary = player.get("rig", {})
	var gun: String = gun_of(player)
	if gun != "" and not Loadout.GUNS.has(gun):
		return
	if loadout != null and gun != "":
		loadout.equip(
			gun,
			String(rig_data.get("optic", "")),
			String(rig_data.get("muzzle", "")),
			String(rig_data.get("laser", ""))
		)
	var rig: WeaponRig = _mounted_rig(controller, loadout)
	_apply_rig(rig, rig_data)
	if rig != null and player.has("supply"):
		rig.supply.load_state(player["supply"])


static func _supply_of(loadout: Loadout) -> Dictionary:
	if loadout == null or loadout.current_rig == null:
		return CarriedAmmo.new().save_state()
	return loadout.current_rig.supply.save_state()


static func _mounted_rig(controller: Controller, loadout: Loadout) -> WeaponRig:
	if loadout != null and loadout.current_rig != null:
		return loadout.current_rig
	var core: Node = controller.get_parent()
	if core != null and core.has_method("get_mount"):
		var mount: Node3D = core.get_mount()
		if mount != null:
			for child: Node in mount.get_children():
				if child is WeaponRig:
					return child
	return null


static func _apply_rig(rig: WeaponRig, rig_data: Dictionary) -> void:
	if rig == null or rig_data.is_empty():
		return
	var slot: SlotData = rig.slotData
	if slot == null:
		return
	slot.amount = int(rig_data.get("amount", slot.amount))
	slot.chamber = bool(rig_data.get("chamber", slot.chamber))
	slot.casing = bool(rig_data.get("casing", slot.casing))
	# Restored verbatim: a saved "Jammed" stays jammed (clearable via R),
	# never bricked into an unclearable state, never silently cleared.
	slot.state = String(rig_data.get("state", slot.state))
	slot.condition = int(rig_data.get("condition", slot.condition))
	slot.mode = int(rig_data.get("mode", slot.mode))
	slot.position = float(rig_data.get("position", slot.position))
	slot.zoom = int(rig_data.get("zoom", slot.zoom))


## A load re-enters clean: no stale reload/clear/fire/aim flags (aim included:
## build() never persists isAiming, and the Optic PIP viewport renders only
## while isAiming is true, so clearing it here guarantees no scope picture
## survives a load). Stance flags come from the save; everything else goes to
## its neutral value.
static func _reset_transients(crouched: bool, gamedata: Dictionary) -> void:
	GAME_DATA.set("isAiming", false)
	GAME_DATA.set("isFiring", false)
	GAME_DATA.set("isReloading", false)
	GAME_DATA.set("isClearing", false)
	GAME_DATA.set("isChecking", false)
	GAME_DATA.set("isInserting", false)
	GAME_DATA.set("isDrawing", false)
	GAME_DATA.set("isScoped", false)
	GAME_DATA.set("isDead", false)
	GAME_DATA.set("freeze", false)
	GAME_DATA.set("isCrouching", crouched)
	GAME_DATA.set("firemode", int(gamedata.get("firemode", 1)))


static func _apply_crouch(controller: Controller, crouched: bool) -> void:
	GAME_DATA.set("isCrouching", crouched)
	(controller.get_node("Stand") as CollisionShape3D).disabled = crouched
	(controller.get_node("Crouch") as CollisionShape3D).disabled = not crouched
	(controller.get_node("Pelvis") as Node3D).position.y = 0.5 if crouched else 1.0


static func _apply_vitals(controller: Controller, health: float, condition: Dictionary) -> void:
	var bridge: Node = controller.get_node_or_null("PlayerDamage")
	if bridge != null and bridge.has_method("load_state"):
		bridge.load_state({"health": health, "condition": condition})
	else:
		GAME_DATA.set("health", health)
