extends RefCounted
# Один телефон: свой экран, приложения и камера. В игре их два.
const U = preload("res://u.gd")

var items: Node3D
var body: Node3D
var page: Node3D
var app := "menu"
var view: SubViewport
var cam: Camera3D
var selfie := false
var photo: Texture2D
var video_bits: Array = []
var bank_to := 0
var bank_note := ""

func setup(owner_items: Node3D, pos: Vector3, color: Color) -> void:
	items = owner_items
	body = U.node(items, pos)
	U.part(body, "box", Vector3(0, 0, -0.012), Vector3(0.22, 0.4, 0.018), color)
	page = U.node(body)
	view = SubViewport.new()
	view.size = Vector2i(256, 320)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	items.add_child(view)
	cam = Camera3D.new()
	cam.far = 120.0
	view.add_child(cam)
	show_app("menu")

func set_color(color: Color) -> void:
	body.get_child(0).material_override = U.mat(color)

func _screen(tex: Texture2D) -> void:
	var q := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.19, 0.2375)
	q.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	q.material_override = m
	q.position = Vector3(0, 0.025, 0.003)
	page.add_child(q)

func _key(pos: Vector3, size: Vector2, color: Color, label: String, action: Callable) -> void:
	items.button(page, pos, Vector3(size.x, size.y, 0.008), color, label, action)

func show_app(name: String) -> void:
	app = name
	items.buttons = items.buttons.filter(func(b): return is_instance_valid(b["node"]) and b["node"].get_parent() != page)
	for c in page.get_children():
		page.remove_child(c)
		c.queue_free()
	video_bits.clear()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if app == "camera" else SubViewport.UPDATE_DISABLED
	U.part(page, "box", Vector3(0, 0, -0.002), Vector3(0.2, 0.37, 0.002), Color(0.12, 0.16, 0.3), true)
	if app == "menu":
		U.text(page, "2019 • " + items.world.DAY_SHORT[items.world.weekday()], Vector3(0, 0.14, 0.004), 0.032)
		var apps := [["Камера", "camera"], ["Фото", "photos"], ["Игра", "game"], ["Видео", "video"]]
		for i in range(4):
			_key(Vector3(-0.047 + (i % 2) * 0.094, 0.06 - (i / 2) * 0.09, 0.004), Vector2(0.082, 0.072), Color.from_hsv(i * 0.23, 0.65, 0.75), apps[i][0], show_app.bind(apps[i][1]))
		_key(Vector3(-0.047, -0.168, 0.004), Vector2(0.082, 0.032), Color(0.1, 0.55, 0.3), "Банк", show_app.bind("bank"))
		_key(Vector3(0.047, -0.168, 0.004), Vector2(0.082, 0.032), Color(0.3, 0.35, 0.6), "Неделя", show_app.bind("week"))
		_key(Vector3(-0.047, -0.12, 0.004), Vector2(0.082, 0.05), Color(0.9, 0.55, 0.05), "Заказы", show_app.bind("orders"))
		_key(Vector3(0.047, -0.12, 0.004), Vector2(0.082, 0.05), Color(0.6, 0.3, 0.8), "Стиль", show_app.bind("style"))
		return
	_key(Vector3(-0.055, -0.16, 0.004), Vector2(0.075, 0.035), Color(0.35, 0.35, 0.4), "Назад", show_app.bind("menu"))
	if app == "orders":
		U.text(page, items.job_text() + ("\n\n" + items.world.jobs.status() if items.world.jobs and items.world.jobs.status() != "" else ""), Vector3(0, 0.05, 0.006), 0.017)
		if items.job.is_empty():
			_key(Vector3(0.04, -0.065, 0.004), Vector2(0.1, 0.05), Color(0.15, 0.6, 0.25), "Принять", accept_order)
	elif app == "bank":
		_bank()
	elif app == "week":
		var today: int = items.world.weekday()
		for i in range(7):
			var line: String = "%s: %s" % [items.world.DAY_SHORT[i], "выходной: работа и школа по желанию" if i >= 5 else "школа или работа"]
			var color := Color(1, 0.9, 0.3) if i == today else (Color(1, 0.6, 0.55) if i >= 5 else Color.WHITE)
			U.text(page, ("▶ " if i == today else "") + line, Vector3(0, 0.145 - i * 0.04, 0.006), 0.017, color)
	elif app == "camera":
		_screen(view.get_texture())
		_key(Vector3(0.03, -0.125, 0.004), Vector2(0.08, 0.035), Color(0.85, 0.2, 0.2), "Снимок", take_photo)
		_key(Vector3(0.055, -0.16, 0.004), Vector2(0.075, 0.035), Color(0.2, 0.4, 0.7), "Селфи", flip_camera)
	elif app == "style":
		U.text(page, "Цвет шерсти", Vector3(0, 0.15, 0.006), 0.02)
		for i in range(U.SKINS.size()):
			_key(Vector3(-0.047 + (i % 2) * 0.094, 0.1 - (i / 2) * 0.052, 0.004), Vector2(0.088, 0.044), U.SKINS[i], U.SKIN_NAMES[i], items.set_style_and_refresh.bind("skin", i, self))
		_key(Vector3(0, -0.07, 0.004), Vector2(0.18, 0.04), Color(0.3, 0.35, 0.5), "Куртка: " + U.COAT_NAMES[items.style["jacket"] % 5], items.set_style_and_refresh.bind("jacket", (items.style["jacket"] + 1) % 5, self))
		_key(Vector3(0, -0.118, 0.004), Vector2(0.18, 0.04), Color(0.3, 0.35, 0.5), U.HAT_NAMES[items.style["hat"] % 5], items.set_style_and_refresh.bind("hat", (items.style["hat"] + 1) % 5, self))
	elif app == "photos":
		if photo:
			_screen(photo)
		else:
			U.text(page, "Фото пока нет", Vector3(0, 0, 0.004), 0.022)
	elif app == "game":
		U.text(page, "Лови банан: %d" % items.mole_score, Vector3(0, 0.145, 0.004), 0.022)
		for i in range(9):
			_key(Vector3(-0.062 + (i % 3) * 0.062, 0.08 - (i / 3) * 0.07, 0.004), Vector2(0.054, 0.058), Color(0.95, 0.8, 0.1) if i == items.mole else Color(0.25, 0.3, 0.45), "", tap_mole.bind(i))
	elif app == "video":
		U.text(page, items.VIDEO_CHANNELS[items.tv_channel], Vector3(0, 0.15, 0.006), 0.02)
		for i in range(10):
			video_bits.append(U.part(page, "ball", Vector3.ZERO, Vector3.ONE * 0.016, Color.from_hsv(i / 10.0, 0.7, 1), true))
		_key(Vector3(0.045, -0.16, 0.004), Vector2(0.095, 0.035), Color(0.2, 0.4, 0.7), "Дальше", next_video)

func _bank() -> void:
	U.text(page, "БАНК\nНа счёте: %d ₽" % items.money, Vector3(0, 0.135, 0.006), 0.022, Color(0.7, 1, 0.7))
	var friends: Array = items.net.others.keys() if items.net else []
	if friends.is_empty():
		U.text(page, "Переводы: никого\nнет онлайн", Vector3(0, 0.02, 0.006), 0.018)
	else:
		var id: String = friends[bank_to % friends.size()]
		_key(Vector3(0, 0.065, 0.004), Vector2(0.18, 0.04), Color(0.3, 0.35, 0.5), "Кому: игрок " + id.left(4), next_friend)
		var sums := [100, 500, 1000]
		for i in range(3):
			_key(Vector3(-0.062 + i * 0.062, 0.0, 0.004), Vector2(0.056, 0.045), Color(0.15, 0.6, 0.25), str(sums[i]), send_money.bind(id, sums[i]))
		U.text(page, "Нажми сумму, чтобы\nперевести", Vector3(0, -0.055, 0.006), 0.015)
	U.text(page, bank_note, Vector3(0, -0.105, 0.006), 0.015, Color(1, 0.9, 0.4))
	_key(Vector3(0.045, -0.16, 0.004), Vector2(0.095, 0.035), Color(0.2, 0.4, 0.7), "Обновить", show_app.bind("bank"))

func next_friend() -> void:
	bank_to += 1
	show_app.call_deferred("bank")

func send_money(id: String, sum: int) -> void:
	bank_note = "Отправлено %d ₽" % sum if items.transfer(id, sum) else "Не получилось"
	show_app.call_deferred("bank")

func accept_order() -> void:
	items.start_job()
	show_app.call_deferred("orders")

func next_video() -> void:
	items.tv_next()
	show_app("video")

func tap_mole(i: int) -> void:
	if i == items.mole:
		items.mole_score += 1
		items.mole = (items.mole + 1 + randi() % 8) % 9
		show_app.call_deferred("game")

func flip_camera() -> void:
	selfie = not selfie

func take_photo() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := view.get_texture().get_image()
	if img:
		photo = ImageTexture.create_from_image(img)
		show_app.call_deferred("photos")

func update() -> void:
	if app == "video":
		items._animate(video_bits, items.tv_channel, 0.08, 0.11)
	if app == "camera":
		var b := body.global_basis.orthonormalized()
		if selfie:
			cam.global_transform = Transform3D(b.rotated(b.y, PI), body.global_position + b.z * 0.03)
			cam.cull_mask = 0xFFFFF
		else:
			cam.global_transform = Transform3D(b, body.global_position - b.z * 0.06)
			cam.cull_mask = 0xFFFFF & ~2
