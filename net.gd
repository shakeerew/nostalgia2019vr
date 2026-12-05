extends Node3D
# Мультиплеер через Supabase Realtime (Broadcast) на встроенном WebSocketPeer.
# Ключ publishable: он по замыслу может находиться в клиенте.
const U = preload("res://u.gd")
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
	return {"h": _pack(player.camera), "l": _pack(player.hands[0]["model"]), "r": _pack(player.hands[1]["model"])}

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
	var pose := [_unpack(data.get("h")), _unpack(data.get("l")), _unpack(data.get("r"))]
	if null in pose:
		return
	if not others.has(id):
		if others.size() >= MAX_PLAYERS:
			return
		others[id] = _avatar(id, pose)
	others[id]["target"] = pose
	others[id]["age"] = 0.0

func _avatar(id: String, pose: Array) -> Dictionary:
	var color := Color.from_hsv(float(absi(id.hash()) % 100) / 100.0, 0.65, 0.75)
	var skin := Color(0.25, 0.2, 0.2)
	var parts := []
	var head := U.node(self)
	U.part(head, "ball", Vector3(0, 0, 0.02), Vector3(0.3, 0.32, 0.3), color)
	U.part(head, "ball", Vector3(0, -0.04, -0.11), Vector3(0.2, 0.17, 0.11), skin)
	for x in [-0.055, 0.055]:
		U.part(head, "ball", Vector3(x, 0.04, -0.135), Vector3.ONE * 0.04, Color.WHITE)
		U.part(head, "ball", Vector3(x, 0.04, -0.153), Vector3.ONE * 0.022, Color.BLACK)
	parts.append(head)
	for i in range(2):
		var hand := U.node(self)
		U.part(hand, "ball", Vector3.ZERO, Vector3(0.11, 0.065, 0.12), color)
		for k in [-1.0, 1.0]:
			U.capsule(hand, Vector3(k * 0.025, 0, -0.08), 0.018, 0.1, skin).rotation.x = PI / 2
		parts.append(hand)
	for i in range(3):
		parts[i].global_transform = pose[i]
	return {"parts": parts, "target": pose, "age": 0.0}

func _update_avatars(delta: float) -> void:
	var weight := 1.0 - exp(-delta * 18.0)
	for id in others.keys():
		var other: Dictionary = others[id]
		other["age"] += delta
		if other["age"] > TIMEOUT:
			for part in other["parts"]:
				part.queue_free()
			others.erase(id)
			continue
		for i in range(3):
			var node: Node3D = other["parts"][i]
			node.global_transform = node.global_transform.interpolate_with(other["target"][i], weight)
