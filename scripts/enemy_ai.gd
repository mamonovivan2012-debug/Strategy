class_name EnemyAI
extends RefCounted
## ИИ противника: абстрактная экономика, строит казармы/логова/башни, растит армию, шлёт волны.

var main: Main
var diff := 1.0
var gold := 250.0
var wood := 150.0
var think := 3.0
var wave_timer := 180.0
var wave_size := 4
var wave_no := 0
var home := Vector3.ZERO
var rally := Vector3.ZERO

func setup(m: Main, d: float) -> void:
	main = m
	diff = d
	home = main.base_pos[1]
	var dir := (main.base_pos[0] - home).normalized()
	var r := home + dir * 26.0
	var c := main.world.nearest_free(main.world.cell_of(r), main.world.cell_of(home), 12)
	rally = main.world.cell_center(c) if c.x >= 0 else home
	wave_timer = 210.0 / diff
	wave_size = 3 + int(diff * 2.0)

func on_spawn(u: Unit) -> void:
	var j := Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	u.cmd_move(rally + j)

func tick(dt: float) -> void:
	var t := main.game_time
	var inc := (3.0 + t / 100.0) * diff
	gold += inc * dt
	wood += inc * 0.7 * dt
	think -= dt
	if think <= 0.0:
		think = 2.5
		_decide()
	wave_timer -= dt
	if wave_timer <= 0.0:
		_launch_wave()
	main.upg_dmg[1] = clampi(int(t / (420.0 / diff)), 0, 3)
	main.upg_hp[1] = clampi(int(t / (480.0 / diff)), 0, 3)

func _count(kind: String, only_built := false) -> int:
	var n := 0
	for b in main.buildings:
		if b.team == 1 and b.alive and b.kind == kind and (b.built or not only_built):
			n += 1
	return n

func _pay(g: float, w: float) -> bool:
	if gold >= g and wood >= w:
		gold -= g
		wood -= w
		return true
	return false

func _try_build(kind: String, toward_enemy := false) -> bool:
	var info: Dictionary = Data.BUILDINGS[kind]
	if gold < float(info["gold"]) or wood < float(info["wood"]):
		return false
	var size: int = info["size"]
	var base_ang := atan2(main.base_pos[0].z - home.z, main.base_pos[0].x - home.x)
	for i in range(40):
		var ang := randf() * TAU
		var d := randf_range(10.0, 34.0)
		if toward_enemy:
			ang = base_ang + randf_range(-0.9, 0.9)
			d = randf_range(24.0, 38.0)
		var p := home + Vector3(cos(ang), 0, sin(ang)) * d
		var cell0 := main.cell0_for(p, size)
		if main.can_build(kind, cell0, 1) == "":
			gold -= float(info["gold"])
			wood -= float(info["wood"])
			main.place_building(kind, 1, cell0, false)
			return true
	return false

func _decide() -> void:
	var t := main.game_time
	var rax := _count("barracks")
	var want_rax := mini(4, 1 + int(t / 300.0 * diff))
	if rax < want_rax:
		_try_build("barracks")
	if t > 400.0 / diff and _count("barracks", true) > 0:
		var want_den := mini(3, 1 + int(t / 600.0))
		if _count("den") < want_den:
			_try_build("den")
	var want_tow := mini(5, int(t / 200.0 * diff))
	if _count("tower") < want_tow:
		_try_build("tower", true)
	var gob := 0
	for u in main.units:
		if u.team == 1 and u.kind == "goblin":
			gob += 1
	for b in main.buildings:
		if b.team != 1 or not b.alive or not b.built or b.queue.size() >= 2:
			continue
		var k := ""
		match b.kind:
			"barracks":
				k = "orc"
			"den":
				k = "troll"
			"hall":
				if gob < 3 + wave_no:
					k = "goblin"
		if k == "":
			continue
		var info: Dictionary = Data.UNITS[k]
		if _pay(float(info["gold"]), float(info["wood"])):
			b.queue.append(k)
	_defend()

func _defend() -> void:
	var threat := Vector3.ZERO
	var found := false
	for u in main.units:
		if u.team == 0 and u.alive and u.position.distance_to(home) < 55.0:
			threat = u.position
			found = true
			break
	if not found:
		return
	for u in main.units:
		if u.team == 1 and u.alive and u.state == Unit.S.IDLE:
			u.cmd_attack_move(threat)

func _launch_wave() -> void:
	var army: Array[Unit] = []
	for u in main.units:
		if u.team == 1 and u.alive:
			army.append(u)
	if army.size() < wave_size:
		wave_timer = 12.0
		return
	var tb := main.nearest_building(0, "", home)
	if tb == null:
		return
	wave_no += 1
	for u in army:
		u.cmd_attack_move(tb.position)
	wave_size = mini(45, wave_size + 2 + int(diff))
	wave_timer = maxf(60.0, 140.0 - wave_no * 6.0) / diff
	main.hud.msg("Волна врагов №%d идёт на вашу базу!" % wave_no, 5.0)
