class_name Minimap
extends Control
## Миникарта: клик ЛКМ — переместить камеру, ПКМ — отправить выбранных юнитов.

var main: Main

func _init() -> void:
	custom_minimum_size = Vector2(176, 176)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	if main == null or not main.in_game or main.world == null or main.world.minimap_tex == null:
		return
	draw_texture_rect(main.world.minimap_tex, Rect2(Vector2.ZERO, size), false)
	var k := size / Data.MAP_W
	for r in main.gold_mines:
		if r.alive:
			draw_rect(Rect2(Vector2(r.position.x, r.position.z) * k - Vector2(2, 2), Vector2(4, 4)), Color(1, 0.85, 0.1))
	for b in main.buildings:
		if b.alive:
			var s := 3.0 + b.size
			draw_rect(Rect2(Vector2(b.position.x, b.position.z) * k - Vector2(s, s) * 0.5, Vector2(s, s)), Data.TEAM_COLORS[b.team])
	for u in main.units:
		if u.alive:
			draw_rect(Rect2(Vector2(u.position.x, u.position.z) * k - Vector2(1.5, 1.5), Vector2(3, 3)), Data.TEAM_COLORS[u.team].lightened(0.3))
	var c := Vector2(main.rig.target.x, main.rig.target.z) * k
	var e := main.rig.dist * 0.5 * k.x
	draw_rect(Rect2(c - Vector2(e, e * 0.7), Vector2(e, e * 0.7) * 2.0), Color(1, 1, 1, 0.9), false, 1.5)

func _gui_input(event: InputEvent) -> void:
	if main == null or not main.in_game:
		return
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		var pos: Vector2 = event.position
		var wp := pos / size * Data.MAP_W
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			main.minimap_command(Vector3(wp.x, 0, wp.y))
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			main.rig.focus(Vector3(wp.x, 0, wp.y))
