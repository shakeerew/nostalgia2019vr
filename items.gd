extends Node3D
# Всё интерактивное: кнопки, дверь, телевизор, подарки, шлемы, телефон, тир.
const U = preload("res://u.gd")
const Player = preload("res://player.gd")
const Models = preload("res://models.gd")
const Phone = preload("res://phone.gd")
const FX = preload("res://fx.gd")
const Arena = preload("res://arena.gd")
const NAMES := {"tag": "Горилла-тэг", "banana": "Бананы", "shooter": "Тир", "boxing": "Бокс", "bubbles": "Пузыри", "snow": "Снежинки"}
const LIBRARY := {"q1": ["tag", "banana", "bubbles"], "q2": ["tag", "banana", "shooter", "bubbles"], "q3": ["tag", "banana", "shooter", "boxing", "bubbles", "snow"]}
const FURNITURE_SIZE := {"sofa": Vector3(1.7, 0.7, 0.8), "chair": Vector3(0.5, 0.9, 0.45), "table": Vector3(1.1, 0.6, 0.8), "lamp": Vector3(0.35, 1.2, 0.35),
	"shelf": Vector3(0.9, 1.4, 0.3), "bed": Vector3(1.1, 0.4, 1.9), "plant": Vector3(0.35, 0.7, 0.35), "tv": Vector3(1.1, 0.7, 0.2),
	"sink": Vector3(0.7, 0.9, 0.45), "toilet": Vector3(0.4, 0.55, 0.6), "bath": Vector3(0.8, 0.5, 1.7), "fridge": Vector3(0.7, 1.7, 0.65)}
const PICKUP := Vector3(-59.5, 0, 7.5)
const VIDEO_CHANNELS := ["Снежное шоу", "Прыгающие мячи", "Гонки"]

var world: Node3D
var player: Player
var buttons: Array = []
var grabs: Array = []
var targets: Array = []
var clock := 0.0

var door_hinge: Node3D
var door_open := false

var tv_on := false
var tv_channel := 0
var tv_screen: Node3D
var tv_bits: Array = []
var tv_title: Label3D

var phones: Array = []
var mole := 0
var mole_score := 0

var game := ""
var arena: Node3D
var menu_spot := Vector3.ZERO
var menu_turn := 0.0
var dome: Node3D
var game_root: Node3D
var game_things: Array = []
var game_label: Label3D
var game_item: Dictionary = {}
var score := 0
var headset := ""
var boot := 0.0
var return_pos := Vector3.ZERO
var back_was := false
var menu_nodes: Array = []
var money := 500
var wallet: Label3D
var backpack: Array = []
var job: Dictionary = {}
var drive: Node3D
var my_cars: Array = []
var has_house := false
var has_apts := [false, false, false]
var latched := [false, false]
var away := [0.0, 0.0]
var press_wait := 0.0
var radios: Array = []
var track := 0
var guests := false
var net: Node3D
var car_nodes: Array = []
var drive_speed := 0.0
var loading := {}
var style := {"skin": 0, "jacket": 0, "hat": 0}
var guest_label: Label3D
var track_phone := -1
var save_wait := 10.0
var loaded := false

func _ready() -> void:
	_door()
	_phone()
	_headset("q2", "Meta Quest 2 (витрина)", Vector3(16, 1.05, -34), Color(0.92, 0.92, 0.94))
	_headset("q3", "Meta Quest 3 (витрина)", Vector3(20, 1.05, -34), Color(0.85, 0.86, 0.9))
	_shops()
	_place_switches()
	_radios()
	wallet = U.text(self, "", Vector3.ZERO, 0.035, Color(0.5, 1, 0.5))
	wallet.billboard = BaseMaterial3D.BILLBOARD_ENABLED

# ---------- общие элементы ----------
func button(parent: Node, pos: Vector3, size: Vector3, color: Color, label: String, action: Callable, vr := false) -> Node3D:
	var b := U.node(parent, pos)
	U.part(b, "box", Vector3.ZERO, size, color)
	if label != "":
		U.fit(U.text(b, label, Vector3(0, 0, size.z / 2 + 0.002), minf(size.y * 0.4, 0.05)), size.x * 0.92)
	buttons.append({"node": b, "half": size / 2 + Vector3(0.012, 0.012, 0.025), "action": action, "inside": [false, false], "wait": 0.0, "vr": vr})
	return b

func add_grab(kind: String, node: Node3D, radius := 0.3) -> Dictionary:
	var g := {"kind": kind, "node": node, "radius": radius, "hand": null, "look": kind, "owned": false, "fall": false, "vel": Vector3.ZERO, "last": node.position}
	grabs.append(g)
	return g

# ---------- дверь дома ----------
func _door() -> void:
	door_hinge = U.node(self, Vector3(-1, 0, -4))
	var sb := U.solid(door_hinge, Vector3(1, 1.25, 0), Vector3(1.96, 2.5, 0.1))
	U.part(sb, "box", Vector3.ZERO, Vector3(1.96, 2.5, 0.1), Color(0.5, 0.28, 0.14))
	for y in [-0.6, 0.55]:
		U.part(sb, "box", Vector3(0, y, 0), Vector3(1.4, 0.8, 0.12), Color(0.62, 0.37, 0.2))
	U.part(sb, "ball", Vector3(0.75, 0, 0.1), Vector3.ONE * 0.11, Color(1, 0.8, 0.2))
	button(self, Vector3(1.35, 1.2, -3.85), Vector3(0.3, 0.2, 0.08), Color(0.2, 0.6, 0.3), "Дверь", toggle_door)
	button(self, Vector3(1.35, 1.2, -4.15), Vector3(0.3, 0.2, 0.08), Color(0.2, 0.6, 0.3), "", toggle_door)

func toggle_door() -> void:
	door_open = not door_open
	var tween := create_tween()
	tween.tween_property(door_hinge, "rotation:y", PI * 0.55 if door_open else 0.0, 0.6).set_trans(Tween.TRANS_SINE)

# ---------- телевизор ----------
func _tv() -> void:
	var tv := U.node(self, Vector3(4.75, 1.45, 1))
	tv.rotation_degrees.y = -90
	U.part(tv, "box", Vector3.ZERO, Vector3(2.2, 1.3, 0.08), Color(0.04, 0.04, 0.05))
	tv_screen = U.node(tv, Vector3(0, 0, 0.06))
	U.part(tv_screen, "box", Vector3(0, 0, -0.015), Vector3(2.05, 1.15, 0.01), Color(0.1, 0.18, 0.35), true)
	for i in range(14):
		tv_bits.append(U.part(tv_screen, "ball", Vector3.ZERO, Vector3.ONE * 0.1, Color.from_hsv(i / 14.0, 0.7, 1), true))
	tv_title = U.text(tv_screen, "", Vector3(0, 0.46, 0.08), 0.1)
	tv_screen.visible = false
	var panel := U.node(self, Vector3(4.15, 0.85, 1))
	panel.rotation_degrees.y = -90
	button(panel, Vector3(-0.35, 0, 0), Vector3(0.28, 0.16, 0.08), Color(0.7, 0.15, 0.15), "Вкл", tv_power)
	button(panel, Vector3(0, 0, 0), Vector3(0.28, 0.16, 0.08), Color(0.2, 0.3, 0.6), "Канал", tv_next)

func tv_power() -> void:
	if tv_screen == null:
		return
	tv_on = not tv_on
	tv_screen.visible = tv_on

func tv_next() -> void:
	tv_channel = (tv_channel + 1) % VIDEO_CHANNELS.size()

func _animate(bits: Array, channel: int, w: float, h: float) -> void:
	for i in range(bits.size()):
		var b: Node3D = bits[i]
		var k := float(i) / bits.size()
		var p := Vector3.ZERO
		if channel == 0:
			p = Vector3(sin(i * 7.3 + clock * 0.4) * w, h - fposmod(clock * 0.25 + k * 2.3, 1.0) * h * 2, 0)
		elif channel == 1:
			p = Vector3((k * 2 - 1) * w, absf(sin(clock * 3 + i * 0.6)) * h * 1.6 - h * 0.8, 0)
		else:
			p = Vector3(fposmod(clock * (0.2 + k * 0.4) + k * 3, 2.0) * w - w, (k * 2 - 1) * h * 0.8, 0)
		b.position = Vector3(p.x, p.y, 0.01)

# ---------- подарки и Quest 1 ----------
func _gifts() -> void:
	for d in [[Vector3(-2.2, 0.25, 4.1), Color(0.85, 0.1, 0.15), "candy"], [Vector3(-2.7, 0.25, 3.2), Color(0.1, 0.35, 0.85), "spinner"], [Vector3(-1.4, 0.25, 4.9), Color(0.5, 0.15, 0.75), "q1"]]:
		var g := U.node(self, d[0])
		U.part(g, "box", Vector3.ZERO, Vector3.ONE * 0.4, d[1])
		U.part(g, "box", Vector3.ZERO, Vector3(0.42, 0.42, 0.07), Color(1, 0.8, 0.15))
		U.part(g, "box", Vector3.ZERO, Vector3(0.07, 0.42, 0.42), Color(1, 0.8, 0.15))
		for x in [-0.07, 0.07]:
			U.part(g, "ball", Vector3(x, 0.24, 0), Vector3(0.14, 0.08, 0.08), Color(1, 0.8, 0.15))
		var item := add_grab("gift", g, 0.45)
		item["content"] = d[2]
		item["look"] = "parcel"
	U.text(self, "Подарки: рука у коробки + grip", Vector3(0, 2.3, 5.8), 0.18, Color.WHITE, 180)

func open_gift(item: Dictionary) -> void:
	var p: Vector3 = item["node"].position
	FX.play(self, "open", p)
	grabs.erase(item)
	var box: Node3D = item["node"]
	var tween := create_tween()
	tween.tween_property(box, "scale", Vector3.ONE * 1.4, 0.15)
	tween.tween_property(box, "scale", Vector3.ONE * 0.01, 0.25)
	tween.tween_callback(box.queue_free)
	if item["content"] == "q1":
		_headset("q1", "Oculus Quest 1\nЛови бананы", p + Vector3(0, 0.1, 0), Color(0.09, 0.09, 0.1))
	elif item["content"] == "candy":
		for i in range(8):
			U.part(self, "ball", p + Vector3(cos(i) * 0.2, -0.18, sin(i) * 0.2), Vector3.ONE * 0.12, Color(1, 0.55, 0.05))
	else:
		var s := U.node(self, p)
		for i in range(3):
			U.part(s, "ball", Vector3(cos(i * TAU / 3) * 0.09, 0, sin(i * TAU / 3) * 0.09), Vector3(0.12, 0.04, 0.12), Color(0.1, 0.85, 0.9))
		add_grab("spinner", s)

func _headset(kind: String, title: String, pos: Vector3, color: Color) -> void:
	var n := Models.build(kind, self)
	n.position = pos
	U.text(n, title, Vector3(0, 0.22, 0), 0.05)
	add_grab(kind, n)

# вещь или мебель по названию модели
func add_item(look: String, pos: Vector3, yaw := 0.0) -> Dictionary:
	var n := Models.build(look, self)
	n.position = pos
	n.rotation.y = yaw
	var kind := look
	var radius := 0.3
	if look in Models.FURNITURE:
		kind = "furniture"
		radius = 0.9
	elif look in ["burger", "fries", "pizza", "icecream", "juice", "fruit", "bun", "donut", "sushi", "sushi_set", "coffee"]:
		kind = "food"
	elif look.begins_with("box_"):
		kind = "box"
	var item := add_grab(kind, n, radius)
	item["look"] = look
	item["owned"] = true
	if kind == "furniture":
		var size: Vector3 = FURNITURE_SIZE.get(look, Vector3(0.6, 0.6, 0.6))
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		body.collision_layer = 4
		body.collision_mask = 0
		n.add_child(body)
		item["body"] = body
	if look == "switch":
		var screen := U.text(n, "Карманные монстры\nПоймано: 0", Vector3(0, 0.025, 0.012), 0.012, Color(0.05, 0.1, 0.05))
		screen.name = "Screen"
		n.set_meta("caught", [])
		button(n, Vector3(0, -0.035, 0.014), Vector3(0.1, 0.03, 0.01), Color(0.9, 0.3, 0.2), "Бросить мяч", _switch_throw.bind(n))
	if kind == "box":
		item["content"] = look.trim_prefix("box_")
		item["lid"] = n.get_node("Lid")
	return item

# ---------- VR: загрузка, меню, игры ----------
func start_game(item: Dictionary) -> void:
	headset = item["kind"]
	game = "boot"
	boot = 0.0
	game_item = item
	item["node"].visible = false
	player.reset_motion()
	player.frozen = true
	# уносим игрока высоко вверх, чтобы город не мешал
	return_pos = player.global_position
	player.global_position += Vector3(0, 150, 0)
	game_root = U.node(self)
	game_root.global_position = player.camera.global_position
	game_root.rotation.y = player.camera.global_rotation.y
	menu_spot = player.global_position
	menu_turn = player.rotation.y
	dome = U.part(game_root, "ball", Vector3.ZERO, Vector3.ONE * 9, Color(0.05, 0.03, 0.16), true)
	var m: StandardMaterial3D = dome.material_override.duplicate()
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	dome.material_override = m
	for i in range(60):
		var a := i * 2.4
		U.part(game_root, "box", Vector3(cos(a) * 3.5, fmod(i * 0.37, 3.5) - 1.2, sin(a) * 3.5), Vector3.ONE * 0.025, Color.WHITE, true)
	game_label = U.text(game_root, "", Vector3(0, 0.4, -1.4), 0.1)
	FX.play(self, "boot", game_root.global_position)

func _clear_game() -> void:
	if arena != null:
		# из большой игры возвращаемся на место меню
		arena = null
		player.reset_motion()
		player.frozen = true
		player.rotation.y = menu_turn  # повороты внутри игры не переносятся в город
		player.global_position = menu_spot
		dome.visible = true
		game_label.visible = true
	for n in menu_nodes + game_things:
		if is_instance_valid(n):
			game_root.remove_child(n)
			n.queue_free()
	menu_nodes.clear()
	game_things.clear()

func show_menu() -> void:
	_clear_game()
	game = "menu"
	game_label.text = ""
	var list: Array = LIBRARY[headset]
	var root := U.node(game_root, Vector3(0, 0.05, -0.75))
	menu_nodes.append(root)
	# окно-панель с заголовком, строкой состояния и плитками приложений
	U.part(root, "box", Vector3(0, 0, 0), Vector3(0.78, 0.46, 0.012), Color(0.1, 0.11, 0.16, 0.92), true)
	U.part(root, "box", Vector3(0, 0.2, 0.008), Vector3(0.78, 0.06, 0.005), Color(0.18, 0.2, 0.3), true)
	U.text(root, "Библиотека  •  %s" % headset.to_upper(), Vector3(-0.1, 0.2, 0.012), 0.022, Color.WHITE)
	U.text(root, "Заряд 87%%   Wi-Fi   %s" % ("друзей онлайн: %d" % net.others.size() if net else ""), Vector3(0.22, 0.2, 0.012), 0.012, Color(0.7, 0.8, 1))
	for i in range(list.size()):
		var pos := Vector3(-0.27 + (i % 4) * 0.18, 0.07 - (i / 4) * 0.19, 0.02)
		U.part(root, "box", pos + Vector3(0, 0, -0.008), Vector3(0.165, 0.165, 0.008), Color.from_hsv(i * 0.17, 0.55, 0.35), true)
		menu_nodes.append(button(root, pos, Vector3(0.15, 0.15, 0.025), Color.from_hsv(i * 0.17, 0.65, 0.85), NAMES[list[i]], play_game.bind(list[i]), true))
	# нижняя панель с иконками, как у настоящего VR
	U.part(root, "box", Vector3(0, -0.285, 0.01), Vector3(0.5, 0.07, 0.012), Color(0.14, 0.15, 0.22, 0.95), true)
	for k in range(5):
		U.part(root, "ball", Vector3(-0.18 + k * 0.09, -0.285, 0.02), Vector3(0.04, 0.04, 0.012), Color.from_hsv(k * 0.2, 0.3, 0.9), true)
	U.text(root, "Снять шлем: B или Y", Vector3(0, -0.34, 0.012), 0.014, Color(0.7, 0.75, 0.9))

func play_game(kind: String) -> void:
	_clear_game()
	game = kind
	score = 0
	if kind == "tag":
		_open_arena()
		return
	var colors := {"banana": Color(1, 0.85, 0.1), "shooter": Color(1, 0.2, 0.25), "boxing": Color(0.15, 0.8, 1), "bubbles": Color(0.5, 0.9, 1, 0.55), "snow": Color.WHITE}
	for i in range(5):
		var size := Vector3.ONE * (0.22 if kind == "shooter" else 0.13)
		if kind == "banana":
			size = Vector3(0.07, 0.19, 0.07)
		var t := U.part(game_root, "box" if kind == "boxing" else "ball", Vector3.ZERO, size, colors[kind], true)
		game_things.append(t)
		_respawn(t)
	_score(0)

func _open_arena() -> void:
	dome.visible = false
	game_label.visible = false
	arena = Arena.new()
	arena.items = self
	arena.player = player
	game_root.add_child(arena)
	arena.global_transform = Transform3D(Basis.IDENTITY, player.camera.global_position + Vector3(0, -0.8, 0))
	arena.build()
	game_things.append(arena)
	player.reset_motion()
	player.frozen = false

func _respawn(t: Node3D) -> void:
	if game == "banana" or game == "snow":
		t.position = Vector3(randf_range(-0.5, 0.5), randf_range(0.4, 1.3), randf_range(-0.55, -0.3))
	elif game == "shooter":
		t.position = Vector3(randf_range(-1.4, 1.4), randf_range(-0.5, 0.8), randf_range(-3.0, -2.0))
	elif game == "bubbles":
		t.position = Vector3(randf_range(-0.5, 0.5), randf_range(-1.4, -0.7), randf_range(-0.55, -0.3))
	else:
		t.position = Vector3(randf_range(-0.45, 0.45), randf_range(-0.45, 0.05), randf_range(-4.0, -1.5))

func _score(add: int) -> void:
	score += add
	game_label.text = "%s\nСчёт: %d\nB или Y: в меню" % [NAMES[game], score]

func stop_game() -> void:
	_clear_game()
	game = ""
	game_root.queue_free()
	game_item["node"].visible = true
	_release(game_item)
	player.global_position = return_pos
	player.frozen = false
	player.reset_motion()

func _play(delta: float) -> void:
	var back := h_exit()
	var pressed := back and not back_was
	back_was = back
	if game == "boot":
		boot += delta
		game_label.text = "∞ Meta\n" + "■".repeat(mini(int(boot * 5), 10))
		game_label.modulate.a = clampf(boot, 0.0, 1.0)
		if boot > 2.2:
			show_menu()
		return
	if pressed:
		if game == "menu":
			stop_game()
		else:
			show_menu()
		return
	if arena != null:
		arena.update(delta)
		return
	for t in game_things:
		if game == "banana":
			t.position.y -= 0.45 * delta
		elif game == "snow":
			t.position.y -= 0.8 * delta
		elif game == "bubbles":
			t.position.y += 0.35 * delta
		elif game == "boxing":
			t.position.z += 1.1 * delta
			t.rotate_y(delta * 2)
		for h in player.hands:
			if game != "shooter" and t.global_position.distance_to(player.fingertip(h)) < 0.13:
				player.buzz(h, 0.7, 0.08)
				FX.play(self, "coin", t.global_position, -8.0)
				_score(1)
				_respawn(t)
		if t.position.y < -1.5 or t.position.y > 1.5 or t.position.z > 0.3:
			_respawn(t)

func h_exit() -> bool:
	for h in player.hands:
		if h["grip"].is_button_pressed("by_button"):
			return true
	return false

# ---------- бластер ----------
func shoot(h: Dictionary) -> void:
	var aim: Node3D = h["aim"]
	var from := player.hand_pos(h)
	var dir := -aim.global_basis.z.normalized()
	player.buzz(h, 0.9, 0.07)
	FX.play(self, "shot", from, -6.0)
	var beam := U.part(self, "box", Vector3.ZERO, Vector3.ONE, Color(0.3, 0.9, 1), true)
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	beam.global_transform = Transform3D(Basis(x * 0.012, x.cross(dir) * 0.012, -dir * 6), from + dir * 3)
	get_tree().create_timer(0.07).timeout.connect(beam.queue_free)
	var list: Array = game_things if game == "shooter" else targets
	for t in list:
		var along: float = (t.global_position - from).dot(dir)
		if along > 0 and (from + dir * along).distance_to(t.global_position) < 0.3 and t.visible:
			if game == "shooter":
				_score(1)
				_respawn(t)
			else:
				t.visible = false
				get_tree().create_timer(3.0).timeout.connect(t.show)
			break

# ---------- телефоны ----------
func _phone() -> void:
	for i in range(2):
		var phone := Phone.new()
		phone.setup(self, Vector3(-2.5, 0.66, 0.7 + i * 0.6), Color(0.08, 0.08, 0.1) if i == 0 else Color(0.7, 0.15, 0.2))
		add_grab("phone", phone.body, 0.3)
		phones.append(phone)
	U.text(self, "Телефоны: grip, кнопки нажимай другой рукой", Vector3(-2.5, 1.12, 1), 0.06, Color.WHITE, 90)

# ---------- обработка рук ----------
func _behind(pos: Vector3) -> bool:
	var local := player.camera.to_local(pos)
	return local.z > 0.02 and local.y < 0.15 and local.length() < 0.6

func _release(item: Dictionary) -> void:
	if item.has("body"):
		item["body"].collision_layer = 4
	item["hand"] = null
	item["fall"] = true
	item["vel"] = Vector3.ZERO

func _grab_input(h: Dictionary) -> void:
	var grip: XRController3D = h["grip"]
	var down := grip.get_float("grip") > 0.6
	var trigger := grip.get_float("trigger") > 0.6
	if down and not h["grip_down"] and h["held"] == null and game == "":
		var found = null
		var best := 99.0
		for item in grabs:
			var d := player.hand_pos(h).distance_to(item["node"].global_position)
			if item["hand"] == null and item["node"].visible and d < item["radius"] and d < best:
				found = item
				best = d
		if found == null and not backpack.is_empty() and _behind(grip.global_position):
			found = backpack.pop_back()
			found["node"].visible = true
		if found != null:
			if found["kind"] == "proxy":
				found = take_proxy(found)
			if found["kind"] == "gift":
				open_gift(found)
			else:
				found["hand"] = h
				found["fall"] = false
				h["held"] = found
				if found.has("body"):
					found["body"].collision_layer = 0
			FX.play(self, "grab", grip.global_position)
			player.buzz(h)
	elif not down and h["held"] != null:
		var item: Dictionary = h["held"]
		h["held"] = null
		if item["kind"] not in ["gun", "furniture"] and _behind(grip.global_position):
			store(item)
		else:
			var throw: Vector3 = item["vel"]
			_release(item)
			item["vel"] = throw.limit_length(6.0)
	if trigger and not h["trigger_down"]:
		var held = h["held"]
		if game == "shooter" or (held != null and held["kind"] == "gun"):
			shoot(h)
		elif held != null and held["kind"] == "box":
			open_box(held)
	h["grip_down"] = down
	h["trigger_down"] = trigger

func store(item: Dictionary) -> void:
	item["hand"] = null
	item["fall"] = false
	item["node"].visible = false
	item["node"].position = Vector3(0, -80, 0)
	backpack.append(item)
	FX.play(self, "open", player.camera.global_position, -6.0)

func _hold(delta: float) -> void:
	var head := player.camera.global_position
	for h in player.hands:
		var item = h["held"]
		if item == null:
			continue
		var node: Node3D = item["node"]
		var pos: Vector3 = player.hand_pos(h)
		if item["kind"] == "gun":
			node.global_transform = Transform3D(h["aim"].global_basis.orthonormalized(), pos)
		elif item["kind"] == "furniture":
			var ahead: Vector3 = -h["aim"].global_basis.z
			ahead.y = 0
			node.global_position = pos + ahead.normalized() * 0.7
			node.rotation = Vector3(0, h["aim"].global_rotation.y, 0)
		elif item["kind"] == "phone":
			node.global_position = pos + Vector3(0, 0.2, 0)
			if head.distance_to(node.global_position) > 0.05:
				node.look_at(head, Vector3.UP, true)
		else:
			node.global_transform = Transform3D(h["aim"].global_basis.orthonormalized(), pos)
			if item["kind"] == "spinner":
				node.rotate_object_local(Vector3.UP, fmod(clock * 14, TAU))
		item["vel"] = (node.position - item["last"]) / maxf(delta, 0.001)
		item["last"] = node.position
		if game == "" and h["grip"].global_position.distance_to(head) < 0.3:
			if item["kind"] in LIBRARY:
				item["hand"] = null
				h["held"] = null
				start_game(item)
			elif item["kind"] == "food":
				FX.play(self, "eat", head)
				h["held"] = null
				grabs.erase(item)
				node.queue_free()

# простое падение брошенных предметов
func _fall(delta: float) -> void:
	for item in grabs:
		if not item["fall"]:
			continue
		var node: Node3D = item["node"]
		item["vel"] += Vector3(0, -8.0 * delta, 0)
		var from := node.global_position
		var half := Models.half(item["look"])
		var to: Vector3 = from + item["vel"] * delta
		var q := PhysicsRayQueryParameters3D.create(from, to + (to - from).normalized() * half, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			if hit.normal.y > 0.6:
				node.global_position = hit.position + Vector3(0, half, 0)
				node.rotation = Vector3(0, node.rotation.y, 0)
				item["fall"] = false
				FX.play(self, "drop", node.global_position, -10.0)
			else:
				item["vel"] = Vector3(0, minf(item["vel"].y, 0.0), 0)
		else:
			node.global_position = to
		if node.global_position.y < -20:
			node.global_position.y = 1.0
			item["vel"] = Vector3.ZERO

func _touch_buttons(delta: float) -> void:
	var stale := false
	press_wait = maxf(press_wait - delta, 0.0)
	for i in range(2):
		var h: Dictionary = player.hands[i]
		var touched = null
		var tip := player.fingertip(h)
		var held_phone: bool = h["held"] != null and h["held"]["kind"] == "phone"
		for b in buttons:
			if not is_instance_valid(b["node"]):
				stale = true
				continue
			var node: Node3D = b["node"]
			if held_phone or b["vr"] != (game != "") or node.global_position.distance_squared_to(tip) > 4.0 or not node.is_visible_in_tree():
				continue
			var local := node.to_local(tip)
			var half: Vector3 = b["half"]
			if absf(local.x) < half.x and absf(local.y) < half.y and absf(local.z) < half.z:
				touched = b
				break
		if stale:
			buttons = buttons.filter(func(b): return is_instance_valid(b["node"]))
			stale = false
		if touched == null:
			away[i] += delta
			if away[i] > 0.12:
				latched[i] = false
			continue
		away[i] = 0.0
		if latched[i] or press_wait > 0.0:
			latched[i] = true
			continue
		latched[i] = true
		press_wait = 0.25
		player.buzz(h)
		FX.play(self, "click", touched["node"].global_position)
		touched["action"].call()

func _process(delta: float) -> void:
	clock += delta
	for h in player.hands:
		_grab_input(h)
	_hold(delta)
	_fall(delta)
	_economy(delta)
	_touch_buttons(delta)
	if tv_on:
		tv_title.text = VIDEO_CHANNELS[tv_channel]
		_animate(tv_bits, tv_channel, 0.95, 0.45)
	for phone in phones:
		phone.update()
	save_wait -= delta
	if save_wait <= 0.0:
		save_wait = 10.0
		_save()
	if game != "":
		_play(delta)
	if not loading.is_empty():
		_loading_tick(delta)

# ---------- магазины, деньги, работа, машины, дом ----------
func _shops() -> void:
	_stand_at("mcd", [["Бургер", 100, "burger"], ["Картошка", 70, "fries"]])
	_stand_at("ikea", [["Quest 1", 600, "q1"], ["Quest 2", 1200, "q2"], ["Quest 3", 2500, "q3"]])
	_stand_at("Игры и диски 2019", [["Бластер", 300, "gun"], ["Консоль Switch + Монстры", 1500, "switch"]])
	_stand_at("mcd_auto", [["Бургер", 100, "burger"], ["Картошка", 70, "fries"], ["Сок", 50, "juice"]], 0.7)
	_stand_at("Салон связи", [["Телефон", 800, "phone"]])
	_stand_at("Спиннеры и слаймы", [["Спиннер", 150, "spinner"]])
	_stand_at("Продукты 24", [["Мандарин", 40, "fruit"]])
	_stand_at("Электроника", [["Телефон розовый", 800, "phone"], ["Телефон синий", 1200, "phone_blue"], ["Телефон золотой", 3000, "phone_gold"]], 0.6)
	_stand_at("el_phones", [["Nintendo Switch", 1500, "switch"]], 0.6)
	_stand_at("ikea_switch", [["Nintendo Switch", 1500, "switch"]], 0.9)
	_stand_at("el_vr", [["Quest 1", 600, "q1"], ["Quest 2", 1200, "q2"], ["Quest 3", 2500, "q3"]], 0.6)
	_stand_at("el_scooter", [["Электросамокат оранж.", 900, "scooter_1"], ["Электросамокат голубой", 1100, "scooter_2"]], 0.6)
	_stand_at("Автосалон", [["Красная машина", 2000, "car_red"], ["Синяя машина", 3500, "car_blue"], ["Спорткар", 6000, "car_gold"], ["Внедорожник", 8000, "car_black"]])
	_stand_at("Агентство жилья", [["Новый дом", 5000, "house"], ["Квартира, 1 этаж", 2500, "apt0"], ["Квартира, 2 этаж", 3500, "apt1"], ["Квартира, 3 этаж", 4500, "apt2"]])
	_stand_at("mall0", [["Бургер", 100, "burger"], ["Пицца", 180, "pizza"], ["Мороженое", 60, "icecream"], ["Сок", 50, "juice"]])
	_stand_at("mall1", [["Телефон розовый", 800, "phone"], ["Телефон синий", 1200, "phone_blue"], ["Телефон золотой", 3000, "phone_gold"]])
	_stand_at("mall2", [["Quest 1", 600, "q1"], ["Quest 2", 1200, "q2"], ["Quest 3", 2500, "q3"]])
	_stand_at("mall3", [["Бластер", 300, "gun"], ["Спиннер", 150, "spinner"], ["Мандарин", 40, "fruit"]])
	_stand_at("ikea_f1", [["Диван", 400, "sofa"], ["Стул", 100, "chair"], ["Стол", 200, "table"], ["Лампа", 150, "lamp"]], 0.9)
	_stand_at("ikea_f3", [["Телевизор", 500, "tv"], ["Раковина", 250, "sink"], ["Унитаз", 300, "toilet"], ["Ванна", 450, "bath"], ["Холодильник", 600, "fridge"]], 0.9)
	_stand_at("ikea_f2", [["Шкаф", 300, "shelf"], ["Кровать", 600, "bed"], ["Цветок", 80, "plant"]], 0.9)
	for spot in [Vector3(2.2, 1.0, -3.8), Vector3(60.0, 1.0, 28.4)]:
		var panel := U.node(self, spot)
		button(panel, Vector3.ZERO, Vector3(0.45, 0.25, 0.08), Color(0.5, 0.2, 0.6), "Гости: вкл/выкл", toggle_guests)
	guest_label = U.text(self, "Гости: нельзя", Vector3(2.2, 1.35, -3.8), 0.09)
	# пункт выдачи заказов у офиса доставки
	var desk := U.node(self, PICKUP)
	U.part(desk, "box", Vector3(0, 0.25, 0), Vector3(1.8, 0.5, 0.8), Color(0.75, 0.5, 0.15))
	U.solid(desk, Vector3(0, 0.25, 0), Vector3(1.8, 0.5, 0.8))
	U.text(desk, "ПУНКТ ВЫДАЧИ ЗАКАЗОВ\nЗаказ: приложение в телефоне\nили зелёная кнопка рядом", Vector3(0, 1.45, 0), 0.13)
	button(desk, Vector3(1.15, 0.7, 0.2), Vector3(0.4, 0.22, 0.1), Color(0.15, 0.6, 0.25), "Заказ", start_job)
	var bin := U.node(self, Vector3(14.5, 0.4, -20))
	U.part(bin, "cyl", Vector3.ZERO, Vector3(0.7, 0.8, 0.7), Color(0.2, 0.35, 0.3))
	U.text(bin, "Мусорка для коробок", Vector3(0, 0.65, 0), 0.09)
	set_meta("bin", bin.position)

# киоск ставится перед прилавком, лицом к покупателям
func _stand_at(key: String, goods: Array, dist := -1.0) -> void:
	var dk: Dictionary = world.desks[key]
	var d: Vector3 = dk["d"]
	var gap: float = dk["depth"] / 2.0 + 0.55 if dist < 0.0 else dist
	var pos: Vector3 = dk["pos"] + d * gap
	pos.y = dk["pos"].y + 0.65  # касса стоит на своём этаже
	_stand(pos, goods, atan2(d.x, d.z), d)

func _stand(pos: Vector3, goods: Array, yaw := 0.0, d := Vector3.ZERO) -> void:
	var n := U.node(self, pos)
	n.rotation.y = yaw
	var dark := Color(0.12, 0.13, 0.16)
	# плоский экран: товары в две колонки, перед кнопками ничего нет
	var columns := 1 if goods.size() <= 3 else 2
	var rows := ceili(goods.size() / float(columns))
	var width := 0.56 if columns == 1 else 1.0
	var top := 0.53
	var bottom := top - 0.09 - rows * 0.19
	U.part(n, "box", Vector3(0, (top + bottom) / 2, -0.07), Vector3(width, top - bottom, 0.05), dark)
	U.part(n, "box", Vector3(0, top + 0.025, -0.07), Vector3(width, 0.05, 0.055), Color(0.1, 0.6, 0.35))
	U.part(n, "box", Vector3(0, (bottom - 0.65) / 2, -0.1), Vector3(0.12, bottom + 0.65, 0.07), Color(0.62, 0.64, 0.7))
	U.part(n, "box", Vector3(0, -0.63, -0.1), Vector3(0.5, 0.04, 0.35), dark)
	U.text(n, "КАССА: нажми на товар", Vector3(0, top - 0.04, -0.04), 0.04, Color.WHITE)
	for i in range(goods.size()):
		var x := 0.0 if columns == 1 else -0.245 + (i % columns) * 0.49
		var y := top - 0.18 - (i / columns) * 0.19
		var b := button(n, Vector3(x, y, -0.02), Vector3(0.46, 0.16, 0.04), Color(0.15, 0.4, 0.75), "", buy.bind(goods[i][2], goods[i][1], pos, d))
		var words: String = goods[i][0]
		U.fit(U.text(b, words, Vector3(0, 0.025, 0.022), 0.04), 0.43)
		U.text(b, "%d ₽" % goods[i][1], Vector3(0, -0.038, 0.022), 0.04, Color(1, 0.9, 0.4))
	# корпус не выступает вперёд за кнопки, иначе рука упирается раньше нажатия
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.5, 1.2, 0.08)
	cs.shape = shape
	cs.position = Vector3(0, -0.05, -0.11)
	body.add_child(cs)
	body.collision_layer = 1
	n.add_child(body)

func buy(what: String, price: int, at: Vector3, d := Vector3.ZERO) -> void:
	if money < price or (what == "house" and has_house) or (what.begins_with("apt") and has_apts[int(what.trim_prefix("apt"))]) or ((what.begins_with("car") or what.begins_with("scooter")) and what in my_cars):
		FX.play(self, "no", at)
		return
	money -= price
	FX.play(self, "coin", at)
	var spot := at - d * 0.9 + Vector3(0, 0.55, 0)
	if what in LIBRARY:
		_release(add_item("box_" + what, spot))
	elif what == "house":
		_unlock_house()
	elif what.begins_with("apt"):
		has_apts[int(what.trim_prefix("apt"))] = true
		_unlock_apts()
	elif what.begins_with("car") or what.begins_with("scooter"):
		_my_car(what)
	elif what.begins_with("phone"):
		_new_phone(what, spot)
	elif what in Models.FURNITURE:
		_release(add_item(what, at + d * 1.6 + Vector3(0, 0.8, 0)))
	else:
		_release(add_item(what, spot))
	_save()

# купленный телефон: следующий из двух перекрашивается и приносится к кассе
func _new_phone(kind: String, pos: Vector3) -> void:
	var colors := {"phone": Color(0.7, 0.2, 0.5), "phone_blue": Color(0.1, 0.35, 0.8), "phone_gold": Color(0.9, 0.7, 0.25)}
	track_phone = (track_phone + 1) % phones.size()
	var phone = phones[track_phone]
	phone.set_color(colors[kind])
	for item in grabs:
		if item["node"] == phone.body and item["hand"] == null:
			if backpack.has(item):
				backpack.erase(item)
				grabs.append(item)
			phone.body.visible = true
			phone.body.global_position = pos + Vector3(0, 0.2, 0)
			_release(item)

func open_box(item: Dictionary) -> void:
	if item["content"] == "":
		return
	var kind: String = item["content"]
	item["content"] = ""
	item["look"] = "parcel"
	item["owned"] = false
	var tween := create_tween()
	tween.tween_property(item["lid"], "rotation:x", -2.0, 0.5).set_trans(Tween.TRANS_BACK)
	var pos: Vector3 = item["node"].global_position + Vector3(0, 0.3, 0)
	FX.play(self, "open", pos)
	add_item(kind, pos)

# перевод другу: деньги списываются, только если сообщение ушло в сеть
func transfer(id: String, sum: int) -> bool:
	if sum <= 0 or money < sum or net == null or not net.send_money(id, sum):
		FX.play(self, "no", player.camera.global_position)
		return false
	money -= sum
	_save()
	return true

func receive_money(sum: int) -> void:
	money += sum
	FX.play(self, "coin", player.camera.global_position)
	_save()
	for phone in phones:
		if phone.app == "bank":
			phone.bank_note = "Получено %d ₽" % sum
			phone.show_app.call_deferred("bank")

func start_job() -> void:
	if not job.is_empty():
		return
	var index: int = randi() % world.drops.size()
	var p := Models.build("parcel", self)
	p.position = PICKUP + Vector3(0, 0.62, 0)
	var item := add_grab("parcel", p)
	_release(item)
	var beacon := U.node(self, PICKUP + Vector3(0, 0, -0.9))
	U.part(beacon, "cyl", Vector3(0, 10, 0), Vector3(0.2, 16, 0.2), Color(0.2, 1, 0.4, 0.4), true)
	var pay: int = 150 + int(PICKUP.distance_to(world.drops[index]["point"])) * 3
	var label := U.text(beacon, "ЗАБЕРИ ЗАКАЗ", Vector3(0, 2.4, 0), 0.2)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	job = {"item": item, "beacon": beacon, "label": label, "pay": pay, "drop": index, "picked": false, "handing": false}
	FX.play(self, "coin", PICKUP + Vector3(0, 1, 0))

func job_text() -> String:
	if job.is_empty():
		return "Свободный заказ есть!" + ("\n(выходной: по желанию)" if world.is_weekend() else "")
	var d: Dictionary = world.drops[job["drop"]]
	return "%s\nОплата: %d ₽\n%s" % [d["name"], job["pay"], "Неси к двери" if job["picked"] else "Забери в пункте выдачи"]

func _update_job() -> void:
	if job.is_empty() or job["handing"]:
		return
	var item: Dictionary = job["item"]
	var d: Dictionary = world.drops[job["drop"]]
	if not job["picked"] and item["hand"] != null:
		job["picked"] = true
		job["beacon"].position = d["point"]
		job["label"].text = "%s: %d ₽" % [d["name"], job["pay"]]
	var offset: Vector3 = item["node"].global_position - d["point"]
	if job["picked"] and item["node"].visible and Vector2(offset.x, offset.z).length() < 1.8:
		_hand_over(d)

# обезьяна открывает дверь, забирает заказ и платит
func _hand_over(d: Dictionary) -> void:
	job["handing"] = true
	var monkey: Node3D = d["monkey"]["root"]
	monkey.visible = true
	FX.play(self, "open", d["point"] + Vector3(0, 1, 0))
	var thanks := U.text(d["root"], "Спасибо за заказ!", Vector3(0, 1.75, 0.6), 0.16)
	var tween := create_tween()
	tween.tween_property(d["hinge"], "rotation:y", -1.8, 0.6)
	tween.tween_interval(0.5)
	tween.tween_callback(_take_parcel)
	tween.tween_interval(1.5)
	tween.tween_property(d["hinge"], "rotation:y", 0.0, 0.6)
	tween.tween_callback(func():
		monkey.visible = false
		thanks.queue_free()
		job = {})

func _take_parcel() -> void:
	var item: Dictionary = job["item"]
	if item["hand"] != null:
		item["hand"]["held"] = null
	grabs.erase(item)
	backpack.erase(item)
	item["node"].queue_free()
	job["beacon"].queue_free()
	money += job["pay"]
	FX.play(self, "coin", player.camera.global_position)
	_save()

func _my_car(kind: String, at = null, yaw := PI) -> void:
	var idx := my_cars.size()
	my_cars.append(kind)
	var pos: Vector3 = at if at != null else Vector3(50.0 + (idx % 5) * 5.5, 0, -22.5 - (idx / 5 % 2) * 5.5)
	var car := U.node(self, pos)
	car.rotation.y = yaw
	car.set_meta("kind", kind)
	car_nodes.append(car)
	Models.owned(kind, car)
	var scooter := kind.begins_with("scooter")
	button(car, Vector3(0.45 if scooter else 0.93, 0.7 if scooter else 0.95, 0), Vector3(0.3, 0.2, 0.06), Color(0.2, 0.7, 0.3), "", enter_car.bind(car)).rotation.y = PI / 2
	button(car, Vector3(0, 0.95, -0.55) if not scooter else Vector3(0.3, 1.1, -0.6), Vector3(0.24, 0.12, 0.05), Color(0.9, 0.5, 0.1), "Выйти", exit_car)
	U.text(car, "Моя машина: кнопка на двери", Vector3(0, 1.8, 0), 0.12).billboard = BaseMaterial3D.BILLBOARD_ENABLED

func car_list() -> Array:
	var list := []
	for c in car_nodes:
		var p: Vector3 = c.global_position
		list.append([c.get_meta("kind"), snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(c.rotation.y, 0.01)])
	return list

func drive_kind() -> String:
	return drive.get_meta("kind", "") if drive != null else ""

# ---------- чужие вещи: видны и берутся ----------
func add_proxy(look: String, pos: Vector3, yaw: float, owner_id: String) -> Dictionary:
	var n := Models.build(look, self)
	n.position = pos
	n.rotation.y = yaw
	var g := add_grab("proxy", n, 0.9 if look in Models.FURNITURE else 0.3)
	g["look"] = look
	g["proxy"] = owner_id
	return g

func take_proxy(proxy: Dictionary) -> Dictionary:
	var n: Node3D = proxy["node"]
	if net:
		net.send_take(proxy["proxy"], proxy["look"], n.position)
	grabs.erase(proxy)
	var item := add_item(proxy["look"], n.position, n.rotation.y)
	n.queue_free()
	return item

# друг взял мою вещь
func give_away(look: String, pos: Vector3) -> void:
	for item in grabs:
		if item["owned"] and item["look"] == look and item["hand"] == null and item["node"].position.distance_to(pos) < 0.6 and not backpack.has(item):
			grabs.erase(item)
			item["node"].queue_free()
			_save()
			return

func enter_car(car: Node3D) -> void:
	if drive != null:
		return
	drive = car
	drive_speed = 0.0
	player.reset_motion()
	player.frozen = true
	FX.loop(car, "engine", Vector3.ZERO, -14.0).name = "Engine"
	_seat()

func _seat() -> void:
	var seat := drive.to_global(Vector3(0, 1.4, 0.2))
	if drive.get_meta("kind", "").begins_with("scooter"):
		seat = drive.get_node("Pivot").to_global(Vector3(0, 1.45, 0.05))
	player.global_position += seat - player.camera.global_position

func exit_car() -> void:
	if drive == null:
		return
	var engine := drive.get_node_or_null("Engine")
	if engine:
		engine.queue_free()
	player.global_position = drive.to_global(Vector3(1.8, 0.5, 0))
	drive = null
	drive_speed = 0.0
	player.frozen = false
	_save()
	player.reset_motion()

func _unlock_apts() -> void:
	for i in range(3):
		if has_apts[i]:
			world.places.unlock_apt(i)

func _unlock_house() -> void:
	has_house = true
	if is_instance_valid(world.house_lock):
		world.house_lock.queue_free()

func _economy(delta: float) -> void:
	var left: Node3D = player.hands[0]["model"]
	wallet.global_position = left.global_position + Vector3(0, 0.11, 0)
	wallet.text = "рюкзак: %d" % backpack.size() if not backpack.is_empty() else ""
	if drive != null:
		var right: Vector2 = player.hands[1]["grip"].get_vector2("primary")
		var lstick: Vector2 = player.hands[0]["grip"].get_vector2("primary")
		var forward := -drive.global_basis.z
		var scooter: bool = drive.get_meta("kind", "").begins_with("scooter")
		var target := right.y * (9.0 if scooter else 14.0) if absf(right.y) > 0.12 else 0.0
		drive_speed = move_toward(drive_speed, target, delta * (9.0 if target != 0.0 else 16.0))
		var steer := clampf(right.x + lstick.x, -1.0, 1.0)
		drive.rotate_y(-steer * clampf(drive_speed / 3.0, -1.0, 1.0) * 1.7 * delta)
		if absf(drive_speed) > 0.1:
			var from := drive.global_position + Vector3(0, 0.6, 0)
			var q := PhysicsRayQueryParameters3D.create(from, from + forward * signf(drive_speed) * 2.6, 1)
			if get_world_3d().direct_space_state.intersect_ray(q):
				drive_speed = 0.0
			else:
				drive.position += forward * drive_speed * delta
		if scooter:
			# wheelie: держи триггер правой руки, пока едешь
			var pivot: Node3D = drive.get_node("Pivot")
			var lift := 0.7 if player.hands[1]["grip"].get_float("trigger") > 0.5 and drive_speed > 1.5 else 0.0
			pivot.rotation.x = lerpf(pivot.rotation.x, lift, minf(delta * 5.0, 1.0))
		_seat()
	var bin: Vector3 = get_meta("bin")
	for item in grabs.duplicate():
		if item["kind"] == "box" and item["hand"] == null and item["node"].global_position.distance_to(bin) < 0.8:
			grabs.erase(item)
			item["node"].queue_free()
			FX.play(self, "drop", bin)
	_update_job()

func toggle_guests() -> void:
	guests = not guests
	guest_label.text = "Гости: можно" if guests else "Гости: нельзя"

# ---------- сохранение: деньги, дом, машины, вещи, мебель, место игрока ----------
const SAVE := "user://save.json"

func _v(p: Vector3) -> Array:
	return [p.x, p.y, p.z]

func _save() -> void:
	if not loaded:
		return
	var things := []
	var gifts := []
	var phone_places := []
	for item in grabs:
		var bag := backpack.has(item)
		if item["kind"] == "gift":
			gifts.append(item["content"])
		elif item["owned"]:
			things.append({"look": item["look"], "pos": _v(item["node"].global_position), "yaw": item["node"].rotation.y, "bag": bag})
	for phone in phones:
		var bag := backpack.any(func(i): return i["node"] == phone.body)
		var color: Color = phone.body.get_child(0).material_override.albedo_color
		phone_places.append({"pos": _v(phone.body.global_position), "bag": bag, "color": color.to_html()})
	var spot: Vector3 = return_pos if game != "" else player.global_position
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"money": money, "house": has_house, "apts": has_apts, "cars": car_list().map(func(c): return {"k": c[0], "p": [c[1], c[2], c[3]], "yaw": c[4]}), "things": things,
			"gifts": gifts, "phones": phone_places, "style": style, "player": _v(spot), "day": world.day_time}))

func _vec(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func load_game() -> void:
	loaded = true
	_loading()
	if not FileAccess.file_exists(SAVE):
		for g in grabs.filter(func(x): return x["node"] == phones[0].body):
			store(g)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not data is Dictionary:
		return
	money = int(data.get("money", 500))
	if data.get("house", false):
		_unlock_house()
	var saved_apts = data.get("apts")
	if saved_apts is Array and saved_apts.size() == 3:
		has_apts = saved_apts.map(func(v): return v == true)
		_unlock_apts()
	for c in data.get("cars", []):
		if c is String:
			_my_car(c)
		elif c is Dictionary and c.has("k"):
			_my_car(c["k"], _vec(c["p"]), float(c["yaw"]))
	if data.has("gifts"):
		for item in grabs.duplicate():
			if item["kind"] == "gift" and not item["content"] in data["gifts"]:
				grabs.erase(item)
				item["node"].queue_free()
	for thing in data.get("things", []):
		if thing["look"] in Models.LOOKS:
			var item := add_item(thing["look"], _vec(thing["pos"]), thing["yaw"])
			if thing["bag"]:
				store(item)
	var saved_phones: Array = data.get("phones", [])
	for i in range(mini(saved_phones.size(), phones.size())):
		var body: Node3D = phones[i].body
		phones[i].set_color(Color.html(saved_phones[i]["color"]))
		var item: Dictionary = grabs.filter(func(g): return g["node"] == body)[0]
		if saved_phones[i]["bag"]:
			store(item)
		else:
			body.position = _vec(saved_phones[i]["pos"])
	if data.has("player"):
		player.global_position = _vec(data["player"]) + Vector3(0, 0.3, 0)
	var saved_style = data.get("style")
	if saved_style is Dictionary:
		for k in style:
			style[k] = int(saved_style.get(k, 0))
		apply_style()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()

# ---------- радио ----------
func _radios() -> void:
	var places := [Vector3(2.8, 0.45, 5.4), Vector3(-12, 0.5, -20), Vector3(9, 0.5, -22), Vector3(88, 0.5, 16)]
	for i in range(places.size()):
		var r := U.node(self, places[i])
		r.rotation.y = PI if i == 0 else 0.0
		U.part(r, "box", Vector3.ZERO, Vector3(0.5, 0.28, 0.18), Color(0.55, 0.3, 0.15))
		for x in [-0.14, 0.14]:
			U.part(r, "cyl", Vector3(x, 0, 0.095), Vector3(0.17, 0.02, 0.17), Color(0.1, 0.1, 0.1)).rotation.x = PI / 2
		button(r, Vector3(0, 0.2, 0), Vector3(0.22, 0.1, 0.1), Color(0.85, 0.6, 0.1), "Радио", next_track)
		var speaker := AudioStreamPlayer3D.new()
		speaker.max_distance = 18.0
		speaker.volume_db = -8.0
		r.add_child(speaker)
		radios.append(speaker)
		_tune(speaker, i)

func _tune(speaker: AudioStreamPlayer3D, index: int) -> void:
	var path := "res://music/track_%d.wav" % (index % 5)
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStreamWAV = load(path)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	speaker.stream = stream
	speaker.play()

func next_track() -> void:
	track += 1
	for i in range(radios.size()):
		_tune(radios[i], i + track)

# ---------- стиль и загрузка ----------
func set_style(key: String, value: int) -> void:
	style[key] = value
	apply_style()
	_save()

func apply_style() -> void:
	player.set_style(style["skin"], style["jacket"], style["hat"])

func _loading() -> void:
	if not get_viewport().use_xr:
		return
	var root := U.node(player.camera, Vector3(0, 0, -0.3))
	var bg := U.part(root, "box", Vector3.ZERO, Vector3(3, 3, 0.01), Color.BLACK, true)
	var title := U.text(root, "2019\nНОСТАЛЬГИЯ", Vector3(0, 0.03, 0.02), 0.05, Color(0.75, 0.75, 0.75))
	var bar := U.part(root, "box", Vector3(-0.1, -0.06, 0.01), Vector3(0.001, 0.004, 0.002), Color(0.55, 0.55, 0.55), true)
	var flakes := []
	for i in range(16):
		flakes.append(U.part(root, "ball", Vector3(cos(i * 2.4) * 0.12, sin(i * 1.7) * 0.1, 0.012), Vector3.ONE * 0.004, Color(0.4, 0.4, 0.4), true))
	for n in [bg, bar] + flakes:
		n.material_override = n.material_override.duplicate()
		n.material_override.no_depth_test = true
		n.material_override.render_priority = 100
	title.no_depth_test = true
	title.render_priority = 120
	loading = {"root": root, "bar": bar, "flakes": flakes, "t": 0.0}

func _loading_tick(delta: float) -> void:
	loading["t"] += delta
	var v: float = clampf(loading["t"] / 3.0, 0.0, 1.0)
	loading["bar"].scale.x = maxf(v * 0.2, 0.001)
	loading["bar"].position.x = -0.1 + v * 0.1
	for i in range(loading["flakes"].size()):
		loading["flakes"][i].position.y = fposmod(0.1 - (v * 0.4 + i * 0.013), 0.2) - 0.1
	if loading["t"] > 3.4:
		loading["root"].queue_free()
		loading = {}

func set_style_and_refresh(key: String, value: int, phone) -> void:
	set_style(key, value)
	phone.show_app.call_deferred("style")

# выключатели света у дверей домов (группы ламп задаёт main)
func _place_switches() -> void:
	for spot in world.switch_spots:
		var n := U.node(world, spot[1])
		n.rotation.y = spot[2]
		button(n, Vector3.ZERO, Vector3(0.14, 0.2, 0.06), Color(0.95, 0.85, 0.3), "", world.cycle_lamp.bind(spot[0]))
		U.text(n, "Свет", Vector3(0, 0.17, 0.04), 0.05, Color.WHITE)

const MONSTERS := ["Искрик", "Пухлик", "Листик", "Огнечок", "Водяшка", "Снежок", "Тучка"]
func _switch_throw(n: Node3D) -> void:
	var caught: Array = n.get_meta("caught")
	var name: String = MONSTERS[randi() % MONSTERS.size()]
	var ok := randf() < 0.6
	if ok and name not in caught:
		caught.append(name)
	n.get_node("Screen").text = "Дикий %s!\n%s\nПоймано: %d/%d" % [name, "Пойман!" if ok else "Убежал...", caught.size(), MONSTERS.size()]
	FX.play(self, "coin" if ok else "no", n.global_position)
