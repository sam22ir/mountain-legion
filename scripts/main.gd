extends Node
## Title, pause and end screens around the game itself.

const INK := Color(0.045, 0.05, 0.055)
const PAPER := Color(0.97, 0.955, 0.92)
const SAND := Color(0.97, 0.73, 0.36)

var stage: Stage
var game: Game
var hud: Hud
var layer: CanvasLayer
var menu: Control
var title_cam: Camera3D
var _t := 0.0
var _screen := ""
var _kept := []
var _back: Callable

signal opened


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = CanvasLayer.new()
	add_child(layer)
	var cover := _cover()
	await _wake_shaders()
	_set_stage(_land(_saved()))
	title_cam = Camera3D.new()
	title_cam.fov = 38.0
	title_cam.near = 0.5
	title_cam.far = 200.0
	add_child(title_cam)
	cover.queue_free()
	_title()
	opened.emit()
	for i in 40:
		await get_tree().process_frame
	Quality.started()


## Which land a saved game is in.
func _land(saved: Dictionary) -> String:
	if saved.get("mode", "") == "land":
		return "land"
	return "mountain" if int(saved.get("chapter", 1)) == 2 else "valley"


func _set_stage(world: String) -> void:
	if stage and stage.world == world:
		return
	if stage:
		stage.free()
	stage = Stage.make(world)
	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(stage)
	Quality.stage = stage
	Sfx.dark(stage.dark())
	Quality._apply()


## The materials come first, a few to a picture. Godot 4.7 waits for itself for ever when more shaders are worked out at
## once than it has worker threads (hence worker_pool/max_threads=12 in project.godot, too): loading models while their materials are still being
## worked out made Godot 4.7 wait for itself for ever.
func _wake_shaders() -> void:
	for dir: String in ["res://shaders/", "res://world/mat/"]:
		for f in ResourceLoader.list_directory(dir):
			if f.ends_with(".gdshader") or f.ends_with(".tres"):
				_kept.append(load(dir + f))
				await get_tree().process_frame
	for i in 6:
		await get_tree().process_frame


## Waits until the title is there. For whoever starts the game from outside.
func open() -> void:
	if _screen == "":
		await opened


func _cover() -> ColorRect:
	var cover := ColorRect.new()
	cover.color = INK
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.z_index = 10
	var l := _label(Tr.t("loading"), 30, SAND)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cover.add_child(l)
	layer.add_child(cover)
	return cover


func _theme_button(b: Button, big := false) -> void:
	b.add_theme_font_override("font", load("res://ui/IBMPlexSansArabic-%s.ttf" % ("Bold" if big else "Medium")))
	b.add_theme_font_size_override("font_size", 27 if big else 21)
	b.custom_minimum_size = Vector2(300, 62 if big else 50)
	b.focus_mode = Control.FOCUS_NONE
	for s: String in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = SAND if big else Color(1, 1, 1, 0.09)
		if s == "hover":
			box.bg_color = SAND.lightened(0.12) if big else Color(1, 1, 1, 0.15)
		elif s == "pressed":
			box.bg_color = SAND.darkened(0.18) if big else Color(1, 1, 1, 0.24)
		box.set_corner_radius_all(14)
		box.corner_detail = 8
		box.content_margin_left = 22
		box.content_margin_right = 22
		b.add_theme_stylebox_override(s, box)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, INK if big else PAPER)


func _label(text: String, px: int, colour: Color, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", load("res://ui/IBMPlexSansArabic-%s.ttf" % ("Bold" if bold else "Medium")))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _open(screen: String) -> VBoxContainer:
	if menu:
		menu.queue_free()
	_screen = screen
	menu = Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu)
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(INK, 0.93), Color(INK, 0.55), Color(INK, 0.0 if screen == "title" else 0.45)])
	g.gradient.offsets = PackedFloat32Array([0.0, 0.42, 0.85])
	g.fill_from = Vector2(1, 0) if Tr.rtl() else Vector2(0, 0)
	g.fill_to = Vector2(0, 0) if Tr.rtl() else Vector2(1, 0)
	shade.texture = g
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	menu.add_child(shade)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.rtl() else Control.LAYOUT_DIRECTION_LTR
	m.add_theme_constant_override("margin_left", 90)
	m.add_theme_constant_override("margin_right", 90)
	m.add_child(box)
	menu.add_child(m)
	return box


func _button(box: Control, text: String, f: Callable, big := false) -> Button:
	var b := Button.new()
	b.text = text
	_theme_button(b, big)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func() -> void:
		Sfx.ui("tap")
		f.call())
	box.add_child(b)
	return b


## One choice: its picture, what it is, and how it stands now. A tap goes to the next.
func _choice(row: Control, icon: String, name_: String, value: String, f: Callable) -> void:
	var b := _button(row, "", f)
	b.custom_minimum_size = Vector2(182, 58)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14
	h.offset_right = -10
	h.add_theme_constant_override("separation", 11)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var t := TextureRect.new()
	t.texture = load("res://ui/icons/%s.svg" % icon)
	t.custom_minimum_size = Vector2(24, 24)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.modulate = SAND
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(t)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -7)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	for q: Array in [[name_, 14, Color(PAPER, 0.62), false], [value, 19, PAPER, true]]:
		var l := _label(q[0], q[1], q[2], q[3])
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)


func _settings(box: Control, again: Callable) -> void:
	var rows := GridContainer.new()
	rows.columns = 4
	rows.add_theme_constant_override("h_separation", 9)
	rows.add_theme_constant_override("v_separation", 9)
	box.add_child(rows)
	_choice(rows, "words", Tr.t("words"), Tr.NAMES[Tr.lang], func() -> void:
		Tr.set_lang(Tr.LANGS[(Tr.LANGS.find(Tr.lang) + 1) % Tr.LANGS.size()])
		again.call())
	_choice(rows, "sound_on" if Sfx.on else "sound_off", Tr.t("sound"), Tr.t("on" if Sfx.on else "off"), func() -> void:
		Sfx.set_on(not Sfx.on)
		again.call())
	_choice(rows, "aim", Tr.t("aim"), Tr.t("aim_" + Quality.aim), func() -> void:
		Quality.set_aim(Quality.AIMS[(Quality.AIMS.find(Quality.aim) + 1) % Quality.AIMS.size()])
		again.call())
	_choice(rows, "hard", Tr.t("hard"), Tr.t("hard_%d" % Quality.hard), func() -> void:
		Quality.set_hard((Quality.hard + 1) % 3)
		again.call())
	_choice(rows, "picture", Tr.t("picture"), Tr.t(Quality.mode), func() -> void:
		Quality.set_mode(Quality.MODES[(Quality.MODES.find(Quality.mode) + 1) % Quality.MODES.size()])
		again.call())
	_choice(rows, "engine", Tr.t("engine"), Tr.t("engine_" + Quality.engine), func() -> void:
		Quality.set_engine(Quality.ENGINES[(Quality.ENGINES.find(Quality.engine) + 1) % Quality.ENGINES.size()])
		again.call())
	_choice(rows, "speed", "FPS", Tr.t("on" if Quality.show_fps else "off"), func() -> void:
		Quality.set_fps(not Quality.show_fps)
		again.call())
	_choice(rows, "map", Tr.t("b_mini"), Tr.t("on" if Quality.mini else "off"), func() -> void:
		Quality.set_mini(not Quality.mini)
		again.call())
	_choice(rows, "shiver", Tr.t("shiver"), Tr.t("on" if Quality.shiver else "off"), func() -> void:
		Quality.set_shiver(not Quality.shiver)
		again.call())
	_choice(rows, "tap", Tr.t("b_title"), Tr.t("b_change"), func() -> void: _arrange(again))
	if Quality.asked and Quality.engine != Quality.engine_now():
		box.add_child(_label(Tr.t("engine_note"), 17, SAND))


## The player's own arrangement of the glass, over the title or over the waiting game.
func _arrange(back: Callable) -> void:
	_open("arrange")
	_back = back
	for c in menu.get_children():
		c.queue_free()
	var e := ButtonEditor.new()
	e.main = self
	if hud:
		hud.visible = false
	e.done.connect(_arranged)
	menu.add_child(e)


func _arranged() -> void:
	Layout.save()
	if hud:
		hud.visible = true
	_back.call()


func _saved() -> Dictionary:
	return Keep.read(Game.SAVE)


func _title() -> void:
	_clear()
	if stage.world == "land":
		# Only the squares round a hero are there: the title looks at the valley or the mountain.
		_set_stage(_land(_saved()))
	title_cam.current = true
	RenderingServer.global_shader_parameter_set("hero_at", Vector3(0, -1000, 0))
	var box := _open("title")
	var name_l := _label(Tr.t("title"), 62, PAPER, true)
	box.add_child(name_l)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	box.add_child(gap)
	# Two games side by side: the story, and the open land.
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 36)
	box.add_child(two)
	var story := VBoxContainer.new()
	var open_ := VBoxContainer.new()
	for c: VBoxContainer in [story, open_]:
		c.add_theme_constant_override("separation", 9)
		two.add_child(c)
	var chapter := int(_saved().get("chapter", 1))
	story.add_child(_label(Tr.t("story_mode") + ":  " + Tr.t("title_sub" if chapter == 1 else "title_sub2"), 19, SAND))
	if not _saved().is_empty():
		_button(story, Tr.t("continue"), func() -> void: play(_saved()), true)
	else:
		_button(story, Tr.t("play"), func() -> void: play({"chapter": 1}), true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	story.add_child(row)
	for n in 2:
		var b := _button(row, Tr.t("chapter_%d" % (n + 1)), func() -> void: _from_start(n + 1, _title))
		b.custom_minimum_size.x = 144
	open_.add_child(_label(Tr.t("land_mode") + ":  " + Tr.t("land_sub"), 19, SAND))
	for l: Label in [story.get_child(0), open_.get_child(0)]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	var kept := Land.read()
	_button(open_, Tr.t("play" if kept.is_empty() else "continue"), func() -> void: _to_land(kept), true)
	if not kept.is_empty():
		_button(open_, Tr.t("restart"), func() -> void: _sure(_title))
	_button(box, Tr.t("gear") + ("  (%d)" % Gear.points if Gear.points else ""), func() -> void: _gear(_title))
	_settings(box, _title)


## Into the open land: where he left it, or, if he fell, to the choice of where to wake.
func _to_land(kept: Dictionary) -> void:
	if kept.is_empty():
		play({"mode": "land"})
	elif kept.get("dead", false):
		_beds(kept)
	else:
		play(kept)


func _beds(kept: Dictionary) -> void:
	var box := _open("end")
	_fallen(box, kept)


func _fallen(box: Control, kept: Dictionary) -> void:
	var st: Dictionary = kept.get("stats", {})
	box.add_child(_label(Tr.t("fell"), 50, PAPER, true))
	if st.get("killer", "") != "":
		box.add_child(_label(Tr.t("fell_by") % st.killer, 22, Color(PAPER, 0.75)))
	box.add_child(_label(Tr.t("fell_thief") % st.thief if st.get("thief", "") != "" else Tr.t("fell_army"), 24, SAND))
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	box.add_child(gap)
	var first := true
	var n := 0
	for b: String in Land.beds(kept):
		n += 1
		if n > 4 and b != "shore":
			continue
		var text := Tr.t("bed_" + b) if b in ["camp", "shore"] else Tr.t("bed_place") % Tr.t("z_" + b)
		_button(box, text, func() -> void:
			var k := kept.duplicate(true)
			k["wake"] = b
			play(k), first)
		first = false


## The land is free. The next season waits as long as he likes.
func _season(box: Control, st: Dictionary) -> void:
	box.add_child(_label(Tr.t("won_land"), 50, PAPER, true))
	box.add_child(_label(Tr.t("won_season") % [int(st.get("season", 1)), int(st.get("days", 1))], 24, SAND))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 40)
	for r: Array in [["stat_kills", "kills"], ["stat_spared", "spared"], ["stat_convoys", "convoys"], ["stat_jobs", "jobs"], ["stat_blown", "blown"], ["stat_falls", "falls"]]:
		g.add_child(_label(Tr.t(r[0]), 21, Color(PAPER, 0.75)))
		g.add_child(_label(str(int(st.get(r[1], 0))), 21, PAPER, true))
	for c: Label in g.get_children():
		c.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(g)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	box.add_child(gap)
	_button(box, Tr.t("season_next") % (int(st.get("season", 1)) + 1), func() -> void: play(Land.read()), true)
	_button(box, Tr.t("to_title"), _title)


## Asks once before a whole land is thrown away.
func _sure(back: Callable) -> void:
	_ask(Tr.t("land_new"), Tr.t("land_sure"), back, func() -> void:
		Keep.drop(Land.FILE)
		play({"mode": "land"}))


## A chapter from its beginning. Its first checkpoint takes the place of the story kept so far, so that is asked first.
func _from_start(chapter: int, back: Callable) -> void:
	var go := func() -> void: play({"chapter": chapter})
	if int(_saved().get("step", 0)) > 0:
		_ask(Tr.t("chapter_%d" % chapter), Tr.t("story_sure"), back, go)
	else:
		go.call()


func _ask(what: String, warning: String, back: Callable, yes: Callable) -> void:
	var box := _open("gear" if game == null else ("end" if game.over else "pause"))
	box.add_child(_label(what, 42, PAPER, true))
	box.add_child(_label(warning, 24, SAND))
	_button(box, Tr.t("back"), back, true)
	_button(box, Tr.t("yes"), yes)


func _clear() -> void:
	Sfx.tension(0.0)
	Sfx.fear(0.0)
	Sfx.hush()
	get_tree().paused = false
	if game:
		# Not one more moment: the land under it may be gone before it is.
		game.process_mode = Node.PROCESS_MODE_DISABLED
		game.queue_free()
		game = null
	if hud:
		hud.process_mode = Node.PROCESS_MODE_DISABLED
		hud.queue_free()
		hud = null


func play(saved: Dictionary) -> void:
	if _screen == "loading":
		return
	_clear()
	_screen = "loading"
	var cover := _cover()
	# Two pictures, so the word is really on the glass before the work starts.
	await get_tree().process_frame
	await get_tree().process_frame
	if menu:
		menu.queue_free()
		menu = null
	_set_stage(_land(saved))
	# Put the radio mast back if an earlier try felled it.
	var mast: Node3D = stage.get_node_or_null("Valley/mast") if stage.world != "land" else null
	if mast and mast.has_meta("up"):
		mast.transform = mast.get_meta("up")
	hud = LandHud.new() if stage.world == "land" else Hud.new()
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	layer.add_child(hud)
	hud.pause_pressed.connect(_pause)
	hud.map_pressed.connect(_map)
	game = Land.new() if stage.world == "land" else (Mountain.new() if stage.world == "mountain" else Game.new())
	game.name = "Game"
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	game.finished.connect(_end)
	game.start(stage, hud, saved)
	await game.warm_up()
	_screen = ""
	cover.queue_free()


func _pause() -> void:
	if game == null or game.over:
		return
	get_tree().paused = true
	var box := _open("pause")
	box.add_child(_label(Tr.t("pause"), 48, PAPER, true))
	_button(box, Tr.t("resume"), _resume, true)
	_button(box, Tr.t("gear") + ("  (%d)" % Gear.points if Gear.points else ""), func() -> void: _gear(_pause))
	if game is Land:
		(game as Land)._save()
		_button(box, Tr.t("leave"), _title)
		_button(box, Tr.t("restart"), func() -> void: _sure(_pause))
	else:
		_button(box, Tr.t("restart"), func() -> void: _from_start(game.chapter, _pause))
		_button(box, Tr.t("to_title"), _title)
	_settings(box, _pause)


func _map() -> void:
	if game == null or game.over or game.talking:
		return
	get_tree().paused = true
	var box := _open("pause")
	Sfx.ui("paper")
	var view := MapView.new()
	view.game = game
	menu.add_child(view)
	var s := get_viewport().get_visible_rect().size
	var high := s.y - 36.0
	view.size = Vector2(high * game.data.size.x / game.data.size.y, high)
	view.position = Vector2(60.0 if Tr.rtl() else s.x - view.size.x - 60.0, 18.0)
	box.add_child(_label(Tr.t("map" if game.chapter == 1 else "map_%d" % game.chapter), 44, PAPER, true))
	var goal := _label(Tr.t(hud._goal) if hud._goal != "" else "", 23, SAND)
	goal.custom_minimum_size.x = 430
	goal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(goal)
	for k: String in (game.side.all if game.side else {}):
		var st: int = game.side.all[k].state
		var l := _label(("✓  " if st == Side.DONE else ("×  " if st == Side.LOST else "!  ")) + Tr.t("s_" + k), 21, Color(PAPER, 0.55 if st >= Side.DONE else 0.95))
		box.add_child(l)
	if game is Land:
		for q: Array in (game as Land).front.lines().slice(0, 10):
			var l := _label({1: "✓  ", -1: "!  "}.get(q[1], "•  ") + q[0], 18, {1: Color(0.62, 0.86, 0.52), -1: Color(0.95, 0.55, 0.42)}.get(q[1], Color(PAPER, 0.9)))
			l.custom_minimum_size.x = 430
			l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			box.add_child(l)
	_button(box, Tr.t("resume"), _resume, true)
	_button(box, Tr.t("gear") + ("  (%d)" % Gear.points if Gear.points else ""), func() -> void: _gear(_map))


## Six things to make better, two steps each. Bought anywhere outside a fight.
func _gear(back: Callable) -> void:
	var box := _open("pause" if game else "gear")
	box.add_theme_constant_override("separation", 7)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 26)
	box.add_child(top)
	var title := _label(Tr.t("gear"), 38, PAPER, true)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(title)
	var have := _label(Tr.t("gear_have") % Gear.points, 22, SAND, true)
	have.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(have)
	for n: String in Gear.LIST:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		box.add_child(row)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -4)
		text.custom_minimum_size.x = 560
		row.add_child(text)
		text.add_child(_label(Tr.t("u_" + n) + "   %d/2" % Gear.step(n), 22, PAPER, true))
		text.add_child(_label(Tr.t("u_%s_do" % n), 17, Color(PAPER, 0.72)))
		if Gear.step(n) < 2:
			var b := _button(row, Tr.t("gear_buy") % Gear.cost(n), func() -> void:
				if Gear.buy(n):
					Sfx.ui("lock")
					if game and game.hero:
						game.hero.armour = 0.40 * Gear.of("coat", [1.0, 0.87, 0.75])
				_gear(back))
			b.custom_minimum_size = Vector2(150, 46)
			b.disabled = Gear.points < Gear.cost(n)
			b.modulate.a = 0.45 if b.disabled else 1.0
	_button(box, Tr.t("back"), back)


func _resume() -> void:
	menu.queue_free()
	menu = null
	_screen = ""
	get_tree().paused = false


func _end(won: bool, stats: Dictionary) -> void:
	hud.visible = false
	var box := _open("end")
	if game is Land:
		if won:
			_season(box, stats)
		else:
			_fallen(box, Land.read())
		return
	box.add_child(_label(Tr.t(("won" if game.chapter == 1 else "won2") if won else game.why), 50, PAPER, true))
	box.add_child(_label(Tr.t(("won_sub" if game.chapter == 1 else "won2_sub") if won else game.why + "_sub"), 24, SAND))
	if won:
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 40)
		var sec := int(stats.time)
		for r: Array in [["stat_time", "%d:%02d" % [sec / 60, sec % 60]], ["stat_kills", str(stats.kills)], ["stat_shots", str(stats.shots)], ["stat_letters", "%d / 3" % stats.letters.size()]]:
			g.add_child(_label(Tr.t(r[0]), 22, Color(PAPER, 0.75)))
			g.add_child(_label(r[1], 22, PAPER, true))
		for c: Label in g.get_children():
			c.autowrap_mode = TextServer.AUTOWRAP_OFF
		box.add_child(g)
		if stats.seen == 0:
			box.add_child(_label(Tr.t("stat_quiet"), 22, SAND, true))
		if game.chapter == 1:
			# Whoever stops here goes on with chapter two.
			Keep.write(Game.SAVE, {"chapter": 2})
		else:
			Keep.drop(Game.SAVE)
	var gap := Control.new()
	gap.custom_minimum_size.y = 16
	box.add_child(gap)
	if won:
		if game.chapter == 1:
			_button(box, Tr.t("next_chapter"), func() -> void: play({"chapter": 2}), true)
		_button(box, Tr.t("to_title"), _title, game.chapter != 1)
	else:
		var here := {"chapter": game.chapter}
		_button(box, Tr.t("again"), func() -> void: play(_saved() if int(_saved().get("chapter", 1)) == here.chapter and not _saved().is_empty() else here), true)
		_button(box, Tr.t("restart"), func() -> void: _from_start(here.chapter, func() -> void: _end(false, stats)))


func _process(delta: float) -> void:
	_t += delta
	Quality.watching = _screen == "" and game != null and not game.talking and not game.over and game.stats.time > 3.0
	if _screen == "title":
		# A slow look over the burnt village.
		var a := sin(_t * 0.06) * 0.35 + 0.35
		var c := stage.data.on_ground(Vector3(-17, 0, 88) if stage.world == "valley" else (Vector3(60, 0, 340) if stage.world == "land" else Vector3(18, 0, -15))) + Vector3(0, 1.0, 0)
		title_cam.position = c + Vector3(sin(a) * 25.0, 12.0, cos(a) * 25.0)
		title_cam.look_at(c + Vector3(-5.5, 0, 0).rotated(Vector3.UP, a))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _screen == "loading":
			return
		if _screen == "gear" or _screen == "end":
			_title()
		elif _screen == "arrange":
			_arranged()
		elif _screen == "pause":
			_resume()
		elif _screen == "" and game:
			_pause()
		else:
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED and _screen == "" and game:
		_pause()
