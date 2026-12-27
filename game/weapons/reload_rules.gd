class_name ReloadRules
extends RefCounted
## What a gun should do about its ammunition now. Pure; WeaponRig plays the result.

enum Action {
	NONE,
	## Work the bolt or the pump: a round goes from the tube into the chamber.
	CYCLE,
	## Load loose rounds one by one (bolt guns and the shotgun).
	LOAD,
	## Swap the magazine.
	RELOAD,
}


## `spare`: loose rounds of a manual gun; for a magazine gun the rounds in its fullest spare magazine, because a swap
## for a magazine with fewer rounds than the one in the gun is no help.
## `asked`: the player pressed reload. Without it, only an empty gun does something by itself.
static func next_action(manual: bool, rounds: int, chambered: bool, capacity: int, spare: int, asked: bool) -> Action:
	if manual and not chambered and rounds > 0:
		return Action.CYCLE
	var empty: bool = rounds <= 0 and not chambered
	if spare <= 0 or not (asked or empty):
		return Action.NONE
	if manual:
		return Action.LOAD if rounds < capacity else Action.NONE
	return Action.RELOAD if spare > rounds else Action.NONE
