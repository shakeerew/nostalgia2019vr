extends RefCounted
# Текстуры и звуки генерируются кодом, без внешних файлов.
const RATE := 22050
static var textures := {}
static var sounds := {}

static func texture(kind: String) -> ImageTexture:
	if textures.has(kind):
		return textures[kind]
	var img := Image.create(128, 128, true, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = kind.hash()
	noise.frequency = 0.08
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	for y in range(128):
		for x in range(128):
			var v := 0.92 + noise.get_noise_2d(x, y) * 0.08 + rng.randf_range(-0.04, 0.04)
			if kind == "brick":
				var row := y / 16
				if y % 16 < 2 or (x + (row % 2) * 16) % 32 < 2:
					v = 1.0
				else:
					v = 0.72 + float((row * 7 + (x + (row % 2) * 16) / 32 * 3) % 5) * 0.045 + rng.randf_range(-0.05, 0.05)
			elif kind == "wood":
				v = 0.82 + sin(y * 0.5 + noise.get_noise_2d(x * 0.2, y) * 8) * 0.1 + rng.randf_range(-0.03, 0.03)
				if y % 32 < 1:
					v = 0.55
			elif kind == "asphalt":
				v = 0.85 + rng.randf_range(-0.15, 0.15)
			elif kind == "tile":
				if x % 64 < 2 or y % 64 < 2:
					v = 0.65
			elif kind == "fur":
				v = 0.78 + noise.get_noise_2d(x * 6.0, y * 1.5) * 0.25 + rng.randf_range(-0.12, 0.12)
			elif kind == "snow":
				v = 0.96 + noise.get_noise_2d(x, y) * 0.05
			v = clampf(v, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	textures[kind] = ImageTexture.create_from_image(img)
	return textures[kind]

static func sound(kind: String) -> AudioStreamWAV:
	if sounds.has(kind):
		return sounds[kind]
	# [длительность, начальная частота, конечная, шум]
	var specs := {"step": [0.09, 140.0, 70.0, 0.5], "grab": [0.07, 500.0, 750.0, 0.0], "drop": [0.12, 180.0, 90.0, 0.3],
		"click": [0.05, 900.0, 900.0, 0.0], "coin": [0.25, 1000.0, 1800.0, 0.0], "no": [0.3, 220.0, 150.0, 0.0],
		"shot": [0.18, 700.0, 80.0, 0.4], "open": [0.35, 250.0, 650.0, 0.15], "boot": [1.4, 260.0, 780.0, 0.0],
		"bark": [0.16, 420.0, 230.0, 0.35], "eat": [0.3, 200.0, 120.0, 0.8], "engine": [0.5, 70.0, 70.0, 0.25], "wind": [2.0, 1.0, 1.0, 1.0]}
	var s: Array = specs.get(kind, specs["click"])
	var count := int(s[0] * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var low := 0.0
	var loop: bool = kind in ["engine", "wind", "music"]
	if kind == "music":
		# своя простая зимняя мелодия
		var notes := [523.0, 659.0, 784.0, 659.0, 587.0, 698.0, 880.0, 698.0, 659.0, 784.0, 988.0, 784.0, 587.0, 494.0, 523.0, 523.0]
		count = notes.size() * RATE / 3
		data.resize(count * 2)
		for i in range(count):
			var n := i / (RATE / 3)
			var t := float(i % (RATE / 3)) / RATE
			var v: float = sin(TAU * notes[n] * t) * exp(-t * 9.0) * 0.4
			data.encode_s16(i * 2, int(v * 32000))
	else:
		for i in range(count):
			var k := float(i) / count
			phase += TAU * lerpf(s[1], s[2], k) / RATE
			low = lerpf(low, randf_range(-1.0, 1.0), 0.05 if kind == "wind" else 0.6)
			var env := 1.0 if loop else (1.0 - k) * minf(k * 40.0, 1.0)
			var v: float = (sin(phase) * (1.0 - s[3]) + low * s[3]) * env * 0.5
			data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	sounds[kind] = wav
	return wav

static func play(parent: Node3D, kind: String, pos: Vector3, db := 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = sound(kind)
	p.volume_db = db
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

static func loop(parent: Node, kind: String, pos: Vector3, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = sound(kind)
	p.volume_db = db
	p.max_distance = 30.0
	p.position = pos
	p.autoplay = true
	parent.add_child(p)
	return p
