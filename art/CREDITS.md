# Art credits

Third-party files here are CC0 (public domain): free for commercial use, no
attribution required. We credit the sources anyway. The one exception is the
animal models, which are derived from an MIT-licensed library (below).

## ambientCG (https://ambientcg.com), CC0

Photo-scanned materials, packed for Terrain3D by `scripts/tools/pack_terrain_textures.gd`
from the 1K-PNG downloads (albedo + height, normal + roughness).

| File | ambientCG asset | Used for |
|---|---|---|
| `textures/terrain/ambientcg/Grass003_*` | Grass003 | Meadow grass |
| `textures/terrain/ambientcg/Ground071_*` | Ground071 | Dirt trail |
| `textures/terrain/ambientcg/Gravel022_*` | Gravel022 | Trailhead and creek gravel bars |
| `textures/terrain/ambientcg/Rock030_*` | Rock030 | Cliffs, talus and the generated boulders |
| `textures/terrain/ambientcg/Ground038_*` | Ground038 | Ash in the burn |
| `textures/terrain/ambientcg/Snow010A_*` | Snow010A | Snow on the peaks |
| `textures/terrain/ambientcg/Gravel020_*` | Gravel020 | Creek bed pebbles |
| `textures/terrain/ambientcg/Ground082S_*` | Ground082S | Needle litter under the trees |
| `textures/trees/Bark014_*` | Bark014 | Conifer trunks |
| `textures/trees/Bark001_*` | Bark001 | Packed for burned snags (not used yet) |

## procedural-animals (https://github.com/majidmanzarpour/threejs-procedural-animals), MIT

Copyright (c) 2026 Majid Manzarpour and procedural-animals contributors. MIT licence;
the full text is in `models/animals/LICENSE-procedural-animals.txt` and must ship with
the models. Built from commit `c95ae49346aa8e140a924376cec6cf0073d99512`.

`models/animals/*.glb` (and the `*.json` beside each) are baked from this library's
procedural bodies, coats and motion by `scripts/tools/animal_bake/` (see its README):
the wolves, black bear, grizzly, cougar, elk, mule deer, mountain goat, raven and
rattlesnake. The library's source is not copied into this repo; the bake tool installs
it with npm.

## Kenney Nature Kit (https://kenney.nl/assets/nature-kit), CC0

Placeholders from milestone 2, no longer placed in the world:
`models/nature/tree_pine*.glb` and `models/nature/stone_*.glb`.

## Made for this project

- `textures/foliage/conifer_branch.png`: needle-branch card painted by `scripts/tools/generate_conifers.gd`.
- `models/generated/conifer_*.tscn`: conifers built by `scripts/tools/generate_conifers.gd`.
- `models/generated/rock_*.tscn`: boulders built by `scripts/tools/generate_rocks.gd`.
- `models/generated/burned_snag.tscn`: dead tree built by `scripts/tools/generate_test_woods.gd`.
- `textures/terrain/*.png` (outside `ambientcg/`): the first placeholder terrain textures,
  made by `scripts/tools/generate_terrain_textures.gd`, no longer used.
- `models/painterly/`: painterly-style conifers, aspens, snag, shrubs, ferns,
  grass tufts, wildflowers, logs, stump and boulders built by
  `scripts/tools/generate_painted_models.gd` and `generate_rocks.gd -- --painterly`.
- `styles/`: art style presets (sky, light, fog and terrain colors), written for this project.
- `models/materials/`, `shaders/`: written for this project, except as noted below.

## Adapted code

- `shaders/painterly/painterly_terrain.gdshader` adapts the vertex stage and
  height-to-normal code of Terrain3D's `extras/shaders/minimum.gdshader`
  (MIT license, Copyright © 2023-2026 Cory Petkovsek, Roope Palmroos, and
  Contributors; full text in `addons/terrain_3d/LICENSE.txt`).
