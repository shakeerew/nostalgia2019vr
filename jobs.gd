extends Node3D
# Дополнительные работы: уборка снега, грузчик (в городе), мойщик окон (Москва-Сити).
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

func build() -> void:
	_board(Vector3(-52, 0, -4), "Уборка снега", "snow", Color(0.5, 0.75, 1.0))
	_board(Vector3(-49, 0, -4), "Грузчик", "load", Color(0.9, 0.6, 0.2))
	_board(CITY + Vector3(-6, 0, 12), "Мойщик окон", "wash", Color(0.3, 0.8, 0.8))
	# фасад-стенд для мойки окон в Москва-Сити
	var f := CITY + Vector3(0, 0, 20)
	world.wall(f + Vector3(0, 5, 1), Vector3(14, 10, 0.4), Color(0.3, 0.4, 0.55))
	U.text(world, "ФАСАД: мой окна", f + Vector3(0, 10.6, 0), 0.7, Color(1, 0.9, 0.4), 180)
	# склад грузчика: поддон с коробками и кузов грузовика
	var s := Vector3(-44, 0, -10)
	world.wall(s + Vector3(0, 0.1, 0), Vector3(3, 0.2, 3), Color(0.5, 0.35, 0.2), "wood")
	U.text(world, "СКЛАД", s + Vector3(0, 2.2, 0), 0.5, Color(1, 0.8, 0.3))
	world.wall(Vector3(-36, 0.6, -10), Vector3(4, 1.2, 3), Color(0.8, 0.2, 0.2))
	U.text(world, "ГРУЗОВИК: клади сюда", Vector3(-36, 2.0, -10), 0.35, Color.WHITE)
	hud = U.text(world, "", Vector3(0, 0, 0), 0.05, Color(1, 1, 0.5))
	hud.visible = false
	hud.billboard = BaseMaterial3D.BILLBOARD_ENABLED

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
			var p := Vector3(-45 + (i % 3) * 0.9, 0.5, -11 + (i / 3) * 0.9)
			var n := U.node(world, p)
			U.part(n, "box", Vector3.ZERO, Vector3(0.5, 0.4, 0.5), Color(0.7, 0.5, 0.25))
			U.part(n, "box", Vector3(0, 0.201, 0), Vector3(0.12, 0.01, 0.52), Color(0.9, 0.85, 0.7))
			targets.append({"node": n, "pay": 50, "top": p})
		drop_zone = Vector3(-36, 1.4, -10)
	elif kind == "wash":
		var f := CITY + Vector3(0, 0, 20)
		for i in range(8):
			var p := f + Vector3(-5.25 + (i % 4) * 3.5, 3.0 + (i / 4) * 4.0, -1.0)
			var n := U.node(world, p)
			U.part(n, "box", Vector3.ZERO, Vector3(2.6, 2.6, 0.08), Color(0.4, 0.35, 0.28), true)
			targets.append({"node": n, "pay": 60, "top": p})
	FX.play(world, "coin", world.player.global_position)

func _clear() -> void:
	for t in targets:
		if is_instance_valid(t["node"]):
			t["node"].queue_free()
	targets.clear()
	carried = {}
	active = ""

func status() -> String:
	if active == "":
		return ""
	return "Работа: %s\nОсталось: %d  Заработано: %d ₽" % [{"snow": "уборка снега", "load": "грузчик", "wash": "мойка окон"}[active], targets.size(), earned]

func _pay(amount: int, at: Vector3) -> void:
	world.items.money += amount
	earned += amount
	FX.play(world, "coin", at)

func _process(delta: float) -> void:
	if active == "" or world.player == null:
		return
	var pl = world.player
	for h in pl.hands:
		var tip: Vector3 = pl.fingertip(h)
		if active == "load":
			if carried.is_empty():
				for t in targets:
					if t["node"].global_position.distance_to(tip) < 0.35:
						carried = t
						break
			else:
				carried["node"].global_position = tip
				if tip.distance_to(drop_zone) < 1.6 and not (Input.is_action_pressed("ui_cancel") and false):
					targets.erase(carried)
					carried["node"].queue_free()
					_pay(carried["pay"], tip)
					pl.buzz(h, 0.6, 0.1)
					carried = {}
		else:
			for t in targets.duplicate():
				var reach := 0.9 if active == "snow" else 1.3
				if t["node"].global_position.distance_to(tip) < reach and (active == "wash" or tip.y < 1.3 or true):
					targets.erase(t)
					t["node"].queue_free()
					_pay(t["pay"], tip)
					pl.buzz(h, 0.5, 0.08)
	if targets.is_empty() and active != "":
		_pay(100, pl.global_position)
		active = ""
