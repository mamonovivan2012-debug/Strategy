class_name Unit
extends Entity
## Боевой/рабочий юнит со спрайтом-билбордом из текстуры монстра.

enum S { IDLE, MOVE, ATTACK, ATTACK_MOVE, GATHER_GO, GATHER, RETURN }

var kind := "goblin"
var data: Dictionary
var state := S.IDLE
var path: Array[Vector3] = []
var target: Entity = null
var res_target: ResNode = null
var last_res_kind := "gold"
var carry_kind := ""
var carry_amt := 0
var gather_timer := 0.0
var attack_timer := 0.0
var repath_timer := 0.0
var scan_timer := 0.0
var cooldown_idle := 0.0
var fail_count := 0
var speed := 5.0
var amove := false
var amove_dest := Vector3.ZERO
var moving := false
var bob := 0.0
var punch := 0.0
var flash := 0.0
var face := Vector2(0, 1)
var sprite: Sprite3D
var sel_ring: MeshInstance3D

func setup(m: Main, k: String, t: int, pos: Vector3) -> void:
	main = m
	kind = k
	team = t
	data = Data.UNITS[k]
	display_name = data["name"]
	max_hp = float(data["hp"]) * (1.0 + 0.2 * main.upg_hp[team])
	hp = max_hp
	speed = data["speed"]
	radius = data["radius"]
	vis_height = data["height"]
	position = pos
	scan_timer = randf() * 0.5
	_build_visual()

func _build_visual() -> void:
	var tex: Texture2D = load(data["tex"])
	sprite = Sprite3D.new()
	sprite.texture = tex
	sprite.pixel_size = vis_height / float(tex.get_height())
	sprite.offset = Vector2(0, tex.get_height() * 0.5)
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if team == 1:
		sprite.modulate = Color(1.0, 0.8, 0.8)
	add_child(sprite)
	var shadow := MeshInstance3D.new()
	shadow.mesh = main.shadow_mesh
	shadow.material_override = main.shadow_mat
	shadow.scale = Vector3(radius * 1.5, 1, radius * 1.5)
	shadow.position.y = 0.04
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	var ring := MeshInstance3D.new()
	ring.mesh = main.ring_mesh
	ring.material_override = main.team_mat[team]
	ring.scale = Vector3(radius * 1.2, 1, radius * 1.2)
	ring.position.y = 0.08
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	sel_ring = MeshInstance3D.new()
	sel_ring.mesh = main.ring_mesh
	sel_ring.material_override = main.sel_mat
	sel_ring.scale = Vector3(radius * 1.7, 1, radius * 1.7)
	sel_ring.position.y = 0.12
	sel_ring.visible = false
	sel_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sel_ring)

func set_selected(v: bool) -> void:
	selected = v
	if sel_ring:
		sel_ring.visible = v

func damage_value() -> float:
	return float(data["dmg"]) * (1.0 + 0.2 * main.upg_dmg[team])

func is_soldier() -> bool:
	return kind != "goblin"

# ---------------- команды ----------------

func cmd_stop() -> void:
	state = S.IDLE
	path.clear()
	target = null
	amove = false

func cmd_move(p: Vector3) -> void:
	target = null
	res_target = null
	amove = false
	state = S.MOVE
	_set_path_to(p)

func cmd_attack_move(p: Vector3) -> void:
	target = null
	res_target = null
	amove = true
	amove_dest = p
	state = S.ATTACK_MOVE
	_set_path_to(p)

func cmd_attack(t: Entity) -> void:
	target = t
	res_target = null
	amove = false
	state = S.ATTACK
	fail_count = 0
	_set_path_to(t.position)
	repath_timer = 0.6

func cmd_gather(r: ResNode) -> void:
	if kind != "goblin":
		cmd_move(r.position)
		return
	target = null
	res_target = r
	last_res_kind = r.kind
	amove = false
	state = S.GATHER_GO
	_set_path_to(r.position)

func cmd_return() -> void:
	if carry_amt <= 0:
		return
	target = null
	state = S.RETURN
	var h := main.nearest_building(team, "hall", position)
	if h:
		_set_path_to(h.position)

func _set_path_to(p: Vector3) -> void:
	path = main.world.find_path(position, p)

# ---------------- обновление ----------------

func tick(dt: float) -> void:
	attack_timer = maxf(0.0, attack_timer - dt)
	cooldown_idle = maxf(0.0, cooldown_idle - dt)
	moving = false
	match state:
		S.IDLE:
			_tick_idle(dt)
		S.MOVE:
			if _follow_path(dt):
				state = S.IDLE
		S.ATTACK_MOVE:
			_tick_attack_move(dt)
		S.ATTACK:
			_tick_attack(dt)
		S.GATHER_GO:
			_tick_gather_go(dt)
		S.GATHER:
			_tick_gather(dt)
		S.RETURN:
			_tick_return(dt)
	_separate(dt)
	_update_visual(dt)

func _scan(range_m: float, dt: float) -> Entity:
	scan_timer -= dt
	if scan_timer > 0.0:
		return null
	scan_timer = 0.45
	return main.find_enemy(position, range_m, team)

func _tick_idle(dt: float) -> void:
	if kind == "goblin" or cooldown_idle > 0.0:
		return
	var e := _scan(12.0, dt)
	if e:
		cmd_attack(e)

func _tick_attack_move(dt: float) -> void:
	var e := _scan(12.0 if kind != "goblin" else 5.0, dt)
	if e:
		var keep := amove_dest
		cmd_attack(e)
		amove = true
		amove_dest = keep
		return
	if _follow_path(dt):
		state = S.IDLE
		amove = false

func _tick_attack(dt: float) -> void:
	if not main.is_alive(target):
		target = null
		path.clear()
		if amove:
			state = S.ATTACK_MOVE
			_set_path_to(amove_dest)
		else:
			state = S.IDLE
		return
	var rng: float = data["range"]
	var d := target.edge_dist(position)
	# если цель — здание, а рядом есть вражеский юнит, переключаемся на него
	if target is Building:
		scan_timer -= dt
		if scan_timer <= 0.0:
			scan_timer = 0.5
			var near := main.find_enemy_unit(position, 8.0, team)
			if near:
				target = near
				path.clear()
				return
	if d > rng:
		repath_timer -= dt
		if path.is_empty() or repath_timer <= 0.0:
			repath_timer = 0.7
			_set_path_to(target.position)
			if path.is_empty():
				fail_count += 1
				if fail_count >= 3:
					target = null
					state = S.IDLE
					cooldown_idle = 4.0
					amove = false
				return
		_follow_path(dt)
	else:
		path.clear()
		fail_count = 0
		face = Vector2(target.position.x - position.x, target.position.z - position.z).normalized()
		if attack_timer <= 0.0:
			attack_timer = float(data["cd"])
			punch = 0.18
			target.take_damage(damage_value(), self)

func _tick_gather_go(dt: float) -> void:
	if not main.is_alive(res_target):
		res_target = main.find_resource(position, last_res_kind, 80.0)
		if res_target == null:
			state = S.IDLE
			return
		_set_path_to(res_target.position)
	if res_target.edge_dist(position) <= 3.0:
		state = S.GATHER
		gather_timer = 0.0
		path.clear()
		return
	repath_timer -= dt
	if path.is_empty() and repath_timer <= 0.0:
		repath_timer = 1.0
		_set_path_to(res_target.position)
		if path.is_empty():
			state = S.IDLE
			return
	_follow_path(dt)

func _tick_gather(dt: float) -> void:
	if not main.is_alive(res_target):
		if carry_amt > 0:
			cmd_return()
		else:
			state = S.GATHER_GO
		return
	var cap := 20 if res_target.kind == "gold" else 12
	if carry_kind != "" and carry_kind != res_target.kind and carry_amt > 0:
		cmd_return()
		return
	face = Vector2(res_target.position.x - position.x, res_target.position.z - position.z).normalized()
	gather_timer += dt
	bob += dt * 12.0
	if gather_timer >= 1.0:
		gather_timer = 0.0
		var per := 5 if res_target.kind == "gold" else 3
		carry_kind = res_target.kind
		carry_amt += res_target.harvest(per)
		punch = 0.12
		if carry_amt >= cap or not main.is_alive(res_target):
			cmd_return()

func _tick_return(dt: float) -> void:
	var h := main.nearest_building(team, "hall", position)
	if h == null:
		state = S.IDLE
		return
	if h.edge_dist(position) <= 2.2:
		if carry_kind == "gold":
			main.add_resources(team, carry_amt, 0)
		else:
			main.add_resources(team, 0, carry_amt)
		carry_amt = 0
		var ck := carry_kind
		carry_kind = ""
		if main.is_alive(res_target):
			state = S.GATHER_GO
			_set_path_to(res_target.position)
		else:
			res_target = main.find_resource(position, ck, 80.0)
			if res_target:
				state = S.GATHER_GO
				_set_path_to(res_target.position)
			else:
				state = S.IDLE
		return
	repath_timer -= dt
	if path.is_empty() and repath_timer <= 0.0:
		repath_timer = 1.0
		_set_path_to(h.position)
	_follow_path(dt)

func _follow_path(dt: float) -> bool:
	if path.is_empty():
		return true
	var wp := path[0]
	var to := Vector2(wp.x - position.x, wp.z - position.z)
	var step := speed * dt
	if to.length() <= step:
		position.x = wp.x
		position.z = wp.z
		path.remove_at(0)
	else:
		var d := to.normalized()
		position.x += d.x * step
		position.z += d.y * step
		face = d
	moving = true
	return path.is_empty()

func _separate(dt: float) -> void:
	var push := Vector2.ZERO
	for o in main.units_near(position, radius + 2.0):
		if o == self:
			continue
		var d := Vector2(position.x - o.position.x, position.z - o.position.z)
		var l := d.length()
		var min_d := radius + o.radius
		if l < min_d:
			if l < 0.001:
				d = Vector2(randf() - 0.5, randf() - 0.5)
				l = d.length() + 0.001
			var w := 0.5 if (o.state == S.IDLE and state != S.IDLE) else 1.0
			push += d / l * (min_d - l) * w
	if push != Vector2.ZERO:
		var np := position + Vector3(push.x, 0, push.y) * minf(1.0, dt * 8.0)
		if main.world.is_walkable_at(np):
			position.x = np.x
			position.z = np.z

func _update_visual(dt: float) -> void:
	position.y = main.world.height_at(position.x, position.z)
	if moving:
		bob += dt * 11.0
		sprite.position.y = absf(sin(bob)) * 0.22
	elif state != S.GATHER:
		sprite.position.y = lerpf(sprite.position.y, 0.0, minf(1.0, dt * 10.0))
	else:
		sprite.position.y = absf(sin(bob)) * 0.15
	if absf(face.x) + absf(face.y) > 0.01:
		var right := main.cam.global_transform.basis.x
		var s := Vector3(face.x, 0, face.y).dot(right)
		if absf(s) > 0.25:
			sprite.flip_h = s < 0.0
	if punch > 0.0:
		punch = maxf(0.0, punch - dt)
		var k := 1.0 + sin(punch / 0.18 * PI) * 0.18
		sprite.scale = Vector3(k, k, k)
	else:
		sprite.scale = Vector3.ONE
	if flash > 0.0:
		flash = maxf(0.0, flash - dt)
		sprite.modulate = Color(2.0, 1.6, 1.6)
	else:
		sprite.modulate = Color(1.0, 0.8, 0.8) if team == 1 else Color.WHITE

func take_damage(amount: float, attacker: Entity) -> void:
	if not alive:
		return
	hp -= amount
	flash = 0.08
	if team == 0:
		main.alert_attacked(position)
	if hp <= 0.0:
		main.kill_unit(self, attacker)
		return
	if state == S.IDLE and is_soldier() and attacker != null and main.is_alive(attacker):
		cmd_attack(attacker)

func info_text() -> String:
	var t := "%s\nЗдоровье: %d / %d\nУрон: %d   Скорость: %.1f" % [display_name, int(hp), int(max_hp), int(damage_value()), speed]
	if kind == "goblin" and carry_amt > 0:
		t += "\nНесёт: %d %s" % [carry_amt, "золота" if carry_kind == "gold" else "дерева"]
	return t
