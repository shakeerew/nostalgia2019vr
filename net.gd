extends Node3D
# Мультиплеер через Supabase Realtime (Broadcast) на встроенном WebSocketPeer.
# Ключ publishable: он по замыслу может находиться в клиенте.
const U = preload("res://u.gd")
const Models = preload("res://models.gd")
const URL := "wss://mcfgoeuaecnxftnalbex.supabase.co/realtime/v1/websocket?apikey=sb_publishable_Bli6X7uWhJl4p3kyTTkVGA_14TNEHSC&vsn=1.0.0"
const HEARTBEAT := 25.0
const TIMEOUT := 3.0
const MAX_RATE := 20.0
const BUDGET := 90.0  # бесплатный план Supabase: 100 сообщений в секунду на проект
const MAX_PLAYERS := 16

static var room := "realtime:room1"

var player: Node3D  # player.gd; null в автотесте
var my_id := ""
var socket: WebSocketPeer
var open := false
var joined := false
var others := {}
var beat := 0.0
var send_wait := 0.0
var retry := 0.0
var status: Label3D
var items: Node3D
var world: Node3D
var furniture_wait := 0.0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	my_id = "p%08x" % rng.randi()
	if player:
		status = U.text(self, "", Vector3(0, 2.35, -3.8), 0.14)
	_connect()

func _connect() -> void:
	open = false
	joined = false
	socket = WebSocketPeer.new()
	if socket.connect_to_url(URL) != OK:
		socket = null
		retry = 5.0

func _send(topic: String, event: String, payload: Dictionary, ref := "1") -> void:
	socket.send_text(JSON.stringify({"topic": topic, "event": event, "payload": payload, "ref": ref}))

# сколько раз в секунду отправлять: каждое сообщение получают все остальные
func send_rate() -> float:
	var count := others.size() + 1
	if count == 1:
		return 1.0  # в комнате никого: не тратим месячную квоту
	return minf(MAX_RATE, BUDGET / (count * count))

func _process(delta: float) -> void:
	_update_avatars(delta)
	if status:
		status.text = "Онлайн: %d" % (others.size() + 1) if joined else "Нет связи с сервером"
	if socket == null:
		retry -= delta
		if retry <= 0:
			_connect()
		return
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED:
		socket = null
		joined = false
		retry = 5.0
		return
	if state != WebSocketPeer.STATE_OPEN:
		return
	if not open:
		open = true
		beat = 0.0
		_send(room, "phx_join", {"config": {"broadcast": {"self": false}}})
	while socket.get_available_packet_count() > 0:
		_receive(socket.get_packet().get_string_from_utf8())
	beat += delta
	if beat >= HEARTBEAT:
		beat = 0.0
		_send("phoenix", "heartbeat", {})
	send_wait -= delta
	if joined and player and send_wait <= 0.0:
		send_wait = maxf(send_wait + 1.0 / send_rate(), 0.0)
		send_pose(_my_pose())
	furniture_wait -= delta
	if joined and items and not others.is_empty() and furniture_wait <= 0.0:
		furniture_wait = 4.0
		send_furniture()

func send_pose(pose: Dictionary) -> void:
	pose["id"] = my_id
	_send(room, "broadcast", {"type": "broadcast", "event": "pose", "payload": pose})

func _pack(n: Node3D) -> Array:
	var p := n.global_position
	var q := n.global_basis.orthonormalized().get_rotation_quaternion()
	var out := []
	for v in [p.x, p.y, p.z, q.x, q.y, q.z, q.w]:
		out.append(snappedf(v, 0.001))
	return out

func _my_pose() -> Dictionary:
	var pose := {"h": _pack(player.camera), "l": _pack(player.hands[0]["model"]), "r": _pack(player.hands[1]["model"])}
	var held := ["", ""]
	var curls := []
	for i in range(2):
		var item = player.hands[i]["held"]
		if item != null:
			held[i] = item["look"]
			pose["o%d" % i] = _pack(item["node"])
		for c in player.hands[i]["curl"]:
			curls.append(snappedf(c, 0.1))
	pose["i"] = held
	pose["c"] = curls
	if items:
		pose["g"] = items.guests
		pose["d"] = items.door_open
	return pose

# мебель отправляется редко, чтобы не тратить квоту
func send_furniture() -> void:
	var list := []
	for item in items.grabs:
		if item["look"] in Models.FURNITURE and item["owned"] and list.size() < 20:
			var p: Vector3 = item["node"].global_position
			list.append([item["look"], snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(item["node"].rotation.y, 0.01)])
	_send(room, "broadcast", {"type": "broadcast", "event": "furniture", "payload": {"id": my_id, "list": list, "g": items.guests}})

func _receive(raw: String) -> void:
	var msg = JSON.parse_string(raw)
	if not msg is Dictionary or msg.get("topic") != room:
		return
	var event = msg.get("event")
	var payload = msg.get("payload")
	if event == "phx_reply" and payload is Dictionary and not joined:
		joined = payload.get("status") == "ok"
		if not joined:
			push_warning("Supabase: вход в канал отклонён: " + raw)
	elif event == "phx_error" or event == "phx_close":
		socket.close()
	elif event == "broadcast" and payload is Dictionary and payload.get("payload") is Dictionary:
		_apply(payload["payload"])

# данные из сети проверяются: чужой клиент может прислать что угодно
func _unpack(data) -> Variant:
	if not data is Array or data.size() != 7:
		return null
	for v in data:
		if not (v is float or v is int) or not is_finite(v) or absf(v) > 1000.0:
			return null
	var q := Quaternion(data[3], data[4], data[5], data[6])
	if q.length() < 0.5:
		return null
	return Transform3D(Basis(q.normalized()), Vector3(data[0], data[1], data[2]))

func _apply(data: Dictionary) -> void:
	var id = data.get("id")
	if not id is String or id == my_id or id.length() > 16:
		return
	if data.has("list"):
		_apply_furniture(id, data)
		return
	var pose := [_unpack(data.get("h")), _unpack(data.get("l")), _unpack(data.get("r"))]
	if null in pose:
		return
	if not others.has(id):
		if others.size() >= MAX_PLAYERS:
			return
		others[id] = _avatar(id, pose)
		furniture_wait = 0.0
	var other: Dictionary = others[id]
	other["target"] = pose
	other["age"] = 0.0
	var held = data.get("i")
	for i in range(2):
		var look := ""
		if held is Array and held.size() == 2 and held[i] is String and held[i] in Models.LOOKS:
			look = held[i]
		if look != other["looks"][i]:
			if other["objects"][i] != null:
				other["objects"][i].queue_free()
				other["objects"][i] = null
			other["looks"][i] = look
			if look != "":
				other["objects"][i] = Models.build(look, self)
		var where = _unpack(data.get("o%d" % i))
		if other["objects"][i] != null and where != null:
			other["objects"][i].global_transform = where
	var curls = data.get("c")
	if curls is Array and curls.size() == 6:
		for i in range(6):
			if curls[i] is float and i % 3 > 0:
				var finger: Node3D = other["fingers"][i / 3][i % 3 - 1]
				finger.rotation.x = -clampf(curls[i], 0.0, 1.0) * 1.3
	if world and data.get("g") == true:
		world.unlock_for_guest()
		if items and data.get("d") is bool and data["d"] != items.door_open:
			items.toggle_door()

func _apply_furniture(id: String, data: Dictionary) -> void:
	if not others.has(id) or not data["list"] is Array:
		return
	var other: Dictionary = others[id]
	var text := JSON.stringify(data["list"]) + str(data.get("g"))
	if text == other["furniture_text"]:
		return
	other["furniture_text"] = text
	for node in other["furniture"]:
		node.queue_free()
	other["furniture"] = []
	if data.get("g") != true:
		return
	for entry in data["list"].slice(0, 20):
		if entry is Array and entry.size() == 5 and entry[0] is String and entry[0] in Models.FURNITURE:
			var values: Array = entry.slice(1)
			if values.all(func(v): return v is float and is_finite(v) and absf(v) < 1000.0):
				var node := Models.build(entry[0], self)
				node.position = Vector3(values[0], values[1], values[2])
				node.rotation.y = values[3]
				other["furniture"].append(node)

# тело, голова, руки с пальцами
func _avatar(id: String, pose: Array) -> Dictionary:
	var color := Color.from_hsv(float(absi(id.hash()) % 100) / 100.0, 0.65, 0.65)
	var skin := Color(0.25, 0.2, 0.2)
	var body := U.gorilla(self, color, true)
	for mi in body["root"].find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1
	var hands := []
	var arms := []
	var fingers := []
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var hand := U.node(self)
		U.part(hand, "ball", Vector3.ZERO, Vector3(0.11, 0.06, 0.12), skin)
		var pair := []
		for k in [-1.0, 1.0]:
			var f := U.node(hand, Vector3(k * 0.025, 0, -0.045))
			U.capsule(f, Vector3(0, 0, -0.04), 0.018, 0.11, skin).rotation.x = PI / 2
			pair.append(f)
		U.capsule(hand, Vector3(-side * 0.05, -0.01, -0.01), 0.018, 0.08, skin).rotation = Vector3(PI / 2, side * 0.7, 0)
		if i == 1:
			pair.reverse()
		fingers.append(pair)
		hands.append(hand)
		var arm := U.part(self, "cyl", Vector3.ZERO, Vector3.ONE, color)
		arm.material_override = U.fur_mat(color)
		arms.append(arm)
	var avatar := {"body": body, "hands": hands, "arms": arms, "fingers": fingers, "target": pose, "age": 0.0,
		"looks": ["", ""], "objects": [null, null], "furniture": [], "furniture_text": ""}
	body["root"].global_position = pose[0].origin
	for i in range(2):
		hands[i].global_transform = pose[i + 1]
	return avatar

func _remove(other: Dictionary) -> void:
	for node in [other["body"]["root"]] + other["hands"] + other["arms"] + other["objects"] + other["furniture"]:
		if node != null:
			node.queue_free()

func _update_avatars(delta: float) -> void:
	var weight := 1.0 - exp(-delta * 18.0)
	for id in others.keys():
		var other: Dictionary = others[id]
		other["age"] += delta
		if other["age"] > TIMEOUT:
			_remove(other)
			others.erase(id)
			continue
		var head: Transform3D = other["target"][0]
		var root: Node3D = other["body"]["root"]
		root.global_position = root.global_position.lerp(head.origin, weight)
		var forward := -head.basis.z
		root.rotation.y = lerp_angle(root.rotation.y, atan2(-forward.x, -forward.z), weight)
		var skull: Node3D = other["body"]["head"]
		skull.global_basis = skull.global_basis.orthonormalized().slerp(head.basis.orthonormalized(), weight)
		for i in range(2):
			var hand: Node3D = other["hands"][i]
			hand.global_transform = hand.global_transform.interpolate_with(other["target"][i + 1], weight)
			var shoulder := root.to_global(Vector3((-0.22 if i == 0 else 0.22), -0.3, 0.07))
			var dir := hand.global_position - shoulder
			if dir.length() > 0.05:
				var y := dir.normalized()
				var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
				other["arms"][i].global_transform = Transform3D(Basis(x * 0.09, dir, x.cross(y) * 0.09), shoulder + dir * 0.5)
