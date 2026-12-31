class_name BiomeSettings
extends Resource
## How strong each part of a mission's landscape is, from 0 (none) to 5 (as much as possible), as in
## docs/design/world-map.md. Read by the builders in arena/; a new biome is a new file.

@export_group("Trees")
## How many trees stand on a hectare.
@export_range(0.0, 5.0) var tree_density: float = 3.0
## How many of them are old giants.
@export_range(0.0, 5.0) var tree_size: float = 3.0
## Part of the trees that is dead (0–1).
@export_range(0.0, 1.0) var dead_share: float = 0.08

@export_group("Sky")
@export_range(0.0, 5.0) var clouds: float = 2.0

@export_group("Ground")
## Ferns and bushes.
@export_range(0.0, 5.0) var undergrowth: float = 2.0
## Rocks, and boulders large enough to hide behind.
@export_range(0.0, 5.0) var boulders: float = 1.0
## Fallen trees, logs, stumps and roots.
@export_range(0.0, 5.0) var dead_wood: float = 1.0
