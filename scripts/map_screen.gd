class_name MapScreen
extends Control
## The map as he holds it: the sheet over the whole glass, a narrow head with the task and the hour, his tools at one side,
## and at the other a strip that comes when something was tapped: what is there, the tasks, or what the signs mean.

const HEAD := 66.0
const STRIP := 404.0
const NEAR_ENOUGH := 6.0

var main: Node
var game: Game
## The game goes on behind it.
var live := false
var view: MapView
## "", "card", "tasks", "signs".
var side := ""
var sign_ := {}
var _strip: Control
var _head: Control
var _tools: VBoxContainer
var _hour: Label
var _foot: Control
var _pick := 0
var _inset := 0.0
var _danger := false
var _hp := 0.0
var _slow := 0.0
var _keys := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inset = maxf(Hud.safe_glass(self).position.x - 26.0, 0.0)
	_hp = game.hero.hp
	var under := Parts.Paper.new({"from": Vector2(200, 300), "hills": 0.10})
	under.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(under)
	view = MapView.new()
	view.game = game
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.offset_top = HEAD
	view.tapped.connect(_tapped)
	view.drawn.connect(_drawn)
	add_child(view)
	_make_head()
	_make_tools()


# ---------------------------------------------------------------- the head

func _make_head() -> void:
	_head = Parts.Paper.new({"from": Vector2(900, 40), "hills": 0.12})
	_head.anchor_right = 1.0
	_head.offset_bottom = HEAD
	_head.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_head)
	var line := Control.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func() -> void: Look.border(line, Vector2(0, line.size.y - 6.0), Vector2(line.size.x, line.size.y - 6.0), 6.0))
	_head.add_child(line)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18.0 + _inset
	row.offset_right = -18.0 - _inset
	row.offset_bottom = -7.0
	row.add_theme_constant_override("separation", 14)
	_head.add_child(row)
	row.add_child(Parts.Key.new("", func() -> void: main._map_shut(), {"pic": "forth" if Tr.rtl() else "back", "custom_minimum_size": Vector2(56, 50)}))
	var name_ := Look.label(Tr.t("map" if game.chapter == 1 else "map_%d" % game.chapter), 32, Look.BONE, "head", false)
	name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_)
	var task := Control.new()
	task.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task.draw.connect(_draw_task.bind(task))
	row.add_child(task)
	_keys["task"] = task
	_hour = Look.label("", Look.TEXT, Look.ASH, "strong", false)
	_hour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_hour)
	for k: Array in [["tasks", "tasks"], ["signs", "layers"]]:
		var b := Parts.Key.new(Tr.t("m_" + k[0]), _turn.bind(k[0]), {"pic": k[1]})
		b.custom_minimum_size.y = 50
		row.add_child(b)
		_keys[k[0]] = b
	_tell_hour()


## The task with its yellow mark, or that they have found him.
func _draw_task(c: Control) -> void:
	var text := Tr.t("hunted") if _danger else (Tr.t(game.hud._goal) if game.hud and game.hud._goal != "" else "")
	if text == "":
		return
	var back := Tr.rtl()
	var y := c.size.y * 0.5
	var x := c.size.x - 14.0 if back else 14.0
	var colour := Look.SIGNAL if _danger else Look.GOAL
	c.draw_rect(Rect2(x - 2.0, y - 13.0, 4.0, 26.0), colour)
	Look.say(c, Vector2(x + (-14.0 if back else 14.0), y), text, Look.TEXT, Look.SIGNAL.lightened(0.2) if _danger else Look.BONE, 1 if back else -1, "strong", c.size.x - 36.0)


func _tell_hour() -> void:
	if not game is Land:
		return
	var t := (game as Land).clock
	_hour.text = "%s   %02d:%02d" % [Tr.t("m_day_n") % game.chart.day_of(t), int(fposmod(t, 24.0)), int(fposmod(t, 1.0) * 6.0) * 10]


# ---------------------------------------------------------------- the tools

func _make_tools() -> void:
	_tools = VBoxContainer.new()
	_tools.anchor_top = 1.0
	_tools.anchor_bottom = 1.0
	_tools.offset_left = 18.0 + _inset
	_tools.offset_right = _tools.offset_left + 58.0
	_tools.offset_bottom = -18.0
	_tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tools.add_theme_constant_override("separation", 6)
	add_child(_tools)
	for k: Array in [["rubber", _rub], ["pencil", _take_pencil], ["", null], ["me", _to_him], ["more", _closer.bind(1.5)], ["less", _closer.bind(1.0 / 1.5)]]:
		if k[0] == "":
			var gap := Control.new()
			gap.custom_minimum_size.y = 10
			_tools.add_child(gap)
			continue
		var b := Parts.Key.new("", k[1], {"pic": k[0], "custom_minimum_size": Vector2(58, 54), "rim": true})
		_tools.add_child(b)
		_keys[k[0]] = b
	_foot = Control.new()
	_foot.anchor_left = 0.0
	_foot.anchor_right = 1.0
	_foot.anchor_top = 1.0
	_foot.anchor_bottom = 1.0
	_foot.offset_top = -74.0
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.draw.connect(_draw_foot)
	add_child(_foot)
	_even()


func _even() -> void:
	_keys.pencil.loud = view.pencil
	_keys.rubber.visible = game.chart.route.size() > 0
	_keys.tasks.loud = side == "tasks"
	_keys.signs.loud = side == "signs"
	for k: String in _keys:
		_keys[k].queue_redraw()
	_foot.queue_redraw()


func _closer(by: float) -> void:
	view.closer(by)


func _to_him() -> void:
	view.show_place(game.hero.global_position, view._most())


func _take_pencil() -> void:
	view.pencil = not view.pencil
	if view.pencil:
		_shut_strip()
	_even()


func _rub() -> void:
	game.chart.rub_out()
	view._signs_t = 0.0
	_even()
	if side == "card":
		_open_strip("card")


func _drawn() -> void:
	view.pencil = false
	view._signs_t = 0.0
	_even()


## What the pencil does, while it is in his hand.
func _draw_foot() -> void:
	if not view.pencil:
		return
	var text := Tr.t("m_pencil")
	var w := Look.wide(text, 20) + 44.0
	var r := Rect2(size.x * 0.5 - w * 0.5, 10.0, w, 42.0)
	_foot.draw_rect(r, Color(Look.CARBON, 0.93))
	Look.say(_foot, r.get_center(), text, 20, Look.BONE, 0)


# ---------------------------------------------------------------- the strip

func _turn(what: String) -> void:
	if side == what:
		_shut_strip()
	else:
		_open_strip(what)


func _shut_strip() -> void:
	side = ""
	sign_ = {}
	view.chosen = {}
	if _strip:
		_strip.queue_free()
		_strip = null
	view.set_hole(Rect2(Vector2.ZERO, view.size))
	_even()


func _tapped(s: Dictionary) -> void:
	if s.kind == "spot" and side != "" and side != "card":
		_shut_strip()
		return
	Sfx.ui("tap")
	sign_ = s
	view.chosen = s
	_open_strip("card")
	# Not under the strip, please.
	var at := view._spot(s.at)
	if not view.hole.grow(-50.0).has_point(at):
		view.show_place(s.at)


func _open_strip(what: String) -> void:
	side = what
	if what != "card":
		sign_ = {}
		view.chosen = {}
	if _strip:
		_strip.queue_free()
	var back := Tr.rtl()
	var wide := STRIP + _inset
	_strip = Parts.Paper.new({"from": Vector2(700, 420), "hills": 0.11})
	_strip.anchor_left = 1.0
	_strip.anchor_right = 1.0
	_strip.anchor_bottom = 1.0
	_strip.offset_left = -wide
	_strip.offset_top = HEAD
	_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_strip)
	move_child(_strip, _head.get_index())
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_right" if back else "margin_left", 28)
	m.add_theme_constant_override("margin_left" if back else "margin_right", int(22 + _inset))
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_bottom", 18)
	_strip.add_child(m)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	m.add_child(box)
	match what:
		"card": _card(box)
		"tasks": _tasks(box)
		"signs": _signs(box)
	view.set_hole(Rect2(wide if back else 0.0, 0.0, view.size.x - wide, view.size.y))
	_even()


func _title(box: Control, text: String, low := "", colour := Look.ASH, end := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", -2)
	row.add_child(v)
	v.add_child(Look.label(text, 32, Look.BONE, "head"))
	if low != "" or end != "":
		var q := HBoxContainer.new()
		q.add_theme_constant_override("separation", 14)
		v.add_child(q)
		if low != "":
			q.add_child(Look.label(low, Look.SMALL + 1, colour, "strong", false))
		if end != "":
			q.add_child(Look.label(end, Look.SMALL + 1, Look.ASH, "body", false))
	var x := Parts.Key.new("", _shut_strip, {"pic": "close", "custom_minimum_size": Vector2(48, 48)})
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(x)
	_gap(box, 10)
	box.add_child(Parts.Rule.new())


func _gap(box: Control, y: float) -> void:
	main._gap(box, y)


func _roll(box: Control) -> VBoxContainer:
	var roll := ScrollContainer.new()
	roll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	box.add_child(roll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	roll.add_child(list)
	return list


func _fact(box: Control, icon: String, text: String, colour := Look.ASH) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 13)
	box.add_child(row)
	var m := Control.new()
	m.custom_minimum_size = Vector2(24, 34)
	m.draw.connect(func() -> void: Look.icon(m, icon, Vector2(12, 17), 21.0, colour))
	row.add_child(m)
	var l := Look.label(text, Look.SMALL + 1, Look.BONE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)


# ---------------------------------------------------------------- the tasks

func _tasks(box: Control) -> void:
	_title(box, Tr.t("m_tasks"))
	_gap(box, 12)
	main._task(box)
	var to := _task_at()
	if to != Vector3.INF:
		_gap(box, 8)
		box.add_child(Parts.Key.new(Tr.t("m_show"), func() -> void: view.show_place(to), {"pic": "eye"}))
	_gap(box, 14)
	box.add_child(Parts.Rule.new())
	_gap(box, 8)
	var list := _roll(box)
	list.add_theme_constant_override("separation", 9)
	for k: String in (game.side.all if game.side else {}):
		var st: int = game.side.all[k].state
		main._note(list, Tr.t("s_" + k), "check" if st == Side.DONE else ("close" if st == Side.LOST else "bad"), Look.FRIEND if st == Side.DONE else (Look.ASH if st == Side.LOST else Look.SIGNAL), st >= Side.DONE)
	if game is Land:
		for q: Array in (game as Land).front.lines().slice(0, 12):
			main._note(list, q[0], {1: "check", -1: "bad"}.get(q[1], ""), {1: Look.FRIEND, -1: Look.SIGNAL}.get(q[1], Look.ASH))
	_gap(box, 10)
	box.add_child(Parts.Row.new(Tr.t("gear"), main._gear.bind(main._map), {"end": str(Gear.points) if Gear.points else "", "line": false}))


func _task_at() -> Vector3:
	if game.goal_at != Vector3.INF:
		return game.goal_at
	if game is Land and (game as Land).aim_zone != "":
		var z := (game as Land).aim_zone
		return game.chart.middle(z) if game.chart.knows(z) else view._about(z)
	return Vector3.INF


# ---------------------------------------------------------------- what the signs mean, and which of them he wants to see

func _signs(box: Control) -> void:
	_title(box, Tr.t("m_signs"))
	var list := _roll(box)
	var open := game is Land
	for q: Array in [["foe", "guard", MapView.BLOOD], ["task", "job", MapView.SAND.darkened(0.12)], ["goods", "drink", MapView.WATER], ["searched", "house", MapView.GREY], ["ours", "tent", MapView.LEAF], ["past", "flag", MapView.GREY], ["heat", "bad", MapView.BLOOD]]:
		if q[0] in ["past", "heat", "searched"] and not open:
			continue
		list.add_child(Parts.Tick.new(Tr.t("m_l_" + q[0]), view.sees(q[0]), _layer.bind(q[0]), {"under": Tr.t("m_u_" + q[0] if open or q[0] == "ours" else "m_v_" + q[0]), "signs": [[q[1], q[2]]]}))
	if open:
		_gap(list, 14)
		list.add_child(Parts.Tick.new(Tr.t("m_live"), Quality.map_live, _set_live, {"under": Tr.t("m_live_sub")}))


func _layer(on: bool, what: String) -> void:
	Quality.set_map_layer(what, on)
	view.layers_changed()


func _set_live(on: bool) -> void:
	Quality.set_map_live(on)
	main._map_live(self)


# ---------------------------------------------------------------- what is there

func _far(at: Vector3) -> String:
	return "%d m" % int(Vector2(at.x - game.hero.global_position.x, at.z - game.hero.global_position.z).length())


func _card(box: Control) -> void:
	var s := sign_
	var facts := VBoxContainer.new()
	facts.add_theme_constant_override("separation", 3)
	var head := _tell(s, facts)
	_title(box, head[0], head[1], head[2], _far(s.at) if s.kind != "you" else "")
	_gap(box, 8)
	var list := _roll(box)
	list.add_child(facts)
	if s.kind != "you":
		_gap(box, 8)
		var here: bool = game.chart.pin != Vector3.INF and game.chart.pin.distance_to(game.data.on_ground(s.at)) < 1.0
		if s.kind == "pin" or here:
			box.add_child(Parts.Key.new(Tr.t("m_unpin"), _unpin, {"pic": "close", "fill": true, "custom_minimum_size": Vector2(0, 54)}))
		else:
			box.add_child(Parts.Key.new(Tr.t("m_pin"), _pin, {"pic": "pin", "loud": true, "fill": true, "custom_minimum_size": Vector2(0, 54)}))
	if s.kind == "friend":
		if s.has("away") or s.who.hold_at != Vector3.INF:
			_gap(box, 8)
			box.add_child(Parts.Key.new(Tr.t("m_back"), _call_back, {"pic": "go", "fill": true, "custom_minimum_size": Vector2(0, 54)}))
	elif s.kind != "you":
		_friends(box, s.at)


## Somebody can go there for him.
func _friends(box: Control, at: Vector3) -> void:
	var men := game.followers()
	if men.is_empty():
		return
	_pick = clampi(_pick, 0, men.size() - 1)
	var c := men[_pick]
	_gap(box, 12)
	box.add_child(Parts.Rule.new())
	_gap(box, 10)
	if men.size() > 1:
		var names := Parts.Choice.new(men.map(func(m: Comrade) -> String: return game.called(m)), _pick, func(i: int) -> void:
			_pick = i
			_open_strip.call_deferred("card"))
		names.size_flags_horizontal = Control.SIZE_FILL
		box.add_child(names)
	else:
		box.add_child(Look.label(Tr.t("m_send") % game.called(c), Look.SMALL + 1, Look.ASH, "strong", false))
	_gap(box, 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var why := ""
	for k: Array in [["wait", "stay"], ["watch", "eye"], ["attack", "hit"]]:
		var no := game.may_send(c, at, k[0])
		if no != "":
			why = Tr.t(no) % game.called(c) if Tr.t(no).contains("%s") else Tr.t(no)
		var now: bool = c.errand == k[0] and c.hold_at.distance_to(game.data.on_ground(at)) < 4.0
		var b := Parts.Key.new(Tr.t("m_do_" + k[0]), _send.bind(k[0]), {"loud": now, "disabled": no != "", "custom_minimum_size": Vector2(60, 52)})
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	if why != "":
		_gap(box, 6)
		box.add_child(Look.label(why, Look.TINY, Look.ASH))


func _pin() -> void:
	game.chart.route = PackedVector2Array()
	game.chart.set_pin(sign_.at)
	_after()


func _unpin() -> void:
	game.chart.rub_out()
	game.chart.set_pin(Vector3.INF)
	if sign_.kind == "pin":
		_shut_strip()
	_after()


func _send(what: String) -> void:
	var c := game.followers()[_pick]
	game.send(c, sign_.at, what)
	_after()


func _call_back() -> void:
	if sign_.has("away"):
		(game as Land).call_back_far(sign_.away)
	elif is_instance_valid(sign_.who):
		game.call_back(sign_.who)
	_shut_strip()
	_after()


func _after() -> void:
	view._signs_t = 0.0
	_even()
	if side == "card":
		_open_strip("card")


## [name, a word under it, its colour]; the rest goes into box.
func _tell(s: Dictionary, box: Control) -> Array:
	var chart := game.chart
	match s.kind:
		"place":
			return _tell_place(s.id, box)
		"men":
			_fact(box, "clock", Tr.t("m_seen_at") % chart.stamp(s.men.t))
			if s.men.officer:
				_fact(box, "star", Tr.t("m_officer"), Look.SIGNAL)
			_fact(box, "pencil", Tr.t("m_fades"))
			_danger_here(s.at, box)
			return [Tr.t("m_men") % s.men.n, Tr.t("m_enemy"), Look.SIGNAL.lightened(0.15)]
		"somewhere":
			_fact(box, "ask", Tr.t("m_somewhere"))
			return [Tr.t("z_" + s.id) + " ?", Tr.t("m_unseen"), Look.ASH]
		"goal":
			_fact(box, "tasks", Tr.t(game.hud._goal), Look.GOAL)
			return [Tr.t("m_goal"), "", Look.GOAL]
		"side":
			var st: int = game.side.all[s.id].state
			_fact(box, "job", Tr.t("m_s_" + s.id), Look.GOAL if st < Side.DONE else Look.ASH)
			return [Tr.t("s_" + s.id), Tr.t("m_side_done" if st == Side.DONE else ("m_side_lost" if st == Side.LOST else "m_side_open")), Look.FRIEND if st == Side.DONE else (Look.ASH if st == Side.LOST else Look.SIGNAL.lightened(0.15))]
		"supply":
			_fact(box, "gear", Tr.t("m_supply_sub"), Look.GOAL)
			return [Tr.t("m_supply"), "", Look.ASH]
		"house":
			var st: Dictionary = s.state
			var name_ := Tr.t("m_h_" + (s.house[0] if Tr.TEXT.has("m_h_" + s.house[0]) else "home"))
			var word := Tr.t("m_h_new")
			if st.done:
				word = Tr.t("m_h_done") if st.done >= st.all else Tr.t("m_h_part") % [st.done, st.all]
			if st.left.size():
				var what: Array = st.left.map(func(w: Array) -> String: return Items.label(w[0], w[1]))
				_fact(box, "bag", Tr.t("m_h_left") % ("، " if Tr.rtl() else ", ").join(what), Look.GOAL)
			if st.locks:
				_fact(box, "lock", Tr.t("m_h_locks") % st.locks, Look.GOAL)
			if st.done >= st.all and st.left.is_empty():
				_fact(box, "clock", Tr.t("m_h_again") % maxi(ceili((Loot.REFILL - (game as Land).clock + st.t) / 24.0), 1))
			_danger_here(s.at, box)
			return [name_, word, Look.ASH]
		"trap":
			_fact(box, "trap", Tr.t("m_trap_" + s.trap.kind))
			return [Items.label(Traps.THING[s.trap.kind]), Tr.t("legend_trap"), Look.FRIEND]
		"fish":
			_fact(box, "fish", Tr.t("m_fish_left") % (game as Land).fishing._left(s.id))
			_danger_here(s.at, box)
			return [Tr.t("m_fish"), "", Look.ASH]
		"well":
			_fact(box, "drink", Tr.t("m_well_sub"))
			_danger_here(s.at, box)
			return [Tr.t("m_well"), "", Look.ASH]
		"trader":
			var q: Dictionary = s.who
			_fact(box, "swap", Tr.t("m_deals_%d" % (int(q.id) % 2)))
			_fact(box, "clock", Tr.t("m_moves") % maxi(int(float(q.until) - (game as Land).clock), 1))
			return [Market.NAMES[int(q.id) % 2], Tr.t("legend_trader"), Look.ASH]
		"stash":
			_fact(box, "chest", Tr.t("m_stash_sub"), Look.GOAL)
			return [Tr.t("legend_stash"), "", Look.ASH]
		"camp":
			var g := game as Land
			_fact(box, "chest", Tr.t("m_chest") % [g.camp.chest.slots.size(), g.camp.chest.room])
			_fact(box, "guard", Tr.t("m_guards") % g.camping.guards().size())
			return [Tr.t("legend_camp"), Tr.t("m_ours"), Look.FRIEND]
		"ride":
			var kind: String = s.ride.kind
			if float(Ride.KINDS[kind].tank) > 0.0:
				var r: Variant = s.ride.get("node")
				_fact(box, "fuel", Tr.t("m_fuel") % roundi((float(r.fuel) if r is Object and is_instance_valid(r) else float(s.ride.get("fuel", 0.0))) / float(Ride.KINDS[kind].tank) * 100.0))
			return [Tr.t("v_" + kind), Tr.t("m_left_here"), Look.ASH]
		"pack":
			_fact(box, "bag", Tr.t("m_pack_sub"))
			return [Tr.t("legend_pack"), "", Look.ASH]
		"thief":
			_fact(box, "bag", Tr.t("m_thief_sub") % s.who.called, Look.SIGNAL)
			return [s.who.called, Tr.t("legend_thief"), Look.SIGNAL.lightened(0.15)]
		"target":
			var t: String = Front.TARGETS[s.id].thing
			if (game as Land).front.broken.has(s.id):
				return [Tr.t("t_" + t), Tr.t("t_%s_down" % t), Look.FRIEND]
			_fact(box, "star", Tr.t("t_%s_sub" % t))
			_fact(box, "charge", Tr.t("m_needs"))
			return [Tr.t("t_" + t), Tr.t("m_target"), Look.SIGNAL.lightened(0.15)]
		"boss":
			var o := (game as Land).officers
			_fact(box, Officers.ICON[s.id], Tr.t("h_o_" + s.id))
			if int(o.all[s.id].level):
				_fact(box, "bad", Tr.t("o_got_away") % int(o.all[s.id].times), Look.SIGNAL)
			return [o.called(s.id), Tr.t("o_%s_sub" % s.id), Look.SIGNAL.lightened(0.15)]
		"convoy":
			_fact(box, "truck", (game as Land).convoy.words(), Look.SIGNAL)
			return [Tr.t("legend_convoy"), Tr.t("m_enemy"), Look.SIGNAL.lightened(0.15)]
		"past":
			var q: Dictionary = s.past
			var text := Tr.t("m_p_" + q.what)
			_fact(box, "clock", chart.stamp(q.t))
			return [text % Tr.t("z_" + q.z) if text.contains("%s") else text, "", Look.ASH]
		"friend":
			var word := ""
			if s.has("away"):
				var e: Dictionary = s.away.errand
				word = "m_coming" if e.what == "back" else ("m_at_" + e.what if e.get("there", false) else "m_going")
				_fact(box, "men", Tr.t(word))
				if s.away.get("trade", "") != "":
					_fact(box, Men.icon(s.away.trade), Tr.t("trade_" + s.away.trade))
				return [s.away.called, Tr.t("m_friend"), Look.FRIEND]
			var c: Comrade = s.who
			var there := c.hold_at != Vector3.INF and c.hold_at.distance_to(c.global_position) < 2.5
			word = "m_with" if c.hold_at == Vector3.INF else (("m_at_" + (c.errand if c.errand != "" else "wait")) if there else "m_going")
			_fact(box, "men", Tr.t(word))
			if c is Stranger and (c as Stranger).trade != "":
				_fact(box, Men.icon((c as Stranger).trade), Tr.t("trade_" + (c as Stranger).trade))
			_fact(box, "medic", "%d %%" % roundi(clampf(c.hp / c.max_hp, 0.0, 1.0) * 100.0), Look.SIGNAL if c.hp < 40.0 else Look.ASH)
			return [game.called(c), Tr.t("m_friend"), Look.FRIEND]
		"pin":
			if chart.route.size():
				_fact(box, "route", Tr.t("m_route") % int(chart.long()))
			_danger_here(s.at, box)
			return [Tr.t("m_mark"), "", Look.ASH]
		"you":
			_danger_here(s.at, box)
			return [Tr.t("m_you"), "", Look.ASH]
	if not chart.inked(s.at):
		_fact(box, "ask", Tr.t("m_never"))
	_danger_here(s.at, box)
	return [Tr.t("m_spot"), "", Look.ASH]


func _danger_here(at: Vector3, box: Control) -> void:
	if not game is Land:
		return
	for n in 2:
		var d := game.chart.danger(at, n)
		if d:
			_fact(box, "bad", Tr.t("m_heat_%d%d" % [n, d]), Look.SIGNAL if d == 2 else Look.ASH)


## What can be found in a place: thing -> [icon, word]. Read from the houses that stand there.
const FINDS := {"water": "drink", "food": "food", "home": "wear", "medical": "medic", "army": "fire", "garage": "fuel", "wood": "axe"}


func _finds(z: String) -> Array:
	var g := game as Land
	var q: Dictionary = g.ground.zones[z]
	var near := func(x: float, y: float) -> bool: return Vector2(x - q.at[0], y - q.at[1]).length() < float(q.r) + 6.0
	var out := []
	for t: Array in g._wells:
		if not "water" in out and near.call(t[1], t[3]):
			out.append("water")
	for h: Array in g.ground.houses:
		if near.call(h[1], h[3]):
			for l: Array in g.ground.buildings[h[0]].stuff:
				var k: String = Loot.FINDS.get(l[5], "") if l.size() > 5 else ""
				if k != "" and not k in out:
					out.append(k)
	for w: Dictionary in g._woods:
		if not "wood" in out and near.call(w.at.x, w.at.z):
			out.append("wood")
	return out


func _tell_place(z: String, box: Control) -> Array:
	var g := game as Land
	var chart := game.chart
	var kind: String = g.ground.zones[z].kind
	var own: String = g.states[z].own
	if g.war.get("zone", "") == z:
		_fact(box, "bad", Tr.t("m_war") if g.war.on else Tr.t("m_war_in") % [int(maxf(g.war.left, 0.0)) / 60, int(maxf(g.war.left, 0.0)) % 60], Look.SIGNAL)
	if own in ["army", "other"]:
		var men := chart.men_in(z)
		if g._left_in(z) == 0 and g.states[z].dead.size():
			_fact(box, "check", Tr.t("m_cleared"), Look.FRIEND)
		elif men.size():
			_fact(box, "men", Tr.t("m_men_when") % [men[0], chart.stamp(men[1])], Look.SIGNAL)
		else:
			_fact(box, "men", Tr.t("m_no_look"))
	elif own == "free":
		_fact(box, "guard", Tr.t("m_arms") % [g.front.arms(z), Front.ARMS], Look.FRIEND if g.front.arms(z) else Look.ASH)
		if int(g.clock / 24.0) > int(g.states[z].gift):
			_fact(box, "chest", Tr.t("m_gift"), Look.GOAL)
	if Tr.TEXT.has("m_%s_what" % kind):
		_fact(box, kind, Tr.t("m_%s_what" % kind), Look.GOAL)
	if kind == "fort" and g.sites.told:
		_fact(box, "lock", Tr.t("cell_count") % [Sites.CELLS - g.sites.captives(), Sites.CELLS])
	var j: Dictionary = g.front.jobs.get(z, {})
	if j.get("state", "") == "on":
		_fact(box, "job", g.front.words(z), Look.GOAL)
	elif own == "free" and (j.is_empty() or j.state == "open" or int(j.day) < int(g.clock / 24.0)):
		_fact(box, "talk", Tr.t("m_wants"))
	for t: String in Front.TARGETS:
		if Front.TARGETS[t].zone == z and own == "army" and chart.inked(g.front.at(t)) and g.front.works(t):
			_fact(box, "star", Tr.t("t_" + Front.TARGETS[t].thing))
	if chart.inked(chart.middle(z)):
		var here := [0, 0]
		for h: Array in g.ground.houses:
			if Vector2(h[1] - g.ground.zones[z].at[0], h[3] - g.ground.zones[z].at[1]).length() < float(g.ground.zones[z].r) + 6.0:
				var st := g.house_state(h)
				here[1] += 1
				here[0] += 1 if st.done >= st.all else 0
		if here[1]:
			_fact(box, "house", Tr.t("m_h_count") % here)
	var finds := _finds(z)
	if finds.size():
		_gap(box, 6)
		box.add_child(Look.label(Tr.t("m_finds"), Look.SMALL, Look.ASH, "strong", false))
		_gap(box, 2)
		for k: String in finds:
			_fact(box, FINDS[k], Tr.t("m_f_" + k))
	_danger_here(chart.middle(z), box)
	var word := Tr.t("own_" + own) if kind in Land.HELD else ""
	return [chart.name_of(z), word, {"free": Look.FRIEND, "army": Look.SIGNAL.lightened(0.15)}.get(own, Look.ASH)]


# ---------------------------------------------------------------- while the game goes on

func _process(delta: float) -> void:
	if not is_instance_valid(game) or game.hero == null:
		return
	if sign_.get("kind", "") in ["you", "friend", "convoy"]:
		# The ring goes with whoever is walking.
		for s in view.signs:
			if s.kind == sign_.kind and s.get("who") == sign_.get("who") and s.get("away") == sign_.get("away"):
				view.chosen = s
	if not live:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.5
		_tell_hour()
		var now := game.has_method("hunted") and (game as Land).hunted()
		if now and not _danger:
			Sfx.ui("spotted")
			Quality.buzz(120, 1.0)
		_danger = now
		_keys.task.queue_redraw()
	if game.hero.hp < _hp - 1.0 or not game.hero.alive:
		# Hit: the paper is the last thing on his mind.
		main._map_shut()
		return
	_hp = game.hero.hp


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_M]:
		get_viewport().set_input_as_handled()
		main._map_shut()
