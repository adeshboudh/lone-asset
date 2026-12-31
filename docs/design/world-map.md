# World map and biomes

First rough version, 2026-12-30, ten missions and their order approved by the developer. **[D]** = decided by the developer. **[P]** = proposal. The missions come from [game-vision.md](game-vision.md); every place name is made up and has not been checked against other games or real places.

![Rough story map](world-map.svg)

The map is drawn by `python tools/world/draw_world_map.py`; change the places at the top of that file and run it again. It is a story map, about 160 x 110 km. Each mission is played on its own land of about 1 km, not on one open world.

## 1. The idea

- **Different biomes for the whole game, chosen by mission. [D]**
- **The year gets colder as the story gets darker. [P]** It starts in green late summer and ends in a January snowstorm.
- **The last mountain, the Warden, can be seen from the first mission. [P]** It comes closer as the story goes on.
- **The railway ties the story together. [P]** Attack supplies land at Sorvik, pass the capital and wait in Tolmen, on the line that leads to the border. That is the proof the agent follows.

## 2. Places [P]

| Place | What it is | Mission |
|---|---|---|
| Camp Hollis | Homeland training camp; HQ gives its orders here | 0 |
| Radar Hill 41 | Border radar station | 1 |
| Blackfir Forest, Lesna | Old fir forest with a logging village; relay and jamming mast | 2 |
| Zhelin | Burnt, abandoned village | 3 |
| Polgrad | Farm town with grain silos | 4 |
| Tolmen | Rail and factory city on the River Vesla; depot at Tolmen Yards | 5 |
| Sorvik, the Lighthouse | Ice port; the security agency sits in the old lighthouse fort | 6 |
| Dravnik | Capital of the Northern State; only the station and the streets around it | 7 |
| Rudvek | Mining town with a quarry | 8 |
| Lake Tiven | Mountain lake with a dam that feeds the bunker's power | 9 |
| The Warden | Highest peak of the Karnel Mountains, 2,870 m; command bunker | 10 |
| Brennick | Last Homeland town, end of the railway; would be hit first | Spoken of only |

## 3. Biome of each mission [P]

Strength from 0 (none) to 5 (as much as possible). These numbers are meant to become the settings of the land, biome and weather tools.

| | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Tree density | 2 | 3 | 5 | 4 | 1 | 2 | 1 | 1 | 1 | 2 | 1 |
| Tree size | 3 | 3 | 5 | 4 | 2 | 2 | 1 | 2 | 1 | 3 | 1 |
| Bushes and ferns | 3 | 3 | 4 | 1 | 3 | 3 | 1 | 0 | 1 | 1 | 0 |
| Boulders and cliffs | 1 | 4 | 2 | 1 | 0 | 1 | 4 | 0 | 5 | 4 | 5 |
| Steepness | 1 | 3 | 2 | 1 | 0 | 1 | 3 | 1 | 4 | 4 | 5 |
| Water and mud | 1 | 2 | 4 | 2 | 2 | 5 | 3 | 0 | 2 | 4 | 0 |
| Snow | 0 | 0 | 0 | 0 | 1 | 1 | 3 | 3 | 4 | 4 | 5 |
| Fog | 0 | 2 | 5 | 3 | 2 | 3 | 2 | 1 | 2 | 4 | 3 |
| Wind | 1 | 3 | 1 | 2 | 4 | 2 | 4 | 1 | 3 | 1 | 5 |
| Cloud | 2 | 3 | 4 | 4 | 1 | 5 | 4 | 3 | 4 | 2 | 5 |
| Buildings | 2 | 2 | 1 | 2 | 2 | 4 | 3 | 5 | 3 | 2 | 2 |

| Mission | Biome | Trees | Month and time | How you hide |
|---|---|---|---|---|
| 0 Training | Green hills | Oak, birch | September, day | Learning |
| 1 First Light | Border hills | Pine, birch, rowan | Early October, grey dawn | Behind boulders |
| 2 Dead Air | Deep fir forest, bog | Old and dead fir | Late October, night | In dark and fog |
| 3 Cold Ashes | Burnt forest, ruins | Black trunks, no leaves | Early November, dull day | In ruins; ash shows footprints |
| 4 Bitter Harvest | Open fields | Lines of poplars, hedges | Mid November, clear moonlit night | In ditches and tall crops, by timing |
| 5 Empty Shelves | River valley, city edge | Birch, willow | Late November, rainy dusk | In grass, wagons and rain noise |
| 6 Inside Voice | Frozen coast | Bent dwarf pine | December, half-light | Among rocks and wave noise |
| 7 Night Train | Old city in snow | Bare street trees | Late December, evening | On roofs, in steam and shadow |
| 8 Deep Seam | Quarry and tunnels | A few firs | Early January, day and underground | In darkness, by machine noise |
| 9 Still Water | Frozen lake, gorge | Snowy fir | Mid January, night | In ice fog; ice cracks aloud |
| 10 Quiet War | High peaks | Dwarf pine, dead trunks | Late January, night to sunrise | Inside the storm |

## 4. What can be shared

Ten missions do not need ten sets of art. Five families cover them:

| Family | Missions |
|---|---|
| Autumn woodland (pine, birch, boulders) | 0, 1, 5 |
| Fir forest (living, burnt, snowy) | 2, 3, 9 |
| Rock and snow | 6, 8, 10 |
| Open farmland | 4 |
| City and industry | 5, 7, 8 |

## 5. Questions for the developer

1. Do the ten places and their order fit the story in your head?
2. Which names do you want to change?
3. Is colder and darker with every mission right?

More than one level needs a change to `docs/architecture.md` in the same pull request.
