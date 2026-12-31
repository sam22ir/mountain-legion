class_name Bullets
extends Node3D
## Rounds in the air. Each one really flies, so a wall, a rock or a crouch can save you.

const SPEED := 190.0
const REACH := 75.0

var game: Game
var _live: Array[Dictionary] = []
var _mesh: BoxMesh
var _pool: Array[MeshInstance3D] = []


func _ready() -> void:
	_mesh = BoxMesh.new()
	_mesh.size = Vector3(0.028, 0.028, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(3.2, 2.2, 1.1, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true
	_mesh.material = m
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func fire(by: Person, from: Vector3, dir: Vector3, damage: float) -> void:
	var t: MeshInstance3D = _pool.pop_back() if _pool.size() else null
	if t == null:
		t = MeshInstance3D.new()
		t.mesh = _mesh
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(t)
	t.visible = false
	_live.append({"by": by, "p": from, "d": dir, "dmg": damage, "short": by.gun in ["smg", "pistol", "silent"], "hush": by.gun == "silent", "gone": 0.0, "t": t, "near": {}})


## Draws one round for a moment, so the phone knows how before the first real one.
func show_one(at: Vector3) -> void:
	var t := MeshInstance3D.new()
	t.mesh = _mesh
	add_child(t)
	t.global_position = at
	get_tree().create_timer(0.3).timeout.connect(t.queue_free)


func _physics_process(delta: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var b := _live[i]
		var a: Vector3 = b.p
		var step := SPEED * delta
		var e: Vector3 = a + b.d * step
		var hit := game.ray(a, e, 1)
		if hit:
			e = hit.position
		var victim: Person = null
		var at := e
		var best := a.distance_to(e)
		for p in game.people:
			if not p.alive or p.side == b.by.side or not p.is_in_group("shootable"):
				continue
			var foot := p.global_position + Vector3(0, 0.15, 0)
			var top := p.global_position + Vector3(0, p.tall(), 0)
			var c := Geometry3D.get_closest_points_between_segments(a, e, foot, top)
			var gap := c[0].distance_to(c[1])
			if gap < 0.30 and not (p is Hero and (p as Hero).slip > 0.0):
				var d := a.distance_to(c[0])
				if d < best:
					best = d
					victim = p
					at = c[0]
			elif gap < 2.0 and not b.near.has(p):
				b.near[p] = true
				p.call("near_miss", b.by)
		if victim:
			_finish(i)
			game.fx.blood(at, b.d)
			Sfx.at("flesh", at, -3.0)
			# A round in the head ends it.
			var head: bool = at.y > victim.global_position.y + victim.tall() - 0.2
			# Pistol rounds lose their strength on the way.
			var tired := 0.55 if b.short and b.gone > 16.0 else 1.0
			# The quiet pistol is made for a man who does not know: near him one round is enough.
			var sure := 2.4 if b.hush and b.gone < 20.0 and victim is Soldier and victim.mood != Soldier.Mood.FIGHT else 1.0
			victim.take_hit(b.dmg * tired * sure * (1.6 if head else 1.0), a, b.by)
			if b.by == game.hero:
				game.hud.strike(victim, at, head)
			continue
		if hit:
			_finish(i)
			var stone: bool = not String(hit.collider.name).begins_with("Ground")
			game.fx.impact(hit.position, hit.normal, stone)
			Sfx.at("stone" if stone else "dirt", hit.position, -8.0)
			game.noise(hit.position, 6.0, b.by, false)
			continue
		b.p = e
		b.gone += step
		if b.gone > REACH:
			_finish(i)
			continue
		var t: MeshInstance3D = b.t
		var long := minf(2.6, b.gone)
		t.visible = b.gone > 2.5
		t.look_at_from_position(e - b.d * long * 0.5, e + b.d, Vector3.UP if absf(b.d.y) < 0.98 else Vector3.RIGHT)
		t.scale = Vector3(1, 1, long)


func _finish(i: int) -> void:
	var t: MeshInstance3D = _live[i].t
	t.visible = false
	_pool.append(t)
	_live.remove_at(i)
