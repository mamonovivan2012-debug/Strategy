class_name CameraRig
extends Node3D
## RTS-камера: стрелки/края экрана — движение, колесо — зум, Q/E или СКМ — поворот.

var main: Main
var cam: Camera3D
var target := Vector3(100, 0, 100)
var yaw := deg_to_rad(40.0)
var pitch := deg_to_rad(52.0)
var dist := 55.0
var dist_goal := 55.0
var enabled := false
var rotating := false

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.5
	cam.far = 1500.0
	add_child(cam)
	cam.current = true
	_apply()

func zoom(dir: float) -> void:
	dist_goal = clampf(dist_goal * (1.0 + dir * 0.12), 18.0, 140.0)

func focus(p: Vector3) -> void:
	target.x = p.x
	target.z = p.z

func update(delta: float) -> void:
	if enabled:
		var mv := Vector2.ZERO
		if Input.is_key_pressed(KEY_UP):
			mv.y -= 1.0
		if Input.is_key_pressed(KEY_DOWN):
			mv.y += 1.0
		if Input.is_key_pressed(KEY_LEFT):
			mv.x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			mv.x += 1.0
		var vp := get_viewport()
		if DisplayServer.window_is_focused() and not rotating:
			var mp := vp.get_mouse_position()
			var sz := vp.get_visible_rect().size
			var m := 3.0
			if mp.x <= m:
				mv.x -= 1.0
			elif mp.x >= sz.x - m:
				mv.x += 1.0
			if mp.y <= m:
				mv.y -= 1.0
			elif mp.y >= sz.y - m:
				mv.y += 1.0
		if Input.is_key_pressed(KEY_Q):
			yaw += delta * 1.6
		if Input.is_key_pressed(KEY_E):
			yaw -= delta * 1.6
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		var spd := dist * 0.95 * (2.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		target += (right * mv.x + fwd * -mv.y) * spd * delta
	target.x = clampf(target.x, 10.0, Data.MAP_W - 10.0)
	target.z = clampf(target.z, 10.0, Data.MAP_W - 10.0)
	dist = lerpf(dist, dist_goal, minf(1.0, delta * 10.0))
	_apply()

func _apply() -> void:
	if main and main.world:
		target.y = lerpf(target.y, maxf(main.world.height_at(target.x, target.z), Data.WATER_LEVEL), 0.2)
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	cam.global_position = target + off
	cam.look_at(target, Vector3.UP)
