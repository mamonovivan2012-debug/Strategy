class_name World
extends Node3D
## Процедурная генерация мира: рельеф (FastNoiseLite), вода, цвета, навигация (AStarGrid2D).

var cells := Data.MAP_CELLS
var vn := Data.MAP_CELLS + 1
var heights := PackedFloat32Array()
var walk := PackedByteArray()
var noise := FastNoiseLite.new()
var detail_noise := FastNoiseLite.new()
var tree_noise := FastNoiseLite.new()
var base_centers: Array[Vector2] = []
var astar := AStarGrid2D.new()
var minimap_tex: ImageTexture

func generate(seed_value: int) -> void:
	for c in get_children():
		c.queue_free()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.0075
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.5
	detail_noise.seed = seed_value + 7
	detail_noise.frequency = 0.15
	tree_noise.seed = seed_value + 99
	tree_noise.frequency = 0.018
	tree_noise.fractal_octaves = 3
	base_centers = [Vector2(70, 70), Vector2(Data.MAP_W - 70.0, Data.MAP_W - 70.0)]
	_build_heights()
	_build_walk()
	_build_mesh()
	_build_water()

func _raw_height(x: float, z: float) -> float:
	var n := noise.get_noise_2d(x, z)
	var t := clampf(n * 0.9 + 0.5, 0.0, 1.0)
	var h := pow(t, 1.7) * Data.HEIGHT_SCALE * 1.3
	var d := minf(minf(x, z), minf(Data.MAP_W - x, Data.MAP_W - z))
	h = lerpf(-3.0, h, smoothstep(0.0, 50.0, d))
	for bc in base_centers:
		var dd := Vector2(x, z).distance_to(bc)
		var w := 1.0 - smoothstep(Data.BASE_RADIUS, Data.BASE_RADIUS + 18.0, dd)
		h = lerpf(h, Data.BASE_HEIGHT, w)
	return h

func _build_heights() -> void:
	heights.resize(vn * vn)
	for z in range(vn):
		for x in range(vn):
			heights[z * vn + x] = _raw_height(x * Data.CELL, z * Data.CELL)

func _hv(ix: int, iz: int) -> float:
	ix = clampi(ix, 0, vn - 1)
	iz = clampi(iz, 0, vn - 1)
	return heights[iz * vn + ix]

func height_at(x: float, z: float) -> float:
	var fx := clampf(x / Data.CELL, 0.0, float(cells) - 0.001)
	var fz := clampf(z / Data.CELL, 0.0, float(cells) - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var h00 := heights[iz * vn + ix]
	var h10 := heights[iz * vn + ix + 1]
	var h01 := heights[(iz + 1) * vn + ix]
	var h11 := heights[(iz + 1) * vn + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func height_range(cell0: Vector2i, size: int) -> float:
	var lo := 1e9
	var hi := -1e9
	for z in range(size + 1):
		for x in range(size + 1):
			var h := _hv(cell0.x + x, cell0.y + z)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo

func height_max(cell0: Vector2i, size: int) -> float:
	var hi := -1e9
	for z in range(size + 1):
		for x in range(size + 1):
			hi = maxf(hi, _hv(cell0.x + x, cell0.y + z))
	return hi

func _build_walk() -> void:
	walk.resize(cells * cells)
	astar.region = Rect2i(0, 0, cells, cells)
	astar.cell_size = Vector2(Data.CELL, Data.CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for z in range(cells):
		for x in range(cells):
			var a := _hv(x, z)
			var b := _hv(x + 1, z)
			var c := _hv(x, z + 1)
			var d := _hv(x + 1, z + 1)
			var lo := minf(minf(a, b), minf(c, d))
			var hi := maxf(maxf(a, b), maxf(c, d))
			var ok := lo > Data.WATER_LEVEL + 0.15 and (hi - lo) < 2.4
			walk[z * cells + x] = 1 if ok else 0
			if not ok:
				astar.set_point_solid(Vector2i(x, z), true)

func _build_mesh() -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(vn * vn)
	normals.resize(vn * vn)
	colors.resize(vn * vn)
	var img := Image.create(vn, vn, false, Image.FORMAT_RGB8)
	var sand := Color(0.76, 0.7, 0.48)
	var rock := Color(0.46, 0.42, 0.38)
	var snow := Color(0.93, 0.95, 0.98)
	for iz in range(vn):
		for ix in range(vn):
			var i := iz * vn + ix
			var h := heights[i]
			var x := ix * Data.CELL
			var z := iz * Data.CELL
			verts[i] = Vector3(x, h, z)
			var n := Vector3(_hv(ix - 1, iz) - _hv(ix + 1, iz), 2.0 * Data.CELL, _hv(ix, iz - 1) - _hv(ix, iz + 1)).normalized()
			normals[i] = n
			var slope := 1.0 - n.y
			var j := detail_noise.get_noise_2d(x, z) * 0.05
			var col := Color(0.27, 0.5, 0.19).lerp(Color(0.5, 0.52, 0.27), clampf((h - 5.0) / 6.0, 0.0, 1.0))
			col = col.lerp(sand, 1.0 - smoothstep(Data.WATER_LEVEL + 0.1, Data.WATER_LEVEL + 0.9, h))
			col = col.lerp(rock, smoothstep(0.16, 0.32, slope))
			col = col.lerp(snow, smoothstep(13.0, 15.5, h) * (1.0 - smoothstep(0.2, 0.4, slope) * 0.6))
			col = Color(col.r + j, col.g + j, col.b + j)
			colors[i] = col
			var mc := col
			if h < Data.WATER_LEVEL:
				mc = Color(0.12, 0.3, 0.55)
			img.set_pixel(ix, iz, mc)
	for iz in range(cells):
		for ix in range(cells):
			var a := iz * vn + ix
			var b := a + 1
			var c := a + vn
			var d := c + 1
			indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	minimap_tex = ImageTexture.create_from_image(img)

func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(Data.MAP_W + 800.0, Data.MAP_W + 800.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.35, 0.6, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.08
	mat.metallic = 0.35
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(Data.MAP_W * 0.5, Data.WATER_LEVEL, Data.MAP_W * 0.5)
	add_child(mi)

# ---------- навигация ----------

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floorf(p.x / Data.CELL)), 0, cells - 1), clampi(int(floorf(p.z / Data.CELL)), 0, cells - 1))

func cell_center(c: Vector2i) -> Vector3:
	var x := (c.x + 0.5) * Data.CELL
	var z := (c.y + 0.5) * Data.CELL
	return Vector3(x, height_at(x, z), z)

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cells and c.y < cells

func is_free(c: Vector2i) -> bool:
	return in_bounds(c) and not astar.is_point_solid(c)

func is_walkable_at(p: Vector3) -> bool:
	return is_free(cell_of(p))

func set_solid(c: Vector2i, v: bool) -> void:
	if in_bounds(c):
		# клетки с непроходимым рельефом всегда остаются закрытыми
		if not v and walk[c.y * cells + c.x] == 0:
			return
		astar.set_point_solid(c, v)

func terrain_ok(c: Vector2i) -> bool:
	return in_bounds(c) and walk[c.y * cells + c.x] == 1

func nearest_free(target: Vector2i, from: Vector2i, max_r: int = 10) -> Vector2i:
	if is_free(target):
		return target
	for r in range(1, max_r + 1):
		var best := Vector2i(-1, -1)
		var best_d := 1e20
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var c := target + Vector2i(dx, dz)
				if not is_free(c):
					continue
				var dd := Vector2(c - from).length_squared()
				if dd < best_d:
					best_d = dd
					best = c
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

func _los(a: Vector2i, b: Vector2i) -> bool:
	var pa := Vector2(a) + Vector2(0.5, 0.5)
	var pb := Vector2(b) + Vector2(0.5, 0.5)
	var dist := pa.distance_to(pb)
	var steps := int(dist / 0.4) + 1
	for i in range(steps + 1):
		var p := pa.lerp(pb, float(i) / float(steps))
		if not is_free(Vector2i(int(floorf(p.x)), int(floorf(p.y)))):
			return false
	return true

func find_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var a := cell_of(from)
	var b := cell_of(to)
	if not is_free(a):
		a = nearest_free(a, a)
		if a.x < 0:
			return out
	if not is_free(b):
		b = nearest_free(b, a)
		if b.x < 0:
			return out
	if a == b:
		out.append(Vector3(to.x, 0.0, to.z) if is_free(cell_of(to)) else cell_center(b))
		return out
	var ids := astar.get_id_path(a, b)
	if ids.size() < 2:
		return out
	# упрощение пути (line-of-sight)
	var i := 0
	while i < ids.size() - 1:
		var far := ids.size() - 1
		while far > i + 1 and not _los(ids[i], ids[far]):
			far -= 1
		out.append(cell_center(ids[far]))
		i = far
	if is_free(cell_of(to)) and not out.is_empty():
		out[out.size() - 1] = Vector3(to.x, 0.0, to.z)
	return out
