extends SceneTree
# Два клиента в тестовой комнате должны увидеть друг друга, затем аватар исчезает.
const Net = preload("res://net.gd")

func _initialize() -> void:
	run()

func run() -> void:
	Net.room = "realtime:citest"
	var a = Net.new()
	var b = Net.new()
	root.add_child(a)
	root.add_child(b)
	var waited := 0.0
	while not (a.joined and b.joined) and waited < 20.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("NET joined ", a.joined, " ", b.joined)
	var pose := [1.0, 2.0, 3.0, 0.0, 0.0, 0.0, 1.0]
	for i in range(20):
		if a.joined:
			a.send_pose({"h": pose, "l": pose, "r": pose, "i": ["juice", ""], "o0": pose})
		await create_timer(0.05).timeout
	await create_timer(0.5).timeout
	print("NET received avatars ", b.others.size(), " self ", a.others.size())
	var seen: bool = b.others.size() == 1
	if seen:
		var friend: Dictionary = b.others.values()[0]
		print("NET held ", friend["looks"][0])
		seen = friend["looks"][0] == "juice" and friend["objects"][0] != null
		b._apply({"id": a.my_id, "list": [["sofa", 1.0, 0.3, 1.0, 0.0], ["bad", 0, 0, 0, 0]], "g": true})
		print("NET furniture ", friend["furniture"].size())
		seen = seen and friend["furniture"].size() == 1
	await create_timer(4.0).timeout
	print("NET after timeout ", b.others.size())
	print("NET RESULT ", "OK" if seen and b.others.is_empty() else "FAIL")
	quit()
