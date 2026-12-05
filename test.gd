extends SceneTree
# Автотест на сервере: запускает игру и дёргает все функции. С аргументом shots делает скриншоты.
var main: Node3D

func _initialize() -> void:
	run()

func wait(n: int) -> void:
	for i in range(n):
		await process_frame

func run() -> void:
	load("res://net.gd").room = "realtime:citest-game"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait(30)
	if "shots" in OS.get_cmdline_user_args():
		await shots()
	else:
		await logic()
	print("TEST DONE")
	quit()

func logic() -> void:
	DirAccess.remove_absolute("user://save.json")
	var items = main.items
	# палец, оставленный на кнопке, не нажимает следующую
	items.set_process(false)
	items.show_app("menu")
	var hand: Dictionary = main.player.hands[1]
	var orders: Node3D = items.buttons.filter(func(b): return b["node"].get_parent() == items.phone_page).back()["node"]
	var tip_offset: Vector3 = main.player.fingertip(hand) - hand["model"].global_position
	hand["model"].global_position = orders.global_position - tip_offset
	items._touch_buttons(0.3)
	assert(items.phone_app == "orders")
	for i in range(20):
		items._touch_buttons(0.3)
	assert(items.job.is_empty())
	print("buttons ok")
	items.set_process(true)
	assert(items.radios[0].stream != null)
	items.next_track()
	items.toggle_door()
	items.tv_power()
	items.tv_next()
	for app in ["camera", "photos", "game", "video", "menu"]:
		items.show_app(app)
		await wait(10)
	items.show_app("game")
	items.tap_mole(items.mole)
	await wait(5)
	for g in items.grabs.duplicate():
		if g["kind"] == "gift":
			items.open_gift(g)
	await wait(60)
	for g in items.grabs.duplicate():
		if g["kind"] in ["q1", "q2", "q3"]:
			items.start_game(g)
			await wait(10)
			items.show_menu()
			await wait(5)
			for k in items.LIBRARY[g["kind"]]:
				items.play_game(k)
				await wait(10)
			items.shoot(main.player.hands[1])
			items.stop_game()
	await wait(60)
	items.money = 100000
	for w in ["q1", "q2", "q3", "gun", "phone", "spinner", "burger", "fries", "fruit", "car_red", "car_blue", "house", "pizza", "icecream", "juice", "phone_blue", "phone_gold"]:
		items.buy(w, 10, Vector3(0, 1, 0))
	await wait(30)
	for g in items.grabs.duplicate():
		if g["kind"] == "box":
			items.open_box(g)
	items.show_app("orders")
	items.accept_order()
	await create_timer(1.5).timeout
	var height: float = items.job["item"]["node"].global_position.y
	print("parcel height ", height)
	assert(height > 0.55)
	var before: int = items.money
	var parcel: Dictionary = items.job["item"]
	items.job["picked"] = true
	parcel["fall"] = false
	parcel["node"].global_position = main.drops[items.job["drop"]]["point"] + Vector3(0, 0.5, 0)
	await create_timer(4.5).timeout
	assert(items.job.is_empty())
	assert(items.money > before)
	print("delivery ok ", items.money - before)
	# высотки не стоят на дорогах и магазинах
	for tower in main.towers:
		for r in main.ROADS + main.PLOTS:
			assert(not tower.intersects(r))
	print("towers ", main.towers.size(), " drops ", main.drops.size())
	items.enter_car(items.get_children().filter(func(n): return n is Node3D and n.position.z == 15.0)[0])
	await wait(10)
	items.exit_car()
	items.store(items.grabs[-1])
	await wait(10)
	items.shoot(main.player.hands[0])
	main.day_time = 0.0
	await wait(30)
	main.player.global_position = Vector3(0, 0.3, -8)
	main.player.reset_motion()
	await create_timer(1.5).timeout
	var h: Dictionary = main.player.hands[0]
	h["grip"].position = Vector3(-0.25, 0.55, -0.1)  # рука опущена, голова на 1.2
	var real_drop: float = main.player.camera.position.y - h["grip"].position.y
	var head_height: float = main.player.camera.global_position.y
	print("head ", head_height, " hand ", main.player.hand_pos(h).y)
	assert(main.player.hand_pos(h).y < 0.1)
	assert(main.player.position.y > -1.0)
	print("player ", main.player.position)

func shots() -> void:
	var cam := Camera3D.new()
	cam.fov = 80
	cam.far = 300
	root.add_child(cam)
	cam.make_current()
	main.items.tv_power()
	var views := [
		["home", Vector3(0.5, 1.8, -3.2), Vector3(-0.8, 0.9, 3), 0.5],
		["street", Vector3(2, 3.5, -2 - 3), Vector3(-6, 1.5, -20), 0.45],
		["mcdonalds", Vector3(-18, 2.4, -19.5), Vector3(-18, 1.2, -29), 0.5],
		["ikea", Vector3(18, 3.2, -20), Vector3(18, 0.8, -34), 0.5],
		["gorillas", Vector3(0, 1.4, 23.5), Vector3(0, 1.0, 26), 0.45],
		["courier", Vector3(-50, 5, -2), Vector3(-64, 1, 14), 0.5],
		["mall", Vector3(94, 3.4, 19), Vector3(94, 1.2, 2), 0.5],
		["monkey", Vector3(83, 1.2, 4.0), Vector3(83, 0.75, 1.8), 0.5],
		["pickup", Vector3(-60.5, 1.5, 9), Vector3(-59.3, 0.6, 4.5), 0.5],
		["suburb", Vector3(-12, 6, 150), Vector3(10, 4, 185), 0.45],
		["kiosk", Vector3(-13.5, 1.0, -25.5), Vector3(-12.4, 0.7, -28.6), 0.5],
		["night", Vector3(24, 6, 2), Vector3(-5, 2, -22), 0.0]]
	for v in views:
		main.day_time = v[3]
		cam.position = v[1]
		cam.look_at(v[2])
		main.player.global_position = Vector3(v[1].x, 0.1, v[1].z) if v[0] != "home" else Vector3(0, 0.1, -3)
		await wait(8)
		root.get_texture().get_image().save_png("res://shot_%s.png" % v[0])
