class_name GunPoseSettings
extends Resource
## Where every gun sits on screen when it is not aimed (data/weapons/gun_pose.tres).

## Added to each gun's own highPosition, in metres: x right, y up, z back (negative z pushes the gun away).
## The aimed, canted and wall poses do not use it, so the sights stay centred.
## Share of the original idle and walking drift a gun keeps when it is not aimed. Shots follow the drift, so less of
## it means shots land closer to the crosshair.
@export_range(0.0, 1.0) var hip_drift: float = 0.35
@export var hip_offset: Vector3 = Vector3.ZERO
