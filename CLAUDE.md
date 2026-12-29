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

- The living valley (he said it felt empty, 29 Dec 2026): `scripts/life.gd` has fog wisps, light beams, dust, ash, crows, the flock, the eagle and the goats;
  the ground mist, the stream and everything in `_fill()` are baked by `tools/godot/bake_world.gd`. Cloud shadows are in `shaders/sky.gdshaderinc`, per corner.
  `Quality.step` turns the see-through layers down. `_fill()` has its own dice, so adding to it does not move the older map. No red, white and blue side by side: no real country.
- Nature sounds: `prepare_elevenlabs.py <folder> nature`.
- Aiming and shooting are separate (Samir asked, 29 Dec 2026): the right stick never fires; `fire` and `fire_l` in `scripts/hud.gd` do.
- Aim style (his ask, same day): lock-on. `Hero.mark` is who a tap would shoot, `Hero.locked` who the gun follows; `Quality.aim` keeps the manual style as an option.
- Rules he agreed to on 29 Dec 2026 ("do all what you said", after `docs/audit.md`): a shot gives a bush away; nobody off the screen shoots the hero (`Game.on_screen`);
  crouched behind cover the hero rises to shoot (`Hero.over`, `Person.up`); the dead stay dead (`Game.fallen`); one enemy grenade at a time, with its ring shown.
  Use `ducked()`, not `low`, wherever being hit or seen is meant. New enemy kinds: `Soldier.be()`; the dog is a `Soldier` without bones (`dog_figure.gd`).
- `Gear` (user://gear.dat) stays when he dies or starts over; each find counts once (`Gear.claim`). `Game.DIFFICULTY` holds the three levels.
- The map picture: `tools/godot/draw_map.tscn` in a window, then `python3 tools/make_map.py`; draw it again after moving places.
- Every picture used in the world must be packed (ETC2) with mipmaps: `python3 tools/fix_textures.py --check` must say 0. Missing this cost 22 fps on his phone in 0.1 and 0.2,
  and nothing on a computer shows it.
- Speed on the phone: `scripts/quality.gd` picks how many lines the 3D picture gets and lowers it by itself. Samir's phone: Snapdragon 6 Gen 1, 12 GB.
  Anything new that is drawn or loaded for the first time in a fight goes into `Game.warm_up()`. `Hud` redraws a part only when its key changes.
  Give him the release build (below), never the debug one: it is slower.

## Check

```
godot --headless --import
godot --headless --fixed-fps 60 res://tests/bot.tscn -- god until=600      # must end with won=true
xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x720 --fixed-fps 30 res://tests/touch.tscn
```

`tests/perf.tscn` prints how long a frame takes at the busiest places (headless: processor; with a window and `draw`: drawing).

```
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$PWD/tools/android/debug.keystore GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
godot --headless --export-release Android build/mountain-legion.apk      # raise version/code in export_presets.cfg first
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
