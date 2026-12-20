class_name ResNode
extends Entity
## Ресурс на карте: дерево или золотая шахта.

var kind := "tree"      # "tree" | "gold"
var amount := 40
var mm_index := -1      # индекс в MultiMesh (для деревьев и камней)

func setup(m: Main, k: String, amt: int, pos: Vector3) -> void:
	main = m
	kind = k
	amount = amt
	position = pos
	team = -1
	if kind == "tree":
		radius = 0.9
		display_name = "Дерево"
		vis_height = 4.0
		set_process(false)
	else:
		radius = 2.8
		display_name = "Золотая шахта"
		vis_height = 3.0
		_build_gold_visual()

func _build_gold_visual() -> void:
	var rock := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.4
	sm.height = 3.2
	sm.radial_segments = 10
	sm.rings = 6
	rock.mesh = sm
	rock.material_override = main.mat_color(Color(0.38, 0.34, 0.3))
	rock.position.y = 0.2
	add_child(rock)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(position.x * 31.0 + position.z * 17.0)
	for i in range(7):
		var nug := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.9, 0.9) * rng.randf_range(0.6, 1.3)
		nug.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.8, 0.15)
		mat.metallic = 0.8
		mat.roughness = 0.3
		mat.emission_enabled = true
		mat.emission = Color(0.6, 0.4, 0.0)
		mat.emission_energy_multiplier = 0.6
		nug.material_override = mat
		var a := rng.randf() * TAU
		nug.position = Vector3(cos(a) * 1.9, rng.randf_range(0.4, 1.5), sin(a) * 1.9)
		nug.rotation = Vector3(rng.randf() * 3.0, rng.randf() * 3.0, rng.randf() * 3.0)
		add_child(nug)

func harvest(n: int) -> int:
	var t := mini(n, amount)
	amount -= t
	if amount <= 0:
		main.deplete(self)
	return t

func info_text() -> String:
	return "%s\nОсталось: %d" % [display_name, amount]
