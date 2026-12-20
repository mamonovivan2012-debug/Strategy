class_name Building
extends Entity
## Здание: производство, строительство, башни.

var kind := "hall"
var data: Dictionary
var cell0 := Vector2i.ZERO
var size := 3
var built := true
var progress := 1.0
var queue: Array[String] = []
var prod_timer := 0.0
var rally := Vector3.ZERO
var rally_res: ResNode = null
var has_rally := false
var attack_timer := 0.0
var body: Node3D
var sel_ring: MeshInstance3D

func setup(m: Main, k: String, t: int, c0: Vector2i, instant: bool) -> void:
	main = m
	kind = k
	team = t
	data = Data.BUILDINGS[k]
	display_name = data["name"]
	size = data["size"]
	cell0 = c0
	max_hp = float(data["hp"])
	built = instant
	progress = 1.0 if instant else 0.0
	hp = max_hp if instant else max_hp * 0.1
	radius = size * Data.CELL * 0.5
	var cx := (c0.x + size * 0.5) * Data.CELL
	var cz := (c0.y + size * 0.5) * Data.CELL
	position = Vector3(cx, main.world.height_max(c0, size), cz)
	vis_height = 5.0
	_build_visual()
	_apply_progress()

func rect() -> Rect2:
	return Rect2(Vector2(cell0) * Data.CELL, Vector2(size, size) * Data.CELL)

func edge_dist(p: Vector3) -> float:
	var r := rect()
	var cx := clampf(p.x, r.position.x, r.end.x)
	var cz := clampf(p.z, r.position.y, r.end.y)
	return Vector2(p.x - cx, p.z - cz).length()

func _box(sx: float, h: float, sz: float, col: Color, y_base: float, off := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sx, h, sz)
	mi.mesh = bm
	mi.material_override = main.mat_color(col)
	mi.position = off + Vector3(0, y_base + h * 0.5, 0)
	body.add_child(mi)
	return mi

func _build_visual() -> void:
	body = Node3D.new()
	add_child(body)
	var w := size * Data.CELL * 0.92
	var wall: Color = data["color"]
	var tc: Color = Data.TEAM_COLORS[team]
	match kind:
		"hall":
			_box(w, 5.5, w, wall, -1.5)
			var roof := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(w * 1.12, 3.0, w * 1.12)
			roof.mesh = pm
			roof.material_override = main.mat_color(tc.darkened(0.2))
			roof.position.y = 4.0 + 1.5
			body.add_child(roof)
			_box(2.2, 3.0, 0.4, Color(0.2, 0.12, 0.08), 0.0, Vector3(0, 0, w * 0.5))
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					_box(1.2, 6.5, 1.2, wall.darkened(0.2), -1.5, Vector3(sx * w * 0.5, 0, sz * w * 0.5))
		"hut":
			_box(w, 3.0, w, wall, -1.5)
			var roof2 := MeshInstance3D.new()
			var pm2 := PrismMesh.new()
			pm2.size = Vector3(w * 1.2, 2.0, w * 1.2)
			roof2.mesh = pm2
			roof2.material_override = main.mat_color(tc.darkened(0.3))
			roof2.position.y = 1.5 + 1.0
			body.add_child(roof2)
		"barracks":
			_box(w, 4.2, w, wall, -1.5)
			_box(w * 1.08, 0.6, w * 1.08, tc, 2.7)
			for sx in [-1, 1]:
				var spike := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.5
				cm.height = 2.4
				spike.mesh = cm
				spike.material_override = main.mat_color(Color(0.75, 0.75, 0.78), 0.4)
				spike.position = Vector3(sx * w * 0.35, 4.2, 0)
				body.add_child(spike)
			_box(2.0, 2.4, 0.4, Color(0.15, 0.08, 0.06), 0.0, Vector3(0, 0, w * 0.5))
		"den":
			var cyl := MeshInstance3D.new()
			var cm2 := CylinderMesh.new()
			cm2.top_radius = w * 0.42
			cm2.bottom_radius = w * 0.5
			cm2.height = 6.5
			cyl.mesh = cm2
			cyl.material_override = main.mat_color(wall)
			cyl.position.y = -1.5 + 3.25
			body.add_child(cyl)
			var cone := MeshInstance3D.new()
			var cn := CylinderMesh.new()
			cn.top_radius = 0.0
			cn.bottom_radius = w * 0.55
			cn.height = 3.5
			cone.mesh = cn
			cone.material_override = main.mat_color(tc.darkened(0.2))
			cone.position.y = 5.0 + 1.75
			body.add_child(cone)
			_box(2.4, 3.0, 0.6, Color(0.05, 0.05, 0.06), 0.0, Vector3(0, 0, w * 0.46))
		"tower":
			var tw := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 1.1
			tm.bottom_radius = 1.4
			tm.height = 8.5
			tw.mesh = tm
			tw.material_override = main.mat_color(wall)
			tw.position.y = -1.5 + 4.25
			body.add_child(tw)
			var top := MeshInstance3D.new()
			var tm2 := CylinderMesh.new()
			tm2.top_radius = 1.7
			tm2.bottom_radius = 1.7
			tm2.height = 1.0
			top.mesh = tm2
			top.material_override = main.mat_color(wall.darkened(0.2))
			top.position.y = 7.5
			body.add_child(top)
			var cap := MeshInstance3D.new()
			var cm3 := CylinderMesh.new()
			cm3.top_radius = 0.0
			cm3.bottom_radius = 1.9
			cm3.height = 2.2
			cap.mesh = cm3
			cap.material_override = main.mat_color(tc.darkened(0.15))
			cap.position.y = 9.1
			body.add_child(cap)
	# знамя команды
	var pole := _box(0.15, 3.0, 0.15, Color(0.3, 0.2, 0.1), 0.0, Vector3(-w * 0.5 - 0.2, 0, w * 0.5 + 0.2))
	var flag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(1.2, 0.8, 0.08)
	flag.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = tc
	fmat.emission_enabled = true
	fmat.emission = tc
	fmat.emission_energy_multiplier = 0.5
	flag.material_override = fmat
	flag.position = Vector3(0.65, 1.0, 0)
	pole.add_child(flag)
	# кольцо выбора
	sel_ring = MeshInstance3D.new()
	sel_ring.mesh = main.ring_mesh
	sel_ring.material_override = main.sel_mat
	sel_ring.scale = Vector3(radius * 1.25, 1, radius * 1.25)
	sel_ring.position.y = 0.3 - 0.0
	sel_ring.visible = false
	sel_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sel_ring)

func _apply_progress() -> void:
	body.scale = Vector3(1, 0.25 + 0.75 * progress, 1)
	body.position.y = 0.0

func set_selected(v: bool) -> void:
	selected = v
	if sel_ring:
		sel_ring.visible = v

func tick(dt: float) -> void:
	if not built:
		progress += dt / float(data["build"])
		hp = minf(max_hp, hp + max_hp * 0.9 * dt / float(data["build"]))
		if progress >= 1.0:
			progress = 1.0
			built = true
			if team == 0:
				main.hud.msg("%s построена" % display_name)
		_apply_progress()
		return
	if not queue.is_empty():
		prod_timer += dt
		var uk: String = queue[0]
		if prod_timer >= float(Data.UNITS[uk]["time"]):
			prod_timer = 0.0
			queue.pop_front()
			_spawn(uk)
	if kind == "tower":
		attack_timer -= dt
		if attack_timer <= 0.0:
			var e := main.find_enemy_unit(position, float(data["range"]), team)
			if e:
				attack_timer = float(data["cd"])
				main.fx_projectile(position + Vector3(0, 8.5, 0), e.position + Vector3(0, 1.5, 0), Data.TEAM_COLORS[team])
				e.take_damage(float(data["dmg"]), self)

func _spawn(uk: String) -> void:
	var from := main.world.cell_of(position)
	var below := Vector2i(cell0.x + size / 2, cell0.y + size)
	var cell := main.world.nearest_free(below, from, 8)
	if cell.x < 0:
		return
	var u := main.spawn_unit(uk, team, main.world.cell_center(cell))
	if team == 1:
		main.ai.on_spawn(u)
	elif has_rally:
		if main.is_alive(rally_res) and uk == "goblin":
			u.cmd_gather(rally_res)
		elif uk == "goblin":
			u.cmd_move(rally)
		else:
			u.cmd_attack_move(rally)
	elif uk == "goblin":
		var r := main.find_resource(u.position, "gold", 60.0)
		if r:
			u.cmd_gather(r)

func take_damage(amount: float, attacker: Entity) -> void:
	if not alive:
		return
	hp -= amount
	if team == 0:
		main.alert_attacked(position)
	if hp <= 0.0:
		main.destroy_building(self)

func info_text() -> String:
	var t := "%s\nЗдоровье: %d / %d" % [display_name, int(hp), int(max_hp)]
	if not built:
		t += "\nСтроится: %d%%" % int(progress * 100.0)
	elif kind == "tower":
		t += "\nУрон: %d   Дальность: %d" % [int(data["dmg"]), int(data["range"])]
	elif not queue.is_empty():
		var names: Array[String] = []
		for q in queue:
			names.append(Data.UNITS[q]["name"])
		var cur: String = queue[0]
		t += "\nОчередь: %s\nГотовность: %d%%" % [", ".join(names), int(prod_timer / float(Data.UNITS[cur]["time"]) * 100.0)]
	if kind == "hall" and team == 0:
		t += "\nУлучшения: оружие %d/3, броня %d/3" % [main.upg_dmg[0], main.upg_hp[0]]
	return t
