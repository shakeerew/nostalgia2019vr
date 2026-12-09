extends Node3D
# 2019 Ностальгия: город, магазины, квартира, обезьяны, машины, снег, день и ночь.
const U = preload("res://u.gd")
const Player = preload("res://player.gd")
const Items = preload("res://items.gd")
const Life = preload("res://life.gd")
const Net = preload("res://net.gd")
const Places = preload("res://places.gd")
const Jobs = preload("res://jobs.gd")
const School = preload("res://school.gd")
const Dialogs = preload("res://dialogs.gd")
const Models = preload("res://models.gd")
const FX = preload("res://fx.gd")
const DAY_LENGTH := 1200.0
const SNOW := 600

var player: Player
var items: Node3D
var batches := {}
var indoor: Array = []
var doors: Array = []
var npcs: Array = []
var cars: Array = []
var towers: Array = []
var trampolines: Array = []
var places: Node3D
var jobs: Node3D
var school: Node3D
var dialogs: Node3D
var talkers: Array = []  # {g, role}: с кем можно поговорить
const DAY_NAMES := ["понедельник", "вторник", "среда", "четверг", "пятница", "суббота", "воскресенье"]
const DAY_SHORT := ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
var day_override := -1  # для автотеста

# игровые сутки длятся DAY_LENGTH и сменяются в игровую полночь, одинаково у всех игроков
func weekday() -> int:
	if day_override >= 0:
		return day_override
	return int(floor(now() / DAY_LENGTH + 0.3)) % 7

func is_weekend() -> bool:
	return weekday() >= 5
var drops: Array = []  # квартиры и дома для доставки
var wave_time := 0.0
var _flush_later: Node3D
var last_hands := [Vector3.ZERO, Vector3.ZERO]
# участки под магазинами (x, z, ширина, глубина), там нельзя строить высотки
const PLOTS := [Rect2(-26, -32, 16, 14), Rect2(5, -40, 26, 22), Rect2(-25, 2, 10, 8), Rect2(15, 2, 10, 8),
	Rect2(-25, 16, 10, 8), Rect2(15, 16, 10, 8), Rect2(-68, 1.5, 12, 16), Rect2(48, -3, 28, 18), Rect2(-68, 17.5, 12, 9),
	Rect2(55, 16, 14, 13), Rect2(76, -6, 50, 36), Rect2(136, -4, 28, 24), Rect2(-222, 8, 100, 54), Rect2(-6, -5, 12, 12), Rect2(-103, 6, 22, 16), Rect2(-111, 54, 22, 18), Rect2(44, -34, 40, 18), Rect2(-10, -34, 8, 18), Rect2(-90, -40, 30, 22), Rect2(-38, -212, 76, 64)]
const ROADS := [Rect2(-230, -16, 460, 8), Rect2(-230, 28, 460, 8), Rect2(-230, 154, 460, 8), Rect2(-46, -230, 8, 460), Rect2(38, -230, 8, 460)]
var sellers: Array = []
var extra_routes: Array = []  # маршруты NPC из других мест
var extra_lanes: Array = []  # полосы машин: [начало, направление, длина]
var desks := {}  # ключ -> {pos, d, top, depth, seller}
var env: Environment
var sun: DirectionalLight3D
var sky_body: MeshInstance3D
var stars: Node3D
var glow: StandardMaterial3D
var day_time := 0.3
var clock := 0.0
var snow: MultiMesh
var flakes: Array = []

func _ready() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.physics_ticks_per_second = 72
	_environment()
	glow = StandardMaterial3D.new()
	glow.albedo_color = Color(1, 0.85, 0.5)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_city()
	_home()
	var life := Life.new()
	life.world = self
	_flush_later = life
	player = Player.new()
	add_child(player)
	items = Items.new()
	items.world = self
	items.player = player
	add_child(items)
	places = Places.new()
	places.world = self
	add_child(places)
	places.build()
	jobs = Jobs.new()
	jobs.world = self
	add_child(jobs)
	jobs.build()
	school = School.new()
	school.world = self
	add_child(school)
	school.build()
	items.load_game()
	var net := Net.new()
	net.player = player
	net.items = items
	net.world = self
	items.net = net
	add_child(net)
	add_child(_flush_later)  # сугробы добавляются до сборки статики
	_flush_batches()
	_npcs()
	_sellers()
	dialogs = Dialogs.new()
	dialogs.world = self
	add_child(dialogs)
	_cars()
	_snow()
	FX.loop(self, "wind", Vector3(0, 6, -8), -22.0)

# ---------- статичная геометрия ----------
func st(kind: String, pos: Vector3, size: Vector3, color: Color, collide := false, lit := false, tex := "") -> void:
	if tex == "" and kind == "box" and not lit and minf(size.x, size.z) < 0.3 and size.y > 1.0:
		tex = "plaster"
	var key := kind + ":" + ("glow" if lit else tex) + ":%d_%d" % [floori(pos.x / 100.0), floori(pos.z / 100.0)]
	if size.x > 100 or size.z > 100:
		key = kind + ":" + tex + ":big"
	if not batches.has(key):
		batches[key] = []
	batches[key].append([Transform3D(Basis.from_scale(size), pos), color])
	if collide:
		U.solid(self, pos, size)

# ветка или цилиндр вдоль направления dir (для деревьев)
func st_along(kind: String, from: Vector3, dir: Vector3, length: float, thick: float, color: Color) -> void:
	var d := dir.normalized()
	var basis := Basis(Quaternion(Vector3.UP, d)) * Basis.from_scale(Vector3(thick, length, thick))
	var key := kind + ":" + ":%d_%d" % [floori(from.x / 100.0), floori(from.z / 100.0)]
	if not batches.has(key):
		batches[key] = []
	batches[key].append([Transform3D(basis, from + d * length / 2.0), color])

func wall(pos: Vector3, size: Vector3, color: Color, tex := "plaster") -> void:
	st("box", pos, size, color, true, false, tex)

func is_free(p: Vector3, size: float) -> bool:
	var area := Rect2(p.x - size / 2, p.z - size / 2, size, size)
	for r in PLOTS + ROADS + towers:
		if r.intersects(area):
			return false
	return true

# Касса: центр прилавка, d = куда смотрят покупатели. По ним ставятся киоск и продавец.
func add_desk(key: String, center: Vector3, d: Vector3, top := 1.0, depth := 0.8, seller := true) -> void:
	desks[key] = {"pos": center, "d": d, "top": top, "depth": depth, "seller": seller}

# общее время для всех игроков: по нему считаются день, NPC, собаки и машины
static func now() -> float:
	return Time.get_unix_time_from_system()

# ---------- свет: лампы с цветом и переключателем ----------
const LIGHT_COLORS := [Color(1.0, 0.78, 0.42), Color(1.0, 1.0, 1.0), Color(0.65, 0.3, 1.0)]
const LIGHT_NAMES := ["жёлтый", "белый", "фиолетовый", "выключен"]
var lamp_groups := {}
var switch_spots: Array = []  # [группа, позиция, поворот] — кнопки создаёт Items

func add_lamp(group: String, pos: Vector3, size := Vector3(1.0, 0.06, 1.0), reach := 8.0, energy := 0.8, panel := true) -> void:
	var entry := {}
	if panel:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		mi.mesh = box
		var mt := StandardMaterial3D.new()
		mt.emission_enabled = true
		mi.material_override = mt
		mi.position = pos
		add_child(mi)
		entry["mat"] = mt
	var light := OmniLight3D.new()
	light.omni_range = reach
	light.light_energy = energy
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 30.0
	light.distance_fade_length = 12.0
	light.position = pos - Vector3(0, 0.25, 0)
	add_child(light)
	entry["light"] = light
	entry["energy"] = energy
	if group != "":
		if not lamp_groups.has(group):
			lamp_groups[group] = {"lamps": [], "mode": 0}
		lamp_groups[group]["lamps"].append(entry)
	_apply_lamp(entry, 0 if group != "" else 1)

func _apply_lamp(entry: Dictionary, mode: int) -> void:
	var on := mode < 3
	var col: Color = LIGHT_COLORS[mode] if on else Color(0.12, 0.12, 0.13)
	if mode == 1 and not entry.has("mat"):
		col = Color(1, 0.96, 0.88)
	entry["light"].visible = on
	entry["light"].light_color = col
	if entry.has("mat"):
		entry["mat"].albedo_color = col
		entry["mat"].emission = col
		entry["mat"].emission_energy_multiplier = 1.6 if on else 0.0

func cycle_lamp(group: String) -> void:
	if not lamp_groups.has(group):
		return
	var g: Dictionary = lamp_groups[group]
	g["mode"] = (g["mode"] + 1) % 4
	for entry in g["lamps"]:
		_apply_lamp(entry, g["mode"])
	FX.play(self, "open", player.camera.global_position)

func _flush_batches() -> void:
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.roughness = 0.9
	for key in batches:
		var list: Array = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var parts: PackedStringArray = key.split(":")
		mm.mesh = U.low_shape(parts[0])
		mm.instance_count = list.size()
		for i in range(list.size()):
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if parts[1] == "glow":
			mi.material_override = glow
		elif parts[1] != "":
			var m: StandardMaterial3D = plain.duplicate()
			m.albedo_texture = FX.texture(parts[1])
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.5
			mi.material_override = m
		else:
			mi.material_override = plain
		add_child(mi)

# ---------- небо, день и ночь ----------
func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	add_child(sun)
	sky_body = U.part(self, "ball", Vector3.ZERO, Vector3.ONE * 8, Color(1, 0.95, 0.6), true)
	sky_body.material_override = sky_body.material_override.duplicate()
	stars = U.node(self)
	for i in range(80):
		var a := i * 2.39996
		var h := 0.15 + fmod(i * 0.137, 0.8)
		var dir := Vector3(cos(a) * (1 - h), h, sin(a) * (1 - h)).normalized()
		U.part(stars, "box", dir * 180, Vector3.ONE * 0.6, Color.WHITE, true)

# t: 0 полночь, 0.5 полдень
func _day(delta: float) -> void:
	day_time = fposmod(now() / DAY_LENGTH + 0.3, 1.0)
	var height := -cos(day_time * TAU)
	var light := clampf(height * 2.0 + 0.4, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(height) * 3.0, 0.0, 1.0)
	env.background_color = Color(0.03, 0.05, 0.13).lerp(Color(0.52, 0.72, 0.95), light).lerp(Color(0.95, 0.55, 0.4), dusk * 0.6)
	env.ambient_light_color = Color(0.45, 0.55, 0.85).lerp(Color(1, 0.97, 0.93), light)
	env.ambient_light_energy = lerpf(0.38, 0.62, light)
	sun.light_energy = lerpf(0.08, 0.65, light)
	sun.light_color = Color(1, 0.96, 0.9).lerp(Color(1, 0.6, 0.35), dusk)
	var angle := (day_time - 0.25) * TAU
	var dir := Vector3(cos(angle), sin(angle), 0.35).normalized()
	if height < 0:
		dir = Vector3(-dir.x, -dir.y, dir.z)
	sun.look_at_from_position(dir * 10, Vector3.ZERO)
	sky_body.position = player.camera.global_position + dir * 170
	sky_body.material_override.albedo_color = Color(1, 0.92, 0.5) if height >= 0 else Color(0.85, 0.88, 1)
	stars.position = player.camera.global_position
	stars.visible = light < 0.3
	glow.albedo_color = Color(1, 0.82, 0.4).lerp(Color(0.55, 0.7, 0.85), light)

# ---------- город ----------
func _city() -> void:
	U.solid(self, Vector3(0, -0.5, 0), Vector3(460, 1, 460))
	st("box", Vector3(0, -0.5, 0), Vector3(460, 1, 460), Color(0.93, 0.95, 1.0), false, false, "snow")
	for z in [-12.0, 32.0, 158.0]:
		_road(Vector3(0, 0.01, z), true)
	for x in [-42.0, 42.0]:
		_road(Vector3(x, 0.015, 0), false)
	for s in [-1.0, 1.0]:
		wall(Vector3(225 * s, 4, 0), Vector3(1, 8, 450), Color(0.7, 0.76, 0.86), "brick")
		wall(Vector3(0, 4, 225 * s), Vector3(450, 8, 1), Color(0.7, 0.76, 0.86), "brick")
	for i in range(-6, 7):
		for z in [-125.0, 122.0]:
			_tower(Vector3(i * 22.0, 0, z), 12.0 + absi(i * 11) % 20, Color(0.72, 0.45, 0.36))
	for i in range(-4, 5):
		for x in [-120.0, 120.0]:
			_tower(Vector3(x, 0, i * 22.0), 12.0 + absi(i * 13) % 18, Color(0.55, 0.6, 0.7))
	_shop(Vector3(-62, 0, 6), Vector3(12, 4, 9), Color(0.75, 0.55, 0.15), "Доставка: работа курьером")
	_shop(Vector3(62, 0, 6), Vector3(26, 5, 16), Color(0.25, 0.3, 0.4), "Автосалон")
	_shop(Vector3(-62, 0, 22), Vector3(12, 4, 9), Color(0.2, 0.5, 0.55), "Агентство жилья")
	_house(Vector3(62, 0, 22))
	_mall(Vector3(100, 0, 10))
	_parking()
	_forest()
	_props(77, Rect2(-215, -215, 430, 430), 450)
	_mcdonalds(Vector3(-18, 0, -25))
	_ikea(Vector3(18, 0, -29))
	_shop(Vector3(-20, 0, 6), Vector3(10, 4, 8), Color(0.5, 0.25, 0.65), "Игры и диски 2019")
	_shop(Vector3(20, 0, 6), Vector3(10, 4, 8), Color(0.15, 0.55, 0.4), "Салон связи")
	_shop(Vector3(-20, 0, 20), Vector3(10, 4, 8), Color(0.9, 0.5, 0.1), "Спиннеры и слаймы")
	_shop(Vector3(20, 0, 20), Vector3(10, 4, 8), Color(0.2, 0.4, 0.75), "Продукты 24")
	_electro(Vector3(-92, 0, 14))
	_showroom(Vector3(62, 0, 6))
	var colors := [Color(0.42, 0.48, 0.6), Color(0.68, 0.52, 0.45), Color(0.36, 0.45, 0.48), Color(0.75, 0.68, 0.55)]
	var n := 0
	for i in range(-4, 5):
		for z in [-62.0, 58.0, -88.0, 84.0]:
			_tower(Vector3(i * 19.0, 0, z), 14.0 + (n * 7) % 22, colors[n % 4])
			n += 1
	for i in range(-1, 3):
		for x in [-68.0, 68.0]:
			_tower(Vector3(x, 0, i * 19.0 - 8), 16.0 + (n * 5) % 18, colors[n % 4])
			n += 1
	for i in range(-7, 8):
		var x := i * 11.0
		if absf(absf(x) - 42) > 6:
			_lamp(Vector3(x + 3, 0, -6.8))
			_lamp(Vector3(x + 3, 0, 26.8))
			if absf(x) > 6:
				tree(Vector3(x - 2, 0, 38), 1.7)
	for p in [Vector3(-8, 0, -6), Vector3(8, 0, -6), Vector3(-9, 0, 12), Vector3(9, 0, 12), Vector3(0, 0, 17)]:
		tree(p, 1.6)
	# квартиры в высотках и дома в пригороде
	for x in [-57.0, -19.0, 0.0, 19.0, 57.0]:
		_drop(Vector3(x, 0, 53.4), PI, "Квартира")
		_drop(Vector3(x, 0, -57.4), 0.0, "Квартира")
	var tones := [Color(0.85, 0.55, 0.4), Color(0.55, 0.7, 0.85), Color(0.9, 0.8, 0.5), Color(0.65, 0.8, 0.6)]
	for i in range(-7, 8):
		var p := Vector3(i * 19.0, 0, 176)
		if absf(absf(p.x) - 42) < 9:
			continue
		var c: Color = tones[absi(i) % 4]
		wall(p + Vector3(0, 1.8, 0), Vector3(9, 3.6, 8), c)
		st("cone", p + Vector3(0, 4.9, 0), Vector3(13, 2.6, 12), Color(0.5, 0.2, 0.18))
		for x in [-2.8, 2.8]:
			st("box", p + Vector3(x, 1.7, -4.04), Vector3(1.6, 1.2, 0.05), Color.WHITE, false, true)
		tree(p + Vector3(6.5, 0, -4), 1.5)
		_drop(p + Vector3(0, 0, -4.05), PI, "Дом")
		towers.append(Rect2(p.x - 6.5, p.z - 6, 13, 12))
	U.text(self, "С НОВЫМ 2019 ГОДОМ!", Vector3(0, 9, -34), 2.4, Color(1, 0.85, 0.2))

func unlock_for_guest() -> void:
	if is_instance_valid(house_lock):
		house_lock.queue_free()
	if places:
		places.unlock_all_apts()

func _drop(p: Vector3, yaw: float, kind: String) -> void:
	var root := U.node(self, p)
	root.rotation.y = yaw  # локальный +Z смотрит на улицу
	U.part(root, "box", Vector3(0, 1.15, 0.03), Vector3(1.3, 2.3, 0.04), Color(0.12, 0.08, 0.06))
	var hinge := U.node(root, Vector3(-0.6, 0, 0.09))
	U.part(hinge, "box", Vector3(0.6, 1.1, 0), Vector3(1.2, 2.2, 0.07), Color(0.5, 0.28, 0.14))
	U.part(hinge, "ball", Vector3(1.05, 1.0, 0.07), Vector3.ONE * 0.09, Color(1, 0.8, 0.2))
	var number := drops.size() + 1
	U.text(root, "%s %d" % [kind, number], Vector3(0, 2.65, 0.1), 0.3)
	var g := U.gorilla(root, Color.from_hsv(number * 0.13, 0.55, 0.7))
	g["root"].position = Vector3(0.1, 1.05, 0.5)
	g["root"].rotation.y = PI
	g["root"].visible = false
	drops.append({"root": root, "hinge": hinge, "monkey": g, "point": root.to_global(Vector3(0, 0, 1.2)), "name": "%s %d" % [kind, number]})

# парковка: машины, купленные игроком, стоят здесь и сохраняются
func _parking() -> void:
	st("box", Vector3(64, 0.012, -25), Vector3(34, 0.02, 14), Color(0.22, 0.23, 0.27), false, false, "asphalt")
	for i in range(6):
		st("box", Vector3(47.25 + i * 5.5, 0.025, -25), Vector3(0.12, 0.01, 5.2), Color.WHITE)
	U.text(self, "ПАРКОВКА", Vector3(64, 3.2, -31.5), 0.9, Color(1, 0.9, 0.3))
	st("box", Vector3(64, 1.6, -31.9), Vector3(10, 0.9, 0.12), Color(0.1, 0.25, 0.6))
	st("cyl", Vector3(59.5, 0.8, -31.9), Vector3(0.12, 1.6, 0.12), Color(0.3, 0.3, 0.33))
	st("cyl", Vector3(68.5, 0.8, -31.9), Vector3(0.12, 1.6, 0.12), Color(0.3, 0.3, 0.33))

func bush(p: Vector3, k := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(p.x) * 97.0 + absf(p.z) * 53.0)
	var green := Color(0.1 + rng.randf() * 0.08, 0.3 + rng.randf() * 0.15, 0.15)
	for i in range(rng.randi_range(2, 4)):
		var q := p + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)) * k
		var r := rng.randf_range(0.4, 0.75) * k
		st("ball", q + Vector3(0, r * 0.5, 0), Vector3(r, r * 0.8, r), green)
		st("ball", q + Vector3(0, r * 0.85, 0), Vector3(r * 0.8, r * 0.3, r * 0.8), Color(0.96, 0.97, 1.0))
	U.solid(self, p + Vector3(0, 0.4, 0), Vector3(0.9, 0.8, 0.9) * k)

func bench(p: Vector3, yaw: float) -> void:
	var f := Vector3(cos(yaw), 0, -sin(yaw))
	var b := Vector3(sin(yaw), 0, cos(yaw))
	for i in range(-1, 2):
		st("box", p + f * i * 0.5 + Vector3(0, 0.45, 0), Vector3(0.45 if abs(f.x) > 0.5 else 0.6, 0.06, 0.6 if abs(f.x) > 0.5 else 0.45), Color(0.55, 0.35, 0.18))
	st("box", p + b * -0.25 + Vector3(0, 0.8, 0), Vector3(1.6, 0.4, 0.06) if abs(f.x) > 0.5 else Vector3(0.06, 0.4, 1.6), Color(0.55, 0.35, 0.18))
	for s in [-0.7, 0.7]:
		st("box", p + f * s + Vector3(0, 0.22, 0), Vector3(0.08, 0.44, 0.45), Color(0.15, 0.15, 0.18))
	st("box", p + Vector3(0, 0.52, 0), Vector3(1.6, 0.05, 0.5) if abs(f.x) > 0.5 else Vector3(0.5, 0.05, 1.6), Color(0.96, 0.97, 1.0))
	U.solid(self, p + Vector3(0, 0.4, 0), Vector3(1.7, 0.8, 0.6) if abs(f.x) > 0.5 else Vector3(0.6, 0.8, 1.7))

func _props(rng_seed: int, area: Rect2, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	for i in range(count):
		var q := Vector3(rng.randf_range(area.position.x, area.end.x), 0, rng.randf_range(area.position.y, area.end.y))
		if not is_free(q, 3.0):
			continue
		match rng.randi() % 5:
			0, 1:
				bush(q, rng.randf_range(0.8, 1.6))
			2:
				bench(q, float(rng.randi() % 2) * PI / 2)
			3:  # урна
				st("cyl", q + Vector3(0, 0.4, 0), Vector3(0.4, 0.8, 0.4), Color(0.2, 0.3, 0.25), true)
				st("cyl", q + Vector3(0, 0.82, 0), Vector3(0.44, 0.06, 0.44), Color(0.96, 0.97, 1.0))
			_:  # камень в снегу
				var r := rng.randf_range(0.5, 1.4)
				st("ball", q + Vector3(0, r * 0.3, 0), Vector3(r, r * 0.65, r * 0.85), Color(0.45, 0.46, 0.5), true)
				st("ball", q + Vector3(0, r * 0.55, 0), Vector3(r * 0.8, r * 0.25, r * 0.65), Color(0.97, 0.98, 1.0))

func _forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2019
	var placed := 0
	for i in range(900):
		var p := Vector3(rng.randf_range(-215, 215), 0, rng.randf_range(-215, 215))
		if is_free(p, 5.0) and placed < 210:
			tree(p, 1.0)
			placed += 1

func _road(p: Vector3, along_x: bool) -> void:
	var size := Vector3(448, 0.02, 8) if along_x else Vector3(8, 0.02, 448)
	st("box", p, size, Color(0.25, 0.26, 0.3), false, false, "asphalt")
	for i in range(-37, 38):
		var offset := Vector3(i * 6.0, 0.015, 0) if along_x else Vector3(0, 0.015, i * 6.0)
		st("box", p + offset, Vector3(2.4, 0.01, 0.18) if along_x else Vector3(0.18, 0.01, 2.4), Color(1, 0.9, 0.5))

func _tower(p: Vector3, h: float, color: Color) -> void:
	var area := Rect2(p.x - 5, p.z - 5.6, 10, 11.2)
	for r in PLOTS + ROADS:
		if r.intersects(area):
			return
	towers.append(area)
	wall(p + Vector3(0, h / 2, 0), Vector3(9, h, 9), color, "brick")
	var level := 3.9
	while level < h - 2:
		for s in [-1.0, 1.0]:
			st("box", p + Vector3(0, level, s * 5.0), Vector3(3.4, 0.14, 1.0), Color(0.7, 0.7, 0.72), false, false, "plaster")
			st("box", p + Vector3(0, level + 0.9, s * 5.46), Vector3(3.4, 0.07, 0.07), Color(0.15, 0.15, 0.18))
			for k in range(9):
				st("box", p + Vector3(-1.65 + k * 0.41, level + 0.48, s * 5.46), Vector3(0.04, 0.82, 0.04), Color(0.15, 0.15, 0.18))
		level += 5.2
	st("box", p + Vector3(0, h + 0.2, 0), Vector3(9.5, 0.4, 9.5), Color.WHITE)
	var y := 2.0
	while y < h - 1:
		for k in [-2.8, 0.0, 2.8]:
			for s in [-4.52, 4.52]:
				st("box", p + Vector3(k, y, s), Vector3(1.4, 1.2, 0.04), Color.WHITE, false, true)
		y += 2.6

func _lamp(p: Vector3) -> void:
	st("cyl", p + Vector3(0, 1.8, 0), Vector3(0.14, 3.6, 0.14), Color(0.2, 0.22, 0.28), true)
	st("ball", p + Vector3(0, 3.7, 0), Vector3.ONE * 0.42, Color.WHITE, false, true)

# заснеженные деревья: у каждого свой тип, высота и расположение веток (по координатам)
func tree(p: Vector3, k: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(p.x) * 131.0 + absf(p.z) * 71.0) + 5
	var kind := rng.randi() % 4
	var s := k * rng.randf_range(0.8, 1.5)
	var bark := Color(0.28, 0.19, 0.12)
	var snow := Color(0.97, 0.98, 1.0)
	U.solid(self, p + Vector3(0, 1.0 * s, 0), Vector3(0.7, 2.0, 0.7) * s)
	if kind == 2:
		_bare_tree(p, s, rng, bark, snow)
		return
	var trunk_h := (rng.randf_range(0.7, 1.4) if kind == 1 else rng.randf_range(0.3, 0.7)) * s
	st("cyl", p + Vector3(0, (trunk_h + 1.5 * s) / 2, 0), Vector3(0.24, trunk_h + 1.5 * s, 0.24) * (1.0 if kind != 1 else 1.2), bark)
	var tiers := rng.randi_range(4, 7)
	var base_w := rng.randf_range(1.3, 2.2) * s
	var tier_h := rng.randf_range(0.8, 1.1) * s
	var green := Color(0.04 + rng.randf() * 0.05, 0.26 + rng.randf() * 0.14, 0.14 + rng.randf() * 0.08)
	for i in range(tiers):
		var w := base_w * (1.0 - i / float(tiers + 1))
		var y := trunk_h + i * tier_h * 0.55
		var off := Vector3(rng.randf_range(-0.07, 0.07), 0, rng.randf_range(-0.07, 0.07)) * s
		st("cone", p + off + Vector3(0, y + tier_h * 0.5, 0), Vector3(w, tier_h, w), green.lightened(i * 0.01))
		# снег лежит шапкой на ярусе и свисает по краям
		st("cone", p + off + Vector3(0, y + tier_h * 0.58, 0), Vector3(w * 0.72, tier_h * 0.62, w * 0.72), snow)
		for n in range(rng.randi_range(3, 6)):
			var ang := rng.randf() * TAU
			st("ball", p + off + Vector3(cos(ang) * w * 0.42, y + tier_h * 0.22, sin(ang) * w * 0.42), Vector3(0.32, 0.14, 0.32) * s, snow)
	st("cone", p + Vector3(0, trunk_h + tiers * tier_h * 0.55 + 0.1 * s, 0), Vector3(0.45, 0.8, 0.45) * s, snow)

# голое лиственное дерево: ствол и ветки под углами с снегом сверху
func _bare_tree(p: Vector3, s: float, rng: RandomNumberGenerator, bark: Color, snow: Color) -> void:
	var h := rng.randf_range(1.6, 2.6) * s
	st_along("cyl", p, Vector3(rng.randf_range(-0.05, 0.05), 1, rng.randf_range(-0.05, 0.05)), h, 0.3 * s, bark)
	for i in range(rng.randi_range(4, 7)):
		var from := p + Vector3(0, h * rng.randf_range(0.35, 0.95), 0)
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.5, 1.1), rng.randf_range(-1, 1)).normalized()
		_branch(from, dir, rng.randf_range(0.8, 1.5) * s, 0.14 * s, 2, rng, bark, snow)
	st_along("cyl", p + Vector3(0, h - 0.1, 0), Vector3(0, 1, 0), 0.5 * s, 0.1 * s, bark)

func _branch(from: Vector3, dir: Vector3, length: float, thick: float, depth: int, rng: RandomNumberGenerator, bark: Color, snow: Color) -> void:
	st_along("cyl", from, dir, length, thick, bark)
	# снег лежит на верхней стороне ветки
	st_along("cyl", from + Vector3(0, thick * 0.55, 0) + dir * length * 0.1, dir, length * 0.8, thick * 1.05, snow)
	var tip := from + dir * length
	if depth > 0:
		for j in range(2):
			var nd := (dir + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.1, 0.7), rng.randf_range(-0.9, 0.9))).normalized()
			_branch(from + dir * length * rng.randf_range(0.5, 1.0), nd, length * 0.6, thick * 0.65, depth - 1, rng, bark, snow)

func _room(p: Vector3, s: Vector3, color: Color, floor_color: Color, facing := 1.0, back_door := false, roof := true) -> void:
	var w := s.x / 2
	var d := s.z / 2 * facing
	st("box", p + Vector3(0, 0.015, 0), Vector3(s.x, 0.02, s.z), floor_color, false, false, "tile")
	wall(p + Vector3(-w, s.y / 2, 0), Vector3(0.25, s.y, s.z), color)
	wall(p + Vector3(w, s.y / 2, 0), Vector3(0.25, s.y, s.z), color)
	if back_door:
		_door_side(p, s, color, -d, -facing, false)
	else:
		wall(p + Vector3(0, s.y / 2, -d), Vector3(s.x, s.y, 0.25), color)
	_door_side(p, s, color, d, facing, true)
	if roof:
		wall(p + Vector3(0, s.y + 0.1, 0), Vector3(s.x + 0.3, 0.2, s.z + 0.3), color.darkened(0.3))
		st("box", p + Vector3(0, s.y + 0.26, 0), Vector3(s.x + 0.4, 0.12, s.z + 0.4), Color.WHITE)
		for i in [-0.25, 0.25]:
			st("box", p + Vector3(s.x * i, s.y - 0.06, 0), Vector3(0.4, 0.08, s.z * 0.6), Color.WHITE, false, true)
	indoor.append(AABB(p - Vector3(w, 0, s.z / 2), s + Vector3(0, 0.3, 0)))
	var n := maxi(ceili(s.x / 12.0), 1)
	for k in range(n):
		add_lamp("", p + Vector3(-w + (k + 0.5) * s.x / n, s.y - 0.1, 0), Vector3(1.4, 0.05, 1.4), maxf(s.z, s.x / n) * 0.8, 0.9)
	# окна со стеклом и рамами на боковых стенах
	for side in [-1.0, 1.0]:
		var cnt := maxi(int(s.z / 5.0), 1)
		for k in range(cnt):
			var z := -s.z / 2 + (k + 0.5) * s.z / cnt
			var wy := minf(s.y * 0.55, 2.2)
			var wh := minf(s.y * 0.4, 1.6)
			st("box", p + Vector3(side * (w + 0.12), wy, z), Vector3(0.05, wh + 0.14, 2.5), Color(0.9, 0.9, 0.92))
			st("box", p + Vector3(side * (w + 0.15), wy, z), Vector3(0.04, wh, 2.3), GLASS)

const GLASS := Color(0.5, 0.74, 0.92)

# стена с раздвижной дверью; z — смещение стены, face — куда она смотрит наружу
func _door_side(p: Vector3, s: Vector3, color: Color, z: float, face: float, windows: bool) -> void:
	var w := s.x / 2
	var gap := 1.5
	for side in [-1.0, 1.0]:
		wall(p + Vector3(side * (w + gap) / 2, s.y / 2, z), Vector3(w - gap, s.y, 0.25), color)
		if windows:
			st("box", p + Vector3(side * (w + gap) / 2, 1.5, z + 0.14 * face), Vector3((w - gap) * 0.7, 1.5, 0.04), GLASS)
	wall(p + Vector3(0, (s.y + 2.5) / 2, z), Vector3(gap * 2, s.y - 2.5, 0.25), color)
	var leaves := []
	for side in [-1.0, 1.0]:
		var leaf := U.solid(self, p + Vector3(side * gap / 2, 1.25, z), Vector3(gap, 2.5, 0.08))
		U.part(leaf, "box", Vector3.ZERO, Vector3(gap - 0.04, 2.46, 0.06), Color(0.6, 0.85, 1, 0.35))
		leaves.append({"node": leaf, "home": leaf.position.x, "side": side})
	doors.append({"center": p + Vector3(0, 1, z), "leaves": leaves, "open": 0.0})

func _shop(p: Vector3, s: Vector3, color: Color, title: String) -> void:
	var f := 1.0 if p.z > 14 else -1.0
	_room(p, s, color, Color(0.75, 0.68, 0.58), f)
	U.text(self, title, p + Vector3(0, s.y - 0.6, (s.z / 2 + 0.2) * f), 0.6, Color.WHITE, 0.0 if f > 0 else 180.0)
	wall(p + Vector3(-s.x * 0.28, 0.5, -s.z * 0.15 * f), Vector3(2.4, 1, 0.8), Color(0.45, 0.28, 0.15))
	add_desk(title, p + Vector3(-s.x * 0.28, 0, -s.z * 0.15 * f), Vector3(0, 0, f), 1.0, 0.8)
	var cols := [Color(0.95, 0.2, 0.25), Color(0.2, 0.7, 0.95), Color(1, 0.8, 0.2), Color(0.4, 0.85, 0.35)]
	for row in range(3):
		var y := 0.8 + row * 0.7
		st("box", p + Vector3(0, y, (-s.z / 2 + 0.4) * f), Vector3(s.x - 1, 0.08, 0.5), Color(0.4, 0.26, 0.14))
		for i in range(14):
			st("box", p + Vector3(-s.x / 2 + 0.9 + i * 0.62, y + 0.22, (-s.z / 2 + 0.4) * f), Vector3(0.3, 0.35, 0.2), cols[(i + row) % 4])

# магазин электроники: телефоны, VR и электросамокаты
func _electro(p: Vector3) -> void:
	_shop(p, Vector3(18, 5, 14), Color(0.15, 0.2, 0.35), "Электроника")
	for k in [[-4.0, "el_phones"], [0.0, "el_vr"], [4.0, "el_scooter"]]:
		add_desk(k[1], p + Vector3(k[0], 0, -1.5), Vector3(0, 0, -1), 0.0, 0.0, false)
	add_desk("Электроника", desks["Электроника"]["pos"], desks["Электроника"]["d"], 1.0, 0.8)
	for x in [-5.0, 0.0, 5.0]:
		wall(p + Vector3(x, 0.4, -4.2), Vector3(2.0, 0.8, 0.9), Color(0.25, 0.28, 0.35))
	Models.scooter(self, Color(0.95, 0.4, 0.1)).position = p + Vector3(5, 0, -4.2) + Vector3(-0.8, 0.8, 0)
	Models.scooter(self, Color(0.15, 0.7, 0.9)).position = p + Vector3(5, 0, -4.2) + Vector3(0.8, 0.8, 0)
	U.text(self, "NINTENDO SWITCH", p + Vector3(-4, 3.4, 6.6), 0.4, Color(1, 0.35, 0.3), 180)
	U.text(self, "NINTENDO SWITCH", p + Vector3(-4, 2.0, -1.5), 0.25, Color(1, 0.35, 0.3), 180)
	U.text(self, "VR шлемы", p + Vector3(0, 3.4, 6.6), 0.4, Color.WHITE, 180)
	U.text(self, "Электросамокаты\nтриггер при езде = wheelie", p + Vector3(5, 3.4, 6.6), 0.3, Color.WHITE, 180)

# автосалон: машины на витрине
func _showroom(p: Vector3) -> void:
	var list := [["car_black", -8.0, "Внедорожник 8000 ₽"], ["car_gold", -3.6, "Спорткар 6000 ₽"], ["car_blue", 0.8, "Синяя 3500 ₽"], ["car_red", 5.2, "Красная 2000 ₽"]]
	for e in list:
		var at: Vector3 = p + Vector3(e[1], 0, -3.6)
		st("cyl", at + Vector3(0, 0.07, 0), Vector3(4.6, 0.14, 4.6), Color(0.85, 0.85, 0.9))
		st("cyl", at + Vector3(0, 0.15, 0), Vector3(4.2, 0.03, 4.2), Color(0.15, 0.17, 0.25), false, true)
		var car := U.node(self, at + Vector3(0, 0.14, 0))
		Models.owned(e[0], car)
		U.solid(self, at + Vector3(0, 0.9, 0), Vector3(1.9, 1.5, 4.0))
		U.text(car, e[2], Vector3(0, 2.0, 0), 0.2).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	U.text(self, "ВЫСТАВОЧНЫЙ ЗАЛ", p + Vector3(0, 4.2, 7.7), 0.6, Color.WHITE, 180)

func _mcdonalds(p: Vector3) -> void:
	var red := Color(0.72, 0.08, 0.08)
	_room(p, Vector3(16, 4.6, 14), red, Color(0.55, 0.35, 0.25))
	U.text(self, "McDonald's", p + Vector3(0, 3.7, 7.2), 1.1, Color(1, 0.8, 0.05))
	wall(p + Vector3(0, 0.55, -4), Vector3(9, 1.1, 1), Color(0.85, 0.82, 0.76))
	# МакАвто: полоса и окно выдачи у восточной стены
	st("box", p + Vector3(12, 0.02, 0), Vector3(7, 0.03, 36), Color(0.22, 0.23, 0.27), false, false, "asphalt")
	for k in range(-5, 6):
		st("box", p + Vector3(12, 0.04, k * 3.2), Vector3(0.12, 0.01, 1.6), Color(1, 0.9, 0.4))
	wall(p + Vector3(8.45, 0.55, 1), Vector3(0.7, 1.1, 2.4), Color(0.85, 0.82, 0.76))
	wall(p + Vector3(8.4, 3.2, 1), Vector3(1.5, 0.15, 3.0), red)
	st("box", p + Vector3(8.06, 1.9, 1), Vector3(0.05, 1.3, 2.0), GLASS)
	U.text(self, "МакАвто", p + Vector3(8.6, 3.7, 1), 0.7, Color(1, 0.8, 0.05), 90)
	add_desk("mcd_auto", p + Vector3(8.5, 0, 1), Vector3(1, 0, 0), 1.1, 0.7, false)
	add_desk("mcd", p + Vector3(-1.5, 0, -4), Vector3(0, 0, 1), 1.1, 1.0)
	add_desk("mcd2", p + Vector3(1.5, 0, -4), Vector3(0, 0, 1), 1.1, 1.0, true)
	for x in [-3.0, 0.0, 3.0]:
		st("box", p + Vector3(x, 2.7, -6.8), Vector3(2.4, 1.3, 0.08), Color(0.08, 0.08, 0.1))
		U.text(self, ["Бургеры", "Картошка фри", "Коктейли"][int(x / 3) + 1], p + Vector3(x, 2.7, -6.7), 0.26)
		st("box", p + Vector3(x, 1.18, -4), Vector3(0.4, 0.12, 0.3), Color(0.85, 0.55, 0.2))
	for x in [-5.0, 5.0]:
		for z in [0.0, 3.5]:
			st("cyl", p + Vector3(x, 0.4, z), Vector3(0.15, 0.8, 0.15), Color(0.3, 0.3, 0.32))
			wall(p + Vector3(x, 0.82, z), Vector3(1.3, 0.1, 1.3), Color(0.93, 0.88, 0.75))
			st("box", p + Vector3(x - 0.2, 0.94, z), Vector3(0.18, 0.14, 0.14), red)
			for k in range(4):
				st("box", p + Vector3(x - 0.26 + k * 0.04, 1.08, z), Vector3(0.025, 0.16, 0.025), Color(1, 0.82, 0.2))
			for dx in [-1.05, 1.05]:
				wall(p + Vector3(x + dx, 0.25, z), Vector3(0.5, 0.5, 0.5), Color(0.95, 0.7, 0.1))

func _ikea(p: Vector3) -> void:
	_room(p, Vector3(26, 7, 22), Color(0.03, 0.22, 0.6), Color(0.72, 0.72, 0.7))
	U.text(self, "IKEA", p + Vector3(0, 5.2, 11.2), 2.6, Color(1, 0.85, 0.05))
	for x in [-9.0, 9.0]:
		for z in [-6.0, 0.0, 6.0]:
			# выставочные уголки
			var c := Color(0.35, 0.55, 0.5) if z == 0.0 else Color(0.7, 0.45, 0.35)
			wall(p + Vector3(x, 0.3, z), Vector3(2.6, 0.6, 1.1), c)
			wall(p + Vector3(x, 0.8, z - 0.45), Vector3(2.6, 0.6, 0.25), c)
			wall(p + Vector3(x, 0.4, z + 1.7), Vector3(1.4, 0.1, 0.8), Color(0.8, 0.64, 0.42))
			st("cyl", p + Vector3(x + 1.8, 0.8, z), Vector3(0.07, 1.6, 0.07), Color(0.2, 0.2, 0.2))
			st("cone", p + Vector3(x + 1.8, 1.7, z), Vector3(0.6, 0.4, 0.6), Color.WHITE, false, true)
	wall(p + Vector3(0, 0.45, -5), Vector3(7, 0.9, 1.4), Color(0.9, 0.9, 0.92))
	add_desk("ikea", p + Vector3(0, 0, -5), Vector3(0, 0, 1), 0.9, 1.4)
	add_desk("ikea_f1", p + Vector3(-4.6, 0, 5), Vector3(0, 0, 1), 0.0, 0.0, false)
	add_desk("ikea_f3", p + Vector3(0, 0, 5), Vector3(0, 0, 1), 0.0, 0.0, false)
	add_desk("ikea_f2", p + Vector3(4.6, 0, 5), Vector3(0, 0, 1), 0.0, 0.0, false)
	add_desk("ikea_switch", p + Vector3(-5, 0, -1), Vector3(0, 0, 1), 0.0, 0.0, false)
	U.text(self, "NINTENDO SWITCH\nкупить здесь", p + Vector3(-5, 2.3, -1), 0.3, Color(1, 0.35, 0.3))
	U.text(self, "Meta Quest 2  и  Meta Quest 3\nВозьми (grip) и поднеси к лицу", p + Vector3(0, 2.6, -5.4), 0.35)

func _mall(p: Vector3) -> void:
	_room(p, Vector3(44, 5, 30), Color(0.82, 0.8, 0.76), Color(0.85, 0.82, 0.78), -1.0, false, false)
	var titles := [["Фудкорт", Vector3(-11, 0, 7), Color(0.8, 0.25, 0.15)], ["Телефоны", Vector3(-3, 0, 9), Color(0.15, 0.4, 0.75)],
		["Гаджеты VR", Vector3(5, 0, 9), Color(0.4, 0.2, 0.65)], ["Игрушки", Vector3(11, 0, 6), Color(0.1, 0.6, 0.35)]]
	var n := 0
	for t in titles:
		var q: Vector3 = p + t[1]
		add_desk("mall%d" % n, q, Vector3(0, 0, -1), 0.9, 1.1)
		n += 1
		wall(q + Vector3(0, 0.45, 0), Vector3(4, 0.9, 1.1), t[2], "wood")
		U.text(self, t[0], q + Vector3(0, 2.7, 0.5), 0.5, Color.WHITE, 180)
	for x in [-11.0, -7.0]:
		for z in [-5.0, -1.0, 2.5]:
			_table(p + Vector3(x, 0, z))
	tree(p + Vector3(-19, 0, -12), 1.8)

func _table(p: Vector3) -> void:
	wall(p + Vector3(0, 0.55, 0), Vector3(1.1, 0.07, 1.1), Color(0.93, 0.93, 0.95))
	st("cyl", p + Vector3(0, 0.27, 0), Vector3(0.12, 0.54, 0.12), Color(0.3, 0.3, 0.33))
	for x in [-0.95, 0.95]:
		wall(p + Vector3(x, 0.17, 0), Vector3(0.5, 0.34, 0.5), Color(0.9, 0.35, 0.2))
		st("box", p + Vector3(x * 1.23, 0.6, 0), Vector3(0.07, 0.55, 0.5), Color(0.9, 0.35, 0.2))

# Новый дом: открывается после покупки (дверной проём закрыт щитом)
var house_lock: StaticBody3D

func _house(p: Vector3) -> void:
	_room(p, Vector3(14, 4, 12), Color(0.85, 0.72, 0.55), Color(0.65, 0.45, 0.28))
	U.text(self, "Новый дом", p + Vector3(0, 3.3, 6.2), 0.6)
	add_lamp("house", p + Vector3(0, 3.8, 0), Vector3(1.2, 0.06, 1.2), 10.0, 0.9)
	switch_spots.append(["house", p + Vector3(-2.4, 1.3, 5.8), 0.0])
	house_lock = U.solid(self, p + Vector3(0, 1.3, 6.2), Vector3(3.1, 2.6, 0.2))
	U.part(house_lock, "box", Vector3.ZERO, Vector3(3.1, 2.6, 0.2), Color(0.45, 0.25, 0.12))
	U.text(house_lock, "Закрыто\nКупить: Агентство жилья", Vector3(0, 0, 0.12), 0.2)
	wall(p + Vector3(-4, 0.35, -3.5), Vector3(3, 0.7, 2.4), Color(0.25, 0.45, 0.75))
	wall(p + Vector3(4, 0.4, -4), Vector3(3, 0.8, 1.2), Color(0.5, 0.3, 0.15), "wood")
	tree(p + Vector3(4.5, 0, 2), 1.2)

# ---------- квартира ----------
func _home() -> void:
	var c := Color(0.93, 0.8, 0.64)
	st("box", Vector3(0, 0.02, 1), Vector3(10, 0.02, 10), Color(0.62, 0.42, 0.25), false, false, "wood")
	for i in range(10):
		st("box", Vector3(-4.5 + i, 0.033, 1), Vector3(0.03, 0.005, 10), Color(0.4, 0.25, 0.14))
	wall(Vector3(-5, 1.6, 1), Vector3(0.2, 3.2, 10), c)
	wall(Vector3(5, 1.6, 1), Vector3(0.2, 3.2, 10), c)
	wall(Vector3(0, 1.6, 6), Vector3(10, 3.2, 0.2), c)
	wall(Vector3(-3, 1.6, -4), Vector3(4, 3.2, 0.2), c)
	wall(Vector3(3, 1.6, -4), Vector3(4, 3.2, 0.2), c)
	wall(Vector3(0, 2.85, -4), Vector3(2, 0.7, 0.2), c)
	wall(Vector3(0, 3.3, 1), Vector3(10.4, 0.2, 10.4), Color(0.85, 0.85, 0.88))
	st("box", Vector3(0, 3.46, 1), Vector3(10.6, 0.12, 10.6), Color.WHITE)
	indoor.append(AABB(Vector3(-5.1, 0, -4.1), Vector3(10.2, 3.6, 10.2)))
	for lx in [-2.0, 2.0]:
		add_lamp("home", Vector3(lx, 3.2, 1), Vector3(0.9, 0.06, 0.9), 9.0, 0.9)
	switch_spots.append(["home", Vector3(1.6, 1.3, -3.8), 0.0])
	wall(Vector3(-2.5, 0.4, 1), Vector3(0.9, 0.08, 1.4), Color(0.45, 0.28, 0.14))
	for x in [-3.0, 3.0]:
		st("box", Vector3(x, 1.7, 5.88), Vector3(1.6, 1.2, 0.04), Color.WHITE, false, true)
		st("box", Vector3(x, 1.7, 5.85), Vector3(0.06, 1.2, 0.02), Color(0.4, 0.26, 0.14))
	U.text(self, "УПРАВЛЕНИЕ\n\nGrip — взять вещь; за спиной — убрать в рюкзак\nТриггер — использовать (открыть коробку, выстрелить)\nB (правая рука) — РАЦИЯ: держи и говори\nКнопки на телефоне нажимай другой рукой\nМашины: руль — стик, выйти — grip", Vector3(-4.85, 1.9, 1), 0.1, Color.WHITE, 90)
	U.text(self, "НАЧАЛО РАБОТЫ\n\n1. Достань телефон из рюкзака (рука за спину + grip)\n2. Приложение «Заказы» → «Принять»\n3. Магазин «Доставка» слева на улице: забери коробку\n4. Отнеси к двери квартиры или дома\n5. На деньги купи еду, VR, мебель, машину, дом", Vector3(4.85, 1.9, 1), 0.1, Color.WHITE, -90)

# ---------- обезьяны ----------
func _npcs() -> void:
	var colors := [Color(0.75, 0.2, 0.18), Color(0.15, 0.35, 0.85), Color(0.2, 0.65, 0.3), Color(0.95, 0.75, 0.15),
		Color(0.6, 0.25, 0.75), Color(0.95, 0.45, 0.1), Color(0.9, 0.9, 0.92), Color(0.95, 0.45, 0.65)]
	var routes := [[-34.0, 34.0, -7.0, -4.8], [-34.0, 34.0, 25.0, 27.0], [-12.0, 12.0, 8.0, 15.0], [-22.0, -14.0, -22.0, -19.0], [12.0, 24.0, -25.0, -21.0], [-70.0, -48.0, 14.0, 15.0], [48.0, 70.0, 14.0, 15.0], [-90.0, 90.0, -46.0, -44.0], [-90.0, 90.0, 44.0, 46.0], [-36.0, -34.0, -40.0, 20.0]]
	routes += extra_routes
	for i in range(22 + extra_routes.size() * 2):
		var r: Array = routes[i % routes.size()]
		var pts := [Vector3(r[0], 1.05, r[2]), Vector3(r[1], 1.05, r[2]), Vector3(r[1], 1.05, r[3]), Vector3(r[0], 1.05, r[3])]
		# внутри магазинов ходят по прямой перед прилавком
		var g := U.gorilla(self, colors[i % colors.size()], false, true)
		if i % 3 == 0:
			# рабочие в жилетах и касках
			U.capsule(g["root"], Vector3(0, -0.42, 0.08), 0.165, 0.42, Color(1.0, 0.55, 0.0))
			U.part(g["head"], "ball", Vector3(0, 0.16, 0), Vector3(0.34, 0.2, 0.34), Color(1.0, 0.85, 0.1))
		g["points"] = pts
		g["target"] = (i + 1) % 4
		g["phase"] = i * 1.7
		g["root"].position = pts[i % 4]
		npcs.append(g)
		talkers.append({"g": g, "role": "worker" if i % 3 == 0 else "passerby"})

func _path_at(pts: Array, dist: float) -> Array:
	var length := 0.0
	for k in range(pts.size()):
		length += pts[k].distance_to(pts[(k + 1) % pts.size()])
	var d := fposmod(dist, length)
	for k in range(pts.size()):
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % pts.size()]
		var seg := a.distance_to(b)
		if d <= seg:
			return [a.lerp(b, d / maxf(seg, 0.001)), (b - a).normalized()]
		d -= seg
	return [pts[0], Vector3.FORWARD]

func _update_npcs(delta: float) -> void:
	var me := player.camera.global_position
	var t := now()
	for g in npcs:
		var root: Node3D = g["root"]
		if not g.get("talking", false) and root.position.distance_squared_to(me) > 4900.0:
			# далёкие прохожие обновляются раз в четыре кадра
			g["tick"] = g.get("tick", 0) + 1
			if g["tick"] % 4 != 0:
				continue
		if g.get("talking", false):
			var face := me - root.position
			root.rotation.y = atan2(-face.x, -face.z)
			for limb in g["legs"] + g["arms"]:
				limb.rotation = Vector3.ZERO
			continue
		var step := _path_at(g["points"], t * 1.1 + g["phase"] * 9.0)
		var dir: Vector3 = step[1]
		root.position = step[0]
		var to_me := me - root.position
		to_me.y = 0
		var near := to_me.length() < 3.5 and wave_time > 0.0
		root.visible = to_me.length() < 150.0
		if near:
			dir = to_me.normalized()
		root.rotation.y = lerp_angle(root.rotation.y, atan2(-dir.x, -dir.z), minf(delta * 6, 1))
		var s := sin(t * 6 + g["phase"])
		root.position.y = 1.05 + (0.0 if near else absf(s) * 0.04)
		g["legs"][0].rotation.x = 0.0 if near else s * 0.6
		g["legs"][1].rotation.x = 0.0 if near else -s * 0.6
		g["arms"][0].rotation.x = 0.0 if near else s * 0.7
		g["arms"][1].rotation.x = 0.0 if near else -s * 0.7
		g["arms"][1].rotation.z = 2.4 + sin(clock * 9) * 0.35 if near else 0.0
		g["head"].rotation.z = sin(clock * 2 + g["phase"]) * 0.08

func _sellers() -> void:
	var i := 0
	for key in desks:
		var dk: Dictionary = desks[key]
		if not dk["seller"]:
			continue
		var d: Vector3 = dk["d"]
		var g := U.gorilla(self, Color.from_hsv(i * 0.11, 0.55, 0.65))
		g["root"].position = dk["pos"] + Vector3(0, dk["top"] + 0.45, 0)
		g["root"].rotation.y = atan2(-d.x, -d.z)
		U.part(g["root"], "box", Vector3(0, -0.48, -0.08), Vector3(0.24, 0.3, 0.02), Color(0.1, 0.5, 0.25))
		U.text(g["root"], "Продавец: привет!", Vector3(0, 0.34, 0), 0.09, Color.WHITE, 180)
		sellers.append(g)
		talkers.append({"g": g, "role": "cook" if key == "school_buffet" else "seller"})
		i += 1

# ---------- машины ----------
func _cars() -> void:
	var colors := [Color(0.85, 0.15, 0.15), Color(0.15, 0.4, 0.8), Color(0.95, 0.75, 0.1), Color(0.9, 0.9, 0.92), Color(0.2, 0.2, 0.24)]
	var lanes := [[Vector3(0, 0, -10), Vector3(1, 0, 0)], [Vector3(0, 0, -14), Vector3(-1, 0, 0)],
		[Vector3(0, 0, 34), Vector3(1, 0, 0)], [Vector3(0, 0, 30), Vector3(-1, 0, 0)],
		[Vector3(-40, 0, 0), Vector3(0, 0, -1)], [Vector3(40, 0, 0), Vector3(0, 0, 1)]]
	for i in range(12 + extra_lanes.size() * 3):
		var lane: Array = lanes[i % 6] if i < 12 else extra_lanes[(i - 12) % extra_lanes.size()]
		var dir: Vector3 = lane[1]
		var car := U.node(self, lane[0])
		car.rotation.y = atan2(-dir.x, -dir.z)
		var model := Models.car_variant(car, colors[i % 5], i % 3)
		var wheels: Array = model["wheels"]
		cars.append({"node": car, "dir": dir, "speed": 6.0, "wheels": wheels, "origin": lane[0], "len": lane[2] if lane.size() > 2 else 430.0, "start": i * 37.0})

func _update_cars(delta: float) -> void:
	var t := now()
	var me := player.camera.global_position
	for c in cars:
		var car: Node3D = c["node"]
		var dir: Vector3 = c["dir"]
		var len: float = c["len"]
		var along := fposmod(c["start"] + c["speed"] * t, len) - len / 2.0
		car.position = c["origin"] + dir * along
		if car.position.distance_squared_to(me) > 10000.0:
			continue  # издалека колёса не крутим
		for w in c["wheels"]:
			w.rotate_x(-c["speed"] * delta / 0.33)

func _update_doors(delta: float) -> void:
	var me := player.camera.global_position
	for d in doors:
		var dist := me.distance_to(d["center"])
		if dist > 40.0 and d["open"] <= 0.0:
			continue  # далеко и закрыта: ничего не делаем
		var near: bool = dist < 3.5
		if dist < 40.0 and not near:
			for g in npcs:
				if g["root"].position.distance_squared_to(d["center"]) < 4.0:
					near = true
					break
		d["open"] = move_toward(d["open"], 1.0 if near else 0.0, delta * 2.0)
		var slide: float = d.get("slide", 1.45)
		for leaf in d["leaves"]:
			leaf["node"].position.x = leaf["home"] + leaf["side"] * slide * smoothstep(0.0, 1.0, d["open"])

# ---------- снег ----------
func _snow() -> void:
	snow = MultiMesh.new()
	snow.transform_format = MultiMesh.TRANSFORM_3D
	var s := SphereMesh.new()
	s.radius = 0.018
	s.height = 0.036
	s.radial_segments = 4
	s.rings = 2
	s.material = U.mat(Color.WHITE, true)
	snow.mesh = s
	snow.instance_count = SNOW
	for i in range(SNOW):
		flakes.append(Vector3(randf_range(-14, 14), randf_range(0, 10), randf_range(-14, 14)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = snow
	mi.custom_aabb = AABB(Vector3(-150, -5, -150), Vector3(300, 50, 300))
	add_child(mi)

var snow_frame := 0
var snow_dt := 0.0
var snow_look := 0.0
var snow_near: Array = []

func _update_snow(delta: float) -> void:
	snow_frame += 1
	snow_dt += delta
	if snow_frame % 2 != 0:
		return  # снег обновляется через кадр
	delta = snow_dt
	snow_dt = 0.0
	var center := player.camera.global_position
	snow_look -= delta
	if snow_look <= 0.0:
		snow_look = 0.5
		snow_near = indoor.filter(func(b: AABB): return b.grow(16.0).has_point(center))
	for i in range(SNOW):
		var f: Vector3 = flakes[i]
		f.y -= (0.55 + (i % 5) * 0.1) * delta
		if f.y < 0:
			f.y += 10
		flakes[i] = f
		var p := Vector3(center.x + f.x + sin(clock + i) * 0.25, f.y, center.z + f.z)
		for box in snow_near:
			if box.has_point(p):
				p.y = -50
				break
		snow.set_instance_transform(i, Transform3D(Basis(), p))

# игрок машет: рука у головы или выше и быстро двигается вбок
func _detect_wave(delta: float) -> void:
	wave_time = maxf(wave_time - delta, 0.0)
	var head := player.camera.global_position
	for i in range(2):
		var p: Vector3 = player.hands[i]["grip"].global_position - head
		var speed: float = Vector2(p.x - last_hands[i].x, p.z - last_hands[i].z).length() / maxf(delta, 0.001)
		if p.y > -0.12 and speed > 0.5 and speed < 8.0:
			wave_time = 2.0
		last_hands[i] = p

func _process(delta: float) -> void:
	clock += delta
	_detect_wave(delta)
	for g in sellers:
		var distance: float = player.camera.global_position.distance_to(g["root"].position)
		g["root"].visible = distance < 100.0
		var close := distance < 5.0 and wave_time > 0.0
		g["arms"][1].rotation.z = 2.4 + sin(clock * 8) * 0.35 if close else 0.0
	_day(delta)
	_update_npcs(delta)
	_update_cars(delta)
	_update_doors(delta)
	_update_snow(delta)
