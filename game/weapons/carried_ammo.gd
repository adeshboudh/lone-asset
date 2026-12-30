class_name CarriedAmmo
extends RefCounted
## The ammunition the player carries besides what is in the gun: spare magazines and loose bullets. It stays with the
## player when the gun changes. Pure; the limits are in data/weapons/reload.tres.

const SETTINGS: ReloadSettings = preload("res://data/weapons/reload.tres")

var magazines: Array[Magazine] = []
## Calibre to count.
var bullets: Dictionary[String, int] = {}


## False when every magazine slot is taken.
func add_magazine(magazine: Magazine) -> bool:
	if magazines.size() >= SETTINGS.magazine_slots:
		return false
	magazines.append(magazine)
	return true


## Rounds in each spare magazine that fits this gun, empty ones included.
func rounds_for(data: WeaponData) -> Array[int]:
	var rounds: Array[int] = []
	for magazine: Magazine in magazines:
		if magazine.fits(data):
			rounds.append(magazine.rounds)
	return rounds


## Replaces the spare magazines that fit this gun, and leaves the others alone.
func set_rounds_for(data: WeaponData, rounds: Array[int]) -> void:
	magazines.assign(magazines.filter(func(magazine: Magazine) -> bool: return not magazine.fits(data)))
	for count: int in rounds:
		add_magazine(Magazine.of(data, count))


## Takes the fullest magazine that fits and returns its rounds; -1 when none has any. The magazine from the gun comes
## back with the rounds it had, also when it is empty (`keep_old` false: there was none in the gun).
func swap(data: WeaponData, rounds_in_gun: int, keep_old: bool) -> int:
	var best: Magazine = null
	for magazine: Magazine in magazines:
		if magazine.fits(data) and magazine.rounds > (best.rounds if best != null else 0):
			best = magazine
	if best == null:
		return -1
	magazines.erase(best)
	if keep_old:
		add_magazine(Magazine.of(data, rounds_in_gun))
	return best.rounds


func bullets_of(caliber: String) -> int:
	return bullets.get(caliber, 0)


func set_bullets(caliber: String, count: int) -> void:
	bullets[caliber] = clampi(count, 0, SETTINGS.bullets_per_caliber)


## Returns how many there was room for.
func add_bullets(caliber: String, count: int) -> int:
	var before: int = bullets_of(caliber)
	set_bullets(caliber, before + maxi(count, 0))
	return bullets_of(caliber) - before


func take_bullet(caliber: String) -> bool:
	if bullets_of(caliber) <= 0:
		return false
	bullets[caliber] -= 1
	return true


func save_state() -> Dictionary:
	return {
		"magazines": magazines.map(func(magazine: Magazine) -> Dictionary: return magazine.save_state()),
		"bullets": bullets.duplicate(),
	}


func load_state(state: Dictionary) -> void:
	magazines.clear()
	bullets.clear()
	for entry: Variant in state.get("magazines", []):
		if entry is Dictionary:
			add_magazine(Magazine.from_state(entry))
	var saved: Dictionary = state.get("bullets", {})
	for caliber: String in saved:
		set_bullets(caliber, int(saved[caliber]))
