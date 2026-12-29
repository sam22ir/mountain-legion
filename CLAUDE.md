# Working on this game

- Samir's choices (29 Dec 2026): fictional colony, never named as a real country; Android first; real-time 3D; tilted camera;
  stealth, tactical and deadly, comrades only in some places; story missions in an open map. The title is not decided.
  The hero's story in `scripts/tr.gd` is a proposal he has not approved yet.
- The font is IBM Plex Sans Arabic. All text lives in `scripts/tr.gd` in English, Arabic and French.
- Every new person must keep the body settings in `tools/blender/build_characters.py`: all share one skeleton and `art/people/moves.res`.
- Long-gun poses are not clips: `weapon_hold.gd` turns the chest and bends both arms to the gun every frame.
- After changing a model used in the valley, delete `world/mesh/` and bake again.

- Sounds: ElevenLabs downloads go through `tools/audio/prepare_elevenlabs.py`; prompts and ids are in `docs/sounds.json`. The story is
  spoken in Algerian Darija (`audio/voice/<text key>.ogg`) whatever the text language; the Arabic subtitles are the spoken words.
  The Darija was written by Claude and needs Samir's ear.

## Check

```
godot --headless --import
godot --headless --fixed-fps 60 res://tests/bot.tscn -- god until=600      # must end with won=true
xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x720 --fixed-fps 30 res://tests/touch.tscn
```

`touch.tscn` needs a window. The bot takes `step=N`, `at=x,z`, `seed=N`, `quiet`, `shots=folder every=seconds`.

## Rebuild the art

```
python3 tools/blender/build_characters.py     # needs bpy, MPFB2 and the MakeHuman CC0 packs in $PACKS
godot --headless -s tools/godot/retarget.gd -- <folder with UAL1.glb UAL2.glb>
python3 tools/blender/fetch_props.py && python3 tools/blender/fetch_textures.py && python3 tools/blender/bake_cards.py
python3 tools/blender/build_guns.py && python3 tools/blender/build_places.py
godot --headless --import && godot --headless -s tools/godot/bake_world.gd
```
