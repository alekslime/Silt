# Silt

A first-person horror game based on SCP-093, "The Red Sea Object". Design: [docs/SCP-093_Game_Design.docx](docs/SCP-093_Game_Design.docx).

Built with **Godot 4.7** (GDScript, Forward+). Targets Windows, macOS and Linux.

## Run

Open the folder in Godot 4.7 and press F5, or:

```sh
godot --path .
```

The main scene is a gray-box test room (`scenes/levels/test_room.tscn`).

| Key | Action |
|---|---|
| WASD / arrows | Move |
| Shift | Sprint (limited by breath) |
| F | Wrist light on/off (battery drains) |
| Left mouse | Fire the pistol (24 rounds, no refills) |
| E | Take what's under the crosshair; mash it to cut free when held (needs the knife) |
| R (hold, standing still) | Reel back to the mirror. Moving cancels it |
| T | Debug: something tugs the cable |
| Esc | Release the mouse; click to recapture |

## Layout

```
scenes/player/   first-person controller, stamina, head bob, lagging wrist light; equipment (pistol, knife, interact)
scenes/pickups/  things the subject can take (the field knife)
scenes/tether/   the cable: corner wrapping, length limit, reel, tug, drawing
scenes/mirror/   mirror prop with the cable anchor
scenes/unclean/  Watchers (move only when unseen) and the director (spawning, gathering)
scenes/ui/       head-camera HUD and wrist gauge
scenes/levels/   test room
shaders/         ps1_world (vertex snap + procedural pixel texture), ps1_post (dither, colour depth, vignette, grain)
materials/       gray-box materials using ps1_world
scripts/core/    input map (registered in code), screenshot helper
assets/models/   exported models (.glb)
assets/audio/    sound effects (.wav)
assets/source/   Blender sources (ignored by Godot)
tools/blender/   scripts that build models (make_watcher.py, make_props.py)
tools/audio/     script that synthesizes the sound effects
tests/           automated tether, Watcher and equipment tests, screenshot pose
docs/            design document
```

The world renders in a `SubViewport` at 1/3 resolution (426×240 at 720p), scaled up with nearest filtering. The HUD draws at full resolution on top.

## The Watchers

The Unclean only move when you are not watching them. They count as watched when they are on screen, not behind a wall, and either in the wrist light's beam or within about 2 m. A few start out of sight, one more appears each time you turn far enough to look away, and one more every 30 seconds, up to 37. Three or more within reach take hold of you: the screen closes in and, after a few seconds, the subject is Lost. Fewer than three and the hold fades.

## Weapons

The pistol never kills. A hit knocks a Watcher down for 8 seconds; it stays down while you watch it and is up the moment you look away. Every shot is loud: Watchers within 30 m hurry for a while, and another is drawn in from out of sight.

The field knife isn't issued; in the test room it lies on the table by the mirror. When three or more Watchers have hold of you, mash E to saw free. Each press costs breath. Break free and they are shoved back and knocked down, and the hold resets.

## Models and sounds

Models and sound effects are built by scripts so they can be regenerated:

```sh
blender --background --python tools/blender/make_watcher.py -- assets/models/watcher.glb assets/source/watcher.blend
blender --background --python tools/blender/make_props.py -- assets/models assets/source
python tools/audio/make_sfx.py assets/audio
```

## Tests

```sh
godot --headless --path . --fixed-fps 60 res://tests/tether_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/watcher_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/equipment_test.tscn
```

Each exits with 0 when every check passes. To grab a screenshot:

```sh
godot --path . --fixed-fps 60 res://tests/screenshot_pose.tscn -- --screenshot=/path/shot.png --frames=480
```

## License

SCP-093 and its test logs (scp-wiki.wikidot.com/scp-093, author unknown, rewritten by NekoChris) are licensed CC BY-SA 3.0. Writing and art derived from them in this project are shared under CC BY-SA 3.0 as well.
