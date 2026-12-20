extends Node3D

var map_tex = preload("res://assets/map_generated.png")
var tree_tex = preload("res://assets/tree_texture.png")
var goblin_tex = preload("res://assets/goblin.png")
var orc_tex = preload("res://assets/orc.png")
var troll_tex = preload("res://assets/troll.png")

var selected = 0
var turn = 1
var info_label: Label
var units = []

func _ready():
    setup_world()
    setup_lighting()
    setup_camera()
    setup_ui()
    spawn_forest()
    spawn_units()

func setup_world():
    var ground = MeshInstance3D.new()
    var plane = PlaneMesh.new()
    plane.size = Vector2(70, 50)
    plane.subdivide_width = 1
    plane.subdivide_depth = 1
    ground.mesh = plane
    var mat = StandardMaterial3D.new()
    mat.albedo_texture = map_tex
    mat.roughness = 1.0
    ground.material_override = mat
    ground.position = Vector3(0, -0.3, 0)
    add_child(ground)

    # 3D raised terrain slabs under the generated map
    for p in [Vector3(-18,-0.8,-8), Vector3(20,-0.7,10), Vector3(0,-0.6,18)]:
        var hill = MeshInstance3D.new()
        var box = BoxMesh.new()
        box.size = Vector3(14, 1.2, 10)
        hill.mesh = box
        hill.position = p
        var hm = StandardMaterial3D.new()
        hm.albedo_color = Color(0.18,0.28,0.12)
        hill.material_override = hm
        add_child(hill)

func setup_lighting():
    var sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55, -25, 0)
    sun.light_energy = 1.4
    sun.shadow_enabled = true
    add_child(sun)
    var world = WorldEnvironment.new()
    var env = Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.42,0.56,0.68)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.72,0.76,0.70)
    env.ambient_light_energy = 0.7
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world.environment = env
    add_child(world)

func setup_camera():
    var cam = Camera3D.new()
    cam.position = Vector3(0, 38, 34)
    cam.rotation_degrees = Vector3(-52, 0, 0)
    cam.current = true
    add_child(cam)

func tree_material():
    var m = StandardMaterial3D.new()
    m.albedo_texture = tree_tex
    m.roughness = 0.95
    return m

func make_tree(pos: Vector3, scale_v: float):
    var root = Node3D.new()
    root.position = pos
    root.scale = Vector3.ONE * scale_v
    add_child(root)

    var trunk = MeshInstance3D.new()
    var cyl = CylinderMesh.new()
    cyl.top_radius = 0.18
    cyl.bottom_radius = 0.28
    cyl.height = 2.8
    trunk.mesh = cyl
    var bark = StandardMaterial3D.new()
    bark.albedo_color = Color(0.20,0.12,0.06)
    bark.albedo_texture = tree_tex
    trunk.material_override = bark
    trunk.position.y = 1.4
    root.add_child(trunk)

    for i in range(3):
        var crown = MeshInstance3D.new()
        var cone = CylinderMesh.new()
        cone.top_radius = 0.05
        cone.bottom_radius = 1.35 - i*0.22
        cone.height = 1.8
        crown.mesh = cone
        crown.material_override = tree_material()
        crown.position.y = 2.1 + i*0.8
        root.add_child(crown)

func spawn_forest():
    var positions = [
        Vector3(-28,0,-15),Vector3(-24,0,-12),Vector3(-21,0,-17),Vector3(-17,0,-14),
        Vector3(-12,0,-18),Vector3(-8,0,-15),Vector3(10,0,-18),Vector3(15,0,-15),
        Vector3(22,0,-12),Vector3(27,0,-16),Vector3(-28,0,8),Vector3(-23,0,12),
        Vector3(-19,0,9),Vector3(18,0,5),Vector3(23,0,8),Vector3(28,0,13),
        Vector3(-8,0,18),Vector3(-3,0,20),Vector3(5,0,17),Vector3(12,0,21)
    ]
    for i in positions.size():
        make_tree(positions[i], 0.8 + (i % 3) * 0.12)

func make_unit(texture: Texture2D, pos: Vector3, label: String, team_color: Color):
    var root = Node3D.new()
    root.position = pos
    root.name = label
    add_child(root)
    units.append(root)

    var ring = MeshInstance3D.new()
    var ring_mesh = CylinderMesh.new()
    ring_mesh.top_radius = 1.1
    ring_mesh.bottom_radius = 1.1
    ring_mesh.height = 0.08
    ring.mesh = ring_mesh
    var ring_mat = StandardMaterial3D.new()
    ring_mat.albedo_color = team_color
    ring.material_override = ring_mat
    ring.position.y = 0.05
    root.add_child(ring)

    var card = MeshInstance3D.new()
    var quad = QuadMesh.new()
    quad.size = Vector2(2.5, 3.8)
    card.mesh = quad
    var mat = StandardMaterial3D.new()
    mat.albedo_texture = texture
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.shading_mode = BaseMaterial3D.SHADING_UNSHADED
    mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    card.material_override = mat
    card.position.y = 2.0
    root.add_child(card)

func spawn_units():
    make_unit(goblin_tex, Vector3(-4,0,3), "Гоблин-разведчик", Color(0.2,1.0,0.3))
    make_unit(goblin_tex, Vector3(-1,0,4), "Гоблин-воин", Color(0.2,1.0,0.3))
    make_unit(orc_tex, Vector3(12,0,-2), "Орк", Color(1.0,0.15,0.12))
    make_unit(troll_tex, Vector3(18,0,4), "Тролль", Color(1.0,0.15,0.12))

func setup_ui():
    var layer = CanvasLayer.new()
    add_child(layer)

    var title = Label.new()
    title.text = "GOBLIN REALMS 3D  •  Сгенерированный мир"
    title.position = Vector2(22,18)
    title.add_theme_font_size_override("font_size", 24)
    layer.add_child(title)

    info_label = Label.new()
    info_label.text = "Ход: 1   |   Золото: 320   Дерево: 180   Камень: 120\nВыберите юнита • Space — конец хода"
    info_label.position = Vector2(22,55)
    info_label.add_theme_font_size_override("font_size", 18)
    layer.add_child(info_label)

    var hint = Label.new()
    hint.text = "3D-карта • процедурная расстановка деревьев • генеративные текстуры монстров"
    hint.position = Vector2(22,665)
    hint.add_theme_font_size_override("font_size", 15)
    layer.add_child(hint)

func _unhandled_input(event):
    if event.is_action_pressed("end_turn"):
        turn += 1
        info_label.text = "Ход: %d   |   Золото: %d   Дерево: %d   Камень: %d\nSpace — конец хода" % [turn, 320 + turn*30, 180 + turn*15, 120 + turn*10]
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        selected = (selected + 1) % units.size()
        for u in units:
            u.scale = Vector3.ONE
        units[selected].scale = Vector3(1.12,1.12,1.12)
