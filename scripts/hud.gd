class_name Hud
extends CanvasLayer
## Весь интерфейс строится кодом: верхняя панель, нижняя панель, меню, финальный экран.

var main: Main
var top_labels := {}
var info_label: Label
var cmd_grid: GridContainer
var cmd_buttons: Array = []
var minimap: Minimap
var overlay: Overlay
var bottom: PanelContainer
var msg_label: Label
var msg_timer := 0.0
var menu_root: Control
var end_root: Control
var end_label: Label
var pause_root: Control
var loading_label: Label
var seed_edit: LineEdit
var diff_option: OptionButton
var cmd_dirty := true
var last_sig := ""

func _ready() -> void:
	overlay = Overlay.new()
	overlay.main = main
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	_build_top()
	_build_bottom()
	_build_message()
	_build_menu()
	_build_end()
	_build_pause()
	set_game_ui(false)

func _label(text := "", size := 16) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l

func _button(text: String, cb: Callable, w := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if w > 0.0:
		b.custom_minimum_size = Vector2(w, 0)
	b.pressed.connect(cb)
	return b

func _build_top() -> void:
	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 34)
	top.add_child(hb)
	for key in ["gold", "wood", "pop", "time", "wave", "speed"]:
		var l := _label("", 17)
		hb.add_child(l)
		top_labels[key] = l
	top_labels["gold"].add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	top_labels["wood"].add_theme_color_override("font_color", Color(0.65, 0.9, 0.45))
	top.name = "TopBar"

func _build_bottom() -> void:
	bottom = PanelContainer.new()
	bottom.custom_minimum_size = Vector2(0, 190)
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	bottom.add_child(hb)
	info_label = _label("", 16)
	info_label.custom_minimum_size = Vector2(330, 0)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.add_child(info_label)
	cmd_grid = GridContainer.new()
	cmd_grid.columns = 5
	cmd_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(cmd_grid)
	minimap = Minimap.new()
	minimap.main = main
	hb.add_child(minimap)

func _build_message() -> void:
	msg_label = _label("", 24)
	msg_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	msg_label.offset_top = 60
	msg_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	msg_label.add_theme_color_override("font_color", Color(1, 0.95, 0.6))
	msg_label.add_theme_color_override("font_outline_color", Color.BLACK)
	msg_label.add_theme_constant_override("outline_size", 8)
	msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(msg_label)

func _center_panel(bg: Color) -> Array:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var cr := ColorRect.new()
	cr.color = bg
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cr)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	var panel := PanelContainer.new()
	cc.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	return [root, vb]

func _build_menu() -> void:
	var r := _center_panel(Color(0.04, 0.06, 0.09, 1.0))
	menu_root = r[0]
	var vb: VBoxContainer = r[1]
	vb.custom_minimum_size = Vector2(560, 0)
	var title := _label("MONSTER WARS", 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.6, 0.9, 0.4))
	vb.add_child(title)
	var sub := _label("3D стратегия: гоблины, орки и тролли. Уничтожьте ратушу врага!", 16)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	var row := HBoxContainer.new()
	row.add_child(_label("Сложность: ", 16))
	diff_option = OptionButton.new()
	diff_option.focus_mode = Control.FOCUS_NONE
	diff_option.add_item("Лёгкая")
	diff_option.add_item("Нормальная")
	diff_option.add_item("Тяжёлая")
	diff_option.select(1)
	row.add_child(diff_option)
	vb.add_child(row)
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "Seed мира (пусто — случайный мир)"
	vb.add_child(seed_edit)
	vb.add_child(_button("ИГРАТЬ", _on_play))
	vb.add_child(_button("Выход", func(): get_tree().quit()))
	var help := _label(
		"Управление:\n" +
		"ЛКМ — выбрать / рамка;  ПКМ — приказ (идти, атаковать, добывать)\n" +
		"Стрелки или край экрана — камера;  колесо — зум;  Q/E или СКМ — поворот\n" +
		"A — атака-движение;  S — стоп;  H — к ратуше;  V — обучить юнита\n" +
		"Гоблин выбран: D — хижина, K — казармы, L — логово, T — башня, N — ратуша\n" +
		"Z — все воины;  X — все гоблины;  Ctrl+1..9 — группа;  1..9 — вызвать\n" +
		"Пробел — пауза;  +/- — скорость;  F — полный экран;  Esc — меню", 14)
	help.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
	vb.add_child(help)
	loading_label = _label("", 22)
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(loading_label)

func _build_end() -> void:
	var r := _center_panel(Color(0, 0, 0, 0.6))
	end_root = r[0]
	var vb: VBoxContainer = r[1]
	vb.custom_minimum_size = Vector2(420, 0)
	end_label = _label("", 30)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(end_label)
	vb.add_child(_button("В главное меню", func(): main.to_menu()))

func _build_pause() -> void:
	var r := _center_panel(Color(0, 0, 0, 0.55))
	pause_root = r[0]
	var vb: VBoxContainer = r[1]
	vb.custom_minimum_size = Vector2(320, 0)
	var l := _label("Пауза", 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l)
	vb.add_child(_button("Продолжить", func(): main.set_paused(false)))
	vb.add_child(_button("В главное меню", func(): main.to_menu()))

func set_game_ui(v: bool) -> void:
	for n in get_children():
		if n == overlay or n == menu_root or n == end_root or n == pause_root:
			continue
		n.visible = v
	overlay.visible = v
	menu_root.visible = not v
	end_root.visible = false
	pause_root.visible = false

func _on_play() -> void:
	var s := seed_edit.text.strip_edges()
	var sd := 0
	if s == "":
		sd = randi()
	elif s.is_valid_int():
		sd = int(s)
	else:
		sd = s.hash()
	var diffs := [0.7, 1.0, 1.4]
	loading_label.text = "Генерация мира..."
	main.start_game(sd, diffs[diff_option.selected])

func show_end(victory: bool, stats: String) -> void:
	end_label.text = ("ПОБЕДА!\n" if victory else "ПОРАЖЕНИЕ\n") + stats
	end_root.visible = true

func show_pause(v: bool) -> void:
	pause_root.visible = v

func msg(text: String, secs := 3.0) -> void:
	msg_label.text = text
	msg_timer = secs

func mouse_over_ui(p: Vector2) -> bool:
	var vh := get_viewport().get_visible_rect().size.y
	return p.y > vh - bottom.size.y or p.y < 36.0

# ---------- кнопки команд ----------

func _add_cmd(text: String, gold: int, wood: int, cb: Callable, tip := "", need := Callable()) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = text + ("\n%d зол  %d др" % [gold, wood] if (gold > 0 or wood > 0) else "")
	b.custom_minimum_size = Vector2(128, 54)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	cmd_grid.add_child(b)
	cmd_buttons.append({"btn": b, "g": gold, "w": wood, "need": need})

func rebuild_commands() -> void:
	for c in cmd_grid.get_children():
		c.queue_free()
	cmd_buttons.clear()
	var sel: Array = main.selected
	if sel.is_empty():
		return
	var first: Entity = sel[0]
	if first is Unit and first.team == 0:
		_add_cmd("Атака [A]", 0, 0, func(): main.begin_attack_move())
		_add_cmd("Стоп [S]", 0, 0, func(): main.cmd_stop())
		var has_gob := false
		for e in sel:
			if e is Unit and e.kind == "goblin":
				has_gob = true
		if has_gob:
			for bk in ["hut", "barracks", "den", "tower", "hall"]:
				var info: Dictionary = Data.BUILDINGS[bk]
				var req: String = info["req"]
				var need := Callable()
				if req != "":
					need = func(): return main.has_building(0, req, true)
				_add_cmd("%s [%s]" % [info["name"], info["key"]], info["gold"], info["wood"], func(): main.try_enter_build(bk), info["desc"], need)
	elif first is Building and first.team == 0:
		var b: Building = first
		if b.built:
			for uk in Data.BUILDINGS[b.kind]["produces"]:
				var ui: Dictionary = Data.UNITS[uk]
				_add_cmd("%s [V]" % ui["name"], ui["gold"], ui["wood"], func(): main.queue_unit(b, uk), "%s\nНаселение: %d" % [ui["desc"], ui["pop"]])
			if b.kind == "hall":
				for uk2 in ["dmg", "hp"]:
					var up: Dictionary = Data.UPGRADES[uk2]
					var lvl: int = main.upg_dmg[0] if uk2 == "dmg" else main.upg_hp[0]
					if lvl < int(up["max"]):
						_add_cmd(up["name"], int(up["gold"]) * (lvl + 1), int(up["wood"]) * (lvl + 1), func(): main.buy_upgrade(uk2))
			if not b.queue.is_empty():
				_add_cmd("Отмена", 0, 0, func(): main.cancel_queue(b))
			if b.kind != "tower":
				_add_cmd("Сбор: ПКМ", 0, 0, func(): msg("Нажмите ПКМ на карте или ресурсе — точка сбора"), "")

func refresh(delta: float) -> void:
	var g: int = main.gold[0]
	var w: int = main.wood[0]
	top_labels["gold"].text = "Золото: %d" % g
	top_labels["wood"].text = "Дерево: %d" % w
	top_labels["pop"].text = "Население: %d / %d" % [main.pop_used(0), main.pop_cap(0)]
	var t := int(main.game_time)
	top_labels["time"].text = "Время: %02d:%02d" % [t / 60, t % 60]
	top_labels["wave"].text = "Следующая волна: ~%d с" % maxi(0, int(main.ai.wave_timer)) if main.ai else ""
	top_labels["speed"].text = "Скорость ×%.1f%s" % [main.speed_mul, "  [ПАУЗА]" if main.paused else ""]
	if msg_timer > 0.0:
		msg_timer -= delta
		if msg_timer <= 0.0:
			msg_label.text = ""
	# сигнатура выбора для перестройки кнопок
	var sig := ""
	for e in main.selected:
		sig += "%d," % e.get_instance_id()
	var first_b = main.selected[0] if not main.selected.is_empty() else null
	if first_b is Building:
		sig += "q%d,%s,%d,%d" % [first_b.queue.size(), str(first_b.built), main.upg_dmg[0], main.upg_hp[0]]
	if sig != last_sig:
		last_sig = sig
		rebuild_commands()
	for e in cmd_buttons:
		var ok: bool = main.can_afford(0, e["g"], e["w"])
		var need: Callable = e["need"]
		if need.is_valid():
			ok = ok and need.call()
		e["btn"].disabled = not ok
	info_label.text = main.selection_text()
	overlay.queue_redraw()
	minimap.queue_redraw()
