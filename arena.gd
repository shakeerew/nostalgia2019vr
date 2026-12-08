extends Node3D
# Горилла-тэг в VR-очках на лесной карте: лава-гориллы заражают остальных.
# Всё живёт внутри этого узла и исчезает, когда выходишь: на город не влияет.
# Ходьба: руками, как в городе, или левым стиком (grip левой руки = бег).
const U = preload("res://u.gd")
const FX = preload("res://fx.gd")
const HALF := 11.0
const WALK := 3.0
const RUN := 5.5

const LAVA := Color(1.0, 0.33, 0.02)

var items: Node3D
var player: Node3D
var label: Label3D
var clock := 0.0
var runners: Array = []
var me_lava := false
var rounds := 0
var restart := 0.0
var grace := 0.0
var hand_glow: Array = []
var trunks: Array = []

func build() -> void:
	_block(Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), Color(0.2, 0.36, 0.17))
	for s in [-1.0, 1.0]:
		_block(Vector3(HALF * s, 1.5, 0), Vector3(0.4, 3, HALF * 2), Color(0.16, 0.2, 0.14))
		_block(Vector3(0, 1.5, HALF * s), Vector3(HALF * 2, 3, 0.4), Color(0.16, 0.2, 0.14))
	_forest()
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-55, 30, 0)
	lamp.light_energy = 0.6
	add_child(lamp)
	label = U.text(self, "", Vector3(0, 3.2, -4), 0.22)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# оранжевые метки на руках, пока ты лава (свои руки не перекрашиваем)
	for i in range(2):
		var glow := U.part(self, "ball", Vector3.ZERO, Vector3.ONE * 0.13, LAVA, true)
		glow.visible = false
		hand_glow.append(glow)
	for i in range(6):
		var g := U.gorilla(self, Color.from_hsv(0.3 + i * 0.12, 0.6, 0.85), false, true)
		g["dir"] = Vector3.BACK
		g["lava"] = false
		g["wait"] = 0.0
		g["old"] = {}
		runners.append(g)
	new_round()

func _block(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := U.solid(self, pos, size)
	U.part(body, "box", Vector3.ZERO, size, color)

func _forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2019
	var spots: Array = []
	while spots.size() < 22:
		var p := Vector3(rng.randf_range(-9.5, 9.5), 0, rng.randf_range(-9.5, 9.5))
		if p.length() < 2.5 or spots.any(func(q): return q.distance_to(p) < 2.2):
			continue
		spots.append(p)
		trunks.append(p)
		var body := U.solid(self, p + Vector3(0, 1.5, 0), Vector3(0.4, 3.0, 0.4))
		U.part(body, "cyl", Vector3.ZERO, Vector3(0.4, 3.0, 0.4), Color(0.36, 0.23, 0.13))
		for k in range(3):
			U.part(self, "cone", p + Vector3(0, 2.9 + k * 0.7, 0), Vector3(2.2 - k * 0.5, 1.3, 2.2 - k * 0.5), Color(0.06, 0.3 + k * 0.06, 0.15))
	# пни, камни и кусты: по ним можно лазить
	for i in range(8):
		var a := i * TAU / 8.0 + 0.2
		var p := Vector3(cos(a) * 5.0, 0, sin(a) * 5.0)
		if spots.any(func(q): return q.distance_to(p) < 1.2):
			continue
		_block(p + Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), Color(0.4, 0.28, 0.16) if i % 2 == 0 else Color(0.42, 0.43, 0.45))
	for i in range(30):
		U.part(self, "ball", Vector3(rng.randf_range(-10, 10), 0.15, rng.randf_range(-10, 10)), Vector3(0.7, 0.45, 0.7), Color(0.1, 0.42, 0.17))

# новый раунд: все чистые, одна случайная горилла лава
func new_round() -> void:
	me_lava = false
	restart = 0.0
	grace = 3.0
	for i in range(runners.size()):
		var g: Dictionary = runners[i]
		_clean(g)
		var a := i * TAU / runners.size()
		g["root"].position = Vector3(cos(a) * 8.0, 1.05, sin(a) * 8.0)
		g["dir"] = Vector3(-sin(a), 0, cos(a))
	infect(runners[randi() % runners.size()])

func _clean(g: Dictionary) -> void:
	for mi in g["old"]:
		mi.material_override = g["old"][mi]
	g["old"] = {}
	g["lava"] = false

func infect(g: Dictionary) -> void:
	if g["lava"]:
		return
	g["lava"] = true
	g["wait"] = 1.0
	for mi in g["root"].find_children("*", "MeshInstance3D", true, false):
		# глаза остаются белыми, всё остальное становится лавой
		if mi.material_override.albedo_color != Color.WHITE:
			g["old"][mi] = mi.material_override
			mi.material_override = U.mat(LAVA if mi.scale.x >= 0.12 or mi.mesh is CapsuleMesh else Color(0.35, 0.05, 0.0), true)
	FX.play(items, "no", g["root"].global_position)
	_check_end()

func infect_me() -> void:
	if me_lava:
		return
	me_lava = true
	for h in player.hands:
		player.buzz(h, 1.0, 0.25)
	FX.play(items, "no", player.camera.global_position)
	_check_end()

func lava_count() -> int:
	return runners.filter(func(g): return g["lava"]).size()

func _check_end() -> void:
	if me_lava and lava_count() == runners.size() and restart <= 0.0:
		rounds += 1
		restart = 5.0
	_info()

func _info() -> void:
	var line := "Все стали лавой! Новый раунд..." if restart > 0.0 else ("ТЫ ЛАВА: догоняй!" if me_lava else "Убегай от лавы!")
	label.text = "Горилла-тэг: лес\n%s\nЛава: %d из %d  Раундов: %d\nЛевый стик: идти, левый grip: бег\nB или Y: в меню" % [
		line, lava_count() + int(me_lava), runners.size() + 1, rounds]

func _walk(delta: float) -> void:
	var left: Node3D = player.hands[0]["grip"]
	var stick: Vector2 = left.get_vector2("primary")
	if stick.length() < 0.2:
		return
	var yaw := Basis(Vector3.UP, player.camera.global_rotation.y)
	var speed := RUN if left.get_float("grip") > 0.6 else WALK
	player.move_and_collide(yaw * Vector3(stick.x, 0, -stick.y) * speed * delta)

func update(delta: float) -> void:
	clock += delta
	grace = maxf(grace - delta, 0.0)
	_walk(delta)
	# не даём упасть или выбраться за стены
	var me := to_local(player.camera.global_position)
	if me.y < -2.0 or absf(me.x) > HALF or absf(me.z) > HALF:
		player.global_position += Vector3(-me.x, 1.2 - me.y, -me.z)
		player.reset_motion()
		me = to_local(player.camera.global_position)
	for i in range(2):
		hand_glow[i].visible = me_lava
		hand_glow[i].global_position = player.fingertip(player.hands[i])
	if restart > 0.0:
		restart -= delta
		if restart <= 0.0:
			new_round()
		return
	for g in runners:
		_move(g, delta, me)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _move(g: Dictionary, delta: float, me: Vector3) -> void:
	var root: Node3D = g["root"]
	var here := root.position
	g["wait"] = maxf(g["wait"] - delta, 0.0)
	var want: Vector3 = g["dir"]
	var speed := 1.2
	if g["lava"]:
		# лава гонится за ближайшим чистым (игрок тоже цель)
		var best := 99.0
		var goal := here
		if not me_lava and grace <= 0.0:
			best = _flat(here, me)
			goal = me
		for other in runners:
			if not other["lava"] and _flat(here, other["root"].position) < best:
				best = _flat(here, other["root"].position)
				goal = other["root"].position
		if best < 99.0:
			want = goal - here
			speed = 3.1
		if g["wait"] > 0.0:
			speed = 0.0
	else:
		for other in runners:
			if other["lava"] and _flat(here, other["root"].position) < 5.0:
				want = here - other["root"].position
				speed = 2.0
		if me_lava and _flat(here, me) < 5.0:
			want = here - me
			speed = 2.0
	want.y = 0
	var dir: Vector3 = g["dir"].lerp(want.normalized(), minf(delta * 4.0, 1.0)).normalized()
	var next := here + dir * speed * delta
	if absf(next.x) > HALF - 1.0:
		dir.x = -signf(next.x)
	if absf(next.z) > HALF - 1.0:
		dir.z = -signf(next.z)
	g["dir"] = dir.normalized()
	# гориллы обходят стволы, а не проходят насквозь
	for t in trunks:
		var off := Vector3(next.x - t.x, 0, next.z - t.z)
		if off.length() < 0.55:
			var push := off.normalized() * 0.55
			next.x = t.x + push.x
			next.z = t.z + push.z
	root.position.x = clampf(next.x, -HALF + 0.8, HALF - 0.8)
	root.position.z = clampf(next.z, -HALF + 0.8, HALF - 0.8)
	root.rotation.y = atan2(-dir.x, -dir.z)
	var s := sin(clock * 10.0) if speed > 0.0 else 0.0
	g["legs"][0].rotation.x = s * 0.6
	g["legs"][1].rotation.x = -s * 0.6
	g["arms"][0].rotation.x = s * 0.7
	g["arms"][1].rotation.x = -s * 0.7
	# касания: лава заражает NPC и игрока, лава-игрок заражает рукой
	if g["lava"] and g["wait"] <= 0.0:
		for other in runners:
			if not other["lava"] and _flat(root.position, other["root"].position) < 0.7:
				infect(other)
		if not me_lava and grace <= 0.0 and _flat(root.position, me) < 0.7 and absf(me.y - root.position.y) < 1.0:
			infect_me()
	for h in player.hands:
		if player.fingertip(h).distance_to(root.global_position + Vector3(0, -0.2, 0)) < 0.45:
			if me_lava and not g["lava"]:
				player.buzz(h, 0.8, 0.1)
				infect(g)
			elif g["lava"] and not me_lava and grace <= 0.0:
				infect_me()
