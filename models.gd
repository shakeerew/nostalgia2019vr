extends RefCounted
# Модели вещей, мебели и машин. Одни и те же модели видят хозяин и другие игроки.
const U = preload("res://u.gd")
const FURNITURE := ["sofa", "chair", "table", "lamp", "shelf", "bed", "plant", "tv", "sink", "toilet", "bath", "fridge"]
const LOOKS := ["book_math", "book_rus", "book_eng", "book_world", "bun", "donut", "sushi", "sushi_set", "coffee", "toyball", "switch", "tv", "sink", "toilet", "bath", "fridge", "phone", "parcel", "gun", "spinner", "burger", "fries", "pizza", "icecream", "juice", "fruit", "q1", "q2", "q3", "box_q1", "box_q2", "box_q3",
	"sofa", "chair", "table", "lamp", "shelf", "bed", "plant"]

static func build(look: String, parent: Node) -> Node3D:
	var n := U.node(parent)
	var wood := Color(0.72, 0.52, 0.3)
	if look == "phone":
		U.part(n, "box", Vector3.ZERO, Vector3(0.2, 0.4, 0.03), Color(0.1, 0.1, 0.13))
		U.part(n, "box", Vector3(0, 0, 0.017), Vector3(0.18, 0.36, 0.003), Color(0.2, 0.45, 0.8), true)
	elif look == "parcel":
		U.part(n, "box", Vector3.ZERO, Vector3(0.3, 0.22, 0.26), Color(0.7, 0.5, 0.3))
		U.part(n, "box", Vector3.ZERO, Vector3(0.31, 0.23, 0.05), Color(0.9, 0.8, 0.5))
	elif look == "switch":
		U.part(n, "box", Vector3(0, 0, 0), Vector3(0.22, 0.13, 0.014), Color(0.05, 0.05, 0.07))
		U.part(n, "box", Vector3(0, 0, 0.008), Vector3(0.2, 0.115, 0.002), Color(0.35, 0.8, 0.5), true)
		U.part(n, "box", Vector3(-0.135, 0, 0), Vector3(0.05, 0.14, 0.02), Color(0.1, 0.6, 0.9))
		U.part(n, "box", Vector3(0.135, 0, 0), Vector3(0.05, 0.14, 0.02), Color(0.9, 0.2, 0.25))
		U.part(n, "ball", Vector3(-0.135, 0.03, 0.012), Vector3.ONE * 0.018, Color(0.15, 0.15, 0.18))
		U.part(n, "ball", Vector3(0.135, -0.03, 0.012), Vector3.ONE * 0.018, Color(0.15, 0.15, 0.18))
	elif look == "gun":
		U.part(n, "box", Vector3(0, 0.03, -0.06), Vector3(0.06, 0.08, 0.26), Color(1, 0.5, 0.05))
		U.part(n, "box", Vector3(0, -0.06, 0.03), Vector3(0.05, 0.12, 0.06), Color(0.15, 0.15, 0.18))
		U.part(n, "box", Vector3(0, 0.03, -0.22), Vector3(0.035, 0.035, 0.07), Color(0.2, 0.8, 1), true)
	elif look == "spinner":
		for i in range(3):
			U.part(n, "ball", Vector3(cos(i * TAU / 3) * 0.09, 0, sin(i * TAU / 3) * 0.09), Vector3(0.12, 0.04, 0.12), Color(0.1, 0.85, 0.9))
	elif look == "burger":
		for k in range(3):
			U.part(n, "ball" if k != 1 else "cyl", Vector3(0, (k - 1) * 0.04, 0), Vector3(0.17, 0.07 if k != 1 else 0.03, 0.17), Color(0.85, 0.55, 0.2) if k != 1 else Color(0.4, 0.2, 0.1))
	elif look == "fries":
		U.part(n, "box", Vector3.ZERO, Vector3(0.11, 0.1, 0.07), Color(0.8, 0.1, 0.1))
		for k in range(6):
			U.part(n, "box", Vector3(-0.04 + k * 0.016, 0.08, 0), Vector3(0.012, 0.1, 0.012), Color(1, 0.82, 0.2))
	elif look == "pizza":
		U.part(n, "cyl", Vector3.ZERO, Vector3(0.26, 0.03, 0.26), Color(0.95, 0.7, 0.25))
		for k in range(5):
			U.part(n, "cyl", Vector3(cos(k * 1.26) * 0.07, 0.02, sin(k * 1.26) * 0.07), Vector3(0.045, 0.012, 0.045), Color(0.75, 0.12, 0.1))
	elif look == "icecream":
		U.part(n, "cone", Vector3(0, -0.06, 0), Vector3(0.09, 0.14, 0.09), Color(0.85, 0.6, 0.3)).rotation.z = PI
		U.part(n, "ball", Vector3(0, 0.05, 0), Vector3.ONE * 0.11, Color(1, 0.7, 0.8))
	elif look.begins_with("book_"):
		var cover: Color = {"book_math": Color(0.15, 0.35, 0.8), "book_rus": Color(0.75, 0.15, 0.2), "book_eng": Color(0.45, 0.2, 0.65), "book_world": Color(0.15, 0.55, 0.3)}[look]
		U.part(n, "box", Vector3.ZERO, Vector3(0.17, 0.23, 0.035), cover)
		U.part(n, "box", Vector3(0.005, 0, 0), Vector3(0.166, 0.215, 0.027), Color(0.95, 0.94, 0.88))
		U.text(n, {"book_math": "Математика", "book_rus": "Русский\nязык", "book_eng": "English", "book_world": "Окружающий\nмир"}[look], Vector3(0, 0.02, 0.019), 0.024)
	elif look == "bun":
		U.part(n, "ball", Vector3.ZERO, Vector3(0.14, 0.08, 0.1), Color(0.82, 0.55, 0.22))
	elif look == "donut":
		U.part(n, "cyl", Vector3.ZERO, Vector3(0.13, 0.045, 0.13), Color(0.8, 0.55, 0.25))
		U.part(n, "cyl", Vector3(0, 0.025, 0), Vector3(0.12, 0.012, 0.12), Color(0.95, 0.4, 0.65))
		U.part(n, "cyl", Vector3(0, 0.033, 0), Vector3(0.04, 0.006, 0.04), Color(0.35, 0.2, 0.1))
	elif look == "sushi" or look == "sushi_set":
		var count := 3 if look == "sushi" else 6
		U.part(n, "box", Vector3(0, -0.025, 0), Vector3(0.2, 0.012, 0.14), Color(0.1, 0.1, 0.12))
		for k in range(count):
			var at := Vector3(-0.06 + (k % 3) * 0.06, 0, -0.03 + (k / 3) * 0.06)
			U.part(n, "cyl", at, Vector3(0.05, 0.035, 0.05), Color(0.08, 0.2, 0.1))
			U.part(n, "cyl", at + Vector3(0, 0.019, 0), Vector3(0.042, 0.006, 0.042), Color(0.96, 0.95, 0.9))
			U.part(n, "ball", at + Vector3(0, 0.025, 0), Vector3.ONE * 0.022, Color(1.0, 0.45, 0.25))
	elif look == "coffee":
		U.part(n, "cyl", Vector3.ZERO, Vector3(0.08, 0.12, 0.08), Color(0.95, 0.92, 0.85))
		U.part(n, "cyl", Vector3(0, 0.066, 0), Vector3(0.088, 0.015, 0.088), Color(0.3, 0.18, 0.1))
		U.part(n, "cyl", Vector3(0, -0.005, 0), Vector3(0.083, 0.045, 0.083), Color(0.15, 0.45, 0.25))
	elif look == "toyball":
		U.part(n, "ball", Vector3.ZERO, Vector3.ONE * 0.24, Color(0.2, 0.6, 0.95))
		U.part(n, "cyl", Vector3.ZERO, Vector3(0.245, 0.04, 0.245), Color(1.0, 0.85, 0.15))
	elif look == "juice":
		U.part(n, "box", Vector3.ZERO, Vector3(0.08, 0.14, 0.06), Color(1, 0.6, 0.05))
		U.part(n, "cyl", Vector3(0.02, 0.1, 0), Vector3(0.012, 0.08, 0.012), Color.WHITE)
	elif look == "fruit":
		U.part(n, "ball", Vector3.ZERO, Vector3.ONE * 0.11, Color(1, 0.55, 0.05))
	elif look in ["q1", "q2", "q3"]:
		var c := Color(0.1, 0.1, 0.11) if look == "q1" else Color(0.9, 0.9, 0.93)
		U.part(n, "ball", Vector3.ZERO, Vector3(0.24, 0.13, 0.15), c)
		U.part(n, "box", Vector3(0, 0, 0.07), Vector3(0.18, 0.09, 0.03), Color(0.15, 0.15, 0.16))
		for x in [-0.11, 0.11]:
			U.part(n, "box", Vector3(x, 0, 0.11), Vector3(0.02, 0.03, 0.14), Color(0.25, 0.25, 0.27))
		U.part(n, "box", Vector3(0, 0, 0.18), Vector3(0.22, 0.03, 0.02), Color(0.25, 0.25, 0.27))
		for x in [-0.065, 0.0, 0.065]:
			U.part(n, "ball", Vector3(x, 0, -0.076), Vector3(0.025, 0.025, 0.012), Color.BLACK)
	elif look.begins_with("box_"):
		U.part(n, "box", Vector3.ZERO, Vector3(0.34, 0.2, 0.26), Color(0.95, 0.95, 0.97))
		var lid := U.node(n, Vector3(0, 0.1, -0.13))
		lid.name = "Lid"
		U.part(lid, "box", Vector3(0, 0.015, 0.13), Vector3(0.35, 0.03, 0.27), Color(0.2, 0.4, 0.9))
		_picture(n, look, Vector3(0, 0, 0.1315), 0.0)
		_picture(lid, look, Vector3(0, 0.0305, 0.13), -PI / 2)
	# мебель: начало координат на высоте half(look) над полом
	elif look == "sofa":
		var c := Color(0.2, 0.55, 0.55)
		U.part(n, "box", Vector3(0, -0.15, 0), Vector3(1.7, 0.3, 0.75), c)
		U.part(n, "box", Vector3(0, 0.18, -0.28), Vector3(1.7, 0.42, 0.2), c.darkened(0.15))
		for x in [-0.78, 0.78]:
			U.part(n, "box", Vector3(x, 0.04, 0), Vector3(0.16, 0.24, 0.75), c.darkened(0.25))
	elif look == "chair" or look == "table":
		var w := 0.5 if look == "chair" else 1.1
		var h := 0.0 if look == "chair" else 0.28
		U.part(n, "box", Vector3(0, h, 0), Vector3(w, 0.06, w * 0.75), wood)
		for x in [-w * 0.42, w * 0.42]:
			for z in [-w * 0.3, w * 0.3]:
				U.part(n, "cyl", Vector3(x, (h - 0.3) / 2, z), Vector3(0.05, h + 0.3, 0.05), wood.darkened(0.2))
		if look == "chair":
			U.part(n, "box", Vector3(0, 0.3, -0.17), Vector3(0.5, 0.45, 0.05), wood)
	elif look == "lamp":
		U.part(n, "cyl", Vector3(0, -0.57, 0), Vector3(0.35, 0.05, 0.35), Color(0.2, 0.2, 0.22))
		U.part(n, "cyl", Vector3.ZERO, Vector3(0.04, 1.15, 0.04), Color(0.2, 0.2, 0.22))
		U.part(n, "cone", Vector3(0, 0.62, 0), Vector3(0.45, 0.3, 0.45), Color(1, 0.88, 0.6), true)
	elif look == "shelf":
		for x in [-0.42, 0.42]:
			U.part(n, "box", Vector3(x, 0, 0), Vector3(0.05, 1.4, 0.3), wood)
		for i in range(4):
			U.part(n, "box", Vector3(0, -0.67 + i * 0.44, 0), Vector3(0.85, 0.05, 0.3), wood)
			for k in range(4):
				if i < 3:
					U.part(n, "box", Vector3(-0.26 + k * 0.16, -0.5 + i * 0.44, 0), Vector3(0.1, 0.28, 0.2), Color.from_hsv((i * 4 + k) * 0.13, 0.6, 0.75))
	elif look == "bed":
		U.part(n, "box", Vector3(0, -0.08, 0), Vector3(1.1, 0.24, 1.9), wood)
		U.part(n, "box", Vector3(0, 0.1, 0.05), Vector3(1.04, 0.16, 1.78), Color(0.35, 0.5, 0.85))
		U.part(n, "box", Vector3(0, 0.22, -0.65), Vector3(0.8, 0.12, 0.38), Color.WHITE)
		U.part(n, "box", Vector3(0, 0.2, -0.93), Vector3(1.1, 0.65, 0.07), wood.darkened(0.2))
	elif look == "tv":
		U.part(n, "box", Vector3(0, 0.1, 0), Vector3(1.1, 0.65, 0.07), Color(0.04, 0.04, 0.05))
		U.part(n, "box", Vector3(0, 0.1, 0.04), Vector3(1.0, 0.57, 0.01), Color(0.1, 0.35, 0.75), true)
		U.part(n, "box", Vector3(0, -0.28, 0), Vector3(0.5, 0.04, 0.25), Color(0.15, 0.15, 0.17))
		U.part(n, "box", Vector3(0, -0.2, 0), Vector3(0.06, 0.16, 0.06), Color(0.15, 0.15, 0.17))
	elif look == "sink":
		U.part(n, "box", Vector3(0, -0.2, 0), Vector3(0.7, 0.6, 0.45), Color(0.85, 0.85, 0.88))
		U.part(n, "box", Vector3(0, 0.12, 0), Vector3(0.72, 0.05, 0.47), Color(0.97, 0.97, 1))
		U.part(n, "ball", Vector3(0, 0.1, 0.02), Vector3(0.4, 0.1, 0.28), Color(0.7, 0.85, 0.95))
		U.part(n, "cyl", Vector3(0, 0.25, -0.17), Vector3(0.03, 0.25, 0.03), Color(0.8, 0.8, 0.85))
		U.part(n, "box", Vector3(0, 0.34, -0.1), Vector3(0.03, 0.03, 0.2), Color(0.8, 0.8, 0.85))
	elif look == "toilet":
		U.part(n, "box", Vector3(0, -0.05, 0.05), Vector3(0.38, 0.35, 0.5), Color(0.96, 0.96, 1))
		U.part(n, "ball", Vector3(0, 0.15, 0.07), Vector3(0.4, 0.1, 0.5), Color(0.98, 0.98, 1))
		U.part(n, "box", Vector3(0, 0.15, -0.18), Vector3(0.4, 0.5, 0.16), Color(0.95, 0.95, 1))
	elif look == "bath":
		U.part(n, "box", Vector3(0, -0.1, 0), Vector3(0.8, 0.5, 1.7), Color(0.95, 0.95, 1))
		U.part(n, "box", Vector3(0, 0.12, 0), Vector3(0.62, 0.1, 1.52), Color(0.55, 0.78, 0.95))
		U.part(n, "cyl", Vector3(0, 0.3, -0.75), Vector3(0.03, 0.3, 0.03), Color(0.8, 0.8, 0.85))
	elif look == "fridge":
		U.part(n, "box", Vector3(0, 0.1, 0), Vector3(0.7, 1.7, 0.65), Color(0.9, 0.92, 0.95))
		U.part(n, "box", Vector3(0, 0.2, 0.331), Vector3(0.68, 0.01, 0.01), Color(0.4, 0.4, 0.45))
		U.part(n, "box", Vector3(0.28, 0.5, 0.35), Vector3(0.03, 0.4, 0.03), Color(0.5, 0.5, 0.55))
	elif look == "plant":
		U.part(n, "cyl", Vector3(0, -0.22, 0), Vector3(0.34, 0.32, 0.34), Color(0.7, 0.35, 0.2))
		for i in range(9):
			U.part(n, "ball", Vector3(cos(i * 2.4) * 0.14, 0.05 + i * 0.045, sin(i * 2.4) * 0.14), Vector3(0.22, 0.14, 0.22), Color(0.1, 0.5 + (i % 3) * 0.08, 0.2))
	return n

static func half(look: String) -> float:
	var heights := {"phone": 0.2, "sofa": 0.3, "chair": 0.3, "table": 0.31, "lamp": 0.6, "shelf": 0.7, "switch": 0.08, "bed": 0.2, "plant": 0.38, "tv": 0.38, "sink": 0.5, "toilet": 0.28, "bath": 0.35, "fridge": 0.95}
	return heights.get(look, 0.1)

# машина: кузов, наклонные стёкла, колёса с дисками, зеркала, фары. Нос смотрит в -Z.
static func car(parent: Node, color: Color, open := false) -> Dictionary:
	var n := U.node(parent)
	var dark := Color(0.09, 0.09, 0.1)
	var glass := Color(0.35, 0.55, 0.7, 0.55)
	U.capsule(n, Vector3(-0.72, 0.55, 0), 0.16, 3.7, color).rotation.x = PI / 2
	U.capsule(n, Vector3(0.72, 0.55, 0), 0.16, 3.7, color).rotation.x = PI / 2
	U.part(n, "box", Vector3(0, 0.5, 0), Vector3(1.45, 0.36, 3.55), color)
	U.part(n, "box", Vector3(0, 0.73, -1.25), Vector3(1.55, 0.14, 1.05), color).rotation.x = -0.08
	U.part(n, "box", Vector3(0, 0.74, 1.4), Vector3(1.55, 0.18, 0.7), color)
	U.part(n, "box", Vector3(0, 0.4, -1.84), Vector3(1.7, 0.22, 0.14), dark)
	U.part(n, "box", Vector3(0, 0.4, 1.84), Vector3(1.7, 0.22, 0.14), dark)
	U.part(n, "box", Vector3(0, 0.58, -1.87), Vector3(0.7, 0.14, 0.05), dark)
	if not open:
		U.part(n, "box", Vector3(0, 1.02, -0.55), Vector3(1.4, 0.04, 0.72), glass).rotation.x = 0.72
		U.part(n, "box", Vector3(0, 1.02, 0.95), Vector3(1.4, 0.04, 0.62), glass).rotation.x = -0.82
		U.part(n, "box", Vector3(0, 1.25, 0.2), Vector3(1.46, 0.09, 1.05), color)
		U.part(n, "box", Vector3(0, 1.0, 0.2), Vector3(1.48, 0.4, 0.98), glass)
		for x in [-0.74, 0.74]:
			U.part(n, "box", Vector3(x, 1.01, 0.25), Vector3(0.05, 0.46, 0.08), color)
	else:
		U.part(n, "box", Vector3(0, 0.95, -0.7), Vector3(1.4, 0.34, 0.03), glass).rotation.x = 0.3
	for x in [-0.74, 0.74]:
		U.part(n, "box", Vector3(x, 0.62, 0.15), Vector3(0.02, 0.3, 0.015), dark)
		U.part(n, "box", Vector3(x, 0.62, -0.6), Vector3(0.02, 0.3, 0.015), dark)
		U.part(n, "box", Vector3(x * 1.03, 0.78, -0.35), Vector3(0.07, 0.05, 0.12), color.darkened(0.2))
	if open:
		for z in [-0.1, 0.2]:
			U.part(n, "box", Vector3(0, 0.75, z), Vector3(0.9, 0.12, 0.36), Color(0.2, 0.2, 0.24))
		U.part(n, "box", Vector3(0, 0.93, 0.35), Vector3(0.9, 0.4, 0.1), Color(0.2, 0.2, 0.24))
		U.part(n, "cyl", Vector3(-0.3, 0.98, -0.5), Vector3(0.34, 0.025, 0.34), dark).rotation.x = 0.9
	U.part(n, "box", Vector3(0, 0.62, 1.9), Vector3(0.5, 0.1, 0.03), Color(0.9, 0.9, 0.92))
	var wheels := []
	for x in [-0.86, 0.86]:
		U.part(n, "box", Vector3(x * 1.08, 0.88, -0.6), Vector3(0.18, 0.12, 0.1), color)
		U.part(n, "box", Vector3(x * 0.99, 0.62, 0.25), Vector3(0.02, 0.05, 0.22), Color(0.8, 0.8, 0.85))
		for z in [-1.2, 1.2]:
			var w := U.node(n, Vector3(x, 0.36, z))
			U.part(w, "cyl", Vector3.ZERO, Vector3(0.72, 0.24, 0.72), dark).rotation.z = PI / 2
			U.part(w, "cyl", Vector3(signf(x) * 0.11, 0, 0), Vector3(0.44, 0.05, 0.44), Color(0.75, 0.77, 0.82)).rotation.z = PI / 2
			for k in range(3):
				U.part(w, "box", Vector3(signf(x) * 0.14, 0, 0), Vector3(0.02, 0.38, 0.06), Color(0.4, 0.42, 0.46)).rotation.x = k * PI / 3
			wheels.append(w)
	for x in [-0.55, 0.55]:
		U.part(n, "ball", Vector3(x, 0.6, -1.84), Vector3(0.36, 0.17, 0.12), Color(1, 0.95, 0.75), true)
		U.part(n, "box", Vector3(x, 0.62, 1.9), Vector3(0.36, 0.13, 0.03), Color(1, 0.12, 0.08), true)
	return {"root": n, "wheels": wheels}

# обычная машина, спорткар или внедорожник
static func car_variant(parent: Node, color: Color, style: int, open := false) -> Dictionary:
	var model := car(parent, color, open)
	if style == 1:
		model["root"].scale = Vector3(1.05, 0.85, 1.1)
		U.part(model["root"], "box", Vector3(0, 1.12, 1.78), Vector3(1.6, 0.05, 0.3), Color(0.08, 0.08, 0.1))
		for x in [-0.6, 0.6]:
			U.part(model["root"], "box", Vector3(x, 0.95, 1.78), Vector3(0.05, 0.3, 0.1), Color(0.08, 0.08, 0.1))
	elif style == 2:
		model["root"].scale = Vector3(1.12, 1.18, 1.0)
		U.part(model["root"], "box", Vector3(0, 1.58, 0.2), Vector3(1.3, 0.04, 1.1), Color(0.1, 0.1, 0.12))
	return model

# электросамокат: начало координат на земле, нос в -Z; "Pivot" наклоняется для wheelie вокруг задней оси
static func scooter(parent: Node, color: Color) -> Node3D:
	var root := U.node(parent)
	var pivot := U.node(root, Vector3(0, 0, 0.45))
	pivot.name = "Pivot"
	var dark := Color(0.08, 0.08, 0.1)
	U.part(pivot, "box", Vector3(0, 0.17, -0.45), Vector3(0.3, 0.07, 1.1), color)
	U.part(pivot, "box", Vector3(0, 0.2, -0.45), Vector3(0.26, 0.012, 0.9), Color(0.2, 0.2, 0.22))
	U.part(pivot, "cyl", Vector3(0, 0.62, -1.0), Vector3(0.05, 0.95, 0.05), Color(0.7, 0.7, 0.75)).rotation.x = 0.12
	U.part(pivot, "box", Vector3(0, 1.07, -1.04), Vector3(0.6, 0.04, 0.04), dark)
	for x in [-0.3, 0.3]:
		U.part(pivot, "cyl", Vector3(x, 1.07, -1.04), Vector3(0.045, 0.14, 0.045), Color(0.9, 0.2, 0.2)).rotation.z = PI / 2
	U.part(pivot, "box", Vector3(0, 0.95, -1.06), Vector3(0.12, 0.08, 0.03), Color(0.2, 0.9, 0.4), true)
	for z in [0.0, -1.1]:
		var wheel := U.part(pivot, "cyl", Vector3(0, 0.14, z), Vector3(0.3, 0.1, 0.3), dark)
		wheel.rotation.z = PI / 2
		U.part(pivot, "cyl", Vector3(0, 0.14, z), Vector3(0.15, 0.12, 0.15), Color(0.8, 0.82, 0.88)).rotation.z = PI / 2
	U.part(pivot, "box", Vector3(0, 0.3, 0.1), Vector3(0.22, 0.04, 0.4), color.darkened(0.2))
	return root

const CAR_COLORS := {"car_red": Color(0.85, 0.1, 0.1), "car_blue": Color(0.1, 0.3, 0.85), "car_gold": Color(0.95, 0.72, 0.1), "car_black": Color(0.1, 0.1, 0.12)}
const CAR_STYLES := {"car_red": 0, "car_blue": 0, "car_gold": 1, "car_black": 2}

# купленный транспорт: открытая машина или самокат
static func owned(kind: String, parent: Node) -> Node3D:
	if kind.begins_with("scooter"):
		return scooter(parent, Color(0.95, 0.4, 0.1) if kind == "scooter_1" else Color(0.15, 0.7, 0.9))
	var n := U.node(parent)
	car_variant(n, CAR_COLORS.get(kind, Color.GRAY), CAR_STYLES.get(kind, 0), true)
	return n

# картинка на коробке (рисуется tools/make_boxes.py)
static func _picture(parent: Node3D, look: String, pos: Vector3, tilt: float) -> void:
	var path := "res://art/%s.png" % look
	var q := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.33, 0.195) if tilt == 0.0 else Vector2(0.34, 0.2)
	q.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	q.material_override = m
	q.position = pos
	q.rotation.x = tilt
	parent.add_child(q)
