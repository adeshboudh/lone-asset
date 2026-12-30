class_name SaveRules
extends RefCounted
## Pure rules for checkpoint files (design §16): the schema version, validation and migration.

## 5 (Task 7 rehost): the player is the sandbox stack — the player section is a
## SandboxCheckpoint snapshot (place, vitals, stance flags, gun SlotData +
## reserves), not the retired Player/Weapon/Inventory payload. Schemas 1–4 are
## rejected explicitly by problem_with (never migrated, never half-loaded).
## 6: the player carries magazines and bullets of their own (CarriedAmmo) instead of the gun's reserve counters.
const SCHEMA_VERSION: int = 6


## "" if the data can be loaded, otherwise a reason to show the player.
static func problem_with(data: Dictionary) -> String:
	if not data.has("schema_version"):
		return "This is not a Lone Asset save."
	var version: int = int(data["schema_version"])
	if version > SCHEMA_VERSION:
		return "This save was made by a newer version of the game."
	if version < SCHEMA_VERSION:
		return "This save uses schema %d and cannot be loaded by this version of the game. Start a new mission." % version
	for key: String in ["mission_id", "mission", "objectives", "player", "guards"]:
		if not data.has(key):
			return "This save is incomplete (missing %s)." % key
	return ""


## Stamps the current schema and fills defaults for sections a new-schema save
## may omit. Older schemas never reach this (problem_with rejects them first).
static func migrate(data: Dictionary) -> Dictionary:
	var migrated: Dictionary = data.duplicate(true)
	migrated["schema_version"] = SCHEMA_VERSION
	if not migrated.has("mission") or not (migrated["mission"] is Dictionary):
		migrated["mission"] = {}
	if not migrated.has("objectives") or not (migrated["objectives"] is Dictionary):
		migrated["objectives"] = {}
	if not migrated.has("player") or not (migrated["player"] is Dictionary):
		migrated["player"] = {}
	if not migrated.has("guards") or not (migrated["guards"] is Array):
		migrated["guards"] = []
	if not migrated.has("world") or not (migrated["world"] is Dictionary):
		migrated["world"] = {"doors": {}, "terminals": {}}
	return migrated


static func to_text(data: Dictionary) -> String:
	return JSON.stringify(data, "\t")


## The parsed save, or an empty dictionary if the text is not a JSON object.
static func from_text(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}


static func vector_to_array(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


static func array_to_vector(a: Variant) -> Vector3:
	var values: Array = a if a is Array else []
	if values.size() != 3:
		return Vector3.ZERO
	return Vector3(float(values[0]), float(values[1]), float(values[2]))
