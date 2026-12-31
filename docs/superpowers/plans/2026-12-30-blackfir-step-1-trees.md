# Blackfir Forest, step 1: trees

Design: [2026-12-30-blackfir-forest-sample-design.md](../specs/2026-12-30-blackfir-forest-sample-design.md). Done in one session; kept as a record of the parts and checks.

- [x] `arena/forest/measure_forest`: pictures and graphics card time at four fixed places, before any change
- [x] `tools/world/make_fir_branch.py`: one full branch from scanned twigs
- [x] `ForestRules` (number, kinds, spacing) with `tests/unit/test_forest_rules.gd`; `BiomeSettings` and `data/world/biomes/blackfir.tres`
- [x] `ForestTrees`: four kinds, each with near mesh, middle mesh and flat picture
- [x] Placement in `build_forest.gd`, largest trees first, path and guard post kept free
- [x] `tree_detail` per graphics level, so that Low is not slower than before
- [x] `forest_by_hand.tscn`, which a rebuild leaves alone
- [ ] Playtest and approval by the developer
