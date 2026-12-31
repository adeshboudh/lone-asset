# Blackfir Forest, step 4: physics

Design: [2026-12-30-blackfir-forest-sample-design.md](../specs/2026-12-30-blackfir-forest-sample-design.md). Kept as a record of the parts and checks.

- [x] `ThinTrees` and `FallingTree`: young firs are solid, break after enough bullets, fall and stay a picture; at most four fall at once
- [x] Broken trees in the checkpoint (`world.broken_trees`), also when the forest is not loaded yet
- [x] `Undergrowth` and `bend.gdshaderinc`: ferns, grass and new small firs lean away and sway; ferns and small firs rustle
- [x] Guards hear rustling (new noise `rustle`) and a landing tree (`tree_fall`, 45 m)
- [x] Crowns and small firs block guards' eyes (new physics layer 5, "foliage")
- [x] Sounds made by `tools/audio/make_forest_sounds.py`
- [x] Speed compared inside one run: old plants against new ones
- [ ] Playtest and approval by the developer

Left out: flattening plants and shaking big trees when something explodes, because the game has no explosives. `ThinTrees.break_tree()` is ready for them.
