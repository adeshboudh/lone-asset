class_name ControlsText
extends RefCounted
## The key list, in one place: the hint at mission start and Settings > Controls.

const HINT: String = "WASD move   Shift sprint   C crouch   Q/E lean   Space jump   G use\nLMB fire   RMB aim   R reload   F fire mode   Tab loadout   Esc pause"
const ALL: Array[Array] = [
	["W A S D", "Move"], ["Shift", "Sprint"], ["C", "Crouch"], ["Q / E", "Lean"], ["Space", "Jump"],
	["G", "Use (hold for downloads)"], ["Tab", "Loadout"], ["Esc / P", "Pause"],
	["Left mouse", "Fire"], ["Right mouse", "Aim"], ["R", "Reload, clear a jam"], ["F", "Fire mode"],
	["X", "Inspect the gun"], ["V", "Check ammo"], ["T", "Laser"], ["Wheel", "Scope zoom while aiming"],
]
