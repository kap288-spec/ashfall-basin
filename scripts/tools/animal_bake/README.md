# Animal bake

Bakes the game's animal bodies from the MIT-licensed
[procedural-animals](https://github.com/majidmanzarpour/threejs-procedural-animals)
library (pinned to commit `c95ae49346aa8e140a924376cec6cf0073d99512` in `package.json`).
The library is installed with npm. Its source is not copied into this repo.

## Regenerate

```sh
cd scripts/tools/animal_bake
npm install
node bake.mjs                  # every model
node bake.mjs grizzly cougar   # only these
cd ../../..
godot --headless --path . --import
```

Node 18 or newer (baked with Node 22). The bake writes `art/models/animals/<model>.glb` and `<model>.json`,
replacing the files there. The `.glb` files are tracked in Git LFS.

## What is in a bake

- `<model>.glb` holds:
  - one skinned mesh, 15k vertices for the raven and 22k to 32k for the others;
  - the skeleton;
  - the coat data in vertex attributes, read by `art/shaders/animals/animal_coat.gdshader`;
  - the eyes as a second surface;
  - 30 fps clips. Clips whose names end in `-loop` loop.
- `<model>.json` holds:
  - the clips, with each loop's ground speed in game metres per second;
  - which clip each game pose plays;
  - the head, neck, jaw, breathing and foot bone names;
  - the body size used to fit the model to its template.

`scenes/animals/baked_animal_body.gd` reads both files.

## Files

| File | Job |
|---|---|
| `models.mjs` | Each game model: species, variant, seed, scale, colour fixes, clips and poses. |
| `bake.mjs` | Builds each model, records it and writes the two files. |
| `clips.mjs`, `clips_bird.mjs`, `clips_snake.mjs` | Record loops and pose clips with the library's own motion. |
| `poses.mjs` | Extra game poses layered on the library's motion: huff, stomp, lowered head, howl and others. |
| `recorder.mjs` | Steps an animal at 120 Hz and samples the bones at 30 fps. |
| `export_glb.mjs`, `glb.mjs` | Write the mesh, skin, coat attributes and clips as glTF. |

## Adding a model

1. Add an entry to `MODELS` in `models.mjs`. Its key is the game model name from
   `scenes/animals/animal_models.gd`.
2. Bake it.
3. `AnimalModels.build()` uses the baked body once `<model>.glb` and `<model>.json` exist.
   Every model without a bake keeps its procedural body.

## Licence

The baked models are derived from the library. Its MIT licence text ships beside them in
`art/models/animals/LICENSE-procedural-animals.txt`, and `art/CREDITS.md` credits it.
The library's own README and docs are reference only. This repo's `CLAUDE.md` rules apply here.
