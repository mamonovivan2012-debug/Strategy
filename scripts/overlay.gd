class_name Overlay
extends Control
## Рисует полоски здоровья и рамку выделения поверх 3D.

var main: Main

func _draw() -> void:
	if main:
		main.draw_overlay(self)
