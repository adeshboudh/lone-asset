class_name ControlsText
extends RefCounted
## The key list, in one place: the hint at mission start and Settings > Controls.

const HINT: String = "WASD move   Shift sprint   C crouch   Q/E lean   Space jump   F use\nLMB fire   RMB aim   R reload   X fire mode   Tab inventory   Esc pause"
const ALL: Array[Array] = [
	["W A S D", "Move"], ["Shift", "Sprint"], ["C", "Crouch"], ["Q / E", "Lean"], ["Space", "Jump"],
	["F", "Use (hold for downloads)"], ["Tab", "Inventory: magazines and bullets"], ["Esc / P", "Pause, resume"],
	["Left mouse", "Fire"], ["Right mouse", "Aim"], ["Middle mouse", "Tilted aim while aiming"], ["R", "Reload, load rounds, clear a jam"], ["X", "Fire mode"],
	["V", "Check ammo"], ["T", "Laser"], ["Wheel", "Scope zoom while aiming"],
	["Alt", "Secondary scope while aiming"], ["Ctrl + wheel", "Move the scope along the rail"],
	["Esc", "Close a screen"],
]
