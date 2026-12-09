extends Node3D
# Дополнительные работы: уборка снега, грузчик (на складе у дороги), курьер (Москва-Сити).
const U = preload("res://u.gd")
const FX = preload("res://fx.gd")
const CITY := Vector3(700, 0, 0)
var world: Node3D
var active := ""
var targets: Array = []   # {node, pay}
var carried: Dictionary = {}
var drop_zone := Vector3.ZERO
var hud: Label3D
var earned := 0
var carry_hand: Dictionary = {}
var beacon: Node3D
const COURIER_START := CITY + Vector3(-6, 0, 10)
# входы пяти башен и кафе
const COURIER_DROPS := [Vector3(-60, 0, -27), Vector3(-30, 0, -27), Vector3(0, 0, -27), Vector3(30, 0, -27), Vector3(60, 0, -27), Vector3(55, 0, 37)]

func build() -> void:
	_board(Vector3(-52, 0, -4), "Уборка снега", "snow", Color(0.5, 0.75, 1.0))
	_board(CITY + Vector3(-6, 0, 12), "Курьер", "courier", Color(0.2, 0.75, 0.35))
	world.wall(COURIER_START + Vector3(0, 0.25, 0), Vector3(1.6, 0.5, 0.8), Color(0.2, 0.55, 0.3), "wood")
	U.text(world, "КУРЬЕР: возьми посылку рукой\nи неси к зелёному лучу", COURIER_START + Vector3(0, 2.3, 0), 0.2, Color(0.7, 1, 0.7))
	_warehouse()
	hud = U.text(world, "", Vector3(0, 0, 0), 0.05, Color(1, 1, 0.5))
	hud.visible = false
	hud.billboard = BaseMaterial3D.BILLBOARD_ENABLED

# склад у дороги: стеллажи, штабели, погрузчик; внутри щит работы, поддон и кузов грузовика
const WH := Vector3(-76, 0, -30)
const PALLET := WH + Vector3(-6, 0, -3)
const TRUCK := WH + Vector3(6, 0, -3)

func _warehouse() -> void:
	world._room(WH, Vector3(22, 6, 14), Color(0.42, 0.48, 0.55), Color(0.5, 0.5, 0.52), 1.0)
	U.text(world, "СКЛАД", WH + Vector3(0, 5.0, 7.3), 1.3, Color(1, 0.8, 0.3))
	U.text(world, "ПОГРУЗКА", WH + Vector3(0, 3.0, 7.3), 0.45, Color.WHITE)
	var crate := Color(0.7, 0.5, 0.25)
	# стеллажи вдоль задней стены с коробками
	for k in range(4):
		var x := -8.0 + k * 5.3
		for level in range(3):
			world.st("box", WH + Vector3(x, 0.6 + level * 1.1, -6.2), Vector3(4.2, 0.1, 1.0), Color(0.2, 0.35, 0.65))
			for j in range(4):
				if (j + level + k) % 5 != 0:
					world.st("box", WH + Vector3(x - 1.5 + j * 1.0, 0.95 + level * 1.1, -6.2), Vector3(0.7, 0.55, 0.7), crate.lightened(0.07 * ((j + k) % 3)))
		for s in [-2.1, 2.1]:
			world.wall(WH + Vector3(x + s, 1.7, -6.2), Vector3(0.12, 3.4, 1.0), Color(0.9, 0.5, 0.1))
	# штабели ящиков и бочки
	for p in [Vector2(-9.2, 1.5), Vector2(-9.2, 3.0), Vector2(9.0, 3.5)]:
		world.wall(WH + Vector3(p.x, 0.5, p.y), Vector3(1.2, 1.0, 1.2), crate, "wood")
		world.wall(WH + Vector3(p.x, 1.4, p.y), Vector3(1.0, 0.8, 1.0), crate.lightened(0.1), "wood")
	for p in [Vector2(9.0, -1.0), Vector2(9.0, 0.2), Vector2(8.0, -0.4)]:
		world.st("cyl", WH + Vector3(p.x, 0.5, p.y), Vector3(0.7, 1.0, 0.7), Color(0.2, 0.4, 0.75), true)
	# погрузчик
	var fork := WH + Vector3(0, 0, -1.5)
	world.wall(fork + Vector3(0, 0.6, 0), Vector3(1.2, 0.8, 1.8), Color(1.0, 0.7, 0.1))
	world.st("box", fork + Vector3(0, 1.6, 0.4), Vector3(0.08, 1.4, 0.08), Color(0.2, 0.2, 0.22))
	world.st("box", fork + Vector3(0, 1.9, -0.6), Vector3(1.0, 0.06, 1.8), Color(0.2, 0.2, 0.22))
	world.st("box", fork + Vector3(-0.35, 0.2, -1.8), Vector3(0.1, 0.1, 1.4), Color(0.4, 0.4, 0.44))
	world.st("box", fork + Vector3(0.35, 0.2, -1.8), Vector3(0.1, 0.1, 1.4), Color(0.4, 0.4, 0.44))
	for sx in [-0.6, 0.6]:
		world.st("cyl", fork + Vector3(sx, 0.25, 0.5), Vector3(0.5, 0.2, 0.5), Color(0.1, 0.1, 0.1))
	# жёлтая линия разметки и опасные полосы у ворот
	for k in range(10):
		world.st("box", WH + Vector3(-8.5 + k * 1.9, 0.03, 5.0), Vector3(1.0, 0.01, 0.35), Color(1, 0.85, 0.1) if k % 2 == 0 else Color(0.1, 0.1, 0.1))
	# поддон с работой и кузов грузовика
	world.wall(PALLET + Vector3(0, 0.1, 0), Vector3(3, 0.2, 3), Color(0.5, 0.35, 0.2), "wood")
	U.text(world, "ЗАБИРАЙ ЯЩИКИ", PALLET + Vector3(0, 2.3, 0), 0.3, Color(1, 0.8, 0.3))
	world.wall(TRUCK + Vector3(0, 0.6, 0), Vector3(4, 1.2, 3), Color(0.8, 0.2, 0.2))
	U.text(world, "ГРУЗОВИК: клади сюда", TRUCK + Vector3(0, 2.0, 0), 0.3, Color.WHITE)
	_board(WH + Vector3(0, 0, 4.0), "Грузчик", "load", Color(0.9, 0.6, 0.2))

func _board(pos: Vector3, title: String, kind: String, col: Color) -> void:
	var n := U.node(world, pos)
	U.part(n, "box", Vector3(0, 0.6, 0), Vector3(0.1, 1.2, 0.1), Color(0.25, 0.25, 0.28))
	U.text(n, "РАБОТА", Vector3(0, 1.75, 0), 0.12, Color.WHITE)
	world.items.button(n, Vector3(0, 1.4, 0), Vector3(0.9, 0.25, 0.1), col, title, start.bind(kind))

func start(kind: String) -> void:
	_clear()
	active = kind
	earned = 0
	if kind == "snow":
		for i in range(8):
			var a := i * 0.785 + 0.3
			var p := Vector3(-50 + cos(a) * (10 + i * 2), 0, 2 + sin(a) * (10 + i * 2))
			var n := U.node(world, p)
			U.part(n, "ball", Vector3(0, 0.25, 0), Vector3(1.2, 0.8, 1.2), Color(0.95, 0.97, 1.0))
			U.part(n, "cone", Vector3(0.3, 0.2, 0.2), Vector3(0.7, 0.6, 0.7), Color(0.9, 0.93, 1.0))
			targets.append({"node": n, "pay": 40, "top": p + Vector3(0, 0.6, 0)})
	elif kind == "load":
		for i in range(6):
			var p := PALLET + Vector3(-0.9 + (i % 3) * 0.9, 0.5, -0.45 + (i / 3) * 0.9)
			var n := U.node(world, p)
			U.part(n, "box", Vector3.ZERO, Vector3(0.5, 0.4, 0.5), Color(0.7, 0.5, 0.25))
			U.part(n, "box", Vector3(0, 0.201, 0), Vector3(0.12, 0.01, 0.52), Color(0.9, 0.85, 0.7))
			targets.append({"node": n, "pay": 50, "top": p})
		drop_zone = TRUCK + Vector3(0, 1.4, 0)
	elif kind == "courier":
		var order := range(COURIER_DROPS.size())
		order.shuffle()
		for i in range(4):
			var p := COURIER_START + Vector3(-0.5 + i * 0.34, 0.65, 0)
			var n := U.node(world, p)
			U.part(n, "box", Vector3.ZERO, Vector3(0.3, 0.26, 0.3), Color(0.2, 0.65, 0.3))
			U.part(n, "box", Vector3(0, 0.131, 0), Vector3(0.08, 0.01, 0.31), Color.WHITE)
			var drop: Vector3 = CITY + COURIER_DROPS[order[i]]
			targets.append({"node": n, "pay": 90 + int(p.distance_to(drop)), "top": p, "drop": drop})
	FX.play(world, "coin", world.player.global_position)

func _clear() -> void:
	for t in targets:
		if is_instance_valid(t["node"]):
			t["node"].queue_free()
	targets.clear()
	carried = {}
	_hide_beacon()
	active = ""

func status() -> String:
	if active == "":
		return ""
	return "Работа: %s\nОсталось: %d  Заработано: %d ₽" % [{"snow": "уборка снега", "load": "грузчик", "courier": "курьер"}[active], targets.size(), earned]

func _pay(amount: int, at: Vector3) -> void:
	world.items.money += amount
	earned += amount
	FX.play(world, "coin", at)

func _process(delta: float) -> void:
	if active == "" or world.player == null:
		return
	var pl = world.player
	if active == "snow":
		for h in pl.hands:
			var tip: Vector3 = pl.fingertip(h)
			for t in targets.duplicate():
				if t["node"].global_position.distance_to(tip) < 0.9:
					targets.erase(t)
					t["node"].queue_free()
					_pay(t["pay"], tip)
					pl.buzz(h, 0.5, 0.08)
	elif carried.is_empty():
		for h in pl.hands:
			var tip: Vector3 = pl.fingertip(h)
			for t in targets:
				if t["node"].global_position.distance_to(tip) < 0.35:
					carried = t
					carry_hand = h
					if active == "courier":
						_show_beacon(t["drop"])
					break
			if not carried.is_empty():
				break
	else:
		var tip: Vector3 = pl.fingertip(carry_hand)
		carried["node"].global_position = tip
		var done := tip.distance_to(drop_zone) < 1.6
		if active == "courier":
			done = Vector2(tip.x - carried["drop"].x, tip.z - carried["drop"].z).length() < 2.0 and tip.y < 3.0
		if done:
			targets.erase(carried)
			carried["node"].queue_free()
			_pay(carried["pay"], tip)
			pl.buzz(carry_hand, 0.6, 0.1)
			carried = {}
			_hide_beacon()
	if targets.is_empty() and active != "":
		_pay(100, pl.global_position)
		active = ""

func _show_beacon(at: Vector3) -> void:
	_hide_beacon()
	beacon = U.node(world, at)
	U.part(beacon, "cyl", Vector3(0, 14, 0), Vector3(0.35, 24, 0.35), Color(0.2, 1, 0.4, 0.4), true)
	U.text(beacon, "ДОСТАВЬ СЮДА", Vector3(0, 2.6, 0), 0.3, Color(0.7, 1, 0.7)).billboard = BaseMaterial3D.BILLBOARD_ENABLED

func _hide_beacon() -> void:
	if is_instance_valid(beacon):
		beacon.queue_free()
	beacon = null
