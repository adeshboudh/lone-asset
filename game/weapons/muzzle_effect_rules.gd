class_name MuzzleEffectRules
extends RefCounted
## Pure rules for how big and bright the muzzle effect of a gun is.


static func flash_scale(settings: MuzzleEffectSettings, pistol: bool, suppressed: bool) -> float:
	var gun: float = settings.pistol_flash_scale if pistol else 1.0
	return gun * (settings.suppressed_flash_scale if suppressed else 1.0)


static func smoke_scale(settings: MuzzleEffectSettings, pistol: bool) -> float:
	return settings.pistol_smoke_scale if pistol else 1.0


static func light_energy(settings: MuzzleEffectSettings, pistol: bool, suppressed: bool) -> float:
	var gun: float = settings.light_energy * (settings.pistol_light_scale if pistol else 1.0)
	return gun * (settings.suppressed_light_scale if suppressed else 1.0)
