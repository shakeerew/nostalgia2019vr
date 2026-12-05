extends Node3D
# Всё интерактивное: кнопки, дверь, телевизор, подарки, шлемы, телефон, тир.
const U = preload("res://u.gd")
const Player = preload("res://player.gd")
const FX = preload("res://fx.gd")
const NAMES := {"banana": "Бананы", "shooter": "Тир", "boxing": "Бокс", "bubbles": "Пузыри", "snow": "Снежинки"}
const LIBRARY := {"q1": ["banana", "bubbles"], "q2": ["banana", "shooter", "bubbles"], "q3": ["banana", "shooter", "boxing", "bubbles", "snow"]}
const PICKUP := Vector3(-59.5, 0, 4.5)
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

var phone: Node3D
var phone_page: Node3D
var phone_app := "menu"
var phone_view: SubViewport
var phone_cam: Camera3D
var selfie := false
var photo: Texture2D
var mole := 0
var mole_score := 0
var video_bits: Array = []

var game := ""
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
var latched := [false, false]
var away := [0.0, 0.0]
var press_wait := 0.0
var radios: Array = []
var track := 0

func _ready() -> void:
	_door()
	_tv()
	_gifts()
	_phone()
	_headset("q2", "Meta Quest 2 (витрина)", Vector3(16, 1.05, -34), Color(0.92, 0.92, 0.94))
	_headset("q3", "Meta Quest 3 (витрина)", Vector3(20, 1.05, -34), Color(0.85, 0.86, 0.9))
	_shops()
	_radios()
	_load()
	wallet = U.text(self, "", Vector3.ZERO, 0.035, Color(0.5, 1, 0.5))
	wallet.billboard = BaseMaterial3D.BILLBOARD_ENABLED

# ---------- общие элементы ----------
func button(parent: Node, pos: Vector3, size: Vector3, color: Color, label: String, action: Callable, vr := false) -> Node3D:
	var b := U.node(parent, pos)
	U.part(b, "box", Vector3.ZERO, size, color)
	if label != "":
		U.text(b, label, Vector3(0, 0, size.z / 2 + 0.002), minf(size.y * 0.4, 0.05))
	buttons.append({"node": b, "half": size / 2 + Vector3(0.012, 0.012, 0.025), "action": action, "inside": [false, false], "wait": 0.0, "vr": vr})
	return b

func add_grab(kind: String, node: Node3D, radius := 0.3) -> Dictionary:
	var g := {"kind": kind, "node": node, "radius": radius, "hand": null, "fall": false, "vel": Vector3.ZERO, "last": node.position}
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
	var n := U.node(self, pos)
	U.part(n, "ball", Vector3.ZERO, Vector3(0.24, 0.13, 0.15), color)
	U.part(n, "box", Vector3(0, 0, 0.07), Vector3(0.18, 0.09, 0.03), Color(0.15, 0.15, 0.16))
	for x in [-0.11, 0.11]:
		U.part(n, "box", Vector3(x, 0, 0.11), Vector3(0.02, 0.03, 0.14), Color(0.25, 0.25, 0.27))
	U.part(n, "box", Vector3(0, 0, 0.18), Vector3(0.22, 0.03, 0.02), Color(0.25, 0.25, 0.27))
	for x in [-0.065, 0.0, 0.065]:
		U.part(n, "ball", Vector3(x, 0, -0.076), Vector3(0.025, 0.04 if kind == "q3" else 0.025, 0.012), Color.BLACK)
	U.text(n, title, Vector3(0, 0.22, 0), 0.05)
	add_grab(kind, n)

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
	var dome := U.part(game_root, "ball", Vector3.ZERO, Vector3.ONE * 9, Color(0.05, 0.03, 0.16), true)
	var m: StandardMaterial3D = dome.material_override.duplicate()
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	dome.material_override = m
	for i in range(60):
		var a := i * 2.4
		U.part(game_root, "box", Vector3(cos(a) * 3.5, fmod(i * 0.37, 3.5) - 1.2, sin(a) * 3.5), Vector3.ONE * 0.025, Color.WHITE, true)
	game_label = U.text(game_root, "", Vector3(0, 0.4, -1.4), 0.1)
	FX.play(self, "boot", game_root.global_position)

func _clear_game() -> void:
	for n in menu_nodes + game_things:
		if is_instance_valid(n):
			game_root.remove_child(n)
			n.queue_free()
	menu_nodes.clear()
	game_things.clear()

func show_menu() -> void:
	_clear_game()
	game = "menu"
	game_label.text = "МЕНЮ\nКоснись игры рукой. B или Y: снять шлем"
	var list: Array = LIBRARY[headset]
	for i in range(list.size()):
		var pos := Vector3(-0.18 + (i % 3) * 0.18, 0.02 - (i / 3) * 0.16, -0.45)
		menu_nodes.append(button(game_root, pos, Vector3(0.16, 0.13, 0.03), Color.from_hsv(i * 0.17, 0.65, 0.8), NAMES[list[i]], play_game.bind(list[i]), true))

func play_game(kind: String) -> void:
	_clear_game()
	game = kind
	score = 0
	var colors := {"banana": Color(1, 0.85, 0.1), "shooter": Color(1, 0.2, 0.25), "boxing": Color(0.15, 0.8, 1), "bubbles": Color(0.5, 0.9, 1, 0.55), "snow": Color.WHITE}
	for i in range(5):
		var size := Vector3.ONE * (0.22 if kind == "shooter" else 0.13)
		if kind == "banana":
			size = Vector3(0.07, 0.19, 0.07)
		var t := U.part(game_root, "box" if kind == "boxing" else "ball", Vector3.ZERO, size, colors[kind], true)
		game_things.append(t)
		_respawn(t)
	_score(0)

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

# ---------- телефон ----------
func _phone() -> void:
	phone = U.node(self, Vector3(-2.5, 0.66, 1))
	U.part(phone, "box", Vector3(0, 0, -0.012), Vector3(0.22, 0.4, 0.018), Color(0.08, 0.08, 0.1))
	phone_page = U.node(phone)
	phone_view = SubViewport.new()
	phone_view.size = Vector2i(256, 320)
	phone_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(phone_view)
	phone_cam = Camera3D.new()
	phone_cam.far = 120.0
	phone_view.add_child(phone_cam)
	add_grab("phone", phone, 0.35)
	U.text(self, "Телефон: grip, кнопки нажимай другой рукой", Vector3(-2.5, 1.12, 1), 0.06, Color.WHITE, 90)
	show_app("menu")

func _screen(tex: Texture2D, pos: Vector3, size: Vector2) -> void:
	var q := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size
	q.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	q.material_override = m
	q.position = pos
	phone_page.add_child(q)

func _key(pos: Vector3, size: Vector2, color: Color, label: String, action: Callable) -> void:
	button(phone_page, pos, Vector3(size.x, size.y, 0.008), color, label, action)

func show_app(app: String) -> void:
	phone_app = app
	# убрать кнопки прошлой страницы
	buttons = buttons.filter(func(b): return b["node"].get_parent() != phone_page)
	for c in phone_page.get_children():
		phone_page.remove_child(c)
		c.queue_free()
	video_bits.clear()
	phone_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if app == "camera" else SubViewport.UPDATE_DISABLED
	U.part(phone_page, "box", Vector3(0, 0, -0.002), Vector3(0.2, 0.37, 0.002), Color(0.12, 0.16, 0.3), true)
	if app == "menu":
		U.text(phone_page, "2019", Vector3(0, 0.14, 0.004), 0.04)
		var apps := [["Камера", "camera"], ["Фото", "photos"], ["Игра", "game"], ["Видео", "video"]]
		for i in range(4):
			_key(Vector3(-0.047 + (i % 2) * 0.094, 0.06 - (i / 2) * 0.09, 0.004), Vector2(0.082, 0.072), Color.from_hsv(i * 0.23, 0.65, 0.75), apps[i][0], show_app.bind(apps[i][1]))
		_key(Vector3(0, -0.12, 0.004), Vector2(0.176, 0.05), Color(0.9, 0.55, 0.05), "Заказы", show_app.bind("orders"))
		return
	_key(Vector3(-0.055, -0.16, 0.004), Vector2(0.075, 0.035), Color(0.35, 0.35, 0.4), "Назад", show_app.bind("menu"))
	if app == "orders":
		U.text(phone_page, job_text(), Vector3(0, 0.05, 0.006), 0.017)
		if job.is_empty():
			_key(Vector3(0.04, -0.065, 0.004), Vector2(0.1, 0.05), Color(0.15, 0.6, 0.25), "Принять", accept_order)
	elif app == "camera":
		_screen(phone_view.get_texture(), Vector3(0, 0.025, 0.003), Vector2(0.19, 0.2375))
		_key(Vector3(0.03, -0.125, 0.004), Vector2(0.08, 0.035), Color(0.85, 0.2, 0.2), "Снимок", take_photo)
		_key(Vector3(0.055, -0.16, 0.004), Vector2(0.075, 0.035), Color(0.2, 0.4, 0.7), "Селфи", flip_camera)
	elif app == "photos":
		if photo:
			_screen(photo, Vector3(0, 0.025, 0.003), Vector2(0.19, 0.2375))
		else:
			U.text(phone_page, "Фото пока нет", Vector3(0, 0, 0.004), 0.022)
	elif app == "game":
		U.text(phone_page, "Лови банан: %d" % mole_score, Vector3(0, 0.145, 0.004), 0.022)
		for i in range(9):
			_key(Vector3(-0.062 + (i % 3) * 0.062, 0.08 - (i / 3) * 0.07, 0.004), Vector2(0.054, 0.058), Color(0.95, 0.8, 0.1) if i == mole else Color(0.25, 0.3, 0.45), "", tap_mole.bind(i))
	elif app == "video":
		U.text(phone_page, VIDEO_CHANNELS[tv_channel], Vector3(0, 0.15, 0.006), 0.02)
		for i in range(10):
			video_bits.append(U.part(phone_page, "ball", Vector3.ZERO, Vector3.ONE * 0.016, Color.from_hsv(i / 10.0, 0.7, 1), true))
		_key(Vector3(0.045, -0.16, 0.004), Vector2(0.095, 0.035), Color(0.2, 0.4, 0.7), "Дальше", next_video)

func accept_order() -> void:
	start_job()
	show_app.call_deferred("orders")

func next_video() -> void:
	tv_next()
	show_app("video")

func tap_mole(i: int) -> void:
	if i == mole:
		mole_score += 1
		mole = (mole + 1 + randi() % 8) % 9
		show_app.call_deferred("game")

func flip_camera() -> void:
	selfie = not selfie

func take_photo() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := phone_view.get_texture().get_image()
	if img:
		photo = ImageTexture.create_from_image(img)
		show_app.call_deferred("photos")

# ---------- обработка рук ----------
func _behind(pos: Vector3) -> bool:
	var local := player.camera.to_local(pos)
	return local.z > 0.02 and local.y < 0.15 and local.length() < 0.6

func _release(item: Dictionary) -> void:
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
			if found["kind"] == "gift":
				open_gift(found)
			else:
				found["hand"] = h
				found["fall"] = false
				h["held"] = found
			FX.play(self, "grab", grip.global_position)
			player.buzz(h)
	elif not down and h["held"] != null:
		var item: Dictionary = h["held"]
		h["held"] = null
		if item["kind"] != "gun" and _behind(grip.global_position):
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
		elif item["kind"] in ["phone", "spare_phone"]:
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
		var half := 0.2 if item["kind"] == "phone" else 0.1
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
		if node.global_position.y < -3:
			node.global_position.y = 1.0
			item["vel"] = Vector3.ZERO

func _touch_buttons(delta: float) -> void:
	press_wait = maxf(press_wait - delta, 0.0)
	for i in range(2):
		var h: Dictionary = player.hands[i]
		var touched = null
		var tip := player.fingertip(h)
		var held_phone: bool = h["held"] != null and h["held"]["kind"] == "phone"
		for b in buttons.duplicate():
			if not is_instance_valid(b["node"]):
				buttons.erase(b)
				continue
			var node: Node3D = b["node"]
			if held_phone or not node.is_visible_in_tree() or b["vr"] != (game != ""):
				continue
			var local := node.to_local(tip)
			var half: Vector3 = b["half"]
			if absf(local.x) < half.x and absf(local.y) < half.y and absf(local.z) < half.z:
				touched = b
				break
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
	if phone_app == "video":
		_animate(video_bits, tv_channel, 0.08, 0.11)
	if phone_app == "camera":
		var b := phone.global_basis.orthonormalized()
		if selfie:
			phone_cam.global_transform = Transform3D(b.rotated(b.y, PI), phone.global_position + b.z * 0.03)
			phone_cam.cull_mask = 0xFFFFF
		else:
			phone_cam.global_transform = Transform3D(b, phone.global_position - b.z * 0.06)
			phone_cam.cull_mask = 0xFFFFF & ~2
	if game != "":
		_play(delta)

# ---------- магазины, деньги, работа, машины, дом ----------
func _shops() -> void:
	_stand(Vector3(-12.4, 0.65, -28.6), [["Бургер", 100, "burger"], ["Картошка", 70, "fries"]])
	_stand(Vector3(13.4, 0.65, -33.4), [["Quest 1", 600, "q1"], ["Quest 2", 1200, "q2"], ["Quest 3", 2500, "q3"]])
	_stand(Vector3(-20.6, 0.65, 4.9), [["Бластер", 300, "gun"]])
	_stand(Vector3(19.4, 0.65, 4.9), [["Телефон", 800, "phone"]])
	_stand(Vector3(-20.6, 0.65, 18.9), [["Спиннер", 150, "spinner"]])
	_stand(Vector3(19.4, 0.65, 18.9), [["Мандарин", 40, "fruit"]])
	_stand(Vector3(60.4, 0.65, 4.6), [["Красная машина", 2000, "car_red"], ["Синяя машина", 3500, "car_blue"]])
	_stand(Vector3(-63.0, 0.65, 20.7), [["Новый дом", 5000, "house"]])
	_stand(Vector3(83.0, 0.65, 4.4), [["Бургер", 100, "burger"], ["Пицца", 180, "pizza"], ["Мороженое", 60, "icecream"], ["Сок", 50, "juice"]])
	_stand(Vector3(91.0, 0.65, 2.4), [["Телефон розовый", 800, "phone"], ["Телефон синий", 1200, "phone_blue"], ["Телефон золотой", 3000, "phone_gold"]])
	_stand(Vector3(99.0, 0.65, 2.4), [["Quest 1", 600, "q1"], ["Quest 2", 1200, "q2"], ["Quest 3", 2500, "q3"]])
	_stand(Vector3(105.0, 0.65, 11.4), [["Бластер", 300, "gun"], ["Спиннер", 150, "spinner"], ["Мандарин", 40, "fruit"]])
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

func _stand(pos: Vector3, goods: Array) -> void:
	var n := U.node(self, pos)
	U.part(n, "box", Vector3(0, 0.3 - goods.size() * 0.09, -0.08), Vector3(0.72, goods.size() * 0.18 + 0.08, 0.07), Color(0.16, 0.17, 0.2))
	U.part(n, "box", Vector3(0, -0.45, -0.1), Vector3(0.12, 0.6, 0.08), Color(0.16, 0.17, 0.2))
	U.text(n, "САМООБСЛУЖИВАНИЕ", Vector3(0, 0.3 + goods.size() * 0.07, 0), 0.07)
	for i in range(goods.size()):
		button(n, Vector3(0, 0.2 - i * 0.18 + 0.1, 0), Vector3(0.6, 0.15, 0.08), Color(0.15, 0.4, 0.7), "%s  %d ₽" % [goods[i][0], goods[i][1]], buy.bind(goods[i][2], goods[i][1], pos))

func buy(what: String, price: int, at: Vector3) -> void:
	if money < price or (what == "house" and has_house) or (what.begins_with("car") and what in my_cars):
		FX.play(self, "no", at)
		return
	money -= price
	FX.play(self, "coin", at)
	var spot := at + Vector3(0.7, 0.1, 0.3)
	if what in LIBRARY:
		_box(what, spot)
	elif what == "house":
		_unlock_house()
	elif what.begins_with("car"):
		_my_car(what)
	elif what == "gun":
		var gun := U.node(self, spot)
		U.part(gun, "box", Vector3(0, 0.03, -0.06), Vector3(0.06, 0.08, 0.26), Color(0.2, 0.8, 0.3))
		U.part(gun, "box", Vector3(0, -0.06, 0.03), Vector3(0.05, 0.12, 0.06), Color(0.15, 0.15, 0.18))
		_release(add_grab("gun", gun))
	elif what.begins_with("phone"):
		_new_phone(what, spot)
	elif what == "spinner":
		var s := U.node(self, spot)
		for i in range(3):
			U.part(s, "ball", Vector3(cos(i * TAU / 3) * 0.09, 0, sin(i * TAU / 3) * 0.09), Vector3(0.12, 0.04, 0.12), Color(1, 0.3, 0.6))
		_release(add_grab("spinner", s))
	else:
		var f := U.node(self, spot)
		if what == "burger":
			for k in range(3):
				U.part(f, "ball" if k != 1 else "cyl", Vector3(0, (k - 1) * 0.04, 0), Vector3(0.17, 0.07 if k != 1 else 0.03, 0.17), Color(0.85, 0.55, 0.2) if k != 1 else Color(0.4, 0.2, 0.1))
		elif what == "fries":
			U.part(f, "box", Vector3.ZERO, Vector3(0.11, 0.1, 0.07), Color(0.8, 0.1, 0.1))
			for k in range(6):
				U.part(f, "box", Vector3(-0.04 + k * 0.016, 0.08, 0), Vector3(0.012, 0.1, 0.012), Color(1, 0.82, 0.2))
		elif what == "pizza":
			U.part(f, "cyl", Vector3.ZERO, Vector3(0.26, 0.03, 0.26), Color(0.95, 0.7, 0.25))
			for k in range(5):
				U.part(f, "cyl", Vector3(cos(k * 1.26) * 0.07, 0.02, sin(k * 1.26) * 0.07), Vector3(0.045, 0.012, 0.045), Color(0.75, 0.12, 0.1))
		elif what == "icecream":
			U.part(f, "cone", Vector3(0, -0.06, 0), Vector3(0.09, 0.14, 0.09), Color(0.85, 0.6, 0.3)).rotation.z = PI
			U.part(f, "ball", Vector3(0, 0.05, 0), Vector3.ONE * 0.11, Color(1, 0.7, 0.8))
		elif what == "juice":
			U.part(f, "box", Vector3.ZERO, Vector3(0.08, 0.14, 0.06), Color(1, 0.6, 0.05))
			U.part(f, "cyl", Vector3(0.02, 0.1, 0), Vector3(0.012, 0.08, 0.012), Color.WHITE)
		else:
			U.part(f, "ball", Vector3.ZERO, Vector3.ONE * 0.11, Color(1, 0.55, 0.05))
		_release(add_grab("food", f))
	_save()

func _new_phone(kind: String, pos: Vector3) -> void:
	var colors := {"phone": Color(0.7, 0.2, 0.5), "phone_blue": Color(0.1, 0.35, 0.8), "phone_gold": Color(0.9, 0.7, 0.25)}
	var body: MeshInstance3D = phone.get_child(0)
	body.material_override = U.mat(colors[kind])
	for item in grabs + backpack:
		if item["kind"] == "phone":
			backpack.erase(item)
			if not grabs.has(item):
				grabs.append(item)
			if item["hand"] == null:
				phone.visible = true
				phone.global_position = pos + Vector3(0, 0.2, 0)
				_release(item)

func _box(content: String, pos: Vector3) -> void:
	var n := U.node(self, pos)
	U.part(n, "box", Vector3.ZERO, Vector3(0.34, 0.2, 0.26), Color(0.95, 0.95, 0.97))
	var lid := U.node(n, Vector3(0, 0.1, -0.13))
	U.part(lid, "box", Vector3(0, 0.015, 0.13), Vector3(0.35, 0.03, 0.27), Color(0.2, 0.4, 0.9))
	var names := {"q1": "Oculus Quest 1", "q2": "Meta Quest 2", "q3": "Meta Quest 3"}
	U.text(n, names[content] + "\nдержи и жми триггер", Vector3(0, 0, 0.135), 0.032, Color.BLACK)
	var item := add_grab("box", n)
	item["content"] = content
	item["lid"] = lid
	_release(item)

func open_box(item: Dictionary) -> void:
	if item["content"] == "":
		return
	var kind: String = item["content"]
	item["content"] = ""
	var tween := create_tween()
	tween.tween_property(item["lid"], "rotation:x", -2.0, 0.5).set_trans(Tween.TRANS_BACK)
	var pos: Vector3 = item["node"].global_position + Vector3(0, 0.3, 0)
	FX.play(self, "open", pos)
	_headset(kind, {"q1": "Quest 1", "q2": "Quest 2", "q3": "Quest 3"}[kind], pos, Color(0.12, 0.12, 0.14) if kind == "q1" else Color(0.9, 0.9, 0.93))

func start_job() -> void:
	if not job.is_empty():
		return
	var index: int = randi() % world.drops.size()
	var p := U.node(self, PICKUP + Vector3(0, 0.62, 0))
	U.part(p, "box", Vector3.ZERO, Vector3(0.3, 0.22, 0.26), Color(0.7, 0.5, 0.3))
	U.part(p, "box", Vector3.ZERO, Vector3(0.31, 0.23, 0.05), Color(0.9, 0.8, 0.5))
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
		return "Свободный заказ есть!"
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

func _my_car(kind: String) -> void:
	my_cars.append(kind)
	var car := U.node(self, Vector3(54 if kind == "car_red" else 70, 0, 15))
	car.rotation.y = PI / 2
	var c := Color(0.85, 0.1, 0.1) if kind == "car_red" else Color(0.1, 0.3, 0.85)
	U.part(car, "box", Vector3(0, 0.45, 0), Vector3(1.7, 0.4, 3.4), c)
	U.part(car, "box", Vector3(0, 0.8, -1.2), Vector3(1.6, 0.3, 0.9), c.lightened(0.1))
	U.part(car, "box", Vector3(0, 0.8, 1.4), Vector3(1.6, 0.3, 0.5), c)
	for x in [-0.86, 0.86]:
		for z in [-1.1, 1.1]:
			U.part(car, "cyl", Vector3(x, 0.34, z), Vector3(0.66, 0.24, 0.66), Color(0.08, 0.08, 0.09)).rotation.z = PI / 2
	button(car, Vector3(0.93, 0.95, 0), Vector3(0.3, 0.2, 0.06), Color(0.2, 0.7, 0.3), "", enter_car.bind(car)).rotation.y = PI / 2
	button(car, Vector3(0, 0.95, -0.55), Vector3(0.24, 0.12, 0.05), Color(0.9, 0.5, 0.1), "Выйти", exit_car)
	U.text(car, "Моя машина: кнопка на двери", Vector3(0, 1.8, 0), 0.12).billboard = BaseMaterial3D.BILLBOARD_ENABLED

func enter_car(car: Node3D) -> void:
	if drive != null:
		return
	drive = car
	player.reset_motion()
	player.frozen = true
	FX.loop(car, "engine", Vector3.ZERO, -14.0).name = "Engine"
	_seat()

func _seat() -> void:
	var seat := drive.to_global(Vector3(0, 1.4, 0.2))
	player.global_position += seat - player.camera.global_position

func exit_car() -> void:
	if drive == null:
		return
	var engine := drive.get_node_or_null("Engine")
	if engine:
		engine.queue_free()
	player.global_position = drive.to_global(Vector3(1.8, 0.5, 0))
	drive = null
	player.frozen = false
	player.reset_motion()

func _unlock_house() -> void:
	has_house = true
	if is_instance_valid(world.house_lock):
		world.house_lock.queue_free()

func _economy(delta: float) -> void:
	var left: Node3D = player.hands[0]["model"]
	wallet.global_position = left.global_position + Vector3(0, 0.11, 0)
	wallet.text = "%d ₽\nрюкзак: %d" % [money, backpack.size()]
	if drive != null:
		var stick: Vector2 = player.hands[1]["grip"].get_vector2("primary")
		var forward := -drive.global_basis.z
		var move := forward * stick.y * 9.0 * delta
		if absf(stick.y) > 0.15:
			drive.rotate_y(-stick.x * signf(stick.y) * 1.4 * delta)
			var from := drive.global_position + Vector3(0, 0.6, 0)
			var q := PhysicsRayQueryParameters3D.create(from, from + forward * signf(stick.y) * 2.1, 1)
			if not get_world_3d().direct_space_state.intersect_ray(q):
				drive.position += move
		_seat()
	var bin: Vector3 = get_meta("bin")
	for item in grabs.duplicate():
		if item["kind"] == "box" and item["hand"] == null and item["node"].global_position.distance_to(bin) < 0.8:
			grabs.erase(item)
			item["node"].queue_free()
			FX.play(self, "drop", bin)
	_update_job()

# сохраняются деньги, дом и машины
func _save() -> void:
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"money": money, "house": has_house, "cars": my_cars}))

func _load() -> void:
	if not FileAccess.file_exists("user://save.json"):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	if data is Dictionary:
		money = int(data.get("money", 500))
		if data.get("house", false):
			_unlock_house()
		for c in data.get("cars", []):
			_my_car(c)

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
