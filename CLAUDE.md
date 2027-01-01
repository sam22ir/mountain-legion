# Working on this game

- Samir's choices (29 Dec 2026): fictional colony, never named as a real country; Android first; real-time 3D; tilted camera;
  stealth, tactical and deadly, comrades only in some places; story missions in an open map. The title is not decided.
  The hero is Mourad (was Idir; he renamed him on 30 Dec 2026 and kept the rest: young shepherd, burned village Tala, brother Yanis).
- The font is IBM Plex (his choice: Sans Arabic; since 0.17 Latin headings and numbers in Sans Condensed, letters in Serif Italic), in `ui/fonts/`. All text lives in `scripts/tr.gd` in English, Arabic and French.
- Every new person must keep the body settings in `tools/blender/build_characters.py`: all share one skeleton and `art/people/moves.res`.
- Long-gun poses are not clips: `weapon_hold.gd` turns the chest and bends both arms to the gun every frame.
- After changing a model used in the valley, delete `world/mesh/` and bake again.

- Film scenes (he asked, 30 Dec 2026): `cine.gd` is the camera, light, bars and skipping; `scenes.gd` the seven films, `scenes_two.gd` the four of chapter two; `extra.gd` the actors (never the game's own people);
  `gaze.gd` turns heads. Every scene must end well when skipped at any moment: `film.tscn -- scene=all` checks it. Look at one with `scene=tala out=<folder> every=1.3 lang=ar`.
  Build all actors at the start, behind `curtain()`: making six men stops a phone for a moment. No focus blur: in Vulkan "mobile" it blurs the faces too.
- Faces: `SPEAKERS` in `build_characters.py` get 2048 pictures; the upper left quarter of every person's picture is skin (`person.gdshader` puts no weave there), eyes in its corner.

- Sounds: ElevenLabs downloads go through `tools/audio/prepare_elevenlabs.py`; prompts and ids are in `docs/sounds.json`. The story is
  spoken in Algerian Darija (`audio/voice/<text key>.ogg`) whatever the text language; the Arabic subtitles are the spoken words.
  The Darija was written by Claude and needs Samir's ear.

- The living valley (he said it felt empty, 29 Dec 2026): `scripts/life.gd` has fog wisps, light beams, dust, ash, crows, the flock, the eagle and the goats;
  the ground mist, the stream and everything in `_fill()` are baked by `tools/godot/bake_world.gd`. Cloud shadows are in `shaders/sky.gdshaderinc`, per corner.
  `Quality.step` turns the see-through layers down. `_fill()` has its own dice, so adding to it does not move the older map. No red, white and blue side by side: no real country.
- The player's own buttons (his ask, 30 Dec 2026): `Layout` (user://buttons.cfg) holds what was moved; `ButtonEditor` is the screen, opened from the settings.
  A new touch button needs a place in `Layout.home()`, a name `b_<name>` in `tr.gd` and a picture in `Hud.PICTURE`; never give it a place anywhere else.
- Fights and the rim of the picture (he chose "mix a b c", 30 Dec 2026): (a) the hero locks on only to what is on the screen, and an enemy shoots or throws at him only after
  standing plainly in the picture (`Game.plain`: well inside the rim, not under a button) for 0.4 s (`Soldier.shown`), until then he walks closer; (b) `_camera()` slides and
  zooms where the gun points, and backs off while an attacker is out of view; the hero must stay clear of the thumbs; (c) `Hud._far_arrows`: red = coming for you, sand filling up = noticing you.
  Check: the bot's `LOG picture` line must show both "unseen" numbers 0; `tests/view.tscn` prints how far the player sees each way.
- Chapter two, "The hunt" (he chose it, 30 Dec 2026): `scripts/mountain.gd` (`Mountain extends Game`) holds only what differs: people, story, night rules, bridge; put rules both chapters share into
  `game.gd`. The land is `world/mountain.scn`, built by `tools/godot/bake_mountain.gd`, which extends `bake_world.gd`; `Stage.make("mountain")` gives it the moon, and the global shader number `night` (0..1) turns every
  sky colour down. A new unshaded shader or particle must look at `night` too, or it glows.
- The dark: `night.gd` knows every light and answers `on(person)` 0..1; `Mountain.reach()` turns that into how far eyes reach. Lamps share 4 to 7 real lights (`_deal`), nearest first: never give each soldier his own light.
  The dog follows `Game.scent`; water leaves a gap in it, and a gap wider than 4.5 m loses the dog. The big lamp needs a free line from the tower to every point of its round.
- Yanis is `Comrade.frail`: down at 0, `BLEEDS` seconds to help him up, else `_lost("dead_yanis")`. He is shot at only while there is a fight (`_guard_ward`).
- The rope bridge: `WorldData.deck` makes `height()` answer with the planks; `hang(false)` when cut. `ground()` is always the earth below.
- The traitor who ties red thread is only hinted at (letter 6, last picture of chapter two). Who it is has not been decided with Samir.
- The open land (he asked for a second mode like DayZ and SCUM, 30 Dec 2026; his choices are in `docs/open_world.md`): `scripts/land.gd` (`Land extends Game`, chapter 0, save `user://land.dat`) holds the rules,
  `land_stage.gd` (`LandStage extends Stage`) sets down squares of 64 m round the hero, `land_data.gd` knows ways only in a window of 192 m (`look()`), `stranger.gd` other people, `ride.gd` mule and wheels,
  `bag.gd`/`items.gd`/`bag_view.gd` things and the pack, `land_hud.gd` the glass. Next step: a second player with a microphone; he comes through `say_phrase`, `Stranger.hear_words`, `pack`, `team`, `spill`.
- The land is drawn by `python3 tools/land/make_land.py` (numpy: heights, roads, places, plants, the paper map; it prints CUT OFF / FIND NOT REACHED when a place cannot be walked to), then `godot --headless --import`, then
  `godot --headless -s tools/godot/bake_land.gd`. Houses: `tools/blender/build_town.py` (walls on whole metres, doors centred on whole metres), what is in them: `tools/land/buildings.json` (written by it). Pictures of things: `tools/godot/draw_items.tscn`.
- Never build nodes in a worker thread: Godot's renderer does not promise it. `LandStage._jobs` does it in slices of 1.5 ms. `land.gdshader` is a copy of `ground.gdshader` with the heights read from a picture: change both.
- Emulated mouse presses arrive before the touch that made them: a screen that closes on a press must not let the same finger through (`LandHud._bag_t`).
- Saved games go through `Keep` (`write`, `read`, `drop`), never straight through `FileAccess`: the new one is written beside the old, and `.old` is read when the first is broken.
- Places of the open land: `Land._manned()` says which spots of a place are filled (the army all, another band the first `BAND`); count men with `_left_in()`, never by the spots alone.
  A `Stranger` with a `post` holds it or comes to take it; one whose `bond` is "foe" goes for the hero again when he sees him. Attackers take a place after `TAKE` seconds at the flag without the hero. `war` is saved.
  `land_test` has two checks of luck ("strangers fight the army", "a killer shoots"): about 1 run in 8 one of them misses; run it again before looking for a fault.
- The richer land (he agreed to the list on 30 Dec 2026, `docs/open_world.md`): `convoy.gd` is a number on a line of roads until it is near the hero, then a jeep and a truck that are `led` along that line (`Ride.led`: no collisions, so nothing at the
  roadside can hold them); a ride with `convoy` in `_parked` belongs to it, `gone` is a free slot, `loan` is what a beaten convoy left. `market.gd` + `trader.gd` + `trade_view.gd` are the smugglers: `Items.WORTH`, `Market.GAIN`, `Market.NEWS`.
  `Land.pocket` survives a fall. `lmg` is found only in convoys. Extra men a convoy brings are spots with `extra` (`_manned()`).
  Whoever is hit in a seat goes through `Ride.throw_out()`. New Darija lines of the smugglers (`s_hello`, `s_deal`) have no voice yet: the ElevenLabs credits were nearly used up and renew around 25 Jan 2027.
- The small map (his ask, same day) is `Hud._mini()`, place and size in `Layout` (`mini`), on or off in the settings (`Quality.mini`). It shows soldiers only when the player could know of them.
- `Sfx._turn` changes a player's loudness only in steps the ear notices: told every frame, Godot 4.7's sound thread crashed once in a few million frames.
  Traced on 31 Dec 2026: starting and stopping sounds crashes that thread (never this code) when pictures follow each other faster than about 3 ms, as in the headless tests; at a phone's
  16 ms it did not happen in 80,000 tries. A test that ends with "signal 11" and `propagate_notification` is that: run it again.
- Nature sounds: `prepare_elevenlabs.py <folder> nature`; spoken lines alone (`t_*`, `t2_*`): `voices`; the mountain: `night`.
- Aiming and shooting are separate (Samir asked, 29 Dec 2026): the right stick never fires; `fire` and `fire_l` in `scripts/hud.gd` do.
- How it feels (he said "go ahead" to the whole list, 30 Dec 2026), measured by `tests/feel.tscn`; run it after touching the camera, the speeds, the figure or the guns:
  the eye runs ahead of a running hero (`_ahead`) and is pushed back by his shots (`_push`); a soldier the player cannot see needs about 2.5 times as long to be sure (`Soldier._sight`);
  `Hud.strike` marks his hits; every tremble goes through `Quality.buzz`; `Hero._pull` waits for the body to come round.
  `Figure` has a table of how fast each clip really walks (`PACE_*`): new clips need theirs, or the feet slide. Steps are heard when a foot comes down (`plants`), the hips turn towards the way he goes while he aims (`Person.hips`).
  `Hero.over_wall` finds a low wall and `vault` takes him over it: by running at it, or with the roll button. Never over wire. A man who runs is harder to hit (`Hero.spread_now`), a man who is hit stumbles (`Person.BLOW`).
- Aim style (his ask, same day): lock-on. `Hero.mark` is who a tap would shoot, `Hero.locked` who the gun follows; `Quality.aim` keeps the manual style as an option.
- Rules he agreed to on 29 Dec 2026 ("do all what you said", after `docs/audit.md`): a shot gives a bush away; nobody off the screen shoots the hero;
  crouched behind cover the hero rises to shoot (`Hero.over`, `Person.up`); the dead stay dead (`Game.fallen`); one enemy grenade at a time, with its ring shown.
  Use `ducked()`, not `low`, wherever being hit or seen is meant. New enemy kinds: `Soldier.be()`; the dog is a `Soldier` without bones (`dog_figure.gd`).
- `Gear` (user://gear.dat) stays when he dies or starts over; each find counts once (`Gear.claim`). `Game.DIFFICULTY` holds the three levels.
- The three maps are drawn sheets, not photographs: `godot --headless -s tools/godot/dump_maps.gd && python3 tools/make_maps.py [valley|mountain|land]`; draw them again after moving places.
- Every picture used in the world must be packed (ETC2) with mipmaps: `python3 tools/fix_textures.py --check` must say 0. Missing this cost 22 fps on his phone in 0.1 and 0.2,
  and nothing on a computer shows it.
- Speed on the phone: `scripts/quality.gd` picks how many lines the 3D picture gets and lowers it by itself. Samir's phone: Snapdragon 6 Gen 1, 12 GB.
  Anything new that is drawn or loaded for the first time in a fight goes into `Game.warm_up()`. `Hud` redraws a part only when its key changes.
  Give him the release build (below), never the debug one: it is slower.

- The look (0.8, he said it looked old, 29 Dec 2026): Vulkan "mobile" engine by default, OpenGL kept as the "Classic" choice (`Quality.set_engine` writes
  `user://picture.cfg`; two starts that never reach the title switch to it by themselves). The two engines do not add up light alike: every colour in a
  shader goes through `seen()` and `shown()` in `sky.gdshaderinc`, fog and dust through `veil`. Check both after touching a shader (`tests/photo.tscn`).
- No normal map, no sky picture on the ground: `fetch_ground.py` bakes the sun into the pebbles, `bake_ground.py` bakes contact darkness, wet edges and wheel
  ruts into `world/detail.png` (needs `build/layout.json`, which `bake_world.gd` writes; run it again after moving places). A Sky in the Environment cost a third of the drawing time.
- `worker_pool/max_threads=12` and `Main._wake_shaders()` keep Godot 4.7 from locking up while it compiles shaders. The shader baker of the export locks up too: leave it off.
- Bought models get `solid.gdshader` in `_calm()`; people get `person.gdshader` in `Figure.dress()`. Grass is real blades (`tuft_*`), thinned by `Quality.STEPS.grass`.
- Icons: `tools/make_icons.py` (Phosphor, MIT, plus our own). Effects sheets: `tools/make_fx.py`.
- The bridge reaches from bank to bank because `_heights()` levels both banks at x=8 and cuts them steeply; keep the two together.

- After the audit of 0.14 (31 Dec 2026, 0.14.2): `Game.pressed()` = somebody is after the hero; then running at a low wall does not take him over it (it threw him out of his cover), the roll button does.
  `Hero.butt` strikes a fighting man within `BUTT_REACH`: the act button, or the trigger of an empty gun. Every new life in the open land begins with the old revolver (`pistol`, eats `rounds_smg`).
  Strangers mind shots (`Stranger.hear_shot`, from `Land.noise`). `Gear`'s pouch counts in the open land too.

- 0.15 (31 Dec 2026, he said "do all of it"): rules both games share, in `game.gd`: `hunt` = the circle they comb (`seek()` moves it, `_search()` lets it widen and end; drawn by `Hud._mini_hunt`); an ear gives only a rough
  place and beyond `Soldier.FAR_OFF` a first shot only makes a man wonder. `haul()` / `_pull_body()` drag a body, `tucked_away()` says where nobody finds it (`hid`). `Soldier.doubt()` -> `surrender()`: he is no longer
  `alive` and lies in `bodies` with `tied`, so every count of living men stays right; `Game.tell()` is what he knows. `Hero._threaten` = a gun in the back. A comrade sent against a man who keeps his head down (`_duck`) goes round him.
- The camp that grows: `camp.gd` (`Camp.BUILDS`, `MAKES`, guards) and `camp_view.gd`; what is built lives in `Land.camp.built` and `.guards`. Wood comes from woodpiles and crates (`Land._woods`), parts from garages, barracks and convoys.

- 0.16 (31 Dec 2026, same day): the war as a whole is `front.gd` (`Land.front`): `TARGETS` (mast, two fuel depots, two planes; `works()`, `fall()`, drawn black by `LandStage.wreck`), what the army learns (`LESSONS`, `level()`,
  `note()`; every new soldier goes through `school()`), guns and jobs of the villages (`states[z].arms`, `jobs`, people come from `villager()`), the last battle (`war.last`, `war.wave`, `WAVES`) and seasons (`win()`, `renew()`:
  a save with `won` becomes the next season when it is loaded). `thin(i)` = spots of the airfield left empty. Gear for freeing a place is claimed once per season.
  `land_bot.tscn -- last=0|2 seed=N` plays only the last battle: without guns in the villages the bot wins about half, with them nearly always. Keep that gap.
- `weather.gd`: rain and mist from one number (`sky`) and the hour; `hush()` for ears, `dim()` for eyes. `LandStage.set_hour` sets the light, `Weather._paint` changes it after that, each half second. The rain sound is `tools/audio/make_rain.py`.

- The UI was made new from nothing in 0.17 (31 Dec 2026; he said the old one felt "cheap and slop"). The idea: a survey sheet. `look.gd` holds colours, letters, shapes; `parts.gd` the pieces of the menus (Row, Key, Choice, Paper, Plate);
  `main.gd` the screens: `_rail()` = a strip beside the living picture, `_full()` = a whole sheet. Rules: carbon blue paper with the real contour lines (`ui/contours.png`), square edges, no rounded boxes, no glow; the main or chosen thing is bone
  with dark letters, one of them to a screen; red (`SIGNAL`) only for danger and the trigger, yellow (`GOAL`) only for the task, supplies and the steady aim, green (`FRIEND`) only for friends and "enough". Nothing below 16 px. Words go through `Look.say` / `Look.label`,
  never a font of their own. The game's glass is hidden behind every menu. `_up` is where the phone's way back leads.
  Arabic turns everything round: containers do it by themselves (never flip an anchor by hand), the pack's sheets through `_r()`, `_p()`, `_word()`. The glass itself (sticks, buttons, small map) stays.
  Look at every screen after a change, in all three languages and at 1280x720 too: `tests/ui.tscn` (below). Fonts, contours, gun outlines, letter paper: `tools/make_ui.py`; the menu's pictures: `tools/godot/draw_plates.tscn`, then `tools/make_plates.py`.
- Ideas he asked to keep: `docs/ideas.md`.
- The map (0.18, 31 Dec 2026; he chose all ten ideas and asked for a new UI of it): `chart.gd` (`Game.chart`) is what the hero knows: ink (where he has been, 128 x 128), `places`, `notes` (whom he saw and when; key `zone|spot` for men of a garrison),
  `past`, danger by day and night, `patrols`, his `pin` and `route`. Nothing on the map or the small map may show more than the chart knows: ask `chart.knows(z)` / `chart.inked(at)`. `map_view.gd` draws the sheet and its signs and reads fingers;
  `map_screen.gd` is the head, the tools and the strip with the cards (`_tell`: a new kind of sign needs its card there; `map_test` opens the card of every sign in three languages).
  The open land has two sheets: `ui/map_land.jpg` (hills, water, roads) and `ui/map_land_ink.jpg` (everything); `chart.gdshader` lets the second through where he has been and hatches danger. Blue (`MapView.PENCIL`) is only for what he wrote himself.
  Orders: `Game.send(c, at, "wait"|"watch"|"attack")`, `may_send`, `call_back`. In the open land a friend with far to go leaves the picture and is a number in `crowd` with an `errand` (`Land._errand_far`), like a stranger; `away()` lists them.
  The army watches three roads for two days (`Land.watched()`); an officer's map (`army_map`, read as soon as it is in the pack) shows them. `Quality.map_live`: the land goes on while he reads; a hit shuts the map.
- The loot (0.19, 31 Dec 2026; he said it "looks like a slop" and asked for things inside furniture; to "a small window, or straight into the pack" he answered the window): `boxes.gd` (`Boxes.ALL`: each piece of furniture, its sound, how far
  it is heard, what of it moves), `loot.gd` (`Loot.TABLES` per kind of place, three levels, `ODDS` by danger, `REFILL` 72 h), `search.gd` (`Land.search`: what is in each piece, one thing after the other, slower and quieter when he crouches),
  `loot_view.gd` (the window; it never moves, hints and the name of the place keep quiet while it is open: `LandHud._busy_top`). Only about every second table or shelf has one thing lying on it (`Land._shelves`). What he puts in stays (`mine`).
  Keep the balance: `loot_test` prints it (food a quarter at most, a house near danger worth more). New furniture needs a line in `Boxes.ALL`, an `s_<name>` in `tr.gd` and a table in `build_town.py` (`put(..., holds=)`; `PLAN_ONLY=1` writes only the plan).
  Models of things and their pictures: `tools/blender/build_items.py [names | pictures names]` (needs `pip install bpy`); furniture cut into body and doors (`__o`, `__a`, `__b`): `PARTED` in `fetch_props.py`; then import and `bake_land.gd`.
  A script run with `godot -s` must not use a class that uses an autoload (`Tr`, `Sfx`, `Quality`): it hangs without a word. That is why the furniture table is in `Boxes`, apart from `Search`.
- 0.20 (31 Dec 2026, "Do the 0.20 first then we will think about the mens"): the second half of the loot. Locks: `Search.locked()` (the strongbox always, `Boxes.MAYBE` about every third where the army is, by the dice of its id), `Boxes.WAYS` = key, crowbar, charge
  (`Land.blow_box`), shown by the same window (`LootView._way`). Outside: `LandData.outdoor`, written by `make_land.py` (`OUTSIDE`, only what can be reached), `Boxes.OUTSIDE`, `Land.outside_near()`; such an entry has `half` and `turn` instead of a front, and every other action comes before it.
  Finds: `Items.WEAR` go on by themselves (`put_on`, `Land.worn`); `Game.shelter/stride/has_blade/tuned` are what they do; `Camp.TUNE` + `Land.fine` = guns made better at the bench (lost when he falls); 4 cigarettes win a WARY stranger (`Stranger.SMOKES`, no voice yet: `r_smoke`);
  a letter calls `hide_stash()`: a pile with `buried` that must be dug up (`_dig`). The map: `Land.house_state()`, sign "house", layer "searched"; it knows only locks he stood before (`seen_locks`).
  The three guns that are not the scan are made in `build_items.py` (`pistol`, `smg`, `lmg`), then `make_ui.py` for their outlines. Wrecks are the driving cars burnt (`build_items.py wreck_a wreck_b`), set down after the plants so that no tree moves.
  An imported model brings its own "dark" with it: rename old materials before making one the bake must know by name.
- After 0.20 (31 Dec 2026): Samir could not get onto a bridge "because it is high". The three bridges of the open land had a hole of 70 cm before their planks, and no test saw it, because the bot is set down further on when it is stuck.
  `tests/bridge.tscn` now walks with real feet over every bridge (and drives), along every road, onto the piers, through all 191 doors, and asks for every way of a convoy: run it after every `make_land.py`. Roads bend round houses by `round_houses()`.
- 0.21 (31 Dec 2026, his "A": more ways to win a fight; open land only): `ruse.gd` (`Land.ruse`) = the uniform. The thing stays in the pack while he wears it; `dress()` swaps only the mesh (`art/people/mourad_army.glb`, made by
  `tools/blender/dress_hero.py` out of soldier + mourad, needs only bpy). `Soldier._sight` is multiplied by `Game.guise()`: 0 beyond `Ruse.NEAR` (plain, sergeant, officer), more while `odd` (run, low, gun, body, loot), all of it after `deed()` or while `blown`.
  Dogs go by `Dog._nose`. Clothes come from a man who gave up or fell to the knife (`clean`), or from lockers. A stranger who does not know him takes him for a soldier.
  `traps.gd`: `wire` (feet of the army and of foes; from wall to wall, `half`) and `mine` (their cars; `Convoy.struck`). He and his friends never set them off. `scout.gd`: binoculars; while `on`, `Land._eye` gives three numbers (no limit for the camera),
  and everything that asks "how far from the hero" for drawing must ask `far_from_eye()`. Trees open round `Game._open_at()` (shader globals `hero_at`, `hole`). `Game.marked()` keeps a man on the small map.
  Guns `scoped` (`Game._scope` lets the eye go out when he stands still) and `silent` (`hush`: no flash, not "loud"). Never write `gun == "rifle"` for "has a bolt": ask `GUNS[gun].bolt`. A new gun: `Person.GUNS`, `BLOW`, `Items`, `make_ui.py`.
  Long texts on the card of a thing wrap (`Look.lines`). No Darija voice yet: `r_uniform`.

- 0.22 (31 Dec 2026, his "go ahead"; open land only): the shape comes from `tools/land/shape.py` (`PEAKS`, `regions()`, `_rain()` = water that cuts valleys, `cliffs()`, `terraces()`), needs `numba` and `scikit-image`. Cliffs face south, east or west and
  hills run out gently to the north: the camera looks from the south, a face turned north would hide him. `REGIONS` = mountain, dry, farm, river, coast, in this order everywhere (`region.bin`, `LandData.region_at`, `LandStage.AIR`, `r_<name>`).
  `make_land.py` also writes `kinds_land.png` (r needles, g red earth, b straw, a sand), `cloudy.png` (round noise: never a noise laid on the grid, it shows square edges), footpaths (`paths`, only drawn on the map and trodden into the ground) and `peaks`.
  Rock faces are `cliff_a` set against the steep places, field walls stand on the edges of terraces. New plants: `build_places.py`; anything that is grass must be named in `LandStage.GRASS`, a tree in `TREES`.
  A photograph of ground whose heights swell once per tile repeats in rows (`land.gdshader` takes only a part of the soil's heights for that reason).
  `LandStage.breathe()` turns the air slowly to that of the region; `set_hour` uses it by day only, `Weather` afterwards. `Land.SHAPE`: raise it whenever hills move; `_reshape()` then sets older saves down on free ground.
  People are set down by their height above the GROUND (`Game._add`), so never pass a point that came from `on_ground()` without `* Vector3(1, 0, 1)`: on a hill he would fall from twice its height.
  `Land._unstick` lets the hero out of a gap between rocks after five seconds of trying three ways; `bridge.tscn -- only=holes` puts him down at 420 steep spots. Hill and region names on the map: `MapView._names_of_the_land`.
  `tests/land_perf.tscn` (needs a window) counts what nine places cost to draw; the story's village has 320,000 triangles and runs well on his phone: stay near that.
  Order after a change of the land: `make_land.py`, import, `fix_textures.py`, import, `bake_land.gd`, `dump_maps.gd`, `make_maps.py land`, import, `bridge.tscn`.

- 0.23 (31 Dec 2026, late; he said "do 1 2 3 4", the list is in `docs/ideas.md`): places worth finding. Models: `tools/blender/build_sites.py` (run through `build_town.py [names]`), where they stand: `make_land.py` (`FORT`, `QUARRY`, `MILL`, `CAVE`, `LIGHT`, `FALL`, `HUTS`, `FORDS`; `SHUT` = where nothing grows).
  Their rules: `sites.gd` (`Land.sites`): `cells` (who sits there; `TRADES` = medic, scout, gunner, kept as `trade` of the stranger), the key of the sergeant (`fort|...`) opens all three, crowbar is loud; freed men are entries of `crowd` with an id from 100 on;
  `den` = the cave with his chest, never robbed; the lighthouse goes through `Scout.from_top()`; `hush()` = the waterfall covers steps. `Land.HELD` = kinds the army holds at the start; the fort and the quarry have no flag and do not count as villages.
  The cave is a house whose "roof" is the hill. The water above the fall: `lvl` + `drop`; anything that asks for the river's height must not smooth over it.
  Houses of a village: `STYLES` in `build_town.py` (`home_a_s` stone, `_m` clay, `_b` blue), plan in `PLANS` of `make_land.py`.
  `tests/sites_test.tscn` plays all of it; `land_look.tscn -- "tour=name:x,z:cx,cy,cz:lx,ly,lz/..."` photographs many places in one run (`/tmp`-free: `out=` + name).

- 0.24 (1 Jan 2027): his men, `men.gd` (`Land.men`): `most()` = 3, then 4 and 5 by `Front.fame`; `enlist()` makes a crowd entry with an id from 100 on (also used by the cells); `volunteer(z)` = the last of the people who come out in a free village (the first ones have the jobs and take the guns);
  trades: medic (`_heals`: lifts the fallen, binds wounds, one cloth each), scout (`_scouts` marks through `Scout.mark`), gunner (`Stranger.steady`, the only one who wants the `lmg`). Orders (`ORDERS`, a row under the ready phrases): "attack" = everybody creeps up on another man and waits, `shot()` is called by `Land.noise`;
  "cover" = `Comrade.eager`; "hold fire" = `Comrade.hold_fire`. While `leads()` says true a man does nothing else. `LandHud._men` draws them in a row under the task; `ward_sign()` is only for the chapters now. New Darija lines without a voice: `r_free`.

- 0.25 (1 Jan 2027): `officer.gd` (`Officer extends Soldier`, `HABITS`: hound, eye, wall) = how each fights and when he runs (`leaves`); `officers.gd` (`Land.officers`) = where each is (`all[w].state`: home, away, dead), `HOME`, the hunt (`_set_out`, `_track`), what he carries, names for three seasons (`o_<habit>_<n>`).
  Whoever gets away (`escaped`) comes back with a level more. He is never `yielded`. Bodies: `tools/blender/dress_officers.py` (needs only bpy; hats, cloaks and coats made there on the same bones). `Officer.glint` = the marksman's light, drawn by `LandHud._officer`: at least a second before every shot.
  `roadside.gd` (`Land.roadside`): one thing at a time beside a road (`DECK`): a wounded man (blood under him: `_bleed`), a trap (no blood, three men `hidden`), a broken truck (`Ride.broken`, 3 parts). The metas `lying` and `hidden` keep a `Stranger` still (`Stranger.think`); a paused `_physics_process` does not: `Game` wakes people itself.
  `LandHud.call_out` = a banner that becomes one line at the top while there is a fight. `Game.turn_to_fire` limits strangers too. No voices yet: `r_hurt`, `r_hurt2`, `r_pay`, `r_secret`, `r_trap`, `r_caught`. Sounds `steel`, `glint`: `tools/audio/make_small.py`.

- 0.26 (1 Jan 2027): `beast.gd` (`Beast extends Person`, side OTHER, in the group "shootable"; `BeastFigure` = its body, moved by the shaders of the goats and the crows) and `wild.gd` (`Land.wild`: `LIVES` per region, `hear` distances, `skin`). Every new loop over `people` that looks for enemies must leave out `Beast`; it is aimed at only when nobody else is there.
  The boar is not food: the land is North African and its people do not eat it. It gives `bait`, which holds dogs (`Wild.bait_for`, asked by `Dog.think`) and can be sold. Keep it so.
  `fishing.gd` (`Land.fishing`: `spots` = piers, then both banks at `RIVER`; WAIT, BITE, REEL, REST) and `fish_view.gd` (the whole glass is one button; `LandHud.fishing()` hides the rest). `kitchen.gd` (`Land.kitchen`: `DISHES`, `DOES`, `meal` = until which hour each help lasts) and `cook_view.gd`.
  Models: `build_places.py hare boar partridge_sit partridge_fly`, `build_items.py meat_raw bait roast fish_raw fish_grilled soup`, then import, `fix_textures.py`, `bake_land.gd`. Sounds `grunt`, `sizzle`: `make_small.py`.

- 0.27 (1 Jan 2027, he asked: "What if we make a test and make the game tps"): a TEST of the view over the shoulder, beside the view from above, which stays the one a new player gets. He decides after playing whether it stays; do not build on it before.
  `behind.gd` (`Game.behind`, `active()`) = camera, turning, whom the cross takes (`find`, `cone`), where a round goes (`point`), the sky dome. Switch: the eye button or the settings (`Quality.view`, `turn`). `Hud._controls_behind` = the thumbs, `_cross` = the cross, `_to_screen` and `_seen_way` = points and ways on the glass: never use `camera.unproject_position` or a raw x,z way in the HUD.
  Rules that differ there: `Game.fair()` / `_show()` = a man out of the picture may shoot too, but only after two seconds; `wider()` = how much further people and squares are drawn and alive. `Stage.open_up()` / `LandStage.open_up()` = clearer air, 14 squares instead of 6, `_far_land` (one coarse sheet of the whole land, `far.gdshader`, not drawn where real ground lies), roofs stay on. Through the binoculars the old eye looks.
  Cost: up to about 405k triangles and 820 calls in the town, against 349k and 348 from above. Check: `behind_test.tscn` (needs a window), `land_perf.tscn -- behind`, pictures with `behind_look.tscn -- out=/tmp/b "land=name:x,z,yaw,pitch,hour/..." do=aim`.
  The signing key is not in the repo (it is public), so each chat that has no key makes its own: the test went out as its own app, "Mountain Legion TPS" (`dev.fennecvision.mountainlegion.tps`), beside the one he has. Do not commit that name.

## Check

```
godot --headless --import
godot --headless --fixed-fps 60 res://tests/bot.tscn -- god until=600      # must end with won=true
godot --headless --fixed-fps 60 res://tests/bot.tscn -- two god until=700  # chapter two, must also win
godot --headless --fixed-fps 60 res://tests/night.tscn                     # each rule of the dark
godot --headless --fixed-fps 30 res://tests/film.tscn -- scene=all
godot --headless --fixed-fps 60 res://tests/land_test.tscn                  # each rule of the open land (-- only=ride,flag)
godot --headless --fixed-fps 60 res://tests/land_bot.tscn -- until=900 seed=3   # crosses the land; prints falls, meetings, slow frames
godot --headless --fixed-fps 60 res://tests/bridge.tscn                     # bridges, roads, piers, doors: nothing stands in his way
godot --headless --fixed-fps 60 res://tests/map_test.tscn                   # each rule of the map (-- only=ink,men,scout,cards)
godot --headless --fixed-fps 60 res://tests/loot_test.tscn                  # each rule of searching, and what the whole land holds (-- only=count,open,locks,outside,finds,map)
godot --headless --fixed-fps 60 res://tests/ruse_test.tscn                  # uniform, traps, binoculars, scope, silent pistol (-- only=uniform,traps,road,glass,guns,keep)
godot --headless --fixed-fps 60 res://tests/sites_test.tscn                 # fort, mill, cave, lighthouse, waterfall (-- only=fort,mill,cave,light,fall,keep)
godot --headless --fixed-fps 60 res://tests/men_test.tscn                   # volunteers, trades, orders (-- only=join,trades,orders,keep)
godot --headless --fixed-fps 60 res://tests/boss_test.tscn                  # the three officers and the roads (-- only=posts,hound,eye,wall,flight,search,hurt,trap,truck,store)
godot --headless --fixed-fps 60 res://tests/wild_test.tscn                  # hunting, fishing, cooking (-- only=comes,creep,hare,covey,boar,bait,fish,cook,meals,save)
godot --headless --fixed-fps 60 res://tests/rules.tscn                      # rules both games share (-- only=jump,butt,body,hunt,yield)
godot --headless --fixed-fps 60 res://tests/feel.tscn                       # how he moves, shoots and sees, in numbers (-- feet eyes shots walls stumble)
xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x720 --fixed-fps 30 res://tests/touch.tscn
```

`tests/photo.tscn -- out=/tmp/x [hud] [only=0,2]` photographs the same places every time (`two` for the mountain; `tests/look.tscn` looks at any spot of the bare land); for Vulkan here: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json godot --rendering-method mobile --rendering-driver vulkan`.

`tests/land_look.tscn -- at=60,340 hour=23 do=bag|mound|things|search:locker [in=barracks things=smg+rags*2]|guns|phrase|map|ride:jeep|meet:1|convoy|smuggler|trade out=/tmp/x` photographs a moment of the open land.

`tests/perf.tscn` prints how long a frame takes at the busiest places (headless: processor; with a window and `draw`: drawing).

```
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$PWD/tools/android/debug.keystore GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
godot --headless --export-release Android build/mountain-legion.apk      # raise version/code in export_presets.cfg and config/version in project.godot first
```

`xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x720 --fixed-fps 60 res://tests/ui.tscn -- out=/tmp/u lang=ar [only=title,bag]` photographs every screen.

`touch.tscn` needs a window (`-- only=buttons` tests the button editor alone). The bot takes `step=N`, `at=x,z`, `seed=N`, `quiet`, `shots=folder every=seconds`.

## Rebuild the art

```
python3 tools/blender/build_characters.py     # needs bpy, MPFB2 and the MakeHuman CC0 packs in $PACKS
godot --headless -s tools/godot/retarget.gd -- <folder with UAL1.glb UAL2.glb>
python3 tools/blender/fetch_props.py && python3 tools/blender/fetch_textures.py && python3 tools/blender/fetch_ground.py && python3 tools/blender/bake_cards.py
python3 tools/blender/build_guns.py && python3 tools/blender/build_places.py && python3 tools/blender/dress_hero.py
godot --headless --import && godot --headless -s tools/godot/bake_world.gd
python3 tools/blender/bake_ground.py && godot --headless --import
godot --headless -s tools/godot/bake_mountain.gd && python3 tools/blender/bake_ground.py mountain && godot --headless --import
```
