# Tether

*"Hold still and I can pull you up."*

A first-person horror game about going down a hole on a rope. A sinkhole has reopened under the mining town of Halloway. Your sister went down with a survey team and their line came back cut. You go down after her on 300 metres of winch cable, and Dez works the winch at the top. Down there are people standing still in the dark who move only when nobody is looking at them, and the winch can only haul you up while you stand still.

Design: [docs/TETHER.md](docs/TETHER.md). The game is being rebuilt from an earlier SCP-093 project; the old worlds are still playable from the title screen as test worlds until the descents replace them (old design: [docs/archive/SCP-093_Game_Design.docx](docs/archive/SCP-093_Game_Design.docx)).

Built with **Godot 4.7** (GDScript, Forward+). Targets Windows, macOS and Linux.

## Run

Open the folder in Godot 4.7 and press F5, or:

```sh
godot --path .
```

The game opens on the title screen: **Descend** lists the four descents. Only the first, **The Throat** (`scenes/throat/throat.tscn`), is in so far, and only its topside and winch: take the flares and the line knife from the camp table, clip in at the winch, walk out on the catwalk, step off, lower sixty metres, then hold R and keep still while Dez hauls you back up. **Test worlds (old build)** opens the earlier SCP-093 worlds (press 1–6 there; Esc returns to the title): the Blue world (`scenes/blue/blue_world.tscn`), the Green world (`scenes/green/green_world.tscn`), the Violet world (`scenes/violet/violet_world.tscn`), the Yellow world (`scenes/yellow/yellow_world.tscn`), the Red world (`scenes/red/red_world.tscn`) and the Amber world (`scenes/amber/amber_world.tscn`). The gray-box test room (`scenes/levels/test_room.tscn`) is still there for trying the systems out.

| Key | Action |
|---|---|
| WASD / arrows | Move |
| Shift | Sprint (limited by breath) |
| F | Wrist light on/off (battery drains) |
| Left mouse | Strike and throw a flare: everything in its light is held still until it burns out. In the old worlds: fire the pistol or the Tears revolver |
| Q | Switch between the pistol and the Tears revolver (once you have it) |
| Right mouse | Throw a bottle or can |
| Left mouse (reading) | Turn the page |
| E | Clip in at the winch; take, read or open what's under the crosshair, step into or out of a locker, take the rope and climb at the bottom of a shaft; mash it to cut free when held (needs the knife) |
| S / Shift+S / W (in a shaft) | Lower / lower fast (costs breath) / climb |
| R (hold, standing still) | The winch hauls you back up the rope, up shafts too. Moving stops it |
| C (hold, with the knife) | Saw through the rope at the harness. There's no undoing it: nobody can haul you up after |
| V | Key the radio: a click down the line to Dez (answers his check-ins) |
| T | Debug: something tugs the cable |
| Esc | Release the mouse; click to recapture |

## Layout

```
scenes/player/   first-person controller, stamina, head bob, lagging wrist light; equipment (flares, the line knife, throwing, interact; the old pistol)
scenes/pickups/  things the subject can take (knife, bottles, cans) and thrown objects
scenes/hiding/   hiding spots (the locker)
scenes/tether/   the rope: corner wrapping, length limit, the haul, tugs, hands on the rope, cutting, drawing
scenes/mirror/   mirror prop with the cable anchor
scenes/unclean/  Watchers (move only when unseen) and the director (spawning, gathering)
scenes/ui/       head-camera HUD and wrist gauge
scenes/props/    doors (Watchers open unlocked ones)
scenes/shaft/    shaft volumes: hang on the cable, lower and climb
scenes/descent/  Descent base class: topside, clipping in, Dez's depth calls and haul count, the winch sounds
scenes/flare/    flares: thrown, burning, holding every Still in their light
scenes/radio/    the radio: Dez's lines as subtitles over a muffled voice, squelch and static, the winch behind him, check-ins; dez_lines.gd holds every take
scenes/throat/   descent 1, the Throat
scenes/blue/     the Blue world: story script, the figure, the crawler, the clipping
scenes/green/    the Green world: story script, the scarecrow, the photograph and the diary
scenes/violet/   the Violet world: story script, the car, the lift, the breaker, its documents
scenes/yellow/   the Yellow world: story script, the wall safe, the terminal and the diary
scenes/red/      the Red world: story script, the gate (pillar and agent), the wall of discs, the agent report
scenes/amber/    the Amber world: story script, storms, the Unburied (giant.gd)
scenes/menu/     title screen (title.gd) and the old test-world selection
scenes/levels/   level base class wiring, test room
scripts/levels/  Level base class
scripts/fx/      small effects (flickering lamp, spinner, scatter for fields, skin)
scripts/interact/ Relay: something you press that belongs to another node (a lift button, the safe dial)
shaders/         ps1_world (vertex snap + procedural pixel texture), ps1_post (dither, colour depth, vignette, grain)
materials/       gray-box materials using ps1_world
scripts/core/    input map (registered in code), screenshot helper
assets/models/   exported models (.glb)
assets/audio/    sound effects (.wav)
assets/source/   Blender sources (ignored by Godot)
tools/blender/   scripts that build models (make_topside.py, make_kit.py, make_unclean.py, make_props.py, make_blue_world.py, make_green_world.py, make_violet_world.py, make_yellow_world.py, make_red_world.py, make_amber_world.py)
tools/levels/    level generators (gen_throat.py and topside.py, the topside every descent shares; gen_blue_world.py, gen_green_world.py, gen_violet_world.py, gen_yellow_world.py, gen_red_world.py, gen_amber_world.py; tscn.py writes the files)
tools/audio/     script that synthesizes the sound effects
tests/           automated tests, screenshot poses
docs/            design document
```

The world renders in a `SubViewport` at 1/3 resolution (426×240 at 720p), scaled up with nearest filtering. The HUD draws at full resolution on top.

## Test worlds (old SCP-093 build)

These come from the project's first direction, a game based on SCP-093. They stay playable while the Tether descents are built, and their parts (the tunnel, the farm, the city, the crowds) will be reused.

### The Blue world

After the Blue test log. You come through the mirror onto a dark blue plain under a starless sky. About 50 m ahead is a square hole. Step off its edge and the harness catches on your cable: lower yourself 100 m to a concrete tunnel. A high screech greets you at the bottom, and a figure stands far down the tunnel before the seventh door. It is gone once you look away, or if you come close.

Six doors line the tunnel on alternating sides; the fifth is locked. Room 3 holds a cot, cereal boxes, empty water bottles, a newspaper clipping and the field knife. Taking the knife is the turn: the crowd starts to build behind you, up to 37, something on the other side pulls at the cable, and far out on the plain a huge shape groans. Hold R to be reeled back: the cable drags you along the tunnel, hoists you up the shaft and pulls you over the plain to the mirror, where the test log is read back. Being Lost restarts the test.

To change the layout, edit `tools/levels/gen_blue_world.py` and run it; it rewrites `scenes/blue/blue_world.tscn`.

### The Green world

After the Green test log. A 1950s farm at dusk: a dirt road between cornfields to a farmhouse, a barn, a windmill and a rusting truck. Two Crawlers circle far out. A few figures stand still in the fields, a scarecrow has always turned a little more toward you when you look back, and the figure stands at the top of the barn's ladder. On the mantel, a family photograph: the grandfather wears the disc.

The farmer's diary is in the storm shelter behind the house. Reading it is the turn: the crickets stop, and three hundred Unclean come out of the corn and stand around the house while you are below. They wait while you are in the house or the shelter. Out in the open they come, only while unwatched, and you hear their feet in the grass when you look away. A shot knocks one down; the knife throws back the ones that take hold. Get back to the mirror.

The crowd (`scenes/unclean/crowd.gd`) is one node for hundreds of figures: a MultiMesh and a bare physics body each. The director counts them toward a gathering like Watchers.

### The Violet world

After the Violet test log. An overgrown city at dusk; an avenue from the mirror to the X.E.A. Research Partners tower. The lobby's terminal lists the floors (there is no 13). The lift goes to floor 74, the recovery ward: tubes with patients still in them, the patient ledger, a sin chart, the figure at the windows. The cable runs down the lift shaft, so Control can't reel you in from up there, and on the ward it gives out before the far corner. Walk round the tubes and back the other way and the cable winds round them: the lift won't take you down until you free it.

Read the ledger and the next ride down stops at 13. The doors open on a dark office, the power dies, and the breaker is across the room among what was waiting at the desks. Back in the lobby the avenue has filled. There's a car at the kerb (E to get in or out, WASD to drive); it shoves them aside, but Control can't reel in a subject in a vehicle. Drive as close to the mirror as you dare, get out, stand still.

The floors are closer together than 74 storeys would be, so the ward is within the 300 m cable.

### The Yellow world

After the Yellow test log: an office tower that goes on for ever, and no cable. You come through the washroom mirror on floor 0, and the only way back is to lay the disc on that mirror again. The terminal on the nearest desk welcomes you back by name (your login name).

The lift goes down to the observation deck on −110. It looks out over an atrium a hundred metres across, and three hundred people stand on its floor far below, looking up at you. A diary on the deck tells you about the safe on 54, gives its combination, and ends: "I suspect they are us."

On the ride up to 54 the lights go out. When they come back there are fourteen people in the lift who weren't there before. They do nothing; they stand there facing you. The lift won't leave while any of them is standing in it. Inside R. Hale's office on 54, the safe holds the Tears revolver: 24 rounds, quiet, and each one gives one of the Unclean rest for good. To get back down you have to clear the lift. Knock them down with the 9mm (they stay down only while you watch them), or spend Tears rounds, which never come back. Floor 0 has filled up by the time you return. Get to the mirror.

The floors are as close together as the lift needs them to be.

### The Red world

After the Red test log, and the finale. You come through the mirror into a machine room and follow a corridor of pipes and gauges. The agent's 1972 report lies on a desk halfway along. The corridor opens into the chamber: a stone cylinder 80 m across and 120 m tall, its walls set row on row with copies of the disc. A pillar ten metres thick turns slowly in the middle and rises out of sight. The 1972 agent is fused into its face: the figure who stood at the edge of every world. He is the seal, and he is awake. Around the pillar, in eleven rings, the Unclean stand facing it. They aren't gathering. They're waiting. One aisle runs through the rings to the terminal at the pillar's foot.

The terminal counts Clean, Unclean and Lost, and takes one of three commands. Control can't reel you out of the chamber until you've answered.

- **SEAL**: take his place. The pillar stops; lay the disc in the socket in his chest. He sleeps.
- **RETURN**: leave the gate as it is. The rings turn to watch you go; hold R.
- **RELEASE** (needs 12 Tears): one round lays a whole ring to rest, and eleven rings means eleven rounds. The agent goes last and won't take a round before then. The round isn't spent if he turns it away.

You arrive with the Tears revolver and 24 rounds (`start_tears`). Each ending is a short card for now; #4 gives them their own scenes.

### The Amber world

Ours, not from the test logs. Golden dunes under a low sun, the ribs and skull of dead giants half buried in the sand, and 230 m out, the bell tower of a sunken basilica. Inside it, on a pedestal, is a Tears round. Take it and be reeled home.

The Unburied lives here: an Unclean that carried so much it grew. It rises out of the sand from the waist, about 110 m tall, and drags itself across the dunes on arms 150 m long, a hand at a time. It sees from its head. Out in the open, its attention grows, slowly while you stand still, faster while you move, at once if you fire. The picture breaks up while it watches you. When its attention is full it raises a hand over where it saw you and a shadow spreads on the sand. The hand follows slower than a walk and comes down when it's over you, or after a few seconds. Standing still is death; sprinting out from under the shadow gets you clear, though the impact throws you. Dunes, the ribs, the skull and the ruins hide you from it, and a roof (the steeple's) keeps the hand off you. Sandstorms blow through every minute or two and blind it for a while. Once you take the round, the storms stop, it knows, and the far ones on the horizon turn to look.

## The Watchers

The Unclean only move when you are not watching them. They count as watched when they are on screen, not behind a wall, and either in the wrist light's beam or within about 2 m. A few start out of sight, one more appears each time you turn far enough to look away, and one more every 30 seconds, up to 37. Three or more within reach take hold of you: the screen closes in and, after a few seconds, the subject is Lost. Fewer than three and the hold fades.

## Weapons

The pistol never kills. A hit knocks a Watcher down for 8 seconds; it stays down while you watch it and is up the moment you look away. Every shot is loud: Watchers within 30 m hurry for a while, and another is drawn in from out of sight.

The field knife isn't issued: in the Blue world it lies in room 3; in the test room, on the table by the mirror. When three or more Watchers have hold of you, mash E to saw free. Each press costs breath. Break free and they are shoved back and knocked down, and the hold resets.

The Tears revolver is in a safe in the Yellow world. A Tears round makes no noise. It gives one of the Unclean rest: it sighs, sinks and crumbles away for good. There are 24 rounds and no more. Q switches weapons.

## Throwing and hiding

Bottles and cans (carry up to three) are thrown with the right mouse button. Where one lands, Watchers within earshot (20 m for a smashing bottle, 12 m for a can) walk to the noise for a few seconds instead of to you. A Watcher within 3 m of you ignores the noise. A bottle smashes; a can clatters and can be picked up again once it stops.

Lockers hide you. Inside, the light is off and you see out through the vents. The Watchers lose track of you: they go to where you were last seen and search around it, and they can't take hold of you. They also move freely, because from inside you can't watch them. You can't reel in from a locker, and you can't step out while one stands right outside.

## Models and sounds

Models and sound effects are built by scripts so they can be regenerated. The Unclean (`watcher.glb`, used by Watchers, crowds, the figure and the agent) is made from a Mixamo mannequin (Ch36, downloaded from mixamo.com, not kept in the repository): the script poses it standing with its arms down, bakes the pose, cuts it to about 1,100 triangles and turns it to face Godot's forward.

```sh
blender --background --python tools/blender/make_unclean.py -- /path/to/Ch36_nonPBR.fbx assets/models/watcher.glb assets/source/watcher.blend
blender --background --python tools/blender/make_props.py -- assets/models assets/source
blender --background --python tools/blender/make_topside.py -- assets/models assets/source
blender --background --python tools/blender/make_kit.py -- assets/models assets/source
blender --background --python tools/blender/make_blue_world.py -- assets/models assets/source
blender --background --python tools/blender/make_green_world.py -- assets/models assets/source
blender --background --python tools/blender/make_violet_world.py -- assets/models assets/source
blender --background --python tools/blender/make_yellow_world.py -- assets/models assets/source
blender --background --python tools/blender/make_red_world.py -- assets/models assets/source
blender --background --python tools/blender/make_amber_world.py -- assets/models assets/source
python tools/audio/make_sfx.py assets/audio
```

## Tests

```sh
godot --headless --path . --fixed-fps 60 res://tests/throat_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/flare_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/line_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/tether_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/watcher_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/equipment_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/stealth_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/blue_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/green_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/violet_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/yellow_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/red_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/amber_test.tscn
```

Each exits with 0 when every check passes. To grab a screenshot:

```sh
godot --path . --fixed-fps 60 res://tests/screenshot_pose.tscn -- --screenshot=/path/shot.png --frames=480
godot --path . --fixed-fps 60 res://tests/blue_shot.tscn -- --shot=tunnel --screenshot=/path/shot.png --frames=260
```

`throat_shot` takes `--shot=start|camp|gate|catwalk|edge|down|up|bottom|mouth|flare|kit|knife`; `blue_shot` takes `--shot=plain|back|hole|shaft|tunnel|room3|figure`; `green_shot` takes `--shot=road|farm|house|shelter|barn|scarecrow|crowd|crowdback`; `violet_shot` takes `--shot=avenue|tower|lobby|cab|ward|window|floor13|floor13lit|car|chase`; `yellow_shot` takes `--shot=washroom|office|deck|atrium|fourteen|safe|revolver|return`; `red_shot` takes `--shot=machine|corridor|doorway|chamber|up|rings|terminal|agent|release`; `amber_shot` takes `--shot=start|close|under|hand|steeple|storm|back`.

## License

Tether's own story, design and writing (docs/TETHER.md and what is built from it) belong to this project.

The old test worlds and the archived design document are derived from SCP-093 and its test logs (scp-wiki.wikidot.com/scp-093, author unknown, rewritten by NekoChris), licensed CC BY-SA 3.0, and that material in this repository is shared under CC BY-SA 3.0 as well. It will be removed as the descents replace it.

The figure model (the Still, formerly the Unclean) is built from a Mixamo character (Adobe), used under Mixamo's royalty-free terms; it is not covered by the CC BY-SA licence above.
