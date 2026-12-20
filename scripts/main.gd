class_name Main
extends Node3D
## Главный скрипт: создаёт мир, ресурсы, камеру, ввод и игровой цикл.

const HASH := 6.0

var world: World
var game_root: Node3D
var cam: Camera3D
var rig: CameraRig
var hud: Hud
var ai: EnemyAI
var rng := RandomNumberGenerator.new()

var units: Array[Unit] = []
var buildings: Array[Building] = []
var resources: Array[ResNode] = []     # деревья
var gold_mines: Array[ResNode] = []
var selected: Array[Entity] = []
var groups := {}
var base_pos: Array[Vector3] = []

var gold := [400, 250]
var wood := [200, 150]
var upg_dmg := [0, 0]
var upg_hp := [0, 0]

var game_time := 0.0
var speed_mul := 1.0
var paused := false
var pause_menu := false
var in_game := false
var game_over := false
var seed_value := 0
var kills := 0
var losses := 0
var last_alert := -100.0
var victory_timer := 1.0

var build_kind := ""
var ghost: MeshInstance3D
var ghost_mat: StandardMaterial3D
var amove_mode := false
var dragging := false
var drag_start := Vector2.ZERO
var drag_now := Vector2.ZERO
var last_group_key := 0
var last_group_time := 0.0

var unit_hash := {}
var mat_cache := {}
var shadow_mesh: CylinderMesh
var shadow_mat: StandardMaterial3D
var ring_mesh: TorusMesh
var team_mat: Array[StandardMaterial3D] = []
var sel_mat: StandardMaterial3D
var trunk_mmi: MultiMeshInstance3D
var leaf_mmi: MultiMeshInstance3D

# ============================================================
# Инициализация
# ============================================================

func _ready() -> void:
	randomize()
	_make_shared()
	_setup_environment()
	rig = CameraRig.new()
	rig.main = self
	add_child(rig)
	cam = rig.cam
	hud = Hud.new()
	hud.main = self
	add_child(hud)

func _make_shared() -> void:
	shadow_mesh = CylinderMesh.new()
	shadow_mesh.top_radius = 1.0
	shadow_mesh.bottom_radius = 1.0
	shadow_mesh.height = 0.02
	shadow_mesh.radial_segments = 16
	shadow_mesh.rings = 1
	shadow_mat = mat_unlit(Color(0, 0, 0, 0.35))
	ring_mesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.88
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 4
	team_mat = [mat_unlit(Data.TEAM_COLORS[0]), mat_unlit(Data.TEAM_COLORS[1])]
	sel_mat = mat_unlit(Color(0.3, 1.0, 0.3))
	ghost_mat = mat_unlit(Color(0.2, 1.0, 0.2, 0.45))

func mat_color(c: Color, rough := 0.9) -> StandardMaterial3D:
	var key := c.to_html() + str(rough)
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	mat_cache[key] = m
	return m

func mat_unlit(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.3, 0.5, 0.85)
	psm.sky_horizon_color = Color(0.72, 0.82, 0.92)
	psm.ground_horizon_color = Color(0.72, 0.82, 0.92)
	psm.ground_bottom_color = Color(0.3, 0.35, 0.4)
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.82, 0.92)
	env.fog_density = 0.0012
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)

# ============================================================
# Запуск / очистка игры
# ============================================================

func _clear_game() -> void:
	if game_root:
		game_root.queue_free()
	game_root = Node3D.new()
	add_child(game_root)
	world = World.new()
	game_root.add_child(world)
	units.clear()
	buildings.clear()
	resources.clear()
	gold_mines.clear()
	selected.clear()
	groups.clear()
	base_pos.clear()
	unit_hash.clear()
	build_kind = ""
	ghost = null
	amove_mode = false
	dragging = false
	trunk_mmi = null
	leaf_mmi = null

func start_game(seed_v: int, diff: float) -> void:
	seed_v = seed_v & 0x7fffffff
	await get_tree().process_frame
	await get_tree().process_frame
	var ok := false
	for attempt in range(10):
		_clear_game()
		ok = _build_map(seed_v + attempt * 7919)
		if ok:
			break
	gold = [400, 250]
	wood = [200, 150]
	upg_dmg = [0, 0]
	upg_hp = [0, 0]
	game_time = 0.0
	speed_mul = 1.0
	paused = false
	pause_menu = false
	game_over = false
	kills = 0
	losses = 0
	last_alert = -100.0
	ai = EnemyAI.new()
	ai.setup(self, diff)
	_spawn_start_units()
	rig.target = base_pos[0]
	rig.dist = 60.0
	rig.dist_goal = 60.0
	rig.enabled = true
	in_game = true
	hud.set_game_ui(true)
	hud.last_sig = "x"
	hud.msg("Мир #%d. Выберите гоблинов (ЛКМ), ПКМ по шахте — добыча. K — казармы, V — обучение." % seed_value, 9.0)

func to_menu() -> void:
	in_game = false
	rig.enabled = false
	paused = false
	pause_menu = false
	build_kind = ""
	ghost = null
	dragging = false
	amove_mode = false
	if game_root:
		game_root.queue_free()
		game_root = null
	world = null
	units.clear()
	buildings.clear()
	resources.clear()
	gold_mines.clear()
	selected.clear()
	hud.loading_label.text = ""
	hud.set_game_ui(false)

func _spawn_start_units() -> void:
	var hall := nearest_building(0, "hall", base_pos[0])
	var below := Vector2i(hall.cell0.x + 2, hall.cell0.y + hall.size)
	var r := find_resource(base_pos[0], "gold", 80.0)
	for i in range(5):
		var c := world.nearest_free(below + Vector2i(i - 2, 0), world.cell_of(base_pos[0]), 8)
		var u := spawn_unit("goblin", 0, world.cell_center(c))
		if r:
			u.cmd_gather(r)

func _build_map(sd: int) -> bool:
	seed_value = sd
	rng.seed = sd
	world.generate(sd)
	base_pos = [
		Vector3(world.base_centers[0].x, 0, world.base_centers[0].y),
		Vector3(world.base_centers[1].x, 0, world.base_centers[1].y),
	]
	_place_resources()
	var size: int = Data.BUILDINGS["hall"]["size"]
	for t in range(2):
		place_building("hall", t, cell0_for(base_pos[t], size), true)
		base_pos[t].y = world.height_at(base_pos[t].x, base_pos[t].z)
	var path := world.find_path(base_pos[0] + Vector3(0, 0, 8), base_pos[1] + Vector3(0, 0, -8))
	return not path.is_empty()

# ============================================================
# Ресурсы и декорации мира
# ============================================================

func _try_gold(p: Vector3, amt: int) -> bool:
	var c := world.cell_of(p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if not world.is_free(c + Vector2i(dx, dz)):
				return false
	if world.height_range(c - Vector2i(1, 1), 3) > 1.5:
		return false
	var r := ResNode.new()
	var pos := world.cell_center(c)
	r.setup(self, "gold", amt, pos)
	game_root.add_child(r)
	gold_mines.append(r)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			world.set_solid(c + Vector2i(dx, dz), true)
	return true

func _place_resources() -> void:
	var center := Vector3(Data.MAP_W * 0.5, 0, Data.MAP_W * 0.5)
	for t in range(2):
		var toward := (center - base_pos[t]).normalized()
		var base_ang := atan2(toward.z, toward.x)
		var placed := 0
		var tries := 0
		while placed < 3 and tries < 60:
			tries += 1
			var ang := base_ang + (placed - 1) * 1.1 + rng.randf_range(-0.25, 0.25)
			var d := rng.randf_range(16.0, 20.0)
			if _try_gold(base_pos[t] + Vector3(cos(ang), 0, sin(ang)) * d, 3500):
				placed += 1
	var placed_n := 0
	var attempts := 0
	while placed_n < 12 and attempts < 500:
		attempts += 1
		var p := Vector3(rng.randf_range(30.0, Data.MAP_W - 30.0), 0, rng.randf_range(30.0, Data.MAP_W - 30.0))
		if p.distance_to(base_pos[0]) < 75.0 or p.distance_to(base_pos[1]) < 75.0:
			continue
		var far := true
		for m in gold_mines:
			if m.position.distance_to(p) < 45.0:
				far = false
				break
		if far and _try_gold(p, 3000):
			placed_n += 1
	# деревья
	var tree_list: Array[Vector3] = []
	for t in range(2):
		for g in range(2):
			var gc := base_pos[t] + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * rng.randf_range(30.0, 40.0)
			for k in range(60):
				var q := gc + Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 9))
				_try_tree(q, tree_list, 12.0)
	attempts = 0
	while tree_list.size() < 2200 and attempts < 16000:
		attempts += 1
		var p2 := Vector3(rng.randf_range(4.0, Data.MAP_W - 4.0), 0, rng.randf_range(4.0, Data.MAP_W - 4.0))
		var dn := world.tree_noise.get_noise_2d(p2.x, p2.z) * 0.5 + 0.5
		if rng.randf() > dn * dn * 0.7:
			continue
		_try_tree(p2, tree_list, 15.0)
	_build_forest(tree_list)
	_build_rocks()

func _try_tree(p: Vector3, list: Array[Vector3], base_clear: float) -> bool:
	if p.x < 4.0 or p.z < 4.0 or p.x > Data.MAP_W - 4.0 or p.z > Data.MAP_W - 4.0:
		return false
	var c := world.cell_of(p)
	if not world.is_free(c):
		return false
	var h := world.height_at(p.x, p.z)
	if h < Data.WATER_LEVEL + 0.8 or h > 12.0:
		return false
	for bp in base_pos:
		if Vector2(p.x - bp.x, p.z - bp.z).length() < base_clear:
			return false
	world.set_solid(c, true)
	list.append(Vector3(p.x, h, p.z))
	return true

func _make_mm(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mmi.material_override = mat
	game_root.add_child(mmi)
	return mmi

func _build_forest(list: Array[Vector3]) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.34
	trunk.height = 1.8
	trunk.radial_segments = 6
	trunk.rings = 1
	var leaf := CylinderMesh.new()
	leaf.top_radius = 0.0
	leaf.bottom_radius = 1.5
	leaf.height = 4.2
	leaf.radial_segments = 7
	leaf.rings = 1
	trunk_mmi = _make_mm(trunk, list.size())
	leaf_mmi = _make_mm(leaf, list.size())
	for i in range(list.size()):
		var p := list[i]
		var s := rng.randf_range(0.8, 1.5)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
		trunk_mmi.multimesh.set_instance_transform(i, Transform3D(b, p + Vector3(0, 0.7 * s, 0)))
		leaf_mmi.multimesh.set_instance_transform(i, Transform3D(b, p + Vector3(0, 3.5 * s, 0)))
		trunk_mmi.multimesh.set_instance_color(i, Color(0.32, 0.22, 0.12))
		var v := rng.randf_range(-0.06, 0.08)
		var lc := Color(0.14 + v * 0.5, 0.36 + v, 0.13)
		if p.y > 10.0:
			lc = lc.lerp(Color(0.85, 0.9, 0.95), 0.5)
		leaf_mmi.multimesh.set_instance_color(i, lc)
		var r := ResNode.new()
		r.setup(self, "tree", 40, p)
		r.mm_index = i
		game_root.add_child(r)
		resources.append(r)

func _build_rocks() -> void:
	var list: Array[Vector3] = []
	var tries := 0
	while list.size() < 260 and tries < 3000:
		tries += 1
		var p := Vector3(rng.randf_range(6.0, Data.MAP_W - 6.0), 0, rng.randf_range(6.0, Data.MAP_W - 6.0))
		var c := world.cell_of(p)
		if not world.is_free(c):
			continue
		var h := world.height_at(p.x, p.z)
		if h < Data.WATER_LEVEL + 0.5:
			continue
		var near := false
		for bp in base_pos:
			if Vector2(p.x - bp.x, p.z - bp.z).length() < 14.0:
				near = true
		if near:
			continue
		world.set_solid(c, true)
		list.append(Vector3(p.x, h, p.z))
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 7
	sm.rings = 4
	var mmi := _make_mm(sm, list.size())
	for i in range(list.size()):
		var s := rng.randf_range(0.9, 1.7)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.2, s * 0.75, s))
		mmi.multimesh.set_instance_transform(i, Transform3D(b, list[i] + Vector3(0, s * 0.2, 0)))
		var g := rng.randf_range(0.38, 0.55)
		mmi.multimesh.set_instance_color(i, Color(g, g * 0.97, g * 0.92))

func deplete(r: ResNode) -> void:
	r.alive = false
	selected.erase(r)
	if r.kind == "tree":
		resources.erase(r)
		var z := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), r.position)
		trunk_mmi.multimesh.set_instance_transform(r.mm_index, z)
		leaf_mmi.multimesh.set_instance_transform(r.mm_index, z)
		world.set_solid(world.cell_of(r.position), false)
	else:
		gold_mines.erase(r)
		var c := world.cell_of(r.position)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				world.set_solid(c + Vector2i(dx, dz), false)
	r.queue_free()

# ============================================================
# Сущности
# ============================================================

func is_alive(e) -> bool:
	return e != null and is_instance_valid(e) and e.alive

func spawn_unit(kind: String, team: int, pos: Vector3) -> Unit:
	var u := Unit.new()
	u.setup(self, kind, team, pos)
	game_root.add_child(u)
	units.append(u)
	return u

func cell0_for(p: Vector3, size: int) -> Vector2i:
	return Vector2i(int(floorf(p.x / Data.CELL - size * 0.5 + 0.5)), int(floorf(p.z / Data.CELL - size * 0.5 + 0.5)))

func place_building(kind: String, team: int, cell0: Vector2i, instant: bool) -> Building:
	var b := Building.new()
	b.setup(self, kind, team, cell0, instant)
	game_root.add_child(b)
	buildings.append(b)
	for x in range(b.size):
		for z in range(b.size):
			world.set_solid(cell0 + Vector2i(x, z), true)
	return b

func can_build(kind: String, cell0: Vector2i, team: int) -> String:
	var info: Dictionary = Data.BUILDINGS[kind]
	var size: int = info["size"]
	for x in range(size):
		for z in range(size):
			if not world.is_free(cell0 + Vector2i(x, z)):
				return "Здесь нельзя строить"
	if world.height_range(cell0, size) > 2.6:
		return "Слишком крутой склон"
	var req: String = info["req"]
	if req != "" and not has_building(team, req, true):
		return "Сначала постройте: %s" % Data.BUILDINGS[req]["name"]
	var ctr := Vector3((cell0.x + size * 0.5) * Data.CELL, 0, (cell0.y + size * 0.5) * Data.CELL)
	if kind == "hall":
		var near_mine := false
		for m in gold_mines:
			if Vector2(m.position.x - ctr.x, m.position.z - ctr.z).length() < 30.0:
				near_mine = true
		if not near_mine:
			return "Ратуша строится рядом с золотой шахтой"
		return ""
	var near := false
	for b in buildings:
		if b.team == team and b.alive and Vector2(b.position.x - ctr.x, b.position.z - ctr.z).length() < 55.0:
			near = true
			break
	if not near:
		return "Слишком далеко от ваших построек"
	return ""

func has_building(team: int, kind: String, only_built: bool) -> bool:
	for b in buildings:
		if b.team == team and b.alive and b.kind == kind and (b.built or not only_built):
			return true
	return false

func destroy_building(b: Building) -> void:
	if not b.alive:
		return
	b.alive = false
	buildings.erase(b)
	selected.erase(b)
	for x in range(b.size):
		for z in range(b.size):
			world.set_solid(b.cell0 + Vector2i(x, z), false)
	if b.team == 0:
		hud.msg("%s уничтожена!" % b.display_name, 3.0)
	var tw := b.create_tween()
	tw.tween_property(b, "position:y", b.position.y - 7.0, 1.2)
	tw.tween_callback(b.queue_free)

func kill_unit(u: Unit, _killer: Entity) -> void:
	if not u.alive:
		return
	u.alive = false
	units.erase(u)
	selected.erase(u)
	if u.team == 1:
		kills += 1
	else:
		losses += 1
	var tw := u.create_tween()
	tw.tween_property(u, "scale", Vector3(1.3, 0.05, 1.3), 0.3)
	tw.tween_callback(u.queue_free)

func alert_attacked(_pos: Vector3) -> void:
	if game_time - last_alert > 12.0:
		last_alert = game_time
		hud.msg("Нас атакуют!", 3.0)

# ============================================================
# Поиск
# ============================================================

func _rebuild_hash() -> void:
	unit_hash.clear()
	for u in units:
		var k := Vector2i(int(u.position.x / HASH), int(u.position.z / HASH))
		if not unit_hash.has(k):
			unit_hash[k] = []
		unit_hash[k].append(u)

func units_near(pos: Vector3, r: float) -> Array:
	var out: Array = []
	var x0 := int((pos.x - r) / HASH)
	var x1 := int((pos.x + r) / HASH)
	var z0 := int((pos.z - r) / HASH)
	var z1 := int((pos.z + r) / HASH)
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			var k := Vector2i(x, z)
			if unit_hash.has(k):
				for u in unit_hash[k]:
					if u.alive:
						out.append(u)
	return out

func find_enemy_unit(pos: Vector3, r: float, team: int) -> Unit:
	var best: Unit = null
	var bd := r * r
	for u in units_near(pos, r):
		if u.team == team or not u.alive:
			continue
		var d := Vector2(u.position.x - pos.x, u.position.z - pos.z).length_squared()
		if d < bd:
			bd = d
			best = u
	return best

func find_enemy(pos: Vector3, r: float, team: int) -> Entity:
	var u := find_enemy_unit(pos, r, team)
	if u:
		return u
	var best: Building = null
	var bd := r
	for b in buildings:
		if b.team == team or not b.alive:
			continue
		var d := b.edge_dist(pos)
		if d < bd:
			bd = d
			best = b
	return best

func find_resource(pos: Vector3, kind: String, max_d: float) -> ResNode:
	var best: ResNode = null
	var bd := max_d * max_d
	var list: Array[ResNode] = gold_mines if kind == "gold" else resources
	for r in list:
		if not r.alive:
			continue
		var d := Vector2(r.position.x - pos.x, r.position.z - pos.z).length_squared()
		if d < bd:
			bd = d
			best = r
	return best

func nearest_building(team: int, kind: String, pos: Vector3) -> Building:
	var best: Building = null
	var bd := 1e18
	for b in buildings:
		if b.team != team or not b.alive or (kind != "" and b.kind != kind):
			continue
		if kind == "hall" and not b.built:
			continue
		var d := Vector2(b.position.x - pos.x, b.position.z - pos.z).length_squared()
		if d < bd:
			bd = d
			best = b
	return best

# ============================================================
# Экономика
# ============================================================

func can_afford(team: int, g: int, w: int) -> bool:
	return gold[team] >= g and wood[team] >= w

func add_resources(team: int, g: int, w: int) -> void:
	gold[team] += g
	wood[team] += w

func pop_used(team: int) -> int:
	var n := 0
	for u in units:
		if u.team == team and u.alive:
			n += int(u.data["pop"])
	for b in buildings:
		if b.team == team and b.alive:
			for q in b.queue:
				n += int(Data.UNITS[q]["pop"])
	return n

func pop_cap(team: int) -> int:
	var n := 0
	for b in buildings:
		if b.team == team and b.alive and b.built:
			n += int(b.data["pop"])
	return n

func queue_unit(b: Building, uk: String) -> void:
	if not is_alive(b) or not b.built:
		return
	var info: Dictionary = Data.UNITS[uk]
	if b.queue.size() >= 5:
		hud.msg("Очередь заполнена")
		return
	if not can_afford(0, info["gold"], info["wood"]):
		hud.msg("Не хватает ресурсов")
		return
	if pop_used(0) + int(info["pop"]) > pop_cap(0):
		hud.msg("Не хватает населения — стройте хижины (D) или ратуши")
		return
	gold[0] -= int(info["gold"])
	wood[0] -= int(info["wood"])
	b.queue.append(uk)

func cancel_queue(b: Building) -> void:
	if b.queue.is_empty():
		return
	var uk: String = b.queue.pop_back()
	gold[0] += int(Data.UNITS[uk]["gold"])
	wood[0] += int(Data.UNITS[uk]["wood"])
	if b.queue.is_empty():
		b.prod_timer = 0.0

func buy_upgrade(key: String) -> void:
	var up: Dictionary = Data.UPGRADES[key]
	var lvl: int = upg_dmg[0] if key == "dmg" else upg_hp[0]
	if lvl >= int(up["max"]):
		return
	var g := int(up["gold"]) * (lvl + 1)
	var w := int(up["wood"]) * (lvl + 1)
	if not can_afford(0, g, w):
		hud.msg("Не хватает ресурсов")
		return
	gold[0] -= g
	wood[0] -= w
	if key == "dmg":
		upg_dmg[0] += 1
	else:
		upg_hp[0] += 1
		for u in units:
			if u.team == 0:
				var old := u.max_hp
				u.max_hp = float(u.data["hp"]) * (1.0 + 0.2 * upg_hp[0])
				u.hp += u.max_hp - old
	hud.msg("Улучшение куплено: %s" % up["name"])

# ============================================================
# Ввод и команды
# ============================================================

func mouse_ground(m: Vector2) -> Variant:
	var from := cam.project_ray_origin(m)
	var dir := cam.project_ray_normal(m)
	var prev := 0.0
	var t := 0.0
	for i in range(700):
		t += 1.0
		var p := from + dir * t
		if p.y <= world.height_at(p.x, p.z):
			var lo := prev
			var hi := t
			for j in range(10):
				var mid := (lo + hi) * 0.5
				var q := from + dir * mid
				if q.y <= world.height_at(q.x, q.z):
					hi = mid
				else:
					lo = mid
			var res := from + dir * hi
			res.y = world.height_at(res.x, res.z)
			return res
		prev = t
	return null

func _ppu(wp: Vector3) -> float:
	var vh := get_viewport().get_visible_rect().size.y
	return vh / (2.0 * tan(deg_to_rad(cam.fov) * 0.5) * cam.global_position.distance_to(wp))

func entity_at_screen(m: Vector2) -> Entity:
	var best: Entity = null
	var best_d := 1e9
	for u in units:
		if not u.alive:
			continue
		var wp := u.position + Vector3(0, u.vis_height * 0.45, 0)
		if cam.is_position_behind(wp):
			continue
		var r := maxf(14.0, u.vis_height * 0.5 * _ppu(wp) * 0.8)
		var d := cam.unproject_position(wp).distance_to(m)
		if d < r and d < best_d:
			best_d = d
			best = u
	if best:
		return best
	for b in buildings:
		if not b.alive:
			continue
		var wp2 := b.position + Vector3(0, 2.5, 0)
		if cam.is_position_behind(wp2):
			continue
		var r2 := maxf(20.0, b.radius * 1.1 * _ppu(wp2))
		var d2 := cam.unproject_position(wp2).distance_to(m)
		if d2 < r2 and d2 < best_d:
			best_d = d2
			best = b
	if best:
		return best
	for g in gold_mines:
		var wp3 := g.position + Vector3(0, 1.5, 0)
		if cam.is_position_behind(wp3):
			continue
		var d3 := cam.unproject_position(wp3).distance_to(m)
		if d3 < maxf(24.0, 2.6 * _ppu(wp3)) and d3 < best_d:
			best_d = d3
			best = g
	if best:
		return best
	for t in resources:
		var wp4 := t.position + Vector3(0, 2.0, 0)
		if cam.is_position_behind(wp4):
			continue
		var d4 := cam.unproject_position(wp4).distance_to(m)
		if d4 < maxf(9.0, 1.5 * _ppu(wp4)) and d4 < best_d:
			best_d = d4
			best = t
	return best

func set_selection(list: Array) -> void:
	for e in selected:
		if is_instance_valid(e):
			e.set_selected(false)
	selected.clear()
	for e in list:
		if is_alive(e):
			selected.append(e)
			e.set_selected(true)

func _own_units_selected() -> Array[Unit]:
	var out: Array[Unit] = []
	for e in selected:
		if e is Unit and e.team == 0:
			out.append(e)
	return out

func finish_select(pos: Vector2, additive: bool) -> void:
	var rect := Rect2(drag_start, pos - drag_start).abs()
	var picked: Array = []
	if rect.size.length() < 8.0:
		var e := entity_at_screen(pos)
		if e:
			picked.append(e)
		elif not additive:
			set_selection([])
			return
	else:
		for u in units:
			if u.team == 0 and u.alive:
				var wp := u.position + Vector3(0, u.vis_height * 0.4, 0)
				if not cam.is_position_behind(wp) and rect.has_point(cam.unproject_position(wp)):
					picked.append(u)
		if picked.is_empty() and not additive:
			set_selection([])
			return
	if additive:
		for e2 in selected:
			if not picked.has(e2):
				picked.append(e2)
	set_selection(picked)

func formation(n: int, center: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cols := int(ceil(sqrt(float(n))))
	var rows := int(ceil(float(n) / float(cols)))
	for i in range(n):
		var cx := (i % cols) - (cols - 1) * 0.5
		var cz := (i / cols) - (rows - 1) * 0.5
		out.append(center + Vector3(cx * 2.2, 0, cz * 2.2))
	return out

func right_click(m: Vector2) -> void:
	if selected.is_empty():
		return
	var e := entity_at_screen(m)
	var hit = mouse_ground(m)
	var us := _own_units_selected()
	if us.is_empty():
		for s in selected:
			if s is Building and s.team == 0 and s.kind != "tower" and s.built:
				if e is ResNode:
					s.rally_res = e
					s.rally = e.position
					s.has_rally = true
				elif hit != null:
					s.rally_res = null
					s.rally = hit
					s.has_rally = true
				fx_ping(s.rally, Color(0.3, 1, 0.3))
		return
	if e and e.team == 1 and e.alive:
		for u in us:
			u.cmd_attack(e)
		fx_ping(e.position, Color(1, 0.2, 0.2))
		return
	if e is ResNode:
		for u in us:
			u.cmd_gather(e)
		fx_ping(e.position, Color(1, 0.9, 0.3))
		return
	if e is Building and e.team == 0 and e.kind == "hall":
		for u in us:
			if u.carry_amt > 0:
				u.cmd_return()
			else:
				u.cmd_move(e.position)
		return
	if hit == null:
		return
	var pts := formation(us.size(), hit)
	for i in range(us.size()):
		us[i].cmd_move(pts[i])
	fx_ping(hit, Color(0.3, 1, 0.3))

func minimap_command(p: Vector3) -> void:
	var us := _own_units_selected()
	var pts := formation(us.size(), p)
	for i in range(us.size()):
		us[i].cmd_move(pts[i])

func begin_attack_move() -> void:
	if _own_units_selected().is_empty():
		return
	amove_mode = true
	hud.msg("Атака-движение: ЛКМ — точка (ПКМ — отмена)")

func do_amove_click(m: Vector2) -> void:
	amove_mode = false
	var us := _own_units_selected()
	var e := entity_at_screen(m)
	if e and e.team == 1 and e.alive:
		for u in us:
			u.cmd_attack(e)
		fx_ping(e.position, Color(1, 0.2, 0.2))
		return
	var hit = mouse_ground(m)
	if hit == null:
		return
	var pts := formation(us.size(), hit)
	for i in range(us.size()):
		us[i].cmd_attack_move(pts[i])
	fx_ping(hit, Color(1, 0.3, 0.2))

func cmd_stop() -> void:
	for u in _own_units_selected():
		u.cmd_stop()

func try_enter_build(kind: String) -> void:
	var has_gob := false
	for u in _own_units_selected():
		if u.kind == "goblin":
			has_gob = true
	if not has_gob:
		hud.msg("Выберите гоблина-рабочего")
		return
	exit_build()
	amove_mode = false
	build_kind = kind
	var size: int = Data.BUILDINGS[kind]["size"]
	var bm := BoxMesh.new()
	bm.size = Vector3(size * Data.CELL, 1.0, size * Data.CELL)
	ghost = MeshInstance3D.new()
	ghost.mesh = bm
	ghost.material_override = ghost_mat
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game_root.add_child(ghost)
	hud.msg("%s: ЛКМ — поставить, ПКМ — отмена, Shift — несколько" % Data.BUILDINGS[kind]["name"])

func exit_build() -> void:
	build_kind = ""
	if ghost and is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null

func try_place(m: Vector2) -> void:
	var hit = mouse_ground(m)
	if hit == null:
		return
	var info: Dictionary = Data.BUILDINGS[build_kind]
	var size: int = info["size"]
	var c0 := cell0_for(hit, size)
	var err := can_build(build_kind, c0, 0)
	if err != "":
		hud.msg(err)
		return
	if not can_afford(0, info["gold"], info["wood"]):
		hud.msg("Не хватает ресурсов")
		return
	gold[0] -= int(info["gold"])
	wood[0] -= int(info["wood"])
	place_building(build_kind, 0, c0, false)
	if not Input.is_key_pressed(KEY_SHIFT):
		exit_build()

func _update_ghost() -> void:
	if build_kind == "" or ghost == null:
		return
	var m := get_viewport().get_mouse_position()
	if hud.mouse_over_ui(m):
		ghost.visible = false
		return
	var hit = mouse_ground(m)
	if hit == null:
		ghost.visible = false
		return
	ghost.visible = true
	var size: int = Data.BUILDINGS[build_kind]["size"]
	var c0 := cell0_for(hit, size)
	ghost.position = Vector3((c0.x + size * 0.5) * Data.CELL, world.height_max(c0, size) + 0.5, (c0.y + size * 0.5) * Data.CELL)
	var ok := can_build(build_kind, c0, 0) == ""
	ghost_mat.albedo_color = Color(0.2, 1.0, 0.2, 0.45) if ok else Color(1.0, 0.2, 0.2, 0.45)

func select_all(only_soldiers: bool) -> void:
	var list: Array = []
	for u in units:
		if u.team == 0 and u.alive and (u.is_soldier() == only_soldiers):
			list.append(u)
	set_selection(list)

func set_paused(v: bool) -> void:
	pause_menu = v
	paused = v
	hud.show_pause(v)
	rig.enabled = in_game and not v

func _unhandled_input(event: InputEvent) -> void:
	if not in_game or game_over:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if pause_menu:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if build_kind != "":
				try_place(mb.position)
			elif amove_mode:
				do_amove_click(mb.position)
			else:
				dragging = true
				drag_start = mb.position
				drag_now = mb.position
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if build_kind != "":
				exit_build()
			elif amove_mode:
				amove_mode = false
			else:
				right_click(mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			rig.zoom(-1.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			rig.zoom(1.0)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			rig.rotating = mb.pressed
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		drag_now = mm.position
		if rig.rotating:
			rig.yaw -= mm.relative.x * 0.005
			rig.pitch = clampf(rig.pitch + mm.relative.y * 0.004, deg_to_rad(25.0), deg_to_rad(80.0))
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			_on_key(ke)

func _on_key(e: InputEventKey) -> void:
	var k := int(e.keycode)
	if k == KEY_ESCAPE:
		if build_kind != "":
			exit_build()
		elif amove_mode:
			amove_mode = false
		else:
			set_paused(not pause_menu)
		return
	if pause_menu:
		return
	if k >= KEY_1 and k <= KEY_9:
		var idx := k - int(KEY_0)
		if e.ctrl_pressed:
			groups[idx] = selected.duplicate()
			hud.msg("Группа %d сохранена" % idx, 1.5)
		elif groups.has(idx):
			set_selection(groups[idx])
			var now := Time.get_ticks_msec() / 1000.0
			if last_group_key == idx and now - last_group_time < 0.5 and not selected.is_empty():
				rig.focus(selected[0].position)
			last_group_key = idx
			last_group_time = now
		return
	match k:
		KEY_A:
			begin_attack_move()
		KEY_S:
			cmd_stop()
		KEY_H:
			var h := nearest_building(0, "hall", rig.target)
			if h:
				rig.focus(h.position)
				set_selection([h])
		KEY_D:
			try_enter_build("hut")
		KEY_K:
			try_enter_build("barracks")
		KEY_L:
			try_enter_build("den")
		KEY_T:
			try_enter_build("tower")
		KEY_N:
			try_enter_build("hall")
		KEY_V:
			for s in selected:
				if s is Building and s.team == 0 and s.built:
					var prod: Array = Data.BUILDINGS[s.kind]["produces"]
					if not prod.is_empty():
						queue_unit(s, prod[0])
		KEY_Z:
			select_all(true)
		KEY_X:
			select_all(false)
		KEY_SPACE:
			paused = not paused
		KEY_EQUAL, KEY_KP_ADD:
			speed_mul = minf(3.0, speed_mul + 0.5)
		KEY_MINUS, KEY_KP_SUBTRACT:
			speed_mul = maxf(0.5, speed_mul - 0.5)
		KEY_F:
			if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

# ============================================================
# Эффекты
# ============================================================

func fx_ping(pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ring_mesh
	var mat := mat_unlit(Color(col.r, col.g, col.b, 0.9))
	mi.material_override = mat
	mi.position = Vector3(pos.x, world.height_at(pos.x, pos.z) + 0.2, pos.z)
	mi.scale = Vector3(0.4, 1, 0.4)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game_root.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.8, 1, 1.8), 0.5)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(mi.queue_free)

func fx_projectile(from: Vector3, to: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = mat_unlit(col.lightened(0.4))
	mi.position = from
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game_root.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "position", to, 0.2)
	tw.tween_callback(mi.queue_free)

# ============================================================
# Цикл
# ============================================================

func _process(delta: float) -> void:
	if not in_game or world == null:
		return
	if dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		dragging = false
		finish_select(drag_now, Input.is_key_pressed(KEY_SHIFT))
	var dt := 0.0
	if not paused and not game_over:
		dt = minf(delta, 0.05) * speed_mul
	if dt > 0.0:
		game_time += dt
		_rebuild_hash()
		for u in units.duplicate():
			if u.alive:
				u.tick(dt)
		for b in buildings.duplicate():
			if b.alive:
				b.tick(dt)
		ai.tick(dt)
		victory_timer -= dt
		if victory_timer <= 0.0:
			victory_timer = 1.0
			_check_victory()
	rig.update(delta)
	_update_ghost()
	hud.refresh(delta)

func _check_victory() -> void:
	var mine := 0
	var theirs := 0
	for b in buildings:
		if b.kind == "hall" and b.alive:
			if b.team == 0:
				mine += 1
			else:
				theirs += 1
	if mine == 0 or theirs == 0:
		game_over = true
		var t := int(game_time)
		var stats := "Время: %02d:%02d\nУничтожено врагов: %d\nПотеряно юнитов: %d\nМир #%d" % [t / 60, t % 60, kills, losses, seed_value]
		hud.show_end(theirs == 0 and mine > 0, stats)

# ============================================================
# Интерфейс: текст и рисование
# ============================================================

func selection_text() -> String:
	if selected.is_empty():
		return "Ничего не выбрано\n\nЛКМ — выбрать, рамка — группа.\nПКМ — приказ."
	if selected.size() == 1:
		return selected[0].info_text()
	var counts := {}
	for e in selected:
		counts[e.display_name] = counts.get(e.display_name, 0) + 1
	var s := "Выбрано: %d\n" % selected.size()
	for k in counts:
		s += "%s × %d\n" % [k, counts[k]]
	return s

func _draw_bar(c: Control, wp: Vector3, w: float, ratio: float, col: Color) -> void:
	if cam.is_position_behind(wp):
		return
	var sp := cam.unproject_position(wp)
	c.draw_rect(Rect2(sp.x - w * 0.5 - 1, sp.y - 1, w + 2, 7), Color(0, 0, 0, 0.75))
	c.draw_rect(Rect2(sp.x - w * 0.5, sp.y, w * clampf(ratio, 0.0, 1.0), 5), col)

func draw_overlay(c: Control) -> void:
	if not in_game or cam == null:
		return
	for u in units:
		if u.alive and (u.selected or u.hp < u.max_hp):
			var r := u.hp / u.max_hp
			_draw_bar(c, u.position + Vector3(0, u.vis_height + 0.5, 0), 36.0, r, Color(1.0 - r, r, 0.15).lerp(Data.TEAM_COLORS[u.team], 0.25))
	for b in buildings:
		if b.alive and (b.selected or b.hp < b.max_hp or not b.built):
			var r2 := b.hp / b.max_hp
			_draw_bar(c, b.position + Vector3(0, 8.0, 0), 80.0, r2, Color(1.0 - r2, r2, 0.15))
			if not b.built:
				_draw_bar(c, b.position + Vector3(0, 7.2, 0), 80.0, b.progress, Color(0.3, 0.8, 1.0))
	if dragging and drag_start.distance_to(drag_now) > 8.0:
		var rect := Rect2(drag_start, drag_now - drag_start).abs()
		c.draw_rect(rect, Color(0.3, 1, 0.3, 0.12), true)
		c.draw_rect(rect, Color(0.3, 1, 0.3, 0.9), false, 1.5)
