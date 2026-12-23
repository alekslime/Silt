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
| R (hold, standing still) | Reel back to the mirror. Moving cancels it |
| T | Debug: something tugs the cable |
| Esc | Release the mouse; click to recapture |

## Layout

```
scenes/player/   first-person controller, stamina, head bob, lagging wrist light
scenes/tether/   the cable: corner wrapping, length limit, reel, tug, drawing
scenes/mirror/   mirror prop with the cable anchor
scenes/unclean/  Watchers (move only when unseen) and the director (spawning, gathering)
scenes/ui/       head-camera HUD and wrist gauge
scenes/levels/   test room
shaders/         ps1_world (vertex snap + procedural pixel texture), ps1_post (dither, colour depth, vignette, grain)
materials/       gray-box materials using ps1_world
scripts/core/    input map (registered in code), screenshot helper
assets/models/   exported models (.glb)
assets/source/   Blender sources (ignored by Godot)
tools/blender/   scripts that build models, e.g. make_watcher.py
tests/           automated tether and Watcher tests, screenshot pose
docs/            design document
```

The world renders in a `SubViewport` at 1/3 resolution (426×240 at 720p), scaled up with nearest filtering. The HUD draws at full resolution on top.

## The Watchers

The Unclean only move when you are not watching them. They count as watched when they are on screen, not behind a wall, and either in the wrist light's beam or within about 2 m. A few start out of sight, one more appears each time you turn far enough to look away, and one more every 30 seconds, up to 37. Three or more within reach take hold of you: the screen closes in and, after a few seconds, the subject is Lost. Fewer than three and the hold fades.

## Models

Models are built by Blender scripts so they can be regenerated:

```sh
blender --background --python tools/blender/make_watcher.py -- assets/models/watcher.glb assets/source/watcher.blend
```

## Tests

```sh
godot --headless --path . --fixed-fps 60 res://tests/tether_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/watcher_test.tscn
```

Each exits with 0 when every check passes. To grab a screenshot:

```sh
godot --path . --fixed-fps 60 res://tests/screenshot_pose.tscn -- --screenshot=/path/shot.png --frames=480
```

## License

SCP-093 and its test logs (scp-wiki.wikidot.com/scp-093, author unknown, rewritten by NekoChris) are licensed CC BY-SA 3.0. Writing and art derived from them in this project are shared under CC BY-SA 3.0 as well.
