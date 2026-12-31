extends Node
## The screens around the game itself. A few choices stand on a strip of carbon paper at the side of the living picture;
## what needs room (settings, gear, chapters, the map) gets a whole sheet.

## How wide the strip is.
const RAIL := 440.0
## What may be read while something loads.
const TIPS := {"valley": ["h_hide", "h_cover", "h_holdup", "h_body", "h_butt", "h_hunt", "h_knife"], "mountain": ["h_stone", "h_scent", "h_beam", "h_power", "h_cover", "h_body"],
	"land": ["h_land", "h_tent", "h_phrase", "h_holdup", "h_wood", "h_arms", "h_job", "h_target", "h_rain", "h_trader"]}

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
## Where the way back leads from this screen; nothing: out of all of them.
var _up: Callable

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


## A sheet over everything while something is being built: where it goes, and something worth knowing.
func _cover(where := "") -> Control:
	var cover := Control.new()
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.z_index = 10
	layer.add_child(cover)
	var paper := Parts.Paper.new({"hills": 0.17, "from": Vector2(300, 60)})
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(paper)
	var m := _margins(cover, 64.0, 46.0)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	if where != "":
		v.add_child(Look.label(Tr.t({"valley": "title_sub", "mountain": "title_sub2"}.get(where, "land_mode")), Look.HUGE, Look.BONE, "head"))
		var tip := Look.label(Tr.t(TIPS[where].pick_random()), Look.TEXT + 1, Look.ASH)
		tip.custom_minimum_size.x = 760
		tip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(tip)
		var gap := Control.new()
		gap.custom_minimum_size.y = 22
		v.add_child(gap)
	v.add_child(Parts.Rule.new(9.0))
	v.add_child(Look.label(Tr.t("loading"), Look.SMALL, Look.ASH, "strong"))
	return cover


## Room at the edges, clear of round corners and the camera hole.
func _margins(where: Control, side: float, top: float) -> MarginContainer:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.rtl() else Control.LAYOUT_DIRECTION_LTR
	side = maxf(side, Hud.safe_glass(where).position.x + 10.0)
	for q: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + q, int(side))
	for q: String in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + q, int(top))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	where.add_child(m)
	return m


## Every screen begins here: the last one goes, the glass of the game goes out of sight.
func _open(screen: String, up := Callable()) -> Control:
	var fresh := menu == null
	if menu:
		menu.queue_free()
	_screen = screen
	_up = up
	menu = Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.rtl() else Control.LAYOUT_DIRECTION_LTR
	layer.add_child(menu)
	if hud:
		hud.visible = false
	if fresh:
		menu.modulate.a = 0.0
		create_tween().tween_property(menu, "modulate:a", 1.0, 0.14)
	return menu


## The strip at the side. The picture beside it stays alive, or waits a little darker.
func _rail(screen: String, up := Callable(), wide := RAIL, dark := 0.42) -> VBoxContainer:
	_open(screen, up)
	if dark > 0.0:
		var shade := ColorRect.new()
		shade.color = Color(Look.CARBON, dark)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		menu.add_child(shade)
	var back := Tr.rtl()
	var inset := maxf(Hud.safe_glass(menu).position.x - 26.0, 0.0)
	var paper := Parts.Paper.new({"solid": 0.97, "edge": "left" if back else "right", "from": Vector2(1100, 90)})
	paper.anchor_bottom = 1.0
	# In Arabic everything here is turned round by the menu itself, places too; only the border and the margins are not.
	paper.offset_right = wide + inset
	paper.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.add_child(paper)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_right" if back else "margin_left", int(44.0 + inset))
	m.add_theme_constant_override("margin_left" if back else "margin_right", 38)
	m.add_theme_constant_override("margin_top", 40)
	m.add_theme_constant_override("margin_bottom", 34)
	m.layout_direction = menu.layout_direction
	paper.add_child(m)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	m.add_child(box)
	return box


## A whole sheet with its name at the top and the way back beside it. More things for the top go into the row that is its first child.
func _full(screen: String, name_: String, up: Callable) -> VBoxContainer:
	_open(screen, up)
	var paper := Parts.Paper.new({"from": Vector2(420, 180), "hills": 0.11})
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.add_child(paper)
	var m := _margins(menu, 56.0, 30.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	m.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	top.custom_minimum_size.y = 62
	box.add_child(top)
	var back := Parts.Key.new("", up, {"pic": "forth" if Tr.rtl() else "back"})
	top.add_child(back)
	var l := Look.label(name_, Look.HEAD, Look.BONE, "head", false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(l)
	box.add_child(Parts.Rule.new(17.0))
	return box


func _gap(box: Control, y: float) -> void:
	var g := Control.new()
	g.custom_minimum_size.y = y
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if y <= 0.0:
		g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(g)


func _saved() -> Dictionary:
	return Keep.read(Game.SAVE)


# ---------------------------------------------------------------- the title

func _title() -> void:
	_clear()
	if stage.world == "land":
		# Only the squares round a hero are there: the title looks at the valley or the mountain.
		_set_stage(_land(_saved()))
	title_cam.current = true
	RenderingServer.global_shader_parameter_set("hero_at", Vector3(0, -1000, 0))
	var box := _rail("title", Callable(), RAIL, 0.0)
	_gap(box, 10)
	box.add_child(Look.label(Tr.t("title"), Look.HUGE, Look.BONE, "head"))
	_gap(box, 0)
	var story := _saved()
	var land := Land.read()
	# What was played last goes on with one touch.
	var last := ""
	if story.size() or land.size():
		last = "story" if land.is_empty() or story.size() and FileAccess.get_modified_time(Game.SAVE) > FileAccess.get_modified_time(Land.FILE) else "land"
	match last:
		"": box.add_child(Parts.Row.new(Tr.t("play"), func() -> void: play({"chapter": 1}), {"under": Tr.t("title_sub"), "loud": true}))
		"story": box.add_child(Parts.Row.new(Tr.t("continue"), func() -> void: play(_saved()), {"under": _chapter_name(int(story.get("chapter", 1))), "loud": true}))
		"land": box.add_child(Parts.Row.new(Tr.t("continue"), func() -> void: _to_land(land), {"under": Tr.t("land_mode"), "loud": true}))
	box.add_child(Parts.Row.new(Tr.t("story_mode"), _story.bind(_title)))
	box.add_child(Parts.Row.new(Tr.t("land_mode"), _land_menu.bind(_title)))
	box.add_child(Parts.Row.new(Tr.t("gear"), _gear.bind(_title), {"end": str(Gear.points) if Gear.points else ""}))
	box.add_child(Parts.Row.new(Tr.t("options"), _options.bind(_title), {"line": false}))
	_gap(box, 0)
	var words := Parts.Choice.new(Tr.LANGS.map(func(l: String) -> String: return Tr.NAMES[l]), Tr.LANGS.find(Tr.lang), func(i: int) -> void:
		Tr.set_lang(Tr.LANGS[i])
		_title())
	words.size_flags_horizontal = Control.SIZE_FILL
	box.add_child(words)


func _chapter_name(n: int) -> String:
	return Tr.t("title_sub" if n == 1 else "title_sub2")


## The two chapters, each with its picture.
func _story(back: Callable) -> void:
	var box := _full("gear", Tr.t("story_mode"), back)
	var two := HBoxContainer.new()
	two.size_flags_vertical = Control.SIZE_EXPAND_FILL
	two.add_theme_constant_override("separation", 28)
	box.add_child(two)
	var kept := _saved()
	for n: int in [1, 2]:
		var here: bool = kept.size() > 0 and int(kept.get("chapter", 1)) == n and int(kept.get("step", 0)) > 0
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 14)
		two.add_child(v)
		v.add_child(Parts.Plate.new({"picture": ["one", "two"][n - 1], "words": _chapter_name(n), "under": Tr.t("chapter_%d_do" % n), "note": Tr.t("saved_here") if here else ""}))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)
		if here:
			row.add_child(Parts.Key.new(Tr.t("continue"), func() -> void: play(_saved()), {"loud": true, "custom_minimum_size": Vector2(190, 56)}))
			row.add_child(Parts.Key.new(Tr.t("restart"), _from_start.bind(n, _story.bind(back)), {"custom_minimum_size": Vector2(170, 56)}))
		else:
			row.add_child(Parts.Key.new(Tr.t("play"), _from_start.bind(n, _story.bind(back)), {"loud": kept.is_empty() and n == 1, "custom_minimum_size": Vector2(190, 56)}))


## The open land: what it is, or how it stands.
func _land_menu(back: Callable) -> void:
	var box := _full("gear", Tr.t("land_mode"), back)
	var two := HBoxContainer.new()
	two.size_flags_vertical = Control.SIZE_EXPAND_FILL
	two.add_theme_constant_override("separation", 44)
	box.add_child(two)
	var plate := Parts.Plate.new({"picture": "land", "words": Tr.t("land_sub")})
	plate.size_flags_stretch_ratio = 1.55
	two.add_child(plate)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	two.add_child(v)
	var kept := Land.read()
	if kept.is_empty():
		var l := Look.label(Tr.t("land_do"), Look.TEXT + 1, Look.ASH)
		l.add_theme_constant_override("line_spacing", 8)
		v.add_child(l)
		_gap(v, 0)
		v.add_child(Parts.Row.new(Tr.t("play"), _to_land.bind(kept), {"loud": true}))
		return
	var free := 0
	for z: String in kept.get("states", {}):
		free += 1 if kept.states[z].get("own", "") == "free" else 0
	var front: Dictionary = kept.get("front", {})
	_facts(v, [[Tr.t("f_season"), str(int(front.get("season", 1)))], [Tr.t("f_day"), str(int((float(kept.get("clock", 0.0)) - float(front.get("began", 0.0))) / 24.0) + 1)],
		[Tr.t("f_free"), "%d / %d" % [free, Land.PLACE_NAMES.size() if Land.PLACE_NAMES is Array else 7]], [Tr.t("legend_camp"), Tr.t("f_stands" if kept.has("camp") else "f_none")],
		[Tr.t("stat_kills"), str(int(kept.get("stats", {}).get("kills", 0)))]])
	_gap(v, 0)
	v.add_child(Parts.Row.new(Tr.t("continue"), _to_land.bind(kept), {"loud": true}))
	v.add_child(Parts.Row.new(Tr.t("restart"), _sure.bind(_land_menu.bind(back)), {"line": false}))


## Names on one side, how much on the other, a thin line between two of them.
func _facts(box: Control, list: Array) -> void:
	for q: Array in list:
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 48
		box.add_child(row)
		var a := Look.label(q[0], Look.TEXT, Look.ASH, "body", false)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(a)
		var b := Look.label(q[1], Look.LEAD, Look.BONE, "num", false)
		b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(b)
		box.add_child(Parts.Rule.new())


## Into the open land: where he left it, or, if he fell, to the choice of where to wake.
func _to_land(kept: Dictionary) -> void:
	if kept.is_empty():
		play({"mode": "land"})
	elif kept.get("dead", false):
		_beds(kept)
	else:
		play(kept)


# ---------------------------------------------------------------- settings and gear

## Every choice with all that can be chosen: nobody has to tap through them to find out.
func _options(back: Callable) -> void:
	var box := _full("pause" if game else "gear", Tr.t("options"), back)
	var ver := Look.label(str(ProjectSettings.get_setting("application/config/version", "")), Look.SMALL, Look.ASH, "body", false)
	ver.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.get_child(0).add_child(ver)
	var two := HBoxContainer.new()
	two.size_flags_vertical = Control.SIZE_EXPAND_FILL
	two.add_theme_constant_override("separation", 72)
	box.add_child(two)
	var sides: Array[VBoxContainer] = []
	for i in 2:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		two.add_child(v)
		sides.append(v)
	var again := func() -> void: _options(back)
	var yes := [Tr.t("off"), Tr.t("on")]
	_setting(sides[0], "words", Parts.Choice.new(Tr.LANGS.map(func(l: String) -> String: return Tr.NAMES[l]), Tr.LANGS.find(Tr.lang), func(i: int) -> void:
		Tr.set_lang(Tr.LANGS[i])
		again.call()))
	_setting(sides[0], "hard", Parts.Choice.new([Tr.t("hard_0"), Tr.t("hard_1"), Tr.t("hard_2")], Quality.hard, Quality.set_hard))
	_setting(sides[0], "aim", Parts.Choice.new(Quality.AIMS.map(func(a: String) -> String: return Tr.t("aim_" + a)), Quality.AIMS.find(Quality.aim), func(i: int) -> void: Quality.set_aim(Quality.AIMS[i])))
	var own := Parts.Key.new(Tr.t("b_change"), func() -> void: _arrange(again))
	own.size_flags_horizontal = Control.SIZE_SHRINK_END
	_setting(sides[0], "b_title", own)
	_setting(sides[0], "shiver", Parts.Choice.new(yes, int(Quality.shiver), func(i: int) -> void: Quality.set_shiver(i == 1)))
	_setting(sides[1], "sound", Parts.Choice.new(yes, int(Sfx.on), func(i: int) -> void: Sfx.set_on(i == 1)))
	_setting(sides[1], "b_mini", Parts.Choice.new(yes, int(Quality.mini), func(i: int) -> void: Quality.set_mini(i == 1)))
	_setting(sides[1], "picture", Parts.Choice.new(Quality.MODES.map(func(a: String) -> String: return Tr.t(a)), Quality.MODES.find(Quality.mode), func(i: int) -> void: Quality.set_mode(Quality.MODES[i])))
	_setting(sides[1], "engine", Parts.Choice.new(Quality.ENGINES.map(func(a: String) -> String: return Tr.t("engine_" + a)), Quality.ENGINES.find(Quality.engine), func(i: int) -> void:
		Quality.set_engine(Quality.ENGINES[i])
		again.call()), Tr.t("engine_note") if Quality.asked and Quality.engine != Quality.engine_now() else "")
	_setting(sides[1], "fps", Parts.Choice.new(yes, int(Quality.show_fps), func(i: int) -> void: Quality.set_fps(i == 1)))


func _setting(box: Control, key: String, what: Control, note := "") -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	row.add_child(v)
	v.add_child(Look.label(Tr.t(key), Look.TEXT + 2, Look.BONE, "strong", false))
	v.add_child(Look.label(note if note != "" else Tr.t("o_" + key), Look.TINY + 1, Look.GOAL if note != "" else Look.ASH))
	row.add_child(what)
	box.add_child(Parts.Rule.new())


## The player's own arrangement of the glass, over the title or over the waiting game.
func _arrange(back: Callable) -> void:
	_open("arrange", back)
	_back = back
	var e := ButtonEditor.new()
	e.main = self
	e.done.connect(_arranged)
	menu.add_child(e)


func _arranged() -> void:
	Layout.save()
	if hud:
		hud.visible = true
	_back.call()


## Six things to make better, two steps each. Bought anywhere outside a fight.
func _gear(back: Callable) -> void:
	var box := _full("pause" if game else "gear", Tr.t("gear"), back)
	var have := Look.label(Tr.t("gear_have") % Gear.points, Look.LEAD, Look.GOAL if Gear.points else Look.ASH, "strong", false)
	have.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.get_child(0).add_child(have)
	_gap(box, 6)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for q: String in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(q, 20)
	box.add_child(grid)
	for n: String in Gear.LIST:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var s := StyleBoxFlat.new()
		s.bg_color = Color(Look.RAISED, 0.88)
		s.border_color = Look.LINE
		s.set_border_width_all(1)
		s.set_content_margin_all(22)
		card.add_theme_stylebox_override("panel", s)
		grid.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 16)
		v.add_child(top)
		var t := TextureRect.new()
		t.texture = Look.pic("icons/%s.svg" % {"steady": "aim", "bolt": "load", "coat": "coat", "steps": "steps", "medic": "medic", "pouch": "bag"}[n])
		t.custom_minimum_size = Vector2(34, 34)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.modulate = Look.BONE
		top.add_child(t)
		var name_l := Look.label(Tr.t("u_" + n), Look.LEAD, Look.BONE, "strong", false)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_l)
		v.add_child(Look.label(Tr.t("u_%s_do" % n), Look.TEXT - 1, Look.ASH))
		_gap(v, 0)
		var low := HBoxContainer.new()
		v.add_child(low)
		var steps := Control.new()
		steps.custom_minimum_size = Vector2(86, 48)
		steps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		steps.draw.connect(func() -> void:
			for i in 2:
				var x := i * 44.0
				if steps.is_layout_rtl():
					x = steps.size.x - x - 38.0
				steps.draw_rect(Rect2(x, 21, 38, 7), Look.BONE if i < Gear.step(n) else Color(Look.ASH, 0.28)))
		low.add_child(steps)
		if Gear.step(n) < 2:
			var b := Parts.Key.new(Tr.t("gear_buy") % Gear.cost(n), func() -> void:
				if Gear.buy(n):
					Sfx.ui("lock")
					if game and game.hero:
						game.hero.armour = 0.40 * Gear.of("coat", [1.0, 0.87, 0.75])
				_gear(back), {"custom_minimum_size": Vector2(136, 48)})
			b.disabled = Gear.points < Gear.cost(n)
			low.add_child(b)
		else:
			var full := Look.label(Tr.t("gear_full"), Look.TEXT, Look.FRIEND, "strong", false)
			full.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			low.add_child(full)


# ---------------------------------------------------------------- questions

## Asks once before a whole land is thrown away.
func _sure(back: Callable) -> void:
	_ask(Tr.t("land_new"), Tr.t("land_sure"), back, func() -> void:
		Keep.drop(Land.FILE)
		play({"mode": "land"}))


## A chapter from its beginning. Its first checkpoint takes the place of the story kept so far, so that is asked first.
func _from_start(chapter: int, back: Callable) -> void:
	var go := func() -> void: play({"chapter": chapter})
	if int(_saved().get("step", 0)) > 0:
		_ask(_chapter_name(chapter), Tr.t("story_sure"), back, go)
	else:
		go.call()


## A small sheet in the middle. What cannot be undone never is the loud one.
func _ask(what: String, warning: String, back: Callable, yes: Callable) -> void:
	_open("gear" if game == null else ("end" if game.over else "pause"), back)
	var shade := ColorRect.new()
	shade.color = Color(Look.CARBON, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(mid)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	mid.add_child(sheet)
	var paper := Parts.Paper.new({"from": Vector2(700, 300)})
	sheet.add_child(paper)
	paper.draw.connect(func() -> void: Look.frame(paper, Rect2(Vector2.ZERO, paper.size)))
	var m := MarginContainer.new()
	for q: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + q, 36)
	sheet.add_child(m)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 560
	box.add_theme_constant_override("separation", 10)
	m.add_child(box)
	box.add_child(Look.label(what, Look.HEAD, Look.BONE, "head"))
	box.add_child(Look.label(warning, Look.TEXT, Look.ASH))
	_gap(box, 16)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	row.add_child(Parts.Key.new(Tr.t("back"), back, {"loud": true, "custom_minimum_size": Vector2(200, 56)}))
	row.add_child(Parts.Key.new(Tr.t("restart"), yes, {"custom_minimum_size": Vector2(200, 56)}))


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
	var cover := _cover(_land(saved))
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


# ---------------------------------------------------------------- while the game waits

func _pause() -> void:
	if game == null or game.over:
		return
	get_tree().paused = true
	var box := _rail("pause")
	box.add_child(Look.label(Tr.t("pause"), Look.HEAD + 6, Look.BONE, "head"))
	_gap(box, 8)
	_task(box)
	_gap(box, 0)
	box.add_child(Parts.Row.new(Tr.t("resume"), _resume, {"loud": true}))
	box.add_child(Parts.Row.new(Tr.t("b_map"), _map))
	box.add_child(Parts.Row.new(Tr.t("gear"), _gear.bind(_pause), {"end": str(Gear.points) if Gear.points else ""}))
	box.add_child(Parts.Row.new(Tr.t("options"), _options.bind(_pause)))
	if game is Land:
		(game as Land)._save()
		box.add_child(Parts.Row.new(Tr.t("restart"), _sure.bind(_pause)))
		box.add_child(Parts.Row.new(Tr.t("leave"), _title, {"line": false}))
	else:
		box.add_child(Parts.Row.new(Tr.t("restart"), func() -> void: _from_start(game.chapter, _pause)))
		box.add_child(Parts.Row.new(Tr.t("to_title"), _title, {"line": false}))


## What is to be done now, with its yellow mark.
func _task(box: Control) -> void:
	if hud == null or hud._goal == "":
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(4, 24)
	mark.draw.connect(func() -> void: mark.draw_rect(Rect2(0, 3, 4, mark.size.y - 6), Look.GOAL))
	row.add_child(mark)
	var l := Look.label(Tr.t(hud._goal), Look.TEXT + 1, Look.BONE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)


## The sheet itself fills the glass beside the strip. It can be pushed about with a finger, and looked at as a whole.
func _map() -> void:
	if game == null or game.over or game.talking:
		return
	get_tree().paused = true
	var box := _rail("pause", _pause if menu else Callable(), 400.0, 1.0)
	Sfx.ui("paper")
	var rail: Control = menu.get_child(menu.get_child_count() - 1)
	var view := MapView.new()
	view.game = game
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.offset_left = rail.offset_right + 7.0
	menu.add_child(view)
	menu.move_child(view, rail.get_index())
	box.add_child(Look.label(Tr.t("map" if game.chapter == 1 else "map_%d" % game.chapter), Look.HEAD, Look.BONE, "head"))
	_gap(box, 6)
	_task(box)
	_gap(box, 14)
	var roll := ScrollContainer.new()
	roll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	box.add_child(roll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 9)
	roll.add_child(list)
	for k: String in (game.side.all if game.side else {}):
		var st: int = game.side.all[k].state
		_note(list, Tr.t("s_" + k), "check" if st == Side.DONE else ("close" if st == Side.LOST else "bad"), Look.FRIEND if st == Side.DONE else (Look.ASH if st == Side.LOST else Look.SIGNAL), st >= Side.DONE)
	if game is Land:
		for q: Array in (game as Land).front.lines().slice(0, 12):
			_note(list, q[0], {1: "check", -1: "bad"}.get(q[1], ""), {1: Look.FRIEND, -1: Look.SIGNAL}.get(q[1], Look.ASH))
	_gap(box, 12)
	box.add_child(Parts.Row.new(Tr.t("resume"), _resume, {"loud": true}))
	box.add_child(Parts.Row.new(Tr.t("gear"), _gear.bind(_map), {"end": str(Gear.points) if Gear.points else "", "line": false}))


func _note(box: Control, text: String, icon: String, c: Color, old := false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var m := Control.new()
	m.custom_minimum_size = Vector2(20, 24)
	m.draw.connect(func() -> void:
		if icon != "":
			Look.icon(m, icon, Vector2(10, 14), 18.0, c)
		else:
			m.draw_rect(Rect2(6, 12, 8, 3), c))
	row.add_child(m)
	var l := Look.label(text, Look.SMALL, Look.ASH if old else Look.BONE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)


func _resume() -> void:
	if menu:
		menu.queue_free()
		menu = null
	if hud:
		hud.visible = true
	_up = Callable()
	_screen = ""
	get_tree().paused = false


# ---------------------------------------------------------------- when it is over

func _end(won: bool, stats: Dictionary) -> void:
	var box := _rail("end", Callable(), 540.0, 0.5 if not won else 0.15)
	if game is Land:
		if won:
			_season(box, stats)
		else:
			_fallen(box, Land.read())
		return
	_verdict(box, Tr.t(("won" if game.chapter == 1 else "won2") if won else game.why), Tr.t(("won_sub" if game.chapter == 1 else "won2_sub") if won else game.why + "_sub"))
	if won:
		var sec := int(stats.time)
		var list := [[Tr.t("stat_time"), "%d:%02d" % [sec / 60, sec % 60]], [Tr.t("stat_kills"), str(stats.kills)], [Tr.t("stat_shots"), str(stats.shots)], [Tr.t("stat_letters"), "%d / 3" % stats.letters.size()]]
		_facts(box, list)
		if stats.seen == 0:
			_gap(box, 12)
			box.add_child(Look.label(Tr.t("stat_quiet"), Look.LEAD, Look.FRIEND, "strong"))
		if game.chapter == 1:
			# Whoever stops here goes on with chapter two.
			Keep.write(Game.SAVE, {"chapter": 2})
		else:
			Keep.drop(Game.SAVE)
	_gap(box, 0)
	if won:
		if game.chapter == 1:
			box.add_child(Parts.Row.new(Tr.t("next_chapter"), func() -> void: play({"chapter": 2}), {"loud": true}))
		box.add_child(Parts.Row.new(Tr.t("to_title"), _title, {"loud": game.chapter != 1, "line": false}))
	else:
		var here := {"chapter": game.chapter}
		box.add_child(Parts.Row.new(Tr.t("again"), func() -> void: play(_saved() if int(_saved().get("chapter", 1)) == here.chapter and not _saved().is_empty() else here), {"loud": true}))
		box.add_child(Parts.Row.new(Tr.t("restart"), func() -> void: _from_start(here.chapter, func() -> void: _end(false, stats))))
		box.add_child(Parts.Row.new(Tr.t("to_title"), _title, {"line": false}))


func _verdict(box: Control, what: String, more: String) -> void:
	_gap(box, 14)
	box.add_child(Look.label(what, Look.HUGE - 8, Look.BONE, "head"))
	_gap(box, 8)
	box.add_child(Look.label(more, Look.TEXT + 1, Look.ASH))
	_gap(box, 26)


func _beds(kept: Dictionary) -> void:
	_fallen(_rail("end", Callable(), 540.0, 0.25), kept)


func _fallen(box: Control, kept: Dictionary) -> void:
	var st: Dictionary = kept.get("stats", {})
	var more := Tr.t("fell_thief") % st.thief if st.get("thief", "") != "" else Tr.t("fell_army")
	_verdict(box, Tr.t("fell"), (Tr.t("fell_by") % st.killer + "\n" if st.get("killer", "") != "" else "") + more)
	_gap(box, 0)
	var first := true
	var n := 0
	for b: String in Land.beds(kept):
		n += 1
		if n > 4 and b != "shore":
			continue
		var text := Tr.t("bed_" + b) if b in ["camp", "shore"] else Tr.t("bed_place") % Tr.t("z_" + b)
		box.add_child(Parts.Row.new(text, func() -> void:
			var k := kept.duplicate(true)
			k["wake"] = b
			play(k), {"loud": first, "pic": {"camp": "camp", "shore": "shore"}.get(b, "flag")}))
		first = false
	box.add_child(Parts.Row.new(Tr.t("to_title"), _title, {"line": false}))


## The land is free. The next season waits as long as he likes.
func _season(box: Control, st: Dictionary) -> void:
	_verdict(box, Tr.t("won_land"), Tr.t("won_season") % [int(st.get("season", 1)), int(st.get("days", 1))])
	var list := []
	for r: Array in [["stat_kills", "kills"], ["stat_spared", "spared"], ["stat_convoys", "convoys"], ["stat_jobs", "jobs"], ["stat_blown", "blown"], ["stat_falls", "falls"]]:
		list.append([Tr.t(r[0]), str(int(st.get(r[1], 0)))])
	_facts(box, list)
	_gap(box, 0)
	box.add_child(Parts.Row.new(Tr.t("season_next") % (int(st.get("season", 1)) + 1), func() -> void: play(Land.read()), {"loud": true}))
	box.add_child(Parts.Row.new(Tr.t("to_title"), _title, {"line": false}))


func _process(delta: float) -> void:
	_t += delta
	Quality.watching = _screen == "" and game != null and not game.talking and not game.over and game.stats.time > 3.0
	if _screen == "title":
		# A slow look over the burnt village.
		var a := sin(_t * 0.06) * 0.35 + 0.35
		var c := stage.data.on_ground(Vector3(-17, 0, 88) if stage.world == "valley" else (Vector3(60, 0, 340) if stage.world == "land" else Vector3(18, 0, -15))) + Vector3(0, 1.0, 0)
		title_cam.position = c + Vector3(sin(a) * 25.0, 12.0, cos(a) * 25.0)
		# The strip covers one side: what there is to see stands beside it.
		title_cam.look_at(c + Vector3(-7.0 if not Tr.rtl() else 7.0, 0, 0).rotated(Vector3.UP, a))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _screen == "loading":
			return
		if _up.is_valid() and _screen != "arrange":
			_up.call()
		elif _screen == "gear" or _screen == "end":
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
