# Mountain Legion (working title)

A top-down tactical shooter for Android, made in Godot 4.7. A young shepherd in an unnamed colony of the
1950s joins the rebels in the mountains after soldiers burn his village.

- Real-time 3D seen from a tilted camera, or over the hero's shoulder (a test: the eye button)
- Few bullets, low walls, bushes to hide in, a knife for the quiet way
- Chapter one, Ash: an open valley with three side missions and hidden caches; comrades fight beside you in some places and take orders
- Chapter two, The hunt: one night on the mountain. Darkness hides you, lamps give you away, dogs follow your steps, and your sick brother has to live
- Rifleman, grenadier, machine gunner, officer with a whistle, guard dog; three levels; gear that stays
- English, Arabic and French

## Play

- **Phone:** left thumb moves (a small push walks, past the ring sprints), the nearest enemy is marked and a red button locks on and fires; the right stick picks another. (Manual aim is in the menu.) The red buttons fire: one by the right thumb (hold and drag it to steer the gun too), one on the left for a free finger. Drag the grenade button to where it should land. Map and pause are top right, orders for comrades top left.
- **PC:** WASD, Shift sprint, C crouch, Space roll, hold right mouse to aim, left to fire, R reload, G grenade, T stone, H bandage, Q change gun, E act, M map, X hold/follow, V attack the marked man.

## Build

Open the folder in Godot 4.7.2, or:

```
godot --headless --import
godot --headless --export-release Android build/mountain-legion.apk   # signing: see CLAUDE.md
```

The Android export signs with `tools/android/debug.keystore` (alias `androiddebugkey`, password `android`) so that a
new test build installs over the old one. It is a throwaway key: make a private one for the Play Store.

## Where things are

| Folder | What |
|---|---|
| `scripts/` | `game.gd` rules and chapter one, `mountain.gd` + `night.gd` chapter two and the dark, `hero.gd`, `soldier.gd` (what enemies see, hear and do), `dog.gd`, `comrade.gd`, `side.gd` side missions, `gear.gd` upgrades, `map_view.gd`, `quality.gd` settings, `cine.gd` + `scenes.gd` + `scenes_two.gd` + `extra.gd` (film scenes), `layout.gd` + `button_editor.gd` (the player's own buttons), `life.gd` nature, `figure.gd` + `weapon_hold.gd` (animation), `hud.gd`, `tr.gd` (every text) |
| `world/` | The baked valley and mountain. Never edit by hand: change the lists in `tools/godot/bake_world.gd` or `bake_mountain.gd` and bake again |
| `art/` | People, guns, props, plants, surfaces |
| `tools/` | The scripts that make all of it |
| `tests/` | `bot.tscn` plays a chapter alone, `night.tscn` tries each rule of the dark, `touch.tscn` presses the real screen, `audit.tscn` measures whether the rules are fair, `perf.tscn` the speed |

## Credits

Button icons are partly [Phosphor Icons](https://phosphoricons.com) (MIT, `ui/icons/LICENSE.txt`). Everything else is CC0, made here, or generated on Samir's own ElevenLabs account: people from [MakeHuman](http://www.makehumancommunity.org) and its CC0 clothes packs,
animation clips by [Quaternius](https://quaternius.com), scanned props, plants and surfaces from
[Poly Haven](https://polyhaven.com). Font: IBM Plex Sans Arabic (SIL Open Font License). Sound effects and the voices
are from ElevenLabs (every prompt is in `docs/sounds.json`), the music from `tools/audio/make_music.py`.
