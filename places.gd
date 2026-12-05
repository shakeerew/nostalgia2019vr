extends Node3D
# Батутный центр, аэропорт с самолётами и Москва-Сити.
const U = preload("res://u.gd")
const FX = preload("res://fx.gd")
const FLIGHT := 10.0
const PARK := Vector3(150, 0, 8)
const AIRPORT := Vector3(-170, 0, 12)
const CITY := Vector3(700, 0, 0)

var world: Node3D
var planes: Array = []
var flight: Dictionary = {}
var lifts: Array = []

func build() -> void:
	_trampolines()
	_airport()
	_moscow()

func _trampolines() -> void:
	var p := PARK
	world._room(p, Vector3(24, 9, 20), Color(0.95, 0.5, 0.1), Color(0.3, 0.32, 0.4), -1.0)
	U.text(world, "БАТУТНЫЙ ЦЕНТР", p + Vector3(0, 6.5, -10.3), 1.2, Color.WHITE, 180)
	for x in [-7.0, 0.0, 7.0]:
		for z in [-2.0, 5.0]:
			var q: Vector3 = p + Vector3(x, 0, z)
			world.st("cyl", q + Vector3(0, 0.06, 0), Vector3(5, 0.1, 5), Color(0.1, 0.3, 0.9))
			world.st("cyl", q + Vector3(0, 0.12, 0), Vector3(4, 0.03, 4), Color(0.08, 0.08, 0.1))
			world.trampolines.append(AABB(q + Vector3(-2.2, -1, -2.2), Vector3(4.4, 2.2, 4.4)))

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
	for z in [-5.0, 5.0]:
		U.part(n, "box", Vector3(0.5, 1.2, z), Vector3(2.4, 0.14, 7.4), white).rotation.y = signf(z) * -0.28
		U.part(n, "cyl", Vector3(0, 0.8, z * 0.75), Vector3(0.9, 1.8, 0.9), stripe).rotation.z = PI / 2
	U.part(n, "box", Vector3(6.8, 4.4, 0), Vector3(1.8, 2.4, 0.14), stripe).rotation.z = -0.4
	for x in [-4.0, 1.5]:
		U.part(n, "cyl", Vector3(x, 0.45, 0), Vector3(0.9, 0.4, 0.9), Color(0.08, 0.08, 0.09)).rotation.x = PI / 2
	for i in range(5):
		for z in [-0.75, 0.75]:
			U.part(n, "box", Vector3(-3 + i * 1.5, 1.35, z), Vector3(0.55, 0.5, 0.7), stripe)
			U.part(n, "box", Vector3(-2.75 + i * 1.5, 1.75, z), Vector3(0.12, 0.9, 0.7), stripe)
	var plane := {"node": n, "home": pos, "to_city": to_city}
	var sign := U.node(n, Vector3(-3, 0, -2.4))
	U.part(sign, "box", Vector3(0, 0.4, 0), Vector3(0.08, 0.8, 0.08), Color(0.2, 0.2, 0.2))
	world.items.button(sign, Vector3(0, 0.9, 0), Vector3(1.0, 0.3, 0.1), Color(0.15, 0.6, 0.25), "Лететь в Москва-Сити" if to_city else "Лететь домой", board.bind(plane)).rotation.y = PI
	planes.append(plane)

func _airport() -> void:
	var p := AIRPORT
	world._room(p + Vector3(0, 0, 8), Vector3(26, 6, 12), Color(0.75, 0.8, 0.86), Color(0.7, 0.72, 0.76), -1.0)
	U.text(world, "АЭРОПОРТ", p + Vector3(0, 4.7, 1.7), 1.4, Color(0.1, 0.25, 0.6), 180)
	for x in [-8.0, -4.0, 4.0, 8.0]:
		world.wall(p + Vector3(x, 0.3, 11), Vector3(2.6, 0.6, 0.8), Color(0.2, 0.3, 0.55))
	world.st("box", p + Vector3(-5, 0.02, 40), Vector3(90, 0.03, 12), Color(0.25, 0.26, 0.3), false, false, "asphalt")
	for i in range(14):
		world.st("box", p + Vector3(-47 + i * 6.5, 0.04, 40), Vector3(3, 0.01, 0.3), Color.WHITE)
	_plane(p + Vector3(0, 0, 40), true)
	U.text(world, "Самолёт за терминалом →", p + Vector3(15, 2.5, 6), 0.4, Color.BLACK)

func _moscow() -> void:
	var c := CITY
	U.solid(world, c + Vector3(0, -0.5, 0), Vector3(240, 1, 240))
	world.st("box", c + Vector3(0, -0.5, 0), Vector3(240, 1, 240), Color(0.85, 0.87, 0.92), false, false, "snow")
	for s in [-1.0, 1.0]:
		world.wall(c + Vector3(120 * s, 4, 0), Vector3(1, 8, 240), Color(0.5, 0.55, 0.65))
		world.wall(c + Vector3(0, 4, 120 * s), Vector3(240, 8, 1), Color(0.5, 0.55, 0.65))
	U.text(world, "МОСКВА-СИТИ", c + Vector3(0, 7, -20), 2.6, Color(1, 0.85, 0.25))
	var glass := [Color(0.25, 0.45, 0.7), Color(0.2, 0.55, 0.6), Color(0.55, 0.45, 0.3), Color(0.35, 0.38, 0.55)]
	for i in range(12):
		var a := i * TAU / 12.0
		var at := c + Vector3(cos(a) * 75, 0, sin(a) * 75)
		var h := 45.0 + (i * 17) % 40
		world.wall(at + Vector3(0, h / 2, 0), Vector3(11, h, 11), glass[i % 4], "tile")
		for k in range(int(h / 4)):
			world.st("box", at + Vector3(0, 3 + k * 4.0, 0), Vector3(11.1, 0.5, 11.1), Color.WHITE, false, k % 3 == 0)
	for i in range(3):
		_enterable(c + Vector3(-30 + i * 30.0, 0, -38), 34.0 + i * 10.0, glass[i], i)
	_plane(c + Vector3(0, 0, 25), false)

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

func board(plane: Dictionary) -> void:
	if not flight.is_empty() or world.items.game != "":
		return
	world.items.exit_car()
	world.player.reset_motion()
	world.player.frozen = true
	flight = {"plane": plane, "time": 0.0, "label": U.text(plane["node"], "", Vector3(-4.5, 2.4, 0), 0.18, Color.WHITE, 90)}
	FX.loop(plane["node"], "engine", Vector3.ZERO, -4.0).name = "Engine"
	_seat()

func _seat() -> void:
	var seat: Vector3 = flight["plane"]["node"].to_global(Vector3(0, 2.2, 0))
	world.player.global_position += seat - world.player.camera.global_position

func _process(delta: float) -> void:
	if flight.is_empty():
		return
	flight["time"] += delta
	var t: float = flight["time"]
	var plane: Dictionary = flight["plane"]
	var n: Node3D = plane["node"]
	var k := clampf(t / FLIGHT, 0.0, 1.0)
	n.position = plane["home"] + Vector3(-110.0 * k * k, maxf(k - 0.3, 0.0) * 60.0, 0)
	n.rotation.z = -clampf((k - 0.25) * 1.2, 0.0, 0.18)
	flight["label"].text = "Летим: %d сек" % ceili(FLIGHT - t)
	_seat()
	if t >= FLIGHT:
		flight["label"].queue_free()
		n.get_node("Engine").queue_free()
		n.position = plane["home"]
		n.rotation.z = 0
		flight = {}
		world.player.frozen = false
		ride((CITY + Vector3(0, 0.3, 15)) if plane["to_city"] else (AIRPORT + Vector3(0, 0.3, 32)))
