class_name ProfileRules
extends RefCounted
## Pure rules for the profile that carries the operative between missions (Task 7):
## health, condition, the gun SlotData snapshot, the ammunition carried, and stance flags.
## Position, stance pose and the mission belong to a checkpoint, not the profile.

const VERSION: int = 3
const KEPT_KEYS: Array[String] = ["health", "condition", "gamedata", "rig", "supply"]


## The profile for a SandboxCheckpoint snapshot (place keys are dropped).
static func build(player_state: Dictionary) -> Dictionary:
	var profile: Dictionary = {"profile_version": VERSION}
	for key: String in KEPT_KEYS:
		if player_state.has(key):
			profile[key] = player_state[key]
	return profile


## "" if the profile can be applied, otherwise the reason.
static func problem_with(data: Dictionary) -> String:
	if not data.has("profile_version"):
		return "This is not a Lone Asset profile."
	if int(data["profile_version"]) > VERSION:
		return "This profile was made by a newer version of the game."
	if not data.has("rig") or not data["rig"] is Dictionary:
		return "This profile has no gun state."
	return ""
