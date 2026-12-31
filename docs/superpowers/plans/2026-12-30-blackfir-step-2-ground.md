# Blackfir Forest, step 2: ground

Design: [2026-12-30-blackfir-forest-sample-design.md](../specs/2026-12-30-blackfir-forest-sample-design.md). Done in one session; kept as a record of the parts and checks.

- [x] Scans reduced to game size: `tools/blender/reduce_forest_props.py`
- [x] Scanned floor, path and rock on the land (`ForestTextures.ground`)
- [x] `ForestProps`: boulders, rocks, logs, stumps, roots, ferns; numbers from the biome file
- [x] Placement: boulders, fallen firs, trees, small things, grass; nothing on the path or the guard post; rocks rest on the lowest ground under them
- [x] Tests: nothing solid where guards walk, a boulder stops bullets and the player, Low graphics
- [ ] Playtest and approval by the developer
