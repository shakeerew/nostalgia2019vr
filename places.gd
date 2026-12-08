extends Node3D
# Батутный центр, аэропорт с самолётами и Москва-Сити.
const U = preload("res://u.gd")
const FX = preload("res://fx.gd")
const Models = preload("res://models.gd")
const FLIGHT := 10.0
const CYCLE := 60.0  # рейсы по общему времени: вылет в конце каждой минуты
const MALL := Vector3(100, 0, 10)
const PARK := Vector3(100, 20, 10)  # батуты теперь на верхнем этаже ТЦ
const FLOOR_H := 5.0
const AIRPORT := Vector3(-170, 0, 12)
const CITY := Vector3(700, 0, 0)
const APT := Vector3(-100, 0, 62)

var world: Node3D
var planes: Array = []
var flight: Dictionary = {}
var portal := Vector3.ZERO
var portal_plane: Dictionary = {}
var portal_wait := 0.0
var balloons: Array = []
var spinner: Node3D
var lifts: Array = []
var phase_offset := 0.0

func build() -> void:
	_mall_tower()
	_airport()
	_moscow()
	_gate_signs()
	_apartments()

var escalators: Array = []
var fishes: Array = []

# ---------- ТЦ: 5 этажей, лифт, эскалаторы, океанариум, батуты и подземная парковка ----------
func _mall_tower() -> void:
	var p := MALL
	var steel := Color(0.2, 0.2, 0.24)
	var shell := Color(0.82, 0.8, 0.76)
	var names := ["", "Этаж 2: кафе и отдых", "Этаж 3: ОКЕАНАРИУМ", "Этаж 4: игровая зона", "Этаж 5: БАТУТНЫЙ ЦЕНТР"]
	for f in range(1, 5):
		var y0 := f * FLOOR_H
		var h := 9.0 if f == 4 else FLOOR_H
		# плита с проёмом под эскалаторы (x 14.6..21.4, z -13..0.5)
		world.wall(p + Vector3(-3.7, y0 - 0.15, 0), Vector3(36.6, 0.3, 30), Color(0.75, 0.72, 0.68), "tile")
		world.wall(p + Vector3(21.7, y0 - 0.15, 0), Vector3(0.6, 0.3, 30), Color(0.75, 0.72, 0.68), "tile")
		world.wall(p + Vector3(18, y0 - 0.15, -14), Vector3(7.2, 0.3, 2), Color(0.75, 0.72, 0.68), "tile")
		world.wall(p + Vector3(18, y0 - 0.15, 7.75), Vector3(7.2, 0.3, 14.5), Color(0.75, 0.72, 0.68), "tile")
		for side in [[Vector3(-22, 0, 0), Vector3(0.3, h, 30)], [Vector3(22, 0, 0), Vector3(0.3, h, 30)], [Vector3(0, 0, 15), Vector3(44, h, 0.3)], [Vector3(0, 0, -15), Vector3(44, h, 0.3)]]:
			var along_x: bool = side[1].x > 1.0
			var length: float = side[1].x if along_x else side[1].z
			var wy := y0 + 1.0
			world.wall(p + side[0] + Vector3(0, y0 + 0.45, 0), Vector3(length, 0.9, 0.3) if along_x else Vector3(0.3, 0.9, length), shell)
			world.wall(p + side[0] + Vector3(0, y0 + h - 0.5, 0), Vector3(length, 1.0, 0.3) if along_x else Vector3(0.3, 1.0, length), shell)
			var gs := Vector3(length, h - 1.9, 0.08) if along_x else Vector3(0.08, h - 1.9, length)
			var pane := U.solid(world, p + side[0] + Vector3(0, y0 + 0.9 + (h - 1.9) / 2, 0), gs)
			U.part(pane, "box", Vector3.ZERO, gs, Color(0.6, 0.82, 1.0, 0.22))
		for x in [-14.0, -2.0, 10.0]:
			for z in [-5.0, 7.0]:
				world.add_lamp("", p + Vector3(x, y0 + h - 0.12, z), Vector3(1.6, 0.05, 1.6), 11.0, 0.7)
		U.text(world, names[f], p + Vector3(0, y0 + h - 1.6, 14.7), 0.6, Color(0.2, 0.25, 0.4), 180)
		indoorize(p + Vector3(-22, y0, -15), Vector3(44, h, 30))
	world.wall(p + Vector3(0, 29.2, 0), Vector3(44.6, 0.4, 30.6), Color(0.5, 0.48, 0.46))
	U.text(world, "ТЦ 2019", p + Vector3(0, 31, -15.5), 3.0, Color(1, 0.45, 0.1), 180)
	# эскалаторы: вверх (x=16.3) и вниз (x=19.3)
	for f in range(4):
		var y0 := f * FLOOR_H
		_escalator(p + Vector3(16.3, y0, -12.8), p + Vector3(16.3, y0 + FLOOR_H, 0.0), 1.0)
		_escalator(p + Vector3(19.3, y0, -12.8), p + Vector3(19.3, y0 + FLOOR_H, 0.0), -1.0)
	# лифт: панель на каждом этаже и под землёй
	for f in range(-1, 5):
		var y0 := f * FLOOR_H if f >= 0 else -12.0
		var panel := U.node(self, p + Vector3(-21.7, y0 + 1.2, -12))
		panel.rotation.y = PI / 2
		for k in range(-1, 5):
			var label := "Парковка" if k < 0 else ("Этаж %d" % (k + 1))
			var dest := p + Vector3(-19, (k * FLOOR_H if k >= 0 else -12.0) + 0.4, -10)
			world.items.button(panel, Vector3(0, (3 - k) * 0.2, 0), Vector3(0.5, 0.17, 0.06), Color(0.85, 0.6, 0.1) if k != f else Color(0.3, 0.6, 0.35), label, ride.bind(dest))
	_aquarium(p + Vector3(0, 2 * FLOOR_H, 0))
	_play_floor(p + Vector3(0, 3 * FLOOR_H, 0))
	_food_floor(p + Vector3(0, FLOOR_H, 0))
	# батуты
	var top := p + Vector3(0, 4 * FLOOR_H, 0)
	for x in [-14.0, -7.0, 0.0, 7.0]:
		for z in [-2.0, 6.0]:
			var q: Vector3 = top + Vector3(x, 0, z)
			world.st("cyl", q + Vector3(0, 0.06, 0), Vector3(5, 0.1, 5), Color(0.1, 0.3, 0.9))
			world.st("cyl", q + Vector3(0, 0.12, 0), Vector3(4, 0.03, 4), Color(0.08, 0.08, 0.1))
			world.trampolines.append(AABB(q + Vector3(-2.2, -1, -2.2), Vector3(4.4, 2.2, 4.4)))
	world.trampolines.append(AABB(top + Vector3(-2.2, -1, -4.2), Vector3(4.4, 2.2, 4.4)))
	U.text(world, "БАТУТНЫЙ ЦЕНТР", top + Vector3(0, 6.5, 14.6), 1.4, Color(1, 0.6, 0.15), 180)
	_underground(p)
	_trampoline_extras(top)

# разнообразие батутного центра: платформы, поролоновая яма, стенки, кольца, препятствия
func _trampoline_extras(top: Vector3) -> void:
	var pads := [Color(0.95, 0.3, 0.35), Color(0.2, 0.75, 0.4), Color(0.95, 0.8, 0.15), Color(0.6, 0.35, 0.9)]
	# ступенчатые платформы для прыжков
	for i in range(5):
		var c: Color = pads[i % 4]
		world.wall(top + Vector3(-18 + i * 1.8, 0.3 + i * 0.3, -10.5), Vector3(1.8, 0.6 + i * 0.6, 3.0), c)
	# большая батутная «стена» с мягкими матами
	for k in range(6):
		world.wall(top + Vector3(-21.5, 1.6, -12 + k * 2.2), Vector3(0.6, 3.2, 2.1), pads[k % 4])
	# поролоновая яма из цветных кубов
	world.st("box", top + Vector3(9, -0.23, -9), Vector3(8, 0.5, 6), Color(0.2, 0.25, 0.4))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in range(70):
		var q := top + Vector3(9 + rng.randf_range(-3.6, 3.6), 0.12 + rng.randf() * 0.1, -9 + rng.randf_range(-2.6, 2.6))
		world.st("box", q, Vector3.ONE * rng.randf_range(0.4, 0.7), pads[rng.randi() % 4])
	world.trampolines.append(AABB(top + Vector3(5, -0.6, -12), Vector3(8, 1.6, 6)))
	# малые круглые батуты и длинная дорожка
	for k in range(4):
		var q := top + Vector3(-17 + k * 2.6, 0, 11.5)
		world.st("cyl", q + Vector3(0, 0.06, 0), Vector3(2.2, 0.1, 2.2), pads[k])
		world.st("cyl", q + Vector3(0, 0.12, 0), Vector3(1.7, 0.03, 1.7), Color(0.08, 0.08, 0.1))
		world.trampolines.append(AABB(q + Vector3(-1.0, -1, -1.0), Vector3(2.0, 2.2, 2.0)))
	world.st("box", top + Vector3(9.5, 0.06, 8), Vector3(5, 0.1, 12), Color(0.1, 0.3, 0.9))
	world.st("box", top + Vector3(9.5, 0.12, 8), Vector3(4.5, 0.03, 11.5), Color(0.08, 0.08, 0.1))
	world.trampolines.append(AABB(top + Vector3(7.2, -1, 2.2), Vector3(4.6, 2.2, 11.6)))
	# баскетбольные кольца над батутами
	for x in [-14.0, 14.0]:
		world.st("cyl", top + Vector3(x, 1.5, 14.3), Vector3(0.12, 3.0, 0.12), Color(0.8, 0.8, 0.85), true)
		world.st("box", top + Vector3(x, 3.1, 14.2), Vector3(1.4, 0.9, 0.08), Color.WHITE)
		world.st("cyl", top + Vector3(x, 2.85, 13.7), Vector3(0.5, 0.04, 0.5), Color(1, 0.4, 0.1))
	# цветные прожекторы и разметка
	for k in range(6):
		world.add_lamp("", top + Vector3(-18 + k * 7.2, 8.7, 0), Vector3(1.2, 0.05, 1.2), 12.0, 0.6)
	for x in [-18.0, -4.0, 6.0]:
		world.st("box", top + Vector3(x, 0.02, 2), Vector3(0.15, 0.01, 22), pads[int(x + 18) % 4])
	U.text(world, "Зона прыжков", top + Vector3(0, 4, -14.6), 0.5, Color(1, 0.9, 0.4), 0)
	U.text(world, "Поролоновая яма", top + Vector3(9, 2.5, -12), 0.3, Color.WHITE, 0)

	_playground(top)

func _playground(top: Vector3) -> void:
	var pads := [Color(0.95, 0.3, 0.35), Color(0.2, 0.75, 0.4), Color(0.95, 0.8, 0.15), Color(0.6, 0.35, 0.9)]
	# ограждение у проёма эскалаторов, чтобы не падать вниз
	world.wall(top + Vector3(14.3, 0.55, -6.25), Vector3(0.2, 1.1, 13.5), Color(0.25, 0.45, 0.85))
	# скалодром
	world.wall(top + Vector3(0, 2.0, -14.4), Vector3(7, 4.0, 0.4), Color(0.45, 0.47, 0.55))
	for i in range(24):
		world.wall(top + Vector3(-3.0 + (i % 6) * 1.2 + (i / 6 % 2) * 0.3, 0.6 + (i / 6) * 0.9, -14.1), Vector3(0.25, 0.15, 0.25), pads[i % 4])
	U.text(world, "СКАЛОДРОМ", top + Vector3(0, 4.5, -14.2), 0.35, Color(1, 0.9, 0.4))
	# рукоход
	for z in [11.0, 13.0]:
		for x in [-3.0, 5.0]:
			world.wall(top + Vector3(x, 1.2, z), Vector3(0.14, 2.4, 0.14), Color(0.8, 0.8, 0.85))
		world.wall(top + Vector3(1, 2.4, z), Vector3(8.14, 0.1, 0.1), Color(0.8, 0.8, 0.85))
	for i in range(11):
		world.wall(top + Vector3(-2.6 + i * 0.72, 2.4, 12), Vector3(0.08, 0.08, 2.0), pads[i % 4])
	# мягкие столбики разной высоты
	for i in range(9):
		var h := 0.5 + (i * 7 % 5) * 0.3
		var q := top + Vector3(14.5 + (i % 3) * 2.2, h / 2, 3.5 + (i / 3) * 2.6)
		world.wall(q, Vector3(0.9, h, 0.9), pads[i % 4])
	# вращающаяся мягкая балка (только для вида и касаний)
	spinner = U.node(self, top + Vector3(-7, 0.9, 2))
	U.part(spinner, "box", Vector3.ZERO, Vector3(5.5, 0.3, 0.3), pads[0])
	U.part(spinner, "cyl", Vector3(0, -0.45, 0), Vector3(0.4, 0.9, 0.4), pads[2])
	# шарики над батутами
	for i in range(14):
		var node := U.node(self, top + Vector3(-15 + (i % 7) * 3.8, 2.4 + (i * 3 % 4) * 0.6, -1.0 + (i / 7) * 6.0))
		U.part(node, "ball", Vector3.ZERO, Vector3(0.4, 0.5, 0.4), pads[i % 4])
		balloons.append({"node": node, "wait": 0.0})
	U.text(world, "Лопай шарики в прыжке!", top + Vector3(-8, 5.2, 14.6), 0.4, Color.WHITE, 180)
	# мячи, которые можно брать и кидать
	for i in range(8):
		var ball := Models.build("toyball", world.items)
		ball.position = top + Vector3(-1.5 + (i % 4) * 0.5, 0.2, -8.0 + (i / 4) * 0.5)
		world.items.add_grab("toyball", ball)

func indoorize(pos: Vector3, size: Vector3) -> void:
	world.indoor.append(AABB(pos, size))

func _escalator(a: Vector3, b: Vector3, dir: float) -> void:
	var length := a.distance_to(b)
	var angle := atan2(b.y - a.y, b.z - a.z)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 0.3, length)
	cs.shape = shape
	body.add_child(cs)
	body.position = (a + b) / 2 - Vector3(0, 0.15, 0)
	body.rotation.x = -angle
	add_child(body)
	U.part(body, "box", Vector3.ZERO, shape.size, Color(0.3, 0.3, 0.34))
	for k in range(int(length / 0.45)):
		U.part(body, "box", Vector3(0, 0.16, -length / 2 + 0.3 + k * 0.45), Vector3(2.0, 0.02, 0.06), Color(0.8, 0.8, 0.85))
	for s in [-1.1, 1.1]:
		U.part(body, "box", Vector3(s, 0.55, 0), Vector3(0.08, 0.8, length), Color(0.55, 0.78, 0.95, 0.5))
		U.part(body, "box", Vector3(s, 0.97, 0), Vector3(0.12, 0.06, length), Color(0.1, 0.1, 0.12))
	escalators.append({"a": a, "b": b, "dir": dir})

func _underground(p: Vector3) -> void:
	var y := -12.0
	U.solid(world, p + Vector3(0, y - 0.25, 0), Vector3(44, 0.5, 30))
	U.solid(world, p + Vector3(0, y + 5.6, 0), Vector3(44, 0.4, 30))
	world.st("box", p + Vector3(0, y + 0.01, 0), Vector3(44, 0.02, 30), Color(0.22, 0.23, 0.27), false, false, "asphalt")
	for s in [[Vector3(-22, 0, 0), Vector3(0.3, 5.6, 30)], [Vector3(22, 0, 0), Vector3(0.3, 5.6, 30)], [Vector3(0, 0, 15), Vector3(44, 5.6, 0.3)], [Vector3(0, 0, -15), Vector3(44, 5.6, 0.3)]]:
		U.solid(world, p + s[0] + Vector3(0, y + 2.8, 0), s[1])
		world.st("box", p + s[0] + Vector3(0, y + 2.8, 0), s[1] + Vector3(0.02, 0.0, 0.02), Color(0.45, 0.45, 0.5), false, false, "plaster")
	var colors := [Color(0.85, 0.1, 0.1), Color(0.1, 0.3, 0.85), Color(0.95, 0.72, 0.1), Color(0.9, 0.9, 0.92), Color(0.1, 0.1, 0.12)]
	for r in range(2):
		for i in range(8):
			var at := p + Vector3(-17 + i * 5.0, y, -7 + r * 14.0)
			world.st("box", at + Vector3(2.5, 0.02, 0), Vector3(0.12, 0.01, 5), Color.WHITE)
			if (i * 3 + r * 5) % 4 != 0:
				var car := U.node(self, at)
				car.rotation.y = 0.0 if r == 0 else PI
				Models.car_variant(car, colors[(i + r) % 5], (i + r) % 3)
				U.solid(world, at + Vector3(0, 0.8, 0), Vector3(1.9, 1.5, 4.0))
	for x in [-10.0, 0.0, 10.0]:
		for z in [-7.0, 7.0]:
			world.st("box", p + Vector3(x, y + 2.8, z), Vector3(0.9, 5.6, 0.9), Color(0.55, 0.55, 0.6))
	for x in [-15.0, -5.0, 5.0, 15.0]:
		for z in [-8.0, 0.0, 8.0]:
			world.add_lamp("", p + Vector3(x, y + 5.3, z), Vector3(1.4, 0.05, 0.4), 9.0, 0.6)
	U.text(world, "ПОДЗЕМНАЯ ПАРКОВКА", p + Vector3(0, y + 4.3, 14.7), 0.5, Color(1, 0.9, 0.3), 180)
	world.indoor.append(AABB(p + Vector3(-22, y, -15), Vector3(44, 6, 30)))

func _food_floor(p: Vector3) -> void:
	for x in [-16.0, -8.0, 0.0, 8.0]:
		for z in [4.0, 9.0]:
			world._table(p + Vector3(x, 0, z))
	var shops := [
		["mall_bakery", -15.0, "Пекарня", [["Булочка", 60, "bun"], ["Пончик", 80, "donut"], ["Пицца", 180, "pizza"]]],
		["mall_sushi", -5.0, "Суши", [["Роллы", 220, "sushi"], ["Суши-сет", 350, "sushi_set"], ["Сок", 50, "juice"]]],
		["mall_coffee", 5.0, "Кофе", [["Кофе", 90, "coffee"], ["Пончик", 80, "donut"], ["Мороженое", 60, "icecream"]]]]
	for e in shops:
		var q := p + Vector3(e[1], 0, -9)
		world.wall(q + Vector3(0, 0.55, 0), Vector3(4, 1.1, 1.2), Color(0.85, 0.5, 0.2), "wood")
		U.text(world, e[2], q + Vector3(0, 2.5, -0.7), 0.45, Color.WHITE)
		world.add_desk(e[0], q, Vector3(0, 0, 1), 1.1, 1.2)
		world.items._stand_at(e[0], e[3])
		# витрина с едой по бокам от кассы
		for k in range(4):
			var food := Models.build(e[3][k % 2][2], self)
			food.position = q + Vector3([-1.6, -1.1, 1.1, 1.6][k], 1.18, 0.2)
	world.tree(p + Vector3(-19, 0, 12), 1.4)

func _play_floor(p: Vector3) -> void:
	for x in [-16.0, -8.0, 0.0, 8.0]:
		world.wall(p + Vector3(x, 0.9, 11.5), Vector3(2.0, 1.8, 1.0), Color(0.15 + x * 0.01 + 0.15, 0.2, 0.55))
		world.st("box", p + Vector3(x, 1.4, 10.98), Vector3(1.6, 0.9, 0.03), Color(0.3, 0.9, 0.6), false, true)
	world.wall(p + Vector3(-8, 0.35, 0), Vector3(14, 0.7, 0.9), Color(0.25, 0.22, 0.3))
	for x in [-14.0, -8.0, -2.0]:
		world.wall(p + Vector3(x, 0.5, -4), Vector3(0.9, 1.0, 0.9), Color(0.7, 0.2, 0.3))
	U.text(world, "ИГРОВАЯ ЗОНА 2019", p + Vector3(-8, 3.2, -7), 0.6, Color(0.4, 1, 0.7))

# ---------- океанариум ----------
func _aquarium(p: Vector3) -> void:
	var water := Color(0.1, 0.45, 0.78, 0.38)
	_tank(p + Vector3(0, 0, 12.2), Vector3(34, 3.8, 5.6), 12, 0)
	_tank(p + Vector3(-19.8, 0, -1.5), Vector3(4.4, 3.8, 20), 7, 1)
	_tank(p + Vector3(19.8, 0, 8.0), Vector3(4.4, 3.8, 11.5), 6, 2)
	# круглый центральный аквариум с медузами
	var c := p + Vector3(-4, 0, -2)
	var glass := U.solid(world, c + Vector3(0, 1.9, 0), Vector3(4.6, 3.8, 4.6))
	U.part(glass, "cyl", Vector3.ZERO, Vector3(4.6, 3.8, 4.6), Color(0.15, 0.5, 0.85, 0.3))
	world.add_lamp("", c + Vector3(0, 4.1, 0), Vector3(0.6, 0.05, 0.6), 6.0, 0.7)
	for i in range(6):
		_fish(c + Vector3(0, 1.9, 0), 4, 1.4, Vector3(1.3, 1.4, 1.3), i)
	U.text(world, "Океанариум 2019", p + Vector3(0, 4.2, -14.6), 0.6, Color(0.7, 0.95, 1), 0)
	world.add_lamp("", p + Vector3(0, 4.7, 0), Vector3(1, 0.05, 1), 14.0, 0.6)

func _tank(c: Vector3, size: Vector3, count: int, theme: int) -> void:
	var water_c := Color(0.08, 0.42, 0.75, 0.33)
	var glass := U.solid(world, c + Vector3(0, size.y / 2 + 0.2, 0), size)
	U.part(glass, "box", Vector3.ZERO, size, water_c)
	world.wall(c + Vector3(0, 0.1, 0), size + Vector3(0.2, 0.2, 0.2) - Vector3(0, size.y, 0), Color(0.85, 0.78, 0.55), "snow")
	world.add_lamp("", c + Vector3(0, size.y + 0.4, 0), Vector3(size.x * 0.5, 0.05, size.z * 0.5), 9.0, 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.x * 7 + c.z * 3) + theme
	var cols := [Color(0.95, 0.3, 0.4), Color(0.95, 0.55, 0.15), Color(0.6, 0.3, 0.8), Color(0.2, 0.8, 0.5)]
	for i in range(int(size.x * size.z / 7.0)):
		var q := c + Vector3(rng.randf_range(-size.x / 2 + 0.4, size.x / 2 - 0.4), 0.25, rng.randf_range(-size.z / 2 + 0.4, size.z / 2 - 0.4))
		var col: Color = cols[rng.randi() % 4]
		match rng.randi() % 3:
			0:
				world.st("cone", q + Vector3(0, 0.3, 0), Vector3(0.3, 0.6, 0.3), col)
			1:
				for k in range(4):
					world.st("cyl", q + Vector3(k * 0.1 - 0.15, 0.3 + (k % 2) * 0.12, 0), Vector3(0.05, 0.5 + (k % 2) * 0.25, 0.05), col)
			_:
				world.st("ball", q + Vector3(0, 0.15, 0), Vector3(0.5, 0.3, 0.45), Color(0.4, 0.4, 0.42))
	for i in range(count):
		var kind: int = [0, 1, 2, 3, 5, 1, 0, 2][i % 8] if theme != 2 else [3, 5, 1, 2, 0, 4][i % 6]
		_fish(c + Vector3(0, size.y / 2 + 0.3, 0), kind, rng.randf_range(0.8, 1.5), Vector3(size.x / 2 - 0.8, size.y / 2 - 0.6, size.z / 2 - 0.8), i)

# рыба: 0 клоун, 1 хирург (синяя), 2 ангел, 3 акула, 4 медуза, 5 скат
func _fish(centre: Vector3, kind: int, k: float, area: Vector3, seed: int) -> void:
	var n := U.node(self, centre)
	var body: Color = [Color(1.0, 0.45, 0.05), Color(0.15, 0.4, 0.95), Color(0.95, 0.85, 0.4), Color(0.45, 0.5, 0.58), Color(0.85, 0.6, 0.95, 0.55), Color(0.5, 0.45, 0.4)][kind]
	var tail := U.node(n, Vector3(0, 0, 0.3 * k))
	var sz := Vector3(0.14, 0.18, 0.42) * k
	match kind:
		3:
			sz = Vector3(0.32, 0.34, 1.3) * k
			U.part(n, "ball", Vector3.ZERO, sz, body)
			U.part(n, "ball", Vector3(0, -0.05 * k, -0.2 * k), Vector3(0.28, 0.2, 0.9) * k, Color(0.9, 0.92, 0.95))
			U.part(n, "cone", Vector3(0, 0.3 * k, 0.05 * k), Vector3(0.28, 0.4, 0.28) * k, body.darkened(0.15))
			U.part(tail, "cone", Vector3(0, 0.15 * k, 0.3 * k), Vector3(0.3, 0.55, 0.12) * k, body.darkened(0.1)).rotation.x = PI / 2 - 0.5
			U.part(tail, "cone", Vector3(0, -0.12 * k, 0.28 * k), Vector3(0.2, 0.3, 0.1) * k, body.darkened(0.1)).rotation.x = -PI / 2 + 0.5
			for s in [-1.0, 1.0]:
				U.part(n, "cone", Vector3(s * 0.25 * k, -0.12 * k, -0.2 * k), Vector3(0.1, 0.5, 0.2) * k, body.darkened(0.1)).rotation.z = s * 1.25
		4:
			U.part(n, "ball", Vector3.ZERO, Vector3(0.5, 0.36, 0.5) * k, body)
			for t in range(8):
				var a := t * TAU / 8.0
				U.part(tail, "cyl", Vector3(cos(a) * 0.16 * k, -0.3 * k, sin(a) * 0.16 * k), Vector3(0.015, 0.45, 0.015) * k, Color(0.9, 0.7, 1.0, 0.5))
		5:
			U.part(n, "ball", Vector3.ZERO, Vector3(0.9, 0.07, 0.75) * k, body)
			U.part(n, "ball", Vector3(0, 0.05 * k, -0.2 * k), Vector3(0.22, 0.12, 0.25) * k, body.lightened(0.1))
			U.part(tail, "cyl", Vector3(0, 0, 0.7 * k), Vector3(0.025, 0.9, 0.025) * k, body.darkened(0.2)).rotation.x = PI / 2
			for s in [-1.0, 1.0]:
				U.part(n, "ball", Vector3(s * 0.45 * k, 0, 0.1 * k), Vector3(0.5, 0.04, 0.4) * k, body)
		_:
			U.part(n, "ball", Vector3.ZERO, sz, body)
			if kind == 0:
				for z in [-0.12, 0.08]:
					U.part(n, "ball", Vector3(0, 0, z * k), Vector3(0.145, 0.185, 0.04) * k, Color.WHITE)
			if kind == 1:
				U.part(n, "ball", Vector3(0, 0.02 * k, 0.06 * k), Vector3(0.145, 0.04, 0.3) * k, Color(0.05, 0.05, 0.1))
			if kind == 2:
				U.part(n, "ball", Vector3.ZERO, Vector3(0.05, 0.42, 0.3) * k, Color(0.9, 0.9, 0.95))
			U.part(n, "cone", Vector3(0, 0.17 * k, 0), Vector3(0.04, 0.2, 0.3) * k, body.darkened(0.2))
			U.part(tail, "cone", Vector3(0, 0, 0.12 * k), Vector3(0.04, 0.26, 0.2) * k, Color(1, 0.85, 0.2) if kind == 1 else body.darkened(0.1)).rotation.x = PI / 2
			for s in [-1.0, 1.0]:
				U.part(n, "ball", Vector3(s * 0.075 * k, 0.03 * k, -0.15 * k), Vector3(0.03, 0.04, 0.03) * k, Color.WHITE)
				U.part(n, "ball", Vector3(s * 0.082 * k, 0.03 * k, -0.158 * k), Vector3(0.015, 0.02, 0.015) * k, Color.BLACK)
				U.part(n, "ball", Vector3(s * 0.1 * k, -0.04 * k, 0.0), Vector3(0.02, 0.1, 0.12) * k, body.darkened(0.15)).rotation.z = s * 0.5
	fishes.append({"node": n, "tail": tail, "centre": centre, "area": area, "speed": 0.35 + (seed % 5) * 0.07 + (0.1 if kind == 3 else 0.0), "phase": seed * 1.7, "kind": kind})

func _update_fish() -> void:
	var t: float = world.now()
	for f in fishes:
		var a: float = t * f["speed"] + f["phase"]
		var area: Vector3 = f["area"]
		var pos := Vector3(cos(a) * area.x, sin(a * 1.6 + f["phase"]) * area.y * 0.8, sin(a * 0.9) * area.z)
		var ahead := Vector3(-sin(a) * area.x, cos(a * 1.6 + f["phase"]) * area.y * 1.28 * 0.1, cos(a * 0.9) * 0.9 * area.z)
		var n: Node3D = f["node"]
		n.position = f["centre"] + pos
		if f["kind"] == 4:
			n.position.y = f["centre"].y + sin(t * 1.2 + f["phase"]) * area.y * 0.8
			f["tail"].scale.y = 1.0 + sin(t * 3.0 + f["phase"]) * 0.12
		else:
			n.rotation.y = atan2(-ahead.x, -ahead.z)
			f["tail"].rotation.y = sin(t * 7.0 + f["phase"]) * (0.5 if f["kind"] != 5 else 0.2)

func _escalator_ride(delta: float) -> void:
	var player: Node3D = world.player
	if player.frozen:
		return
	var feet := player.global_position
	for e in escalators:
		var d: Vector3 = e["b"] - e["a"]
		var t: float = (feet - e["a"]).dot(d) / d.length_squared()
		if t > 0.0 and t < 1.0 and absf(feet.x - e["a"].x) < 1.1 and absf(feet.y - (e["a"].y + d.y * t)) < 0.7:
			player.global_position += d.normalized() * e["dir"] * 1.4 * delta
			return

# самолёт, нос смотрит в -X
func _plane(pos: Vector3, to_city: bool) -> void:
	var n := U.node(self, pos)
	var white := Color(0.93, 0.94, 0.97)
	var stripe := Color(0.15, 0.35, 0.8)
	# салон открыт изнутри: пол, борта с окнами, крыша
	U.part(n, "box", Vector3(0, 1.0, 0), Vector3(12, 0.15, 2.6), Color(0.35, 0.37, 0.45))
	for z in [-1.35, 1.35]:
		U.part(n, "box", Vector3(0, 1.45, z), Vector3(12, 0.8, 0.12), white)
		U.part(n, "box", Vector3(0, 3.0, z), Vector3(12, 0.5, 0.12), white)
		U.part(n, "box", Vector3(0, 1.75, z * 1.04), Vector3(12, 0.12, 0.04), stripe)
		for i in range(9):
			U.part(n, "box", Vector3(-6 + i * 1.5, 2.3, z), Vector3(0.45, 0.95, 0.12), white)
	U.part(n, "box", Vector3(0, 3.3, 0), Vector3(12, 0.15, 2.8), white)
	U.part(n, "ball", Vector3(-6, 2.15, 0), Vector3(3.2, 2.4, 2.75), white)
	U.part(n, "cone", Vector3(7.4, 2.15, 0), Vector3(2.4, 3.0, 2.7), white).rotation.z = -PI / 2
	# крылья со стреловидностью, закрылки, двигатели с лопастями
	var metal := Color(0.7, 0.72, 0.78)
	for s in [-1.0, 1.0]:
		var w := U.part(n, "box", Vector3(0.8, 1.15, s * 4.9), Vector3(2.8, 0.16, 7.2), white)
		w.rotation.y = s * -0.42
		U.part(n, "box", Vector3(1.7, 1.15, s * 5.9), Vector3(0.7, 0.18, 5.0), stripe).rotation.y = s * -0.42
		U.part(n, "box", Vector3(-0.2, 1.4, s * 8.1), Vector3(0.9, 0.7, 0.1), stripe).rotation.y = s * -0.42
		var eng := U.part(n, "cyl", Vector3(-1.0, 0.7, s * 3.6), Vector3(0.95, 2.0, 0.95), metal)
		eng.rotation.z = PI / 2
		U.part(n, "cyl", Vector3(-2.02, 0.7, s * 3.6), Vector3(0.7, 0.1, 0.7), Color(0.05, 0.05, 0.07)).rotation.z = PI / 2
		U.part(n, "box", Vector3(-1.0, 0.95, s * 3.6), Vector3(0.5, 0.5, 0.15), metal)
		# горизонтальный стабилизатор
		U.part(n, "box", Vector3(6.6, 2.7, s * 1.9), Vector3(1.6, 0.1, 2.6), white).rotation.y = s * -0.5
	# хвост: плавник и сужающийся конус
	U.part(n, "box", Vector3(6.6, 4.5, 0), Vector3(2.2, 3.0, 0.14), stripe).rotation.z = -0.35
	U.part(n, "box", Vector3(7.0, 5.7, 0), Vector3(1.0, 0.5, 0.16), white).rotation.z = -0.35
	# кабина пилотов: лобовые стёкла
	for z in [-0.5, 0.5]:
		U.part(n, "box", Vector3(-7.15, 2.45, z), Vector3(0.1, 0.45, 0.65), Color(0.1, 0.15, 0.25), true).rotation.y = z * 0.9
	U.part(n, "ball", Vector3(-7.3, 1.7, 0), Vector3(0.6, 0.6, 0.6), Color(0.15, 0.15, 0.17))
	# надписи на борту
	for z in [-1.42, 1.42]:
		U.text(n, "НОСТАЛЬГИЯ ЭЙР", Vector3(0, 2.85, z), 0.28, Color(0.1, 0.25, 0.65), 0.0 if z > 0 else 180.0)
	for x in [-4.0, 1.5]:
		U.part(n, "cyl", Vector3(x, 0.45, 0), Vector3(0.9, 0.4, 0.9), Color(0.08, 0.08, 0.09)).rotation.x = PI / 2
	for i in range(5):
		for z in [-0.75, 0.75]:
			U.part(n, "box", Vector3(-3 + i * 1.5, 1.35, z), Vector3(0.55, 0.5, 0.7), stripe)
			U.part(n, "box", Vector3(-2.75 + i * 1.5, 1.75, z), Vector3(0.12, 0.9, 0.7), stripe)
	var plane := {"node": n, "home": pos, "to_city": to_city, "seat": 0}
	planes.append(plane)
	if to_city:
		planes.append(plane)
		return  # в аэропорту вместо кнопки зелёный портал в трубе
	var sign := U.node(n, Vector3(-3, 0, -2.4))
	U.part(sign, "box", Vector3(0, 0.4, 0), Vector3(0.08, 0.8, 0.08), Color(0.2, 0.2, 0.2))
	world.items.button(sign, Vector3(0, 0.9, 0), Vector3(1.0, 0.3, 0.1), Color(0.15, 0.6, 0.25), "Сесть в самолёт: Москва-Сити" if to_city else "Сесть в самолёт: домой", board.bind(plane)).rotation.y = PI
	planes.append(plane)

func _airport() -> void:
	var p := AIRPORT
	var t := p + Vector3(0, 0, 14)
	world._room(t, Vector3(44, 7, 16), Color(0.75, 0.8, 0.86), Color(0.7, 0.72, 0.76), -1.0, true)
	U.text(world, "АЭРОПОРТ", t + Vector3(0, 5.6, -8.3), 1.6, Color(0.1, 0.25, 0.6), 180)
	# стойки регистрации, скамейки и кафе
	for x in [-6.0, 0.0, 6.0]:
		world.wall(t + Vector3(x, 0.5, -2), Vector3(3.6, 1.0, 0.9), Color(0.2, 0.3, 0.55))
		U.text(world, "Регистрация", t + Vector3(x, 1.6, -2.5), 0.2, Color.WHITE, 180)
	for x in [-18.0, -14.0, 14.0, 18.0]:
		world.wall(t + Vector3(x, 0.25, 3), Vector3(3, 0.5, 0.8), Color(0.3, 0.32, 0.4))
	world.wall(t + Vector3(-17, 0.55, -4.5), Vector3(5, 1.1, 1.2), Color(0.55, 0.3, 0.15), "wood")
	U.text(world, "Кафе", t + Vector3(-17, 2.6, -5.2), 0.6, Color(1, 0.85, 0.3), 180)
	world.add_desk("air_cafe", t + Vector3(-17, 0, -4.5), Vector3(0, 0, -1), 1.1, 1.2)
	world.items._stand_at("air_cafe", [["Бургер", 100, "burger"], ["Пицца", 180, "pizza"], ["Сок", 50, "juice"], ["Мороженое", 60, "icecream"]])
	for x in [-23.0, -21.0, -19.0, -15.0, -13.0]:
		world._table(t + Vector3(x, 0, 2.2 if x < -17 else 0.5))
	# рукав к самолёту: от задней двери терминала до борта
	var z0 := t.z + 8.0
	var z1 := p.z + 40.0 - 1.4
	var tube := Vector3(p.x, 0, (z0 + z1) / 2)
	var length := z1 - z0
	world.st("box", tube + Vector3(0, 0.04, 0), Vector3(2.8, 0.08, length), Color(0.35, 0.37, 0.42))
	for s in [-1.0, 1.0]:
		var wallb := U.solid(world, tube + Vector3(s * 1.45, 1.4, 0), Vector3(0.12, 2.8, length))
		U.part(wallb, "box", Vector3(0, -0.5, 0), Vector3(0.12, 1.8, length), Color(0.85, 0.87, 0.92))
		U.part(wallb, "box", Vector3(0, 0.5, 0), Vector3(0.08, 1.0, length), Color(0.6, 0.8, 1.0, 0.3))
	world.wall(tube + Vector3(0, 2.85, 0), Vector3(3.0, 0.2, length), Color(0.85, 0.87, 0.92))
	world.indoor.append(AABB(tube - Vector3(1.5, 0, length / 2), Vector3(3, 3, length)))
	world.st("box", tube + Vector3(0, 1.4, length / 2 + 0.05), Vector3(3.2, 3.0, 0.2), Color(0.1, 0.1, 0.12))
	for k in range(5):
		world.add_lamp("", tube + Vector3(0, 2.7, -length / 2 + 3 + k * (length - 6) / 4), Vector3(0.5, 0.04, 1.2), 7.0, 0.5)
	U.text(world, "Посадка на рейс →", t + Vector3(-2, 3.0, 7.7), 0.3, Color(0.1, 0.25, 0.6))
	world.st("box", p + Vector3(-5, 0.02, 40), Vector3(110, 0.03, 14), Color(0.25, 0.26, 0.3), false, false, "asphalt")
	for i in range(16):
		world.st("box", p + Vector3(-52 + i * 6.5, 0.04, 40), Vector3(3, 0.01, 0.3), Color.WHITE)
	_plane(p + Vector3(4.5, 0, 40), true)  # крыло не должно заходить в трубу
	portal = Vector3(p.x, 0, z1 - 0.5)
	portal_plane = planes[-1]
	U.part(world, "box", portal + Vector3(0, 1.35, 0), Vector3(2.6, 2.6, 0.06), Color(0.1, 1.0, 0.3, 0.55), true)
	for s in [-1.3, 1.3]:
		U.part(world, "box", portal + Vector3(s, 1.35, 0), Vector3(0.16, 2.7, 0.16), Color(0.1, 0.8, 0.25), true)
	U.part(world, "box", portal + Vector3(0, 2.66, 0), Vector3(2.76, 0.16, 0.16), Color(0.1, 0.8, 0.25), true)
	U.text(world, "ВХОД", portal + Vector3(0, 1.7, -0.08), 0.55, Color.WHITE, 180)
	world.extra_routes.append([-215.0, -125.0, 24.0, 26.0])

func _moscow() -> void:
	var c := CITY
	var size := 380.0
	U.solid(world, c + Vector3(0, -0.5, 0), Vector3(size, 1, size))
	world.st("box", c + Vector3(0, -0.5, 0), Vector3(size, 1, size), Color(0.85, 0.87, 0.92), false, false, "snow")
	for s in [-1.0, 1.0]:
		world.wall(c + Vector3(size / 2 * s, 4, 0), Vector3(1, 8, size), Color(0.5, 0.55, 0.65))
		world.wall(c + Vector3(0, 4, size / 2 * s), Vector3(size, 8, 1), Color(0.5, 0.55, 0.65))
	U.text(world, "МОСКВА-СИТИ", c + Vector3(0, 9, -48), 3.2, Color(1, 0.85, 0.25))
	# дороги с машинами
	var lanes := []
	for z in [-75.0, 75.0]:
		world.st("box", c + Vector3(0, 0.02, z), Vector3(size - 4, 0.03, 10), Color(0.25, 0.26, 0.3), false, false, "asphalt")
		for i in range(-30, 31):
			world.st("box", c + Vector3(i * 6.0, 0.04, z), Vector3(2.4, 0.01, 0.18), Color(1, 0.9, 0.5))
		lanes.append([c + Vector3(0, 0, z - 2.5), Vector3(1, 0, 0), size - 10])
		lanes.append([c + Vector3(0, 0, z + 2.5), Vector3(-1, 0, 0), size - 10])
	for x in [-100.0, 100.0]:
		world.st("box", c + Vector3(x, 0.02, 0), Vector3(10, 0.03, size - 4), Color(0.25, 0.26, 0.3), false, false, "asphalt")
		for i in range(-30, 31):
			world.st("box", c + Vector3(x, 0.04, i * 6.0), Vector3(0.18, 0.01, 2.4), Color(1, 0.9, 0.5))
		lanes.append([c + Vector3(x - 2.5, 0, 0), Vector3(0, 0, 1), size - 10])
		lanes.append([c + Vector3(x + 2.5, 0, 0), Vector3(0, 0, -1), size - 10])
	world.extra_lanes += lanes
	# небоскрёбы в стиле Москва-Сити
	var glass := [Color(0.25, 0.45, 0.7), Color(0.2, 0.55, 0.6), Color(0.55, 0.5, 0.4), Color(0.35, 0.4, 0.6)]
	var n := 0
	for z in [-125.0, 125.0]:
		for i in range(-4, 5):
			if absf(i * 38.0) > 150 or (absf(i * 38.0) < 20 and z < 0):
				continue
			_skyscraper(c + Vector3(i * 38.0, 0, z), 60.0 + (n * 23) % 70, glass[n % 4], n % 4)
			n += 1
	for x in [-155.0, 155.0]:
		for z in [-40.0, 10.0, 60.0]:
			_skyscraper(c + Vector3(x, 0, z), 55.0 + (n * 19) % 60, glass[n % 4], n % 4)
			n += 1
	# вторая линия зданий и дальние кварталы
	var extra: Array = []
	for i in range(-3, 4):
		extra.append(Vector3(i * 40.0, 0, -165))
		extra.append(Vector3(i * 38.0 + 19.0, 0, -102))
		if absf(i * 38.0 + 19.0) < 90:
			extra.append(Vector3(i * 38.0 + 19.0, 0, 103))
	for x in [-130.0, 130.0]:
		for z in [-45.0, 5.0, 55.0, 105.0]:
			extra.append(Vector3(x, 0, z))
	for e in extra:
		_skyscraper(c + e, 30.0 + (n * 17) % 55, glass[(n + 1) % 4], (n + 2) % 4)
		n += 1
	for i in range(5):
		_enterable(c + Vector3(-60 + i * 30.0, 0, -35), 30.0 + i * 8.0, glass[i % 4], i)
	# кафе, парк и живность
	var cafe := c + Vector3(55, 0, 30)
	world._room(cafe, Vector3(16, 4.4, 10), Color(0.75, 0.45, 0.2), Color(0.5, 0.35, 0.25), 1.0)
	U.text(world, "КАФЕ  Сити", cafe + Vector3(0, 3.6, 5.3), 0.9, Color(1, 0.9, 0.5))
	world.wall(cafe + Vector3(0, 0.55, -3), Vector3(7, 1.1, 1), Color(0.85, 0.82, 0.76))
	world.add_desk("msk_cafe", cafe + Vector3(0, 0, -3), Vector3(0, 0, 1), 1.1, 1.0)
	world.items._stand_at("msk_cafe", [["Бургер", 100, "burger"], ["Пицца", 180, "pizza"], ["Сок", 50, "juice"], ["Мороженое", 60, "icecream"]])
	for x in [-5.0, 5.0]:
		world._table(cafe + Vector3(x, 0, 0.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 700
	for k in range(330):
		var q := c + Vector3(rng.randf_range(-170, 170), 0, rng.randf_range(-170, 170))
		if absf(absf(q.z - c.z) - 75) < 7 or absf(absf(q.x - c.x) - 100) < 7 or (absf(q.z - c.z + 35) < 9 and absf(q.x - c.x) < 90):
			continue
		if absf(q.z - c.z) > 112 and absf(q.z - c.z) < 140 and rng.randf() < 0.7:
			continue
		if extra.any(func(e): return absf(q.x - c.x - e.x) < 11 and absf(q.z - c.z - e.z) < 11):
			continue
		# входы башен, кафе и пункт курьера остаются свободными
		var local := q - c
		if (absf(local.x) < 70 and local.z > -32 and local.z < -20) or local.distance_to(Vector3(-6, 0, 11)) < 6 or local.distance_to(Vector3(55, 0, 33)) < 11:
			continue
		if k % 5 == 0:
			world.bush(q, rng.randf_range(0.8, 1.5))
		else:
			world.tree(q, 1.0)
	for k in range(10):
		world.bench(c + Vector3(-80 + k * 18.0, 0, 15.0), 0.0)
	world.extra_routes.append_array([[c.x - 90, c.x - 10, 20.0, 24.0], [c.x + 10, c.x + 90, -60.0, -56.0], [c.x - 90, c.x + 90, 55.0, 57.0]])
	_plane(c + Vector3(0, 0, 160), false)
	world.st("box", c + Vector3(-5, 0.02, 160), Vector3(110, 0.03, 14), Color(0.25, 0.26, 0.3), false, false, "asphalt")
	for i in range(16):
		world.st("box", c + Vector3(-52 + i * 6.5, 0.04, 160), Vector3(3, 0.01, 0.3), Color.WHITE)

# высотка: ступенчатый стеклянный корпус и шпиль
func _skyscraper(at: Vector3, h: float, color: Color, kind: int) -> void:
	var w := 12.0 + kind * 1.5
	world.wall(at + Vector3(0, h * 0.35, 0), Vector3(w, h * 0.7, w), color, "tile")
	world.wall(at + Vector3(0, h * 0.7 + h * 0.15, 0), Vector3(w * 0.8, h * 0.3, w * 0.8), color.lightened(0.1), "tile")
	if kind == 0:
		world.st("box", at + Vector3(0, h * 0.95, 0), Vector3(w * 0.5, h * 0.12, w * 0.5), color.darkened(0.2))
		world.st("cone", at + Vector3(0, h * 1.12, 0), Vector3(w * 0.3, h * 0.25, w * 0.3), Color(0.75, 0.78, 0.85))
	elif kind == 1:
		world.st("box", at + Vector3(w * 0.15, h * 0.95, 0), Vector3(w * 0.35, h * 0.12, w * 0.7), color.darkened(0.2))
	elif kind == 2:
		world.st("cyl", at + Vector3(0, h * 1.0, 0), Vector3(w * 0.45, h * 0.15, w * 0.45), Color(0.8, 0.82, 0.88))
		world.st("cone", at + Vector3(0, h * 1.14, 0), Vector3(w * 0.2, h * 0.14, w * 0.2), Color(0.9, 0.9, 0.95))
	else:
		world.st("box", at + Vector3(0, h * 0.94, 0), Vector3(w * 0.45, h * 0.1, w * 0.45), color.darkened(0.3))
	for k in range(int(h / 6)):
		world.st("box", at + Vector3(0, 4 + k * 6.0, 0), Vector3(w + 0.1, 0.35, w + 0.1) if k * 6 < h * 0.7 else Vector3(w * 0.8 + 0.1, 0.35, w * 0.8 + 0.1), Color.WHITE, false, k % 4 == 0)

# башня с лобби и смотровым этажом с панорамными окнами
func _enterable(p: Vector3, height: float, color: Color, index: int) -> void:
	world._room(p, Vector3(14, 5, 12), color, Color(0.8, 0.78, 0.72), 1.0)
	var top := p + Vector3(0, height, 0)
	for sx in [-6.8, 6.8]:
		for sz in [-5.8, 5.8]:
			world.st("box", p + Vector3(sx, (height + 5) / 2, sz), Vector3(0.6, height - 5, 0.6), color)
	world.wall(top + Vector3(0, -0.15, 0), Vector3(14, 0.3, 12), Color(0.55, 0.4, 0.3), "wood")
	world.wall(top + Vector3(0, 3.7, 0), Vector3(14.4, 0.3, 12.4), color)
	var glass := Color(0.6, 0.8, 1.0, 0.18)
	for side in [[Vector3(0, 1.75, -6), Vector3(14, 3.5, 0.08)], [Vector3(0, 1.75, 6), Vector3(14, 3.5, 0.08)],
		[Vector3(-7, 1.75, 0), Vector3(0.08, 3.5, 12)], [Vector3(7, 1.75, 0), Vector3(0.08, 3.5, 12)]]:
		var pane := U.solid(self, top + side[0], side[1])
		U.part(pane, "box", Vector3.ZERO, side[1], glass)
	for k in range(-3, 4):
		for z in [-5.95, 5.95]:
			world.st("box", top + Vector3(k * 2.0, 1.75, z), Vector3(0.08, 3.5, 0.08), Color(0.2, 0.22, 0.28))
	world.st("box", top + Vector3(0, 7, 0), Vector3(12, 6, 10), color, false, false, "tile")
	U.text(world, "Смотровая, этаж %d" % int(height / 3), top + Vector3(0, 2.9, -5.8), 0.35)
	world.items.add_item("sofa", top + Vector3(3, 0.35, 2))["owned"] = false
	world.indoor.append(AABB(top - Vector3(7, 0.3, 6), Vector3(14, 4, 12)))
	var outside := U.node(self, p + Vector3(2.6, 0.95, 6.7))
	world.items.button(outside, Vector3.ZERO, Vector3(0.7, 0.3, 0.1), Color(0.85, 0.6, 0.1), "Лифт на смотровую", ride.bind(top + Vector3(-3, 0.5, 0)))
	U.text(world, "ЛИФТ ↑", p + Vector3(2.6, 1.4, 6.7), 0.14)
	for pair in [[p + Vector3(4, 0, -3), top + Vector3(-3, 0.5, 0), "Лифт наверх"], [top + Vector3(-5, 0, -3), p + Vector3(0, 0.5, 2), "Лифт вниз"]]:
		var n := U.node(self, pair[0] + Vector3(0, 0.85, 0))
		world.items.button(n, Vector3.ZERO, Vector3(0.6, 0.3, 0.1), Color(0.85, 0.6, 0.1), pair[2], ride.bind(pair[1]))
		lifts.append(pair[1])

func ride(to: Vector3) -> void:
	var player: Node3D = world.player
	var offset: Vector3 = player.camera.global_position - player.global_position
	player.global_position = to - Vector3(offset.x, 0, offset.z)
	player.reset_motion()
	FX.play(world, "open", to + Vector3(0, 1, 0))

# рейсы идут по общему времени: все, кто сел, взлетают и приземляются одновременно
func _phase() -> float:
	return fposmod(world.now() + phase_offset, CYCLE)

func _seat_spot(plane: Dictionary) -> Vector3:
	var k: int = plane["seat"]
	return Vector3(-3.5 + (k / 2) * 1.5, 1.95, -0.75 if k % 2 == 0 else 0.75)

func board(plane: Dictionary) -> void:
	if not flight.is_empty() or world.items.game != "":
		return
	if _phase() >= CYCLE - FLIGHT:
		FX.play(world, "no", plane["node"].global_position)
		return
	world.items.exit_car()
	world.player.reset_motion()
	world.player.frozen = true
	var id: String = str(world.items.net.my_id) if world.items.net else ""
	plane["seat"] = absi(id.hash()) % 10
	flight = {"plane": plane, "flying": false, "label": U.text(plane["node"], "", Vector3(-4.5, 2.7, 0), 0.18, Color.WHITE, 90)}
	FX.loop(plane["node"], "engine", Vector3.ZERO, -4.0).name = "Engine"
	var leave := U.node(plane["node"], Vector3(-3, 1.2, 1.1))
	flight["leave"] = leave
	world.items.button(leave, Vector3.ZERO, Vector3(0.5, 0.18, 0.06), Color(0.9, 0.5, 0.1), "Выйти", leave_plane)
	_seat()

func leave_plane() -> void:
	if flight.is_empty() or flight["flying"]:
		return
	var plane: Dictionary = flight["plane"]
	_end_flight()
	ride(plane["home"] + (Vector3(-4.5, 0.3, -6) if plane["to_city"] else Vector3(-5, 0.3, -6)))

func _end_flight() -> void:
	flight["label"].queue_free()
	flight["leave"].queue_free()
	var engine = flight["plane"]["node"].get_node_or_null("Engine")
	if engine:
		engine.queue_free()
	world.items.buttons = world.items.buttons.filter(func(b): return is_instance_valid(b["node"]))
	flight = {}
	world.player.frozen = false

func _seat() -> void:
	var seat: Vector3 = flight["plane"]["node"].to_global(_seat_spot(flight["plane"]))
	world.player.global_position += seat - world.player.camera.global_position

func _plane_pose(plane: Dictionary, phase: float) -> void:
	var n: Node3D = plane["node"]
	var k := clampf((phase - (CYCLE - FLIGHT)) / FLIGHT, 0.0, 1.0)
	n.position = plane["home"] + Vector3(-110.0 * k * k, maxf(k - 0.3, 0.0) * 60.0, 0)
	n.rotation.z = -clampf((k - 0.25) * 1.2, 0.0, 0.18)

var gate_cd := 0.0
const GATE_IN := Vector3(82, 0, -24)
func _gates(delta: float) -> void:
	gate_cd = maxf(0.0, gate_cd - delta)
	var car: Node3D = world.items.drive
	if car == null or gate_cd > 0.0:
		return
	var out := MALL + Vector3(20, -12, 0)
	var inn := MALL + Vector3(-19, -12, 0)
	if car.global_position.distance_to(GATE_IN) < 3.5:
		car.global_position = inn + Vector3(0, 0.1, 0)
		world.items._seat()
		gate_cd = 3.0
	elif car.global_position.distance_to(out) < 3.0:
		car.global_position = GATE_IN + Vector3(3.5, 0.1, -3.5)
		world.items._seat()
		gate_cd = 3.0

func _gate_signs() -> void:
	U.part(world, "box", GATE_IN + Vector3(0, 0.03, 0), Vector3(5, 0.04, 5), Color(0.2, 0.7, 0.3, 0.6), true)
	U.text(world, "ВЪЕЗД В ПОДЗЕМНУЮ ПАРКОВКУ ТЦ\n(заезжай на зелёный круг)", GATE_IN + Vector3(0, 3.2, 0), 0.35, Color(1, 0.95, 0.4))
	U.part(world, "box", MALL + Vector3(20, -12 + 0.03, 0), Vector3(4, 0.04, 4), Color(0.8, 0.2, 0.2, 0.6), true)
	U.text(world, "ВЫЕЗД НАРУЖУ", MALL + Vector3(20, -12 + 3.5, 0), 0.4, Color(1, 0.5, 0.4), 90)

func _portal(delta: float) -> void:
	portal_wait = maxf(portal_wait - delta, 0.0)
	if portal_wait > 0.0 or not flight.is_empty():
		return
	var me: Vector3 = world.player.camera.global_position - portal
	if absf(me.x) < 1.3 and absf(me.z) < 0.6 and me.y > 0.0 and me.y < 2.8:
		portal_wait = 2.0
		board(portal_plane)

# шарики лопаются рукой и появляются снова, мягкая балка крутится
func _fun(delta: float) -> void:
	if spinner:
		spinner.rotate_y(delta * 1.2)
	for b in balloons:
		var node: Node3D = b["node"]
		if b["wait"] > 0.0:
			b["wait"] -= delta
			node.visible = b["wait"] <= 0.0
			continue
		for h in world.player.hands:
			if world.player.fingertip(h).distance_to(node.global_position) < 0.35:
				b["wait"] = 6.0
				node.visible = false
				world.player.buzz(h, 0.7, 0.08)
				FX.play(world, "coin", node.global_position, -6.0)
				break

func _process(delta: float) -> void:
	_portal(delta)
	_fun(delta)
	_gates(delta)
	_update_fish()
	_escalator_ride(delta)
	var phase := _phase()
	for plane in planes:
		_plane_pose(plane, phase)
	if flight.is_empty():
		return
	var plane: Dictionary = flight["plane"]
	var flying := phase >= CYCLE - FLIGHT
	if flying:
		flight["flying"] = true
		flight["label"].text = "Летим: %d сек" % ceili(CYCLE - phase)
	elif flight["flying"]:
		var to_city: bool = plane["to_city"]
		_end_flight()
		ride((CITY + Vector3(0, 0.3, 140)) if to_city else (AIRPORT + Vector3(-8, 0.3, 30)))
		return
	else:
		flight["label"].text = "Взлёт через %d сек" % ceili(CYCLE - FLIGHT - phase)
	_seat()

# ---------- жилой дом: лобби, лифт и три квартиры (по этажу), в каждой комнаты, двери и окна ----------
var apt_locks: Array = [null, null, null]

func _apartments() -> void:
	var p := APT
	world._room(p, Vector3(20, 3.4, 14), Color(0.7, 0.62, 0.55), Color(0.6, 0.58, 0.55), 1.0)
	U.text(world, "ЖИЛОЙ ДОМ", p + Vector3(0, 3.0, 7.4), 0.8, Color(1, 0.9, 0.6))
	var panel := U.node(self, p + Vector3(-7.5, 0.95, -6.75))
	for f in range(3):
		world.items.button(panel, Vector3(-0.4 + f * 0.4, 0, 0), Vector3(0.34, 0.2, 0.08), Color(0.85, 0.6, 0.1), "Этаж %d" % (f + 1), ride.bind(p + Vector3(-8, 3.75 + f * 3.8 + 0.3, 3)))
	for f in range(3):
		var y0 := 3.75 + f * 3.8
		world.wall(p + Vector3(0, y0 - 0.15, 0), Vector3(20.4, 0.3, 14.4), Color(0.8, 0.78, 0.74))
		if f == 2:
			world.wall(p + Vector3(0, y0 + 3.55, 0), Vector3(20.4, 0.3, 14.4), Color(0.55, 0.5, 0.46))
		# наружные стены с окнами
		for s in [[Vector3(0, 0, 7), Vector3(20, 0.2, 0.2)], [Vector3(0, 0, -7), Vector3(20, 0.2, 0.2)], [Vector3(10, 0, 0), Vector3(0.2, 0.2, 14)], [Vector3(-10, 0, 0), Vector3(0.2, 0.2, 14)]]:
			var along_x: bool = s[1].x > 1.0
			var len: float = 20.0 if along_x else 14.0
			world.wall(p + s[0] + Vector3(0, y0 + 0.5, 0), Vector3(len, 1.0, 0.2) if along_x else Vector3(0.2, 1.0, len), Color(0.7, 0.62, 0.55))
			world.wall(p + s[0] + Vector3(0, y0 + 3.0, 0), Vector3(len, 0.8, 0.2) if along_x else Vector3(0.2, 0.8, len), Color(0.7, 0.62, 0.55))
			var glass_size := Vector3(len, 1.6, 0.05) if along_x else Vector3(0.05, 1.6, len)
			var pane := U.solid(world, p + s[0] + Vector3(0, y0 + 1.8, 0), glass_size)
			U.part(pane, "box", Vector3.ZERO, glass_size, Color(0.6, 0.8, 1.0, 0.2))
		# перегородки: прихожая с лифтом (замок), спальня, ванная, гостиная-кухня
		var lock := U.solid(world, p + Vector3(-6, y0 + 1.3, 0), Vector3(0.25, 2.6, 1.6))
		U.part(lock, "box", Vector3.ZERO, Vector3(0.2, 2.6, 1.6), Color(0.6, 0.15, 0.15))
		U.text(lock, "Квартира %d\nкупи в агентстве" % (f + 1), Vector3(0.2, 0, 0), 0.07, Color.WHITE, 90)
		apt_locks[f] = lock
		world.wall(p + Vector3(-6, y0 + 1.7, -3.9), Vector3(0.2, 3.4, 6.2), Color(0.85, 0.82, 0.78))
		world.wall(p + Vector3(-6, y0 + 1.7, 3.9), Vector3(0.2, 3.4, 6.2), Color(0.85, 0.82, 0.78))
		world.wall(p + Vector3(-6, y0 + 3.05, 0), Vector3(0.2, 0.7, 1.6), Color(0.85, 0.82, 0.78))
		for seg in [[-4.35, 3.3], [2.0, 6.6], [8.35, 3.3]]:
			world.wall(p + Vector3(seg[0] + (seg[1] - 4.0) * 0.0 - 0.0, y0 + 1.7, 1), Vector3(seg[1], 3.4, 0.2), Color(0.85, 0.82, 0.78))
		world.wall(p + Vector3(2, y0 + 1.7, 4.0), Vector3(0.2, 3.4, 6.0), Color(0.85, 0.82, 0.78))
		for gx in [-2.0, 6.0]:
			var leaf := U.solid(world, p + Vector3(gx, y0 + 1.1, 1), Vector3(1.4, 2.2, 0.08))
			U.part(leaf, "box", Vector3.ZERO, Vector3(1.36, 2.18, 0.06), Color(0.55, 0.38, 0.22))
			world.doors.append({"center": p + Vector3(gx, y0 + 1, 1), "leaves": [{"node": leaf, "home": leaf.position.x, "side": 1.0}], "open": 0.0})
		# обстановка
		world.wall(p + Vector3(-2, y0 + 0.25, 5.4), Vector3(1.8, 0.5, 1.2), Color(0.85, 0.85, 0.9))
		world.wall(p + Vector3(6, y0 + 0.25, 5.8), Vector3(1.7, 0.5, 0.8), Color(0.9, 0.9, 0.95))
		world.wall(p + Vector3(9, y0 + 0.45, 3.5), Vector3(0.5, 0.9, 0.5), Color(0.95, 0.95, 1))
		world.wall(p + Vector3(3, y0 + 0.3, -5.2), Vector3(2.4, 0.6, 1.0), Color(0.2, 0.3, 0.6))
		world.wall(p + Vector3(3, y0 + 0.2, -3.4), Vector3(1.2, 0.4, 0.8), Color(0.5, 0.35, 0.2))
		world.wall(p + Vector3(8.5, y0 + 0.45, -4), Vector3(1.0, 0.9, 4.0), Color(0.75, 0.75, 0.78))
		for lp in [Vector3(3, 3.2, -2), Vector3(-2, 3.2, 4), Vector3(6, 3.2, 4)]:
			world.add_lamp("apt%d" % f, p + lp + Vector3(0, y0, 0), Vector3(1.0, 0.06, 1.0), 7.0, 0.8)
		var sw := U.node(self, p + Vector3(-5.75, y0 + 1.3, -2))
		sw.rotation.y = PI / 2
		world.items.button(sw, Vector3.ZERO, Vector3(0.14, 0.2, 0.06), Color(0.95, 0.85, 0.3), "", world.cycle_lamp.bind("apt%d" % f))
		U.text(sw, "Свет", Vector3(0, 0.17, 0.04), 0.05, Color.WHITE)
		U.text(world, "Спальня", p + Vector3(-2, y0 + 2.7, 1.2), 0.2)
		U.text(world, "Ванная", p + Vector3(6, y0 + 2.7, 1.2), 0.2)
		U.text(world, "Гостиная и кухня", p + Vector3(3, y0 + 2.7, -6.8), 0.2)
		var up := U.node(self, p + Vector3(-8, y0 + 0.95, -6.75))
		world.items.button(up, Vector3(-0.3, 0, 0), Vector3(0.5, 0.2, 0.08), Color(0.85, 0.6, 0.1), "Вниз", ride.bind(p + Vector3(-6.5, 0.4, 3)))
		world.items.button(up, Vector3(0.3, 0, 0), Vector3(0.5, 0.2, 0.08), Color(0.3, 0.6, 0.9), "Этаж %d" % (f + 1 if f < 2 else 1), ride.bind(p + Vector3(-8, 3.75 + (f + 1 if f < 2 else 0) * 3.8 + 0.3, 3)))
		world.indoor.append(AABB(p + Vector3(-10, y0, -7), Vector3(20, 3.4, 14)))

func unlock_apt(i: int) -> void:
	if is_instance_valid(apt_locks[i]):
		apt_locks[i].queue_free()

func unlock_all_apts() -> void:
	for i in range(3):
		unlock_apt(i)
