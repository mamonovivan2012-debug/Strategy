class_name Entity
extends Node3D
## Базовый класс для всего, что можно выбрать/атаковать: юниты, здания, ресурсы.

var main: Main
var team := -1          # 0 — игрок, 1 — враг, -1 — нейтрал
var hp := 1.0
var max_hp := 1.0
var alive := true
var radius := 1.0
var selected := false
var display_name := ""
var vis_height := 2.0   # высота для полосок здоровья и выбора

func edge_dist(p: Vector3) -> float:
	return maxf(0.0, Vector2(position.x - p.x, position.z - p.z).length() - radius)

func take_damage(_amount: float, _attacker: Entity) -> void:
	pass

func set_selected(v: bool) -> void:
	selected = v

func info_text() -> String:
	return display_name
