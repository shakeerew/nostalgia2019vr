extends Node3D
# 2019 Ностальгия. Всё строится кодом, внешние модели не нужны.

const SPAWN := Vector3(0, 0.1, 2)
const GRAVITY := 9.8
const MAX_SPEED := 7.0
const JUMP_BOOST := 1.15

var body: CharacterBody3D
var origin: XROrigin3D
var camera: XRCamera3D
var body_shape: CollisionShape3D
var hands: Array = []
var torso: Node3D
var gifts: Array = []
var quest: Node3D
var quest_holder = null
var game_root: Node3D
var playing := false
var bananas: Array = []
var score := 0
var score_label: Label3D
var snow: MultiMesh
var flakes: Array = []
var materials := {}

func _ready() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_environment()
	_city()
	_apartment()
	_player()
	_snow()

# ---------- помощники ----------
func mat(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		materials[color] = m
	return materials[color]

func mesh(parent: Node, shape: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	mi.material_override = mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi

func box(parent: Node, pos: Vector3, size: Vector3, color: Color, solid := true) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := mesh(parent, b, pos, color)
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		cs.shape = s
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func ball(parent: Node, pos: Vector3, r: float, color: Color) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return mesh(parent, s, pos, color)

func cone(parent: Node, pos: Vector3, bottom: float, top: float, h: float, color: Color) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = h
	c.radial_segments = 12
	return mesh(parent, c, pos, color)

func text(parent: Node, t: String, pos: Vector3, size := 64, rot_y := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = size
	l.outline_size = 12
	l.position = pos
	l.rotation_degrees.y = rot_y
	parent.add_child(l)
	return l

# ---------- мир ----------
func _environment() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.35, 0.45, 0.65)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.55
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.7
	add_child(sun)

func _city() -> void:
	# снежная земля и дорога
	box(self, Vector3(0, -0.5, 0), Vector3(100, 1, 100), Color(0.92, 0.94, 0.98))
	box(self, Vector3(0, 0.005, -12), Vector3(100, 0.01, 6), Color(0.2, 0.2, 0.23), false)
	for x in range(-45, 50, 6):
		box(self, Vector3(x, 0.015, -12), Vector3(2, 0.01, 0.2), Color.WHITE, false)
	# границы карты
	for s in [-1, 1]:
		box(self, Vector3(50 * s, 5, 0), Vector3(1, 10, 100), Color(0.5, 0.55, 0.65))
		box(self, Vector3(0, 5, 50 * s), Vector3(100, 10, 1), Color(0.5, 0.55, 0.65))
	_shop(Vector3(-14, 0, -21), Vector3(10, 4, 7), Color(0.75, 0.3, 0.25), "КАФЕ «Снежинка» 2019")
	for x in [-17, -14, -11]:
		cone(self, Vector3(x, 0.4, -16), 0.08, 0.08, 0.8, Color(0.3, 0.2, 0.1))
		box(self, Vector3(x, 0.83, -16), Vector3(1, 0.08, 1), Color(0.55, 0.35, 0.2))
	_shop(Vector3(15, 0, -25), Vector3(20, 7, 12), Color(0.05, 0.25, 0.65), "IKEA")
	_shop(Vector3(-18, 0, 5), Vector3(7, 3.5, 6), Color(0.45, 0.2, 0.6), "Игры и диски\nХиты 2019")
	_shop(Vector3(18, 0, 5), Vector3(7, 3.5, 6), Color(0.15, 0.55, 0.35), "Салон связи\nТелефоны 2019")
	_shop(Vector3(-18, 0, 18), Vector3(7, 3.5, 6), Color(0.85, 0.55, 0.1), "Спиннеры и слаймы")
	# высотки
	var colors := [Color(0.4, 0.45, 0.55), Color(0.6, 0.5, 0.45), Color(0.35, 0.4, 0.45)]
	for i in range(10):
		var x := -40.0 + i * 9.0
		var h := 14.0 + (i * 7) % 16
		box(self, Vector3(x, h / 2, -41), Vector3(6, h, 6), colors[i % 3])
		for y in range(2, int(h) - 1, 2):
			for wx in [-1.8, 0.0, 1.8]:
				box(self, Vector3(x + wx, y, -37.95), Vector3(0.9, 1, 0.05), Color(1, 0.85, 0.4), false)
	text(self, "С НОВЫМ 2019 ГОДОМ!", Vector3(0, 6, -18), 220)
	# уличные ёлки
	for p in [Vector3(-7, 0, -6), Vector3(7, 0, -6), Vector3(-9, 0, 10), Vector3(9, 0, 10)]:
		_tree(p, 1.4)

func _shop(p: Vector3, s: Vector3, color: Color, title: String) -> void:
	box(self, p + Vector3(0, s.y / 2, 0), s, color)
	var front := s.z / 2 + 0.03
	box(self, p + Vector3(0, 1.1, front), Vector3(1.4, 2.2, 0.04), Color(0.2, 0.15, 0.1), false)
	for side in [-1, 1]:
		box(self, p + Vector3(side * s.x * 0.3, 1.5, front), Vector3(s.x * 0.22, 1.4, 0.04), Color(0.7, 0.9, 1), false)
	var col := Color(1, 0.85, 0.1) if title == "IKEA" else Color.WHITE
	var l := text(self, title, p + Vector3(0, s.y - 0.6, front + 0.05), 200 if title == "IKEA" else 80)
	l.modulate = col
	box(self, p + Vector3(0, s.y + 0.1, 0), Vector3(s.x + 0.3, 0.2, s.z + 0.3), Color.WHITE)

func _tree(p: Vector3, k: float) -> void:
	cone(self, p + Vector3(0, 0.2, 0) * k, 0.12 * k, 0.12 * k, 0.4 * k, Color(0.35, 0.2, 0.1))
	for i in range(3):
		cone(self, p + Vector3(0, 0.65 + i * 0.4, 0) * k, (0.65 - i * 0.15) * k, 0.0, 0.7 * k, Color(0.05, 0.4, 0.15))
	var cols := [Color.RED, Color.GOLD, Color.DEEP_SKY_BLUE]
	for i in range(15):
		var y := 0.45 + i * 0.07
		var r := 0.6 - i * 0.034
		ball(self, p + Vector3(cos(i * 2.4) * r, y, sin(i * 2.4) * r) * k, 0.045 * k, cols[i % 3])
	ball(self, p + Vector3(0, 1.85, 0) * k, 0.09 * k, Color.YELLOW)

# ---------- квартира ----------
func _apartment() -> void:
	var wall := Color(0.9, 0.78, 0.62)
	box(self, Vector3(0, 0.01, 1), Vector3(10, 0.02, 10), Color(0.5, 0.32, 0.18), false)
	box(self, Vector3(-5, 1.6, 1), Vector3(0.2, 3.2, 10), wall)
	box(self, Vector3(5, 1.6, 1), Vector3(0.2, 3.2, 10), wall)
	box(self, Vector3(0, 1.6, 6), Vector3(10, 3.2, 0.2), wall)
	box(self, Vector3(-3, 1.6, -4), Vector3(4, 3.2, 0.2), wall) # дверной проём по центру
	box(self, Vector3(3, 1.6, -4), Vector3(4, 3.2, 0.2), wall)
	box(self, Vector3(0, 2.85, -4), Vector3(2, 0.7, 0.2), wall)
	box(self, Vector3(0, 3.3, 1), Vector3(10.4, 0.2, 10.4), Color(0.85, 0.85, 0.85))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.8, 1)
	lamp.omni_range = 7.0
	lamp.light_color = Color(1, 0.8, 0.55)
	lamp.light_energy = 0.6
	add_child(lamp)
	# диван, стол, телевизор, кровать
	box(self, Vector3(-4.2, 0.3, 1), Vector3(1.1, 0.6, 2.6), Color(0.25, 0.35, 0.55))
	box(self, Vector3(-4.65, 0.85, 1), Vector3(0.3, 0.7, 2.6), Color(0.25, 0.35, 0.55))
	box(self, Vector3(-2.5, 0.35, 1), Vector3(0.9, 0.1, 1.4), Color(0.4, 0.25, 0.12))
	box(self, Vector3(4.6, 0.35, 1), Vector3(0.6, 0.7, 2), Color(0.3, 0.2, 0.12))
	box(self, Vector3(4.7, 1.35, 1), Vector3(0.1, 1, 1.7), Color(0.05, 0.05, 0.07))
	text(self, "2019", Vector3(4.62, 1.35, 1), 128, -90)
	box(self, Vector3(3.6, 0.3, 4.6), Vector3(2.4, 0.6, 2.4), Color(0.8, 0.2, 0.25))
	box(self, Vector3(3.6, 0.7, 5.4), Vector3(1.6, 0.2, 0.6), Color.WHITE)
	# гирлянда
	var cols := [Color.RED, Color.GREEN, Color.YELLOW, Color.DEEP_SKY_BLUE]
	for i in range(32):
		var b := ball(self, Vector3(-4.7 + i * 0.3, 2.8 - 0.12 * abs(sin(i * 0.7)), 5.85), 0.06, cols[i % 4])
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[i % 4]
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.material_override = m
	_tree(Vector3(-3.5, 0, 4.5), 1.4)
	_gift(Vector3(-2.2, 0.2, 4.2), Color.RED, "candy")
	_gift(Vector3(-2.6, 0.2, 3.2), Color.BLUE, "spinner")
	_gift(Vector3(-1.5, 0.2, 5), Color.PURPLE, "quest")
	text(self, "Открыть подарок: поднеси руку и нажми GRIP", Vector3(0, 2.2, 5.85), 40, 180)
	# аватар для просмотра
	var statue := _gorilla(self, true)
	statue.position = Vector3(3.5, 1.1, -2.5)
	statue.rotation_degrees.y = 135

func _gift(p: Vector3, color: Color, content: String) -> void:
	var g := Node3D.new()
	g.position = p
	add_child(g)
	box(g, Vector3.ZERO, Vector3(0.4, 0.4, 0.4), color, false)
	box(g, Vector3.ZERO, Vector3(0.42, 0.42, 0.07), Color.GOLD, false)
	box(g, Vector3.ZERO, Vector3(0.07, 0.42, 0.42), Color.GOLD, false)
	gifts.append({"node": g, "content": content})

func _open_gift(g: Dictionary) -> void:
	var p: Vector3 = g["node"].position
	g["node"].queue_free()
	gifts.erase(g)
	match g["content"]:
		"candy":
			for i in range(8):
				ball(self, p + Vector3(cos(i) * 0.2, -0.13, sin(i) * 0.2), 0.06, Color.ORANGE)
			text(self, "Мандарины!", p + Vector3(0, 0.3, 0), 40, 180)
		"spinner":
			for i in range(3):
				ball(self, p + Vector3(cos(i * TAU / 3) * 0.1, 0, sin(i * TAU / 3) * 0.1), 0.07, Color.CYAN)
			text(self, "Спиннер!", p + Vector3(0, 0.3, 0), 40, 180)
		"quest":
			quest = Node3D.new()
			quest.position = p
			add_child(quest)
			box(quest, Vector3.ZERO, Vector3(0.22, 0.12, 0.12), Color(0.08, 0.08, 0.08), false)
			box(quest, Vector3(0, 0, 0.09), Vector3(0.2, 0.03, 0.08), Color(0.25, 0.25, 0.25), false)
			for x in [-0.08, 0.08]:
				ball(quest, Vector3(x, 0.03, -0.06), 0.015, Color.BLACK)
			text(quest, "Oculus Quest 1\nВозьми (GRIP) и поднеси к лицу", Vector3(0, 0.25, 0), 28, 180)

# ---------- игрок и аватар ----------
func _gorilla(parent: Node, with_arms: bool) -> Node3D:
	var g := Node3D.new()
	parent.add_child(g)
	var fur := Color(0.16, 0.13, 0.12)
	var skin := Color(0.4, 0.3, 0.26)
	var t := ball(g, Vector3(0, -0.45, 0.12), 0.27, fur)
	t.scale = Vector3(1.2, 1.15, 0.8)
	ball(g, Vector3(0, -0.45, -0.07), 0.16, skin)
	var parts := [ball(g, Vector3(0, 0, 0.02), 0.18, fur), ball(g, Vector3(0, -0.04, -0.13), 0.11, skin)]
	for x in [-0.06, 0.06]:
		parts.append(ball(g, Vector3(x, 0.04, -0.16), 0.025, Color.BLACK))
	if with_arms:
		for x in [-0.4, 0.4]:
			ball(g, Vector3(x * 0.85, -0.55, 0.05), 0.12, fur).scale.y = 2.2
			ball(g, Vector3(x, -0.85, 0), 0.11, skin)
	else:
		# свою голову камера не видит
		for part in parts:
			part.layers = 2
	return g

func _player() -> void:
	body = CharacterBody3D.new()
	body.position = SPAWN
	body.collision_layer = 2
	body.collision_mask = 1
	add_child(body)
	body_shape = CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.25
	body_shape.shape = s
	body.add_child(body_shape)
	origin = XROrigin3D.new()
	body.add_child(origin)
	camera = XRCamera3D.new()
	camera.position.y = 1.2
	camera.cull_mask = 0xFFFFF & ~2
	camera.far = 200.0
	origin.add_child(camera)
	for side in ["left_hand", "right_hand"]:
		var c := XRController3D.new()
		c.tracker = side
		c.pose = &"grip"
		origin.add_child(c)
		var visual := Node3D.new()
		add_child(visual)
		ball(visual, Vector3.ZERO, 0.08, Color(0.4, 0.3, 0.26))
		var arm := cone(self, Vector3.ZERO, 0.07, 0.09, 1.0, Color(0.16, 0.13, 0.12))
		hands.append({"ctrl": c, "visual": visual, "arm": arm, "touch": false, "anchor": Vector3.ZERO, "grip": false})
	torso = _gorilla(self, false)

func _physics_process(delta: float) -> void:
	if playing:
		_play_banana(delta)
		return
	body_shape.position = body.to_local(camera.global_position) + Vector3(0, -0.45, 0)
	var space := get_world_3d().direct_space_state
	var move := Vector3.ZERO
	var count := 0
	for h in hands:
		var c: XRController3D = h["ctrl"]
		var p := c.global_position
		if not c.get_has_tracking_data():
			h["touch"] = false
		elif h["touch"]:
			var diff: Vector3 = h["anchor"] - p
			if diff.length() > 0.8:
				h["touch"] = false
			elif (p - h["anchor"]).dot(h["normal"]) > 0.06:
				h["touch"] = false
			else:
				move += diff
				count += 1
		else:
			var q := PhysicsRayQueryParameters3D.create(camera.global_position, p + (p - camera.global_position).normalized() * 0.07, 1)
			var hit := space.intersect_ray(q)
			if hit:
				h["touch"] = true
				h["normal"] = hit.normal
				h["anchor"] = hit.position + hit.normal * 0.07
				c.trigger_haptic_pulse("haptic", 0.0, 0.3, 0.05, 0.0)
	if count > 0:
		body.velocity = (move / count / delta).limit_length(MAX_SPEED)
		body.move_and_slide()
		for h in hands:
			if h["touch"]:
				h["last_vel"] = body.velocity
	else:
		body.velocity.y -= GRAVITY * delta
		if body.is_on_floor():
			body.velocity.x = move_toward(body.velocity.x, 0, 8 * delta)
			body.velocity.z = move_toward(body.velocity.z, 0, 8 * delta)
		body.move_and_slide()
	# толчок при отрыве рук
	for h in hands:
		if not h["touch"] and h.has("last_vel"):
			if count == 0:
				body.velocity = (h["last_vel"] * JUMP_BOOST).limit_length(MAX_SPEED)
			h.erase("last_vel")
	if body.position.y < -5:
		body.position = SPAWN
		body.velocity = Vector3.ZERO

func _process(delta: float) -> void:
	_update_snow(delta)
	var head := camera.global_position
	torso.global_position = head
	torso.rotation.y = camera.global_rotation.y
	for i in range(2):
		var h: Dictionary = hands[i]
		var c: XRController3D = h["ctrl"]
		var pos: Vector3 = h["anchor"] if h["touch"] else c.global_position
		h["visual"].global_position = pos
		var shoulder := torso.to_global(Vector3(-0.27 if i == 0 else 0.27, -0.3, 0.1))
		var dir := pos - shoulder
		var arm: MeshInstance3D = h["arm"]
		if dir.length() > 0.05:
			var y := dir.normalized()
			var x := y.cross(Vector3.FORWARD if abs(y.z) < 0.9 else Vector3.RIGHT).normalized()
			arm.global_transform = Transform3D(Basis(x, y * dir.length(), x.cross(y)), shoulder + dir * 0.5)
		_hand_actions(h, c)
	if quest_holder != null and not playing:
		quest.global_position = quest_holder.global_position
		if quest.global_position.distance_to(head) < 0.25:
			_start_game()

func _hand_actions(h: Dictionary, c: XRController3D) -> void:
	var grip := c.is_button_pressed("grip_click")
	if grip and not h["grip"] and not playing:
		for g in gifts.duplicate():
			if c.global_position.distance_to(g["node"].global_position) < 0.45:
				_open_gift(g)
				h["grip"] = true
				return
		if quest and c.global_position.distance_to(quest.global_position) < 0.35:
			quest_holder = c
	if not grip and quest_holder == c:
		quest_holder = null
	if playing and c.is_button_pressed("by_button"):
		_stop_game()
	h["grip"] = grip

# ---------- игра внутри Quest 1: «Лови бананы» ----------
func _start_game() -> void:
	playing = true
	quest_holder = null
	quest.visible = false
	score = 0
	body.velocity = Vector3.ZERO
	# отдельная арена высоко над городом
	game_root = Node3D.new()
	add_child(game_root)
	var fwd := -camera.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	game_root.global_transform = Transform3D(Basis(right, Vector3.UP, -fwd), camera.global_position)
	var screen := SphereMesh.new()
	screen.radius = 3.0
	screen.height = 6.0
	var dome := mesh(game_root, screen, Vector3.ZERO, Color.BLACK)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.03, 0.15)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	dome.material_override = m
	score_label = text(game_root, "", Vector3(0, 0.4, -1.5), 64)
	_update_score()
	for i in range(5):
		var b := ball(game_root, Vector3.ZERO, 0.06, Color.YELLOW)
		b.scale = Vector3(0.7, 1.8, 0.7)
		_reset_banana(b)
		b.position.y += i * 0.3
		bananas.append(b)

func _reset_banana(b: Node3D) -> void:
	b.position = Vector3(randf_range(-0.5, 0.5), randf_range(0.5, 1.0), randf_range(-0.55, -0.3))

func _update_score() -> void:
	score_label.text = "ЛОВИ БАНАНЫ\nСчёт: %d\nB или Y — снять шлем" % score

func _play_banana(delta: float) -> void:
	for b in bananas:
		b.position.y -= 0.45 * delta
		for h in hands:
			if b.global_position.distance_to(h["ctrl"].global_position) < 0.14:
				score += 1
				h["ctrl"].trigger_haptic_pulse("haptic", 0.0, 0.7, 0.08, 0.0)
				_update_score()
				_reset_banana(b)
		if b.position.y < -0.9:
			_reset_banana(b)

func _stop_game() -> void:
	playing = false
	bananas.clear()
	game_root.queue_free()
	quest.visible = true
	quest.global_position = Vector3(-2.5, 0.5, 1)
	for h in hands:
		h["touch"] = false
		h.erase("last_vel")

# ---------- снег ----------
func _snow() -> void:
	snow = MultiMesh.new()
	snow.transform_format = MultiMesh.TRANSFORM_3D
	var s := SphereMesh.new()
	s.radius = 0.02
	s.height = 0.04
	s.radial_segments = 4
	s.rings = 2
	s.material = mat(Color.WHITE)
	snow.mesh = s
	snow.instance_count = 700
	for i in range(700):
		flakes.append(Vector3(randf_range(-15, 15), randf_range(0, 10), randf_range(-15, 15)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = snow
	mi.custom_aabb = AABB(Vector3(-100, -5, -100), Vector3(200, 40, 200))
	add_child(mi)

func _update_snow(delta: float) -> void:
	var center := camera.global_position
	for i in range(flakes.size()):
		var f: Vector3 = flakes[i]
		f.y -= (0.6 + (i % 5) * 0.1) * delta
		if f.y < 0:
			f.y += 10
		flakes[i] = f
		var p := Vector3(center.x + f.x, f.y, center.z + f.z)
		var indoors := absf(p.x) < 5.2 and p.z > -4.2 and p.z < 6.2 and p.y < 3.5
		var hidden := indoors or playing
		snow.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -50, 0) if hidden else p))
