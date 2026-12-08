extends Node3D
# Мультиплеер через Supabase Realtime (Broadcast) на встроенном WebSocketPeer.
# Ключ publishable: он по замыслу может находиться в клиенте.
const U = preload("res://u.gd")
const Models = preload("res://models.gd")
const Adpcm = preload("res://adpcm.gd")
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
var taken := []  # недавно забранные чужие вещи: [look, pos, время]
# голос (рация)
const VOICE_RATE := 16000
const VOICE_CHUNK := 3200  # 200 мс: вдвое меньше сообщений
const SILENCE := 0.008
var capture: AudioEffectCapture
var mic_ok := false
var talking := false
var pending := PackedFloat32Array()
var src_pos := 0.0
var mic_icon: Node3D
var level := 0.0
var mic: AudioStreamPlayer
var mic_keep := []  # старые потоки: если их освободить, Godot на Android выключает запись насовсем
var mic_wait := 1.0
var mic_dead := 0.0  # сколько секунд при нажатой кнопке с микрофона идёт полная тишина
var silence := 0.0  # сколько секунд сервер молчит

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	my_id = "p%08x" % rng.randi()
	if player:
		status = U.text(self, "", Vector3(0, 2.35, -3.8), 0.14)
	if player:
		_setup_mic()
	_connect()

func _connect() -> void:
	open = false
	joined = false
	socket = WebSocketPeer.new()
	if socket.connect_to_url(URL) != OK:
		socket = null
		retry = 5.0

func _send(topic: String, event: String, payload: Dictionary, ref := "1") -> void:
	if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	socket.send_text(JSON.stringify({"topic": topic, "event": event, "payload": payload, "ref": ref}))

# сколько раз в секунду отправлять: каждое сообщение получают все остальные
func send_rate() -> float:
	var count := others.size() + 1
	if count == 1:
		return 1.0  # в комнате никого: не тратим месячную квоту
	# голос тоже сообщения: пока кто-то говорит, позы шлём реже, чтобы не превысить лимит
	var talkers := 1 if talking else 0
	for other in others.values():
		if other.get("talk", 0.0) > 0.0:
			talkers += 1
	var voice := talkers * count * float(VOICE_RATE) / VOICE_CHUNK
	return minf(MAX_RATE, maxf(BUDGET - voice, BUDGET / 3.0) / (count * count))

func _process(delta: float) -> void:
	_update_avatars(delta)
	_voice_update(delta)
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
		silence = 0.0
		_send(room, "phx_join", {"config": {"broadcast": {"self": false}}})
	while socket.get_available_packet_count() > 0:
		silence = 0.0
		_receive(socket.get_packet().get_string_from_utf8())
	# связь может «зависнуть» после сна гарнитуры: сокет открыт, а ответов нет
	silence += delta
	if silence > HEARTBEAT * 2.0 + 10.0:
		socket.close()
		socket = null
		joined = false
		retry = 0.0
		return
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

func _pack(n: Node3D, shift := Vector3.ZERO) -> Array:
	var p := n.global_position + shift
	var q := n.global_basis.orthonormalized().get_rotation_quaternion()
	var out := []
	for v in [p.x, p.y, p.z, q.x, q.y, q.z, q.w]:
		out.append(snappedf(v, 0.001))
	return out

func _my_pose() -> Dictionary:
	# в VR-очках игрок улетает на 150 м вверх: друзьям показываем его на месте
	var shift: Vector3 = items.return_pos - player.global_position if items and items.game != "" else Vector3.ZERO
	var pose := {"h": _pack(player.camera, shift), "l": _pack(player.hands[0]["model"], shift), "r": _pack(player.hands[1]["model"], shift)}
	var held := ["", ""]
	var curls := []
	for i in range(2):
		var item = player.hands[i]["held"]
		if item != null:
			held[i] = item["look"]
			pose["o%d" % i] = _pack(item["node"], shift)
		for c in player.hands[i]["curl"]:
			curls.append(snappedf(c, 0.1))
	pose["i"] = held
	pose["c"] = curls
	if items:
		pose["g"] = items.guests
		pose["d"] = items.door_open
		pose["s"] = [items.style["skin"], items.style["jacket"], items.style["hat"]]
		if items.game != "" and items.game_item.has("look"):
			pose["v"] = items.game_item["look"]
		if items.drive != null:
			pose["cr"] = [items.drive_kind(), snappedf(items.drive.global_position.x, 0.01), snappedf(items.drive.global_position.y, 0.01),
				snappedf(items.drive.global_position.z, 0.01), snappedf(items.drive.rotation.y, 0.01)]
	return pose

# вещи и машины отправляются редко, чтобы не тратить квоту
func send_furniture() -> void:
	var list := []
	for item in items.grabs:
		if item["owned"] and item["look"] in Models.LOOKS and item["look"] not in ["phone", "parcel"] and item["hand"] == null \
				and item["node"].visible and not items.backpack.has(item) and list.size() < 40:
			var p: Vector3 = item["node"].global_position
			list.append([item["look"], snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(item["node"].rotation.y, 0.01)])
	_send(room, "broadcast", {"type": "broadcast", "event": "world", "payload": {"id": my_id, "list": list, "cars": items.car_list(), "g": items.guests}})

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
			socket.close()  # через 5 секунд попробуем снова
	elif event == "phx_error" or event == "phx_close":
		socket.close()
	elif event == "broadcast" and payload is Dictionary and payload.get("payload") is Dictionary:
		if payload.get("event") == "voice":
			_apply_voice(payload["payload"])
		elif payload.get("event") == "money":
			_apply_money(payload["payload"])
		elif payload.get("event") == "take":
			_apply_take(payload["payload"])
		else:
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
	_apply_extras(other, data)
	if world and data.get("g") == true:
		world.unlock_for_guest()
		if items and data.get("d") is bool and data["d"] != items.door_open:
			items.toggle_door()

func _num_ok(values: Array) -> bool:
	return values.all(func(v): return (v is float or v is int) and is_finite(v) and absf(v) < 2000.0)

# вещи и машины друга: видны всем, вещи можно брать
func _apply_furniture(id: String, data: Dictionary) -> void:
	if not others.has(id) or not data["list"] is Array:
		return
	var other: Dictionary = others[id]
	var text := JSON.stringify(data["list"]) + JSON.stringify(data.get("cars"))
	if text == other["furniture_text"]:
		return
	other["furniture_text"] = text
	for node in other["furniture"]:
		node.queue_free()
	for proxy in other["proxies"]:
		if items:
			items.grabs.erase(proxy)
		if is_instance_valid(proxy["node"]):
			proxy["node"].queue_free()
	other["furniture"] = []
	other["proxies"] = []
	for entry in data["list"].slice(0, 40):
		if entry is Array and entry.size() == 5 and entry[0] is String and entry[0] in Models.LOOKS:
			var values: Array = entry.slice(1)
			if _num_ok(values) and not _recently_taken(entry[0], Vector3(values[0], values[1], values[2])):
				if items:
					var proxy: Dictionary = items.add_proxy(entry[0], Vector3(values[0], values[1], values[2]), values[3], id)
					other["proxies"].append(proxy)
				else:
					var node := Models.build(entry[0], self)
					node.position = Vector3(values[0], values[1], values[2])
					other["furniture"].append(node)
	var cars = data.get("cars")
	if cars is Array:
		for entry in cars.slice(0, 6):
			if entry is Array and entry.size() == 5 and entry[0] is String:
				_show_car(other, entry)

func _recently_taken(look: String, pos: Vector3) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	taken = taken.filter(func(t): return now - t[2] < 5.0)
	return taken.any(func(t): return t[0] == look and t[1].distance_to(pos) < 0.5)

func _show_car(other: Dictionary, entry: Array) -> void:
	var values: Array = entry.slice(1)
	if not _num_ok(values):
		return
	var kind: String = entry[0]
	if not other["cars"].has(kind):
		if kind.length() > 16:
			return
		other["cars"][kind] = Models.owned(kind, self)
	var node: Node3D = other["cars"][kind]
	node.position = Vector3(values[0], values[1], values[2])
	node.rotation.y = values[3]

# друг взял мою вещь: убираю её у себя
func send_take(owner_id: String, look: String, pos: Vector3) -> void:
	taken.append([look, pos, Time.get_ticks_msec() / 1000.0])
	_send(room, "broadcast", {"type": "broadcast", "event": "take", "payload": {"id": my_id, "to": owner_id, "look": look, "p": [pos.x, pos.y, pos.z]}})

func send_money(to: String, sum: int) -> bool:
	if not joined or not others.has(to):
		return false
	_send(room, "broadcast", {"type": "broadcast", "event": "money", "payload": {"id": my_id, "to": to, "sum": sum}})
	return true

func _apply_money(data: Dictionary) -> void:
	var sum = data.get("sum")
	if data.get("to") != my_id or not items or not others.has(data.get("id")) or not (sum is float or sum is int):
		return
	if not is_finite(sum) or sum < 1 or sum > 1000:
		return
	items.receive_money(int(sum))

func _apply_take(data: Dictionary) -> void:
	if data.get("to") != my_id or not items or not data.get("look") is String or not data.get("p") is Array or data["p"].size() != 3:
		return
	if not _num_ok(data["p"]):
		return
	items.give_away(data["look"], Vector3(data["p"][0], data["p"][1], data["p"][2]))

func _apply_extras(other: Dictionary, data: Dictionary) -> void:
	var s = data.get("s")
	if s is Array and s.size() == 3 and s.all(func(v): return v is float or v is int):
		var key := "%d,%d,%d" % [int(s[0]), int(s[1]), int(s[2])]
		if key != other["style"]:
			other["style"] = key
			var c: Color = U.SKINS[absi(int(s[0])) % U.SKINS.size()] if int(s[0]) > 0 else other["base_color"]
			U.recolor(other["body"]["root"], other["fur"], c)
			for node in other["hands"] + other["arms"]:
				U.recolor(node, other["fur"], c)
			other["fur"] = c
			U.dress(other["body"], absi(int(s[1])) % 5, absi(int(s[2])) % 5, false)
	var v = data.get("v")
	var look: String = v if v is String and v in ["q1", "q2", "q3"] else ""
	if look != other["worn_look"]:
		other["worn_look"] = look
		if other["worn"] != null:
			other["worn"].queue_free()
			other["worn"] = null
		if look != "":
			var w := Models.build(look, other["body"]["head"])
			w.position = Vector3(0, 0.0, -0.17)
			w.scale = Vector3.ONE * 1.4
			other["worn"] = w
	var cr = data.get("cr")
	if cr is Array and cr.size() == 5 and cr[0] is String:
		_show_car(other, cr)

# ---------- голос: рация на кнопке B правой руки ----------
func _setup_mic() -> void:
	if not OS.has_feature("android"):
		return
	OS.request_permissions()
	var bus := AudioServer.get_bus_index("Mic")
	if bus >= 0:
		capture = AudioServer.get_bus_effect(bus, 0)
	else:
		bus = AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, "Mic")
		AudioServer.set_bus_volume_db(bus, -80.0)
		capture = AudioEffectCapture.new()
		capture.buffer_length = 0.5
		AudioServer.add_bus_effect(bus, capture)
	mic = AudioStreamPlayer.new()
	mic.stream = AudioStreamMicrophone.new()
	mic.bus = "Mic"
	add_child(mic)
	mic_ok = true  # сам микрофон включит _mic_watch, когда будет разрешение
	mic_icon = U.node(player.camera, Vector3(-0.16, -0.13, -0.4))
	var body := U.part(mic_icon, "cyl", Vector3(0, 0.012, 0), Vector3(0.016, 0.03, 0.016), Color(0.3, 1, 0.4), true)
	U.part(mic_icon, "ball", Vector3(0, 0.027, 0), Vector3(0.016, 0.016, 0.016), Color(0.3, 1, 0.4), true)
	U.part(mic_icon, "box", Vector3(0, -0.012, 0), Vector3(0.003, 0.014, 0.003), Color(0.3, 1, 0.4), true)
	U.part(mic_icon, "box", Vector3(0, -0.02, 0), Vector3(0.022, 0.003, 0.003), Color(0.3, 1, 0.4), true)
	for mi in mic_icon.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mi.material_override.duplicate()
		mi.material_override.no_depth_test = true
		mi.material_override.render_priority = 100
		mi.layers = 1
	mic_icon.visible = false
	body.name = "MicBody"

# Godot может сам отключить поток микрофона (не успели прийти данные), а без разрешения
# он не включается вовсе. Поэтому раз в секунду проверяем и запускаем заново.
func _mic_watch(delta: float, granted: bool) -> void:
	if mic == null:
		return
	mic_wait -= delta
	if mic_wait > 0.0:
		return
	mic_wait = 1.0
	if granted and not mic.playing:
		mic.play()
		if mic.has_stream_playback():
			mic_keep.append(mic.get_stream_playback())

func _tint_mic(dead: bool) -> void:
	var color := Color(1, 0.25, 0.2) if dead else Color(0.3, 1, 0.4)
	for mi in mic_icon.find_children("*", "MeshInstance3D", true, false):
		mi.material_override.albedo_color = color

func _voice_update(delta: float) -> void:
	if mic:
		_mic_watch(delta, "android.permission.RECORD_AUDIO" in OS.get_granted_permissions())
	var down := false
	if player and items and items.game == "":
		var grip: XRController3D = player.hands[1]["grip"]
		down = grip.is_button_pressed("by_button")
	if mic_icon:
		mic_icon.visible = down
		mic_icon.scale = Vector3.ONE * (1.0 + level * 1.5)
	if not mic_ok or capture == null:
		return
	if not down:
		if talking:
			talking = false
			_flush_voice(true)
		capture.clear_buffer()
		mic_dead = 0.0
		return
	talking = true
	var frames := capture.get_buffer(capture.get_frames_available())
	mic_dead += delta
	for f in frames:
		if f != Vector2.ZERO:
			mic_dead = 0.0
			break
	if mic_icon:
		_tint_mic(mic_dead > 1.5)
	var step := float(AudioServer.get_mix_rate()) / VOICE_RATE
	for f in frames:
		pending.append((f.x + f.y) * 0.5)
	while pending.size() > src_pos + step + 1:
		var sum := 0.0
		var count := maxi(int(step), 1)
		for k in range(count):
			sum += pending[int(src_pos) + k]
		_voice_out.append(sum / count)
		src_pos += step
	var drop := int(src_pos)
	if drop > 0:
		pending = pending.slice(drop)
		src_pos -= drop
	_flush_voice(false)

var _voice_out := PackedFloat32Array()

func _flush_voice(final: bool) -> void:
	while _voice_out.size() >= VOICE_CHUNK or (final and _voice_out.size() > 400):
		var chunk := _voice_out.slice(0, VOICE_CHUNK)
		_voice_out = _voice_out.slice(chunk.size())
		var rms := 0.0
		for s in chunk:
			rms += s * s
		rms = sqrt(rms / chunk.size())
		level = clampf(rms * 8.0, 0.0, 1.0)
		if rms >= SILENCE and joined and not others.is_empty():
			send_voice(chunk)
	if final:
		_voice_out.clear()
		pending.clear()
		src_pos = 0.0
		level = 0.0

func send_voice(samples: PackedFloat32Array) -> void:
	_send(room, "broadcast", {"type": "broadcast", "event": "voice", "payload": {"id": my_id, "n": samples.size(), "a": Marshalls.raw_to_base64(Adpcm.encode(samples))}})

func _apply_voice(data: Dictionary) -> void:
	var id = data.get("id")
	if not id is String or not others.has(id) or not data.get("a") is String or not data.get("n") is float and not data.get("n") is int:
		return
	var count := int(data["n"])
	if data["a"].length() > 6000 or count < 1 or count > 3200:
		return
	var samples := Adpcm.decode(Marshalls.base64_to_raw(data["a"]), count)
	var other: Dictionary = others[id]
	other["talk"] = 0.35
	var playback: AudioStreamGeneratorPlayback = other["voice"].get_stream_playback()
	if playback == null:
		return
	if not other["voice"].playing:
		other["voice"].play()
		playback = other["voice"].get_stream_playback()
	if other["idle"] > 0.4:
		for i in range(1600):
			playback.push_frame(Vector2.ZERO)
	other["idle"] = 0.0
	var room_left := playback.get_frames_available()
	for i in range(mini(samples.size(), room_left)):
		playback.push_frame(Vector2(samples[i], samples[i]))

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
	var speaker := AudioStreamPlayer3D.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = VOICE_RATE
	gen.buffer_length = 1.0
	speaker.stream = gen
	speaker.unit_size = 4.0
	speaker.max_distance = 45.0
	speaker.volume_db = 6.0
	body["head"].add_child(speaker)
	speaker.play()
	var dot := U.part(body["head"], "ball", Vector3(0, 0.34, 0), Vector3.ONE * 0.09, Color(0.2, 1, 0.3), true)
	dot.visible = false
	var avatar := {"body": body, "hands": hands, "arms": arms, "fingers": fingers, "target": pose, "age": 0.0,
		"looks": ["", ""], "objects": [null, null], "furniture": [], "furniture_text": "", "proxies": [], "cars": {},
		"style": "", "base_color": color, "fur": color, "worn": null, "worn_look": "", "voice": speaker, "dot": dot, "talk": 0.0, "idle": 9.0}
	body["root"].global_position = pose[0].origin
	for i in range(2):
		hands[i].global_transform = pose[i + 1]
	return avatar

func _remove(other: Dictionary) -> void:
	for node in [other["body"]["root"]] + other["hands"] + other["arms"] + other["objects"] + other["furniture"] + other["cars"].values():
		if node != null:
			node.queue_free()
	for proxy in other["proxies"]:
		if items:
			items.grabs.erase(proxy)
		if is_instance_valid(proxy["node"]):
			proxy["node"].queue_free()

func _update_avatars(delta: float) -> void:
	var weight := 1.0 - exp(-delta * 18.0)
	for id in others.keys():
		var other: Dictionary = others[id]
		other["age"] += delta
		other["idle"] += delta
		other["talk"] = maxf(other["talk"] - delta, 0.0)
		other["dot"].visible = other["talk"] > 0.0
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
