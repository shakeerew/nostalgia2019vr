extends Node3D
# Всё интерактивное: кнопки, дверь, телевизор, подарки, шлемы, телефон, тир.
const U = preload("res://u.gd")
const Player = preload("res://player.gd")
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

func _ready() -> void:
	_door()
	_tv()
	_gifts()
	_phone()
	_headset("q2", "Meta Quest 2\nТир: стреляй триггером", Vector3(16, 1.05, -34), Color(0.92, 0.92, 0.94))
	_headset("q3", "Meta Quest 3\nБокс: бей кубики", Vector3(20, 1.05, -34), Color(0.85, 0.86, 0.9))
	_range()

# ---------- общие элементы ----------
func button(parent: Node, pos: Vector3, size: Vector3, color: Color, label: String, action: Callable) -> Node3D:
	var b := U.node(parent, pos)
	U.part(b, "box", Vector3.ZERO, size, color)
	if label != "":
		U.text(b, label, Vector3(0, 0, size.z / 2 + 0.002), minf(size.y * 0.4, 0.05))
	buttons.append({"node": b, "half": size / 2 + Vector3(0.012, 0.012, 0.025), "action": action, "inside": [false, false], "wait": 0.0})
	return b

func add_grab(kind: String, node: Node3D, radius := 0.3) -> Dictionary:
	var g := {"kind": kind, "node": node, "radius": radius, "home": node.transform, "hand": null}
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
	button(panel, Vector3(0.35, 0, 0), Vector3(0.28, 0.16, 0.08), Color(0.8, 0.1, 0.1), "YouTube", open_youtube)

func tv_power() -> void:
	tv_on = not tv_on
	tv_screen.visible = tv_on

func tv_next() -> void:
	tv_channel = (tv_channel + 1) % VIDEO_CHANNELS.size()

func open_youtube() -> void:
	OS.shell_open("https://www.youtube.com")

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

# ---------- мини-игры в шлемах ----------
func start_game(item: Dictionary) -> void:
	game = item["kind"]
	game_item = item
	item["node"].visible = false
	score = 0
	player.reset_motion()
	player.frozen = true
	game_root = U.node(self)
	var head := player.camera.global_position
	game_root.position = head
	game_root.rotation.y = player.camera.global_rotation.y
	var dome := U.part(game_root, "ball", Vector3.ZERO, Vector3.ONE * 8, Color(0.05, 0.03, 0.16), true)
	var m: StandardMaterial3D = dome.material_override.duplicate()
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	dome.material_override = m
	for i in range(40):
		var a := i * 2.4
		U.part(game_root, "box", Vector3(cos(a) * 3, fmod(i * 0.37, 3.0) - 1, sin(a) * 3), Vector3.ONE * 0.025, Color.WHITE, true)
	game_label = U.text(game_root, "", Vector3(0, 0.45, -1.6), 0.11)
	game_things.clear()
	for i in range(5):
		var t: MeshInstance3D
		if game == "q1":
			t = U.part(game_root, "ball", Vector3.ZERO, Vector3(0.08, 0.2, 0.08), Color(1, 0.85, 0.1), true)
		elif game == "q2":
			t = U.part(game_root, "ball", Vector3.ZERO, Vector3.ONE * 0.22, Color(1, 0.2, 0.25), true)
		else:
			t = U.part(game_root, "box", Vector3.ZERO, Vector3.ONE * 0.17, Color(0.15, 0.8, 1), true)
		game_things.append(t)
		_respawn(t)
	_score(0)

func _respawn(t: Node3D) -> void:
	if game == "q1":
		t.position = Vector3(randf_range(-0.5, 0.5), randf_range(0.4, 1.3), randf_range(-0.55, -0.3))
	elif game == "q2":
		t.position = Vector3(randf_range(-1.4, 1.4), randf_range(-0.5, 0.8), randf_range(-3.0, -2.0))
	else:
		t.position = Vector3(randf_range(-0.45, 0.45), randf_range(-0.45, 0.05), randf_range(-4.0, -1.5))

func _score(add: int) -> void:
	score += add
	var names := {"q1": "ЛОВИ БАНАНЫ", "q2": "ТИР: жми триггер", "q3": "БОКС: бей кубики"}
	game_label.text = "%s\nСчёт: %d\nB или Y: снять шлем" % [names[game], score]

func stop_game() -> void:
	game = ""
	game_root.queue_free()
	game_things.clear()
	game_item["node"].visible = true
	game_item["node"].transform = game_item["home"]
	player.frozen = false
	player.reset_motion()

func _play(delta: float) -> void:
	for t in game_things:
		if game == "q1":
			t.position.y -= 0.45 * delta
		elif game == "q3":
			t.position.z += 1.1 * delta
			t.rotate_y(delta * 2)
		for h in player.hands:
			if game != "q2" and t.global_position.distance_to(h["grip"].global_position) < 0.16:
				player.buzz(h, 0.7, 0.08)
				_score(1)
				_respawn(t)
		if t.position.y < -1.0 or t.position.z > 0.3:
			_respawn(t)
		if h_exit():
			stop_game()
			return

func h_exit() -> bool:
	for h in player.hands:
		if h["grip"].is_button_pressed("by_button"):
			return true
	return false

# ---------- тир на улице и бластер ----------
func _range() -> void:
	var stand := U.node(self, Vector3(9, 0, 3))
	U.part(stand, "box", Vector3(0, 0.45, 0), Vector3(1.2, 0.9, 0.7), Color(0.5, 0.3, 0.15))
	U.text(stand, "ТИР: возьми бластер (grip),\nстреляй триггером", Vector3(0, 2.0, 0), 0.14)
	var gun := U.node(self, Vector3(9, 1.0, 3))
	U.part(gun, "box", Vector3(0, 0.03, -0.06), Vector3(0.06, 0.08, 0.26), Color(1, 0.5, 0.05))
	U.part(gun, "box", Vector3(0, -0.06, 0.03), Vector3(0.05, 0.12, 0.06), Color(0.15, 0.15, 0.18))
	U.part(gun, "box", Vector3(0, 0.03, -0.22), Vector3(0.035, 0.035, 0.07), Color(0.2, 0.8, 1), true)
	add_grab("gun", gun)
	for i in range(5):
		var t := U.node(self, Vector3(6.5 + i * 1.3, 1.5 + (i % 2) * 0.6, -3))
		U.part(t, "ball", Vector3.ZERO, Vector3(0.6, 0.6, 0.1), Color(0.9, 0.1, 0.1))
		U.part(t, "ball", Vector3(0, 0, 0.04), Vector3(0.38, 0.38, 0.08), Color.WHITE)
		U.part(t, "ball", Vector3(0, 0, 0.08), Vector3(0.15, 0.15, 0.06), Color(0.9, 0.1, 0.1))
		targets.append(t)

func shoot(h: Dictionary) -> void:
	var aim: Node3D = h["aim"]
	var from := aim.global_position
	var dir := -aim.global_basis.z.normalized()
	player.buzz(h, 0.9, 0.07)
	var beam := U.part(self, "box", Vector3.ZERO, Vector3.ONE, Color(0.3, 0.9, 1), true)
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	beam.global_transform = Transform3D(Basis(x * 0.012, x.cross(dir) * 0.012, -dir * 6), from + dir * 3)
	get_tree().create_timer(0.07).timeout.connect(beam.queue_free)
	var list: Array = game_things if game == "q2" else targets
	for t in list:
		var along: float = (t.global_position - from).dot(dir)
		if along > 0 and (from + dir * along).distance_to(t.global_position) < 0.3 and t.visible:
			if game == "q2":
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
		_key(Vector3(0, -0.12, 0.004), Vector2(0.176, 0.05), Color(0.8, 0.08, 0.08), "YouTube", open_youtube)
		return
	_key(Vector3(-0.055, -0.16, 0.004), Vector2(0.075, 0.035), Color(0.35, 0.35, 0.4), "Назад", show_app.bind("menu"))
	if app == "camera":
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
func _grab_input(h: Dictionary) -> void:
	var grip: XRController3D = h["grip"]
	var down := grip.get_float("grip") > 0.6
	var trigger := grip.get_float("trigger") > 0.6
	if down and not h["grip_down"] and h["held"] == null and game == "":
		for item in grabs:
			if item["hand"] == null and grip.global_position.distance_to(item["node"].global_position) < item["radius"]:
				if item["kind"] == "gift":
					open_gift(item)
				else:
					item["hand"] = h
					h["held"] = item
				player.buzz(h)
				break
	elif not down and h["held"] != null:
		var item: Dictionary = h["held"]
		item["hand"] = null
		h["held"] = null
		item["node"].transform = item["home"]
	if trigger and not h["trigger_down"]:
		if game == "q2" or (h["held"] != null and h["held"]["kind"] == "gun"):
			shoot(h)
	h["grip_down"] = down
	h["trigger_down"] = trigger

func _hold(delta: float) -> void:
	var head := player.camera.global_position
	for h in player.hands:
		var item = h["held"]
		if item == null:
			continue
		var node: Node3D = item["node"]
		var pos: Vector3 = h["grip"].global_position
		if item["kind"] == "gun":
			node.global_transform = Transform3D(h["aim"].global_basis.orthonormalized(), pos)
		elif item["kind"] == "phone":
			node.global_position = pos + Vector3(0, 0.2, 0)
			if head.distance_to(node.global_position) > 0.05:
				node.look_at(head, Vector3.UP, true)
		else:
			node.global_position = pos
			if item["kind"] == "spinner":
				node.rotate_y(delta * 14)
			elif item["kind"].begins_with("q") and pos.distance_to(head) < 0.25 and game == "":
				item["hand"] = null
				h["held"] = null
				start_game(item)

func _touch_buttons(delta: float) -> void:
	for b in buttons.duplicate():
		var node: Node3D = b["node"]
		b["wait"] = maxf(b["wait"] - delta, 0.0)
		for i in range(2):
			var h: Dictionary = player.hands[i]
			var local := node.to_local(player.fingertip(h))
			var half: Vector3 = b["half"]
			var held_phone: bool = h["held"] != null and h["held"]["kind"] == "phone"
			var inside := absf(local.x) < half.x and absf(local.y) < half.y and absf(local.z) < half.z and not held_phone
			if inside and not b["inside"][i] and b["wait"] == 0.0 and game == "":
				b["wait"] = 0.5
				b["inside"][i] = true
				player.buzz(h)
				b["action"].call()
				return
			b["inside"][i] = inside

func _process(delta: float) -> void:
	clock += delta
	for h in player.hands:
		_grab_input(h)
	_hold(delta)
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
