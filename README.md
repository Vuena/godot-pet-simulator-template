# Godot 4 Pet Simulator Template

A free, small pet simulator template for **Godot 4**: your pets follow you round a snowy garden, get hungry and lonely over time, and you look after them. Fill the food bowl and the hungry ones run over and eat; click a pet to give it a pat. Plain GDScript (MIT) and free CC0 low-poly models, so you can copy anything into your own game.

**Open `project.godot` in Godot 4.x and press F5.** No addons, no C#.

![Demo: two hungry pets show food bubbles, the character fills the bowl, the cat and the fox run over and eat, then each pet gets a pat and hearts pop up](docs/demo.gif)

*(Recorded with `tools/record.sh`: the real game, driven by a small autopilot script.)*

## What it does

- **Pet needs.** Every pet has **Food** and **Love** (0-100). Both go down over time. A thought bubble over its head shows what it wants: a food bowl, a heart, or "z" when it sleeps.
- **Feeding.** Walk to the bowl and press **E** to fill it (3 servings). A pet whose food is low walks to its own spot round the bowl, plays its `eat` clip, and comes back full. Pets that are not hungry leave the food alone.
- **Petting.** Click a pet: +30 love, a happy clip, a hop and floating pixel hearts. The cursor turns into a hand over a pet.
- **Following.** Each pet keeps its own spot behind you, walks or runs by distance (the owl flies), idles, sits after 5 seconds and falls asleep after 16.
- **Third-person controller.** Camera-relative WASD, run, jump, orbit camera with zoom. 8 rigged characters on one skeleton: press **C** to swap.
- **HUD** built in code: a card per pet with its two bars and its mood, a key prompt next to the bowl, short messages ("Rusty is hungry"), a controls panel. One font and a handful of colours at the top of `hud.gd`.
- **A headless smoke test** that plays the whole loop: walk, follow, needs dropping, petting by mouse click, filling the bowl with E, a hungry pet eating and coming back full.

About 1,600 lines of commented, typed GDScript. The garden, the bowl, the bubbles and the hearts are made in code, so the only files you import are the CC0 `.glb` models and one font.

![Screenshot: pet cards with food and love bars on the left; Mochi and Rusty are hungry, Hoot wants a pat; thought bubbles over their heads](docs/screenshot.png)

## Run it

1. Install **Godot 4.x** from [godotengine.org](https://godotengine.org/download). Tested with **Godot 4.7.2**. It only uses long-standing 4.x features, so 4.3 and newer should work, but I have not tried older versions.
2. Clone or download this repo.
3. In the Project Manager choose **Import**, pick `project.godot`, open it and press **F5**.

The first import takes a few seconds while Godot converts the models. The project uses the *Compatibility* renderer, so it runs on almost any GPU and exports to the web.

### Controls

| Input | Action |
| --- | --- |
| `W A S D` / arrow keys | Move (relative to the camera) |
| `Shift` | Run |
| `Space` | Jump |
| Left click on a pet | Pat it |
| `E` (next to the bowl) | Fill the food bowl |
| Right mouse drag, or `Z` / `X` | Orbit the camera |
| Mouse wheel | Zoom |
| `1` / `2` | Wave / dance |
| `C` | Next character |
| `H` | Hide the controls panel |

## How it works

```
scenes/main.tscn       Main (main.gd): Garden, Player, Pets, CameraRig, HUD; the bowl is added in code
scenes/player.tscn     CharacterBody3D + capsule; the model is loaded by player.gd
scenes/pet.tscn        CharacterBody3D + capsule; the model is loaded by pet.gd
scripts/pet.gd         needs (food, love), states FOLLOW / TO_BOWL / EATING / HAPPY, follow logic, bubble
scripts/food_bowl.gd   the bowl model, servings, eating spots round it
scripts/main.gd        spawns pets and the bowl, mouse picking, E to fill, the pet table (names, start needs)
scripts/hud.gd         pet cards, prompt, messages, controls panel
scripts/player.gd      controller, animation state machine, character swapping
scripts/camera_rig.gd  orbit / zoom / smooth follow
scripts/garden.gd      sky, light, snow, fence, falling snow, props table (edit PROPS to redecorate)
scripts/effects.gd     pixel icons (heart, food, sleep), thought bubbles, floating hearts
scripts/anim_util.gd   helpers for imported .glb files (see below)
scripts/input_setup.gd registers the input actions in code (change the key table to rebind)
scripts/autopilot.gd   scripted demo used only for recording the GIF (`--autopilot`)
tools/smoke_test.gd    headless test; tools/record.sh re-records the GIF
```

All the tuning lives in exported variables on `Pet` (Inspector, group *Needs*): `food_decay`, `love_decay`, `hungry_below`, `needy_below`, `meal_value`, `pat_value`, `eat_time`. `FoodBowl` has `max_servings` and `reach`.

Three things that trip people up with imported `.glb` animals, and how this project handles them (all in `scripts/anim_util.gd`):

- **Clips do not loop after import.** `AnimUtil.set_looping()` switches `idle`, `walk`, `run`, `eat` ... to `LOOP_LINEAR` once per model.
- **Each animal file contains two meshes** (`*_LOD0` detailed, `*_LOD1` mobile) that would draw on top of each other. `AnimUtil.setup_lod()` uses Godot's visibility ranges so LOD0 shows up close and LOD1 far away.
- **One-shot clips.** `idle_alt`, `sit` and the happy clips play once and must not be restarted every frame; `pet.gd` tracks that with a small timer.

### Extend it

- **Another animal:** drop a rigged `.glb` with `idle`, `walk`, `run` and `eat` clips into `assets/pets/`, add an entry to `Pet.SPECIES` in `scripts/pet.gd` (path, scale, speeds, happy clip, bubble height) and one line to `PET_SLOTS` in `scripts/main.gd` (name, spot, starting needs).
- **A third need** (energy, fun ...): add a variable and a decay rate in `pet.gd` next to `food` and `love`, a state that fixes it (copy `TO_BOWL` / `EATING`), an icon in `effects.gd` and one `_bar_row()` call in `hud.gd`.
- **Something to spend:** give `main.gd` a coin counter, pay out when a pet is fed or patted, and charge for filling the bowl. That is where a pet game starts to become a game.
- **Saving:** the state you need is small: each pet's `food`, `love` and position, and the bowl's `servings`. Write them to a `ConfigFile` or JSON in `user://`.

### Tests

```bash
# imports the project and runs the main scene for a few seconds; should print no errors
godot --headless --path . --quit-after 300

# the smoke test: prints one "ok" line per check and "SMOKE TEST: PASSED"
godot --headless --fixed-fps 60 --path . --script res://tools/smoke_test.gd
```

## Assets and licences

- **Code** (`scripts/`, `scenes/`, `tools/`, `project.godot`): MIT, see [LICENSE](LICENSE).
- **3D models, animations, textures** in `assets/`: **CC0 1.0 (public domain)**, see [assets/LICENSE-ASSETS.txt](assets/LICENSE-ASSETS.txt). Use them for anything, commercial included, no credit needed. They are the free samples of my packs; nothing from a paid pack is in this repo.
- **Font** `assets/fonts/Fredoka-Bold.ttf`: SIL Open Font License 1.1, see [assets/fonts/OFL.txt](assets/fonts/OFL.txt).

**Honest note:** I (Vuena) made these models myself with my own procedural Blender Python code, which I wrote with AI help. The meshes and textures are not AI-generated. This template's code was also written with AI assistance, then tested by running it (the smoke test above).

## More

Full Pet Simulator Complete Kit (more animals, systems, UI): https://vuena.itch.io/pet-simulator-complete-kit

It is a separate paid Godot 4 project: 99 pets, eggs and hatching, merge tiers, islands to unlock, upgrades, saving, and a full phone-ready UI. None of its code or files are in this repo.

Other packs, including the full **Cute Pets & Wildlife** set these three animals come from: [vuena.itch.io](https://vuena.itch.io). Free CC0 models: [Vuena Free Mega Starter](https://vuena.itch.io/vuena-free-mega-starter).

If you make something with this, I would love to see it.
