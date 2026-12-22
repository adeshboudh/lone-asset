extends ItemData
class_name AttachmentData
# DATA for an attachment item (optic here; the full game also uses it for muzzles, lasers,
# magazines). Extends ItemData, so name/weight/icon/etc. come from there.
# Values live in attachments/<name>/<Name>.tres, e.g. attachments/kobra/Kobra.tres.
# Read by scripts/rig/WeaponRig.gd (via activeOptic.attachmentData) in ADS().
#   scope    = magnified scope (narrow FOV when aiming)
#   variable = scope with zoom steps (mouse wheel while aiming)
#   secondary= has a second, closer-range sight
#   hasMount = brings its own mount, so the gun's default mount is hidden
#   reticleSize / reticleSizeP = size of the reticle image at zoom 1/2/3 (x/y/z);
#                                 P = size when picture-in-picture is on

@export_group("Optic Parameters")
@export var scope = false
@export var variable = false
@export var secondary = false
@export var hasMount = false
@export var reticleSize: Vector3 = Vector3(0.1, 0.2, 0.3)
@export var reticleSizeP: Vector3 = Vector3(0.1, 0.2, 0.3)
