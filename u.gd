extends RefCounted
const FX = preload("res://fx.gd")
const TwoSided = preload("res://label.gd")
# Помощники для построения моделей. Статичная геометрия собирается в MultiMesh (мало draw calls).

static var mats := {}
static var meshes := {}

static func mat(color: Color, unshaded := false) -> StandardMaterial3D:
	var key := color.to_html() + str(unshaded)
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		if unshaded:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mats[key] = m
	return mats[key]

static func shape(kind: String) -> Mesh:
	if not meshes.has(kind):
		var m: Mesh
		if kind == "box":
			m = BoxMesh.new()
		elif kind == "ball":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 40
			s.rings = 20
			m = s
		else:
			var c := CylinderMesh.new()
			c.top_radius = 0.0 if kind == "cone" else 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 32
			c.rings = 0
			m = c
		meshes[kind] = m
	return meshes[kind]

static func fur_mat(color: Color) -> StandardMaterial3D:
	var key := "fur" + color.to_html()
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.albedo_texture = FX.texture("fur")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 4.0
		m.roughness = 1.0
		mats[key] = m
	return mats[key]

static func capsule(parent: Node, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 40
	m.rings = 12
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi

# упрощённые копии для тысяч деталей города
static func low_shape(kind: String) -> Mesh:
	var key := "low_" + kind
	if not meshes.has(key):
		var m: Mesh = shape(kind).duplicate()
		if m is SphereMesh:
			m.radial_segments = 16
			m.rings = 8
		elif m is CylinderMesh:
			m.radial_segments = 16
		meshes[key] = m
	return meshes[key]

static func part(parent: Node, kind: String, pos: Vector3, size: Vector3, color: Color, unshaded := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape(kind)
	mi.material_override = mat(color, unshaded)
	mi.position = pos
	mi.scale = size
	parent.add_child(mi)
	return mi

static func node(parent: Node, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

static func solid(parent: Node, pos: Vector3, size: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	sb.add_child(cs)
	sb.position = pos
	parent.add_child(sb)
	return sb

static func text(parent: Node, t: String, pos: Vector3, height: float, color := Color.WHITE, rot_y := 0.0) -> Label3D:
	var l := TwoSided.new()
	l.font = TwoSided.game_font()
	l.text = t
	l.font_size = 64
	l.outline_size = 10
	l.pixel_size = height / 64.0
	l.modulate = color
	l.position = pos
	l.rotation_degrees.y = rot_y
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.visibility_range_end = clampf(height * 70.0, 14.0, 130.0)
	parent.add_child(l)
	return l

# уменьшает текст, если он шире заданного
static func fit(l: Label3D, width: float) -> void:
	var wide: float = l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size
	if wide > width:
		l.pixel_size *= width / wide

# Горилла без ног (свой дизайн). Возвращает корень и части для анимации.
static func gorilla(parent: Node, fur: Color, own := false, legs := false) -> Dictionary:
	var root := node(parent)
	var skin := Color(0.23, 0.19, 0.19).lerp(fur, 0.15)
	var face := Color(0.78, 0.62, 0.5).lerp(fur, 0.2)
	var hair := fur_mat(fur)
	# круглое туловище и короткая шея
	part(root, "ball", Vector3(0, -0.3, 0.06), Vector3(0.4, 0.44, 0.34), fur).material_override = hair
	part(root, "ball", Vector3(0, -0.3, -0.05), Vector3(0.27, 0.3, 0.14), face.lightened(0.1))
	var head := node(root)
	var skull := part(head, "ball", Vector3(0, 0, 0.02), Vector3(0.33, 0.31, 0.31), fur)
	skull.material_override = hair
	var tuft := part(head, "ball", Vector3(0, 0.15, 0.0), Vector3(0.1, 0.08, 0.1), fur)
	tuft.material_override = hair
	var bits := [skull, tuft,
		part(head, "ball", Vector3(0, -0.06, -0.11), Vector3(0.2, 0.15, 0.1), face),
		part(head, "ball", Vector3(0, -0.035, -0.17), Vector3(0.045, 0.03, 0.02), Color(0.12, 0.08, 0.08)),
		part(head, "ball", Vector3(0, -0.105, -0.155), Vector3(0.07, 0.014, 0.02), Color(0.35, 0.12, 0.12)),
	]
	for x in [-0.062, 0.062]:
		bits.append(part(head, "ball", Vector3(x, 0.04, -0.12), Vector3(0.1, 0.11, 0.06), Color.WHITE))
		bits.append(part(head, "ball", Vector3(x * 0.95, 0.04, -0.152), Vector3(0.06, 0.07, 0.03), Color(0.08, 0.05, 0.04)))
		bits.append(part(head, "ball", Vector3(x * 0.8, 0.065, -0.17), Vector3.ONE * 0.018, Color.WHITE))
		bits.append(part(head, "ball", Vector3(x * 1.9, -0.05, -0.12), Vector3(0.05, 0.03, 0.02), Color(0.95, 0.55, 0.55)))
		bits.append(part(head, "ball", Vector3(x * 2.6, 0.02, 0.03), Vector3(0.07, 0.07, 0.04), face))
	var arms := []
	if own:
		for bit in bits:
			bit.layers = 2  # свою голову видит только камера телефона
	else:
		for side in [-1.0, 1.0]:
			var arm := node(root, Vector3(side * 0.22, -0.2, 0.06))
			var limb := capsule(arm, Vector3(side * 0.07, -0.2, 0), 0.075, 0.5, fur)
			limb.material_override = hair
			limb.rotation.z = side * 0.3
			part(arm, "ball", Vector3(side * 0.15, -0.43, -0.01), Vector3(0.13, 0.13, 0.12), fur).material_override = hair
			for k in range(3):
				part(arm, "ball", Vector3(side * (0.13 + k * 0.03), -0.5, -0.03 + k * 0.012), Vector3.ONE * 0.04, skin)
			arms.append(arm)
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 45.0 if mi.scale.x < 0.12 else 160.0
	var leg_nodes := []
	if legs and not own:
		for side in [-1.0, 1.0]:
			var leg := node(root, Vector3(side * 0.1, -0.5, 0.04))
			capsule(leg, Vector3(0, -0.25, 0), 0.075, 0.5, fur).material_override = hair
			part(leg, "ball", Vector3(0, -0.52, -0.04), Vector3(0.15, 0.1, 0.22), skin)
			leg_nodes.append(leg)
	return {"root": root, "head": head, "arms": arms, "legs": leg_nodes}

# ---------- стиль: цвет шерсти и одежда ----------
const SKINS := [Color(0.17, 0.14, 0.13), Color(0.94, 0.93, 0.9), Color(0.07, 0.07, 0.08), Color(0.45, 0.46, 0.5), Color(0.76, 0.77, 0.8)]
const SKIN_NAMES := ["Обычный", "Белый", "Чёрный", "Серый", "Серо-белый"]
const COATS := [Color(0.8, 0.15, 0.15), Color(0.15, 0.35, 0.8), Color(0.2, 0.6, 0.3), Color(0.95, 0.75, 0.15)]
const COAT_NAMES := ["нет", "красная", "синяя", "зелёная", "жёлтая"]
const HAT_NAMES := ["нет", "красная шапка", "синяя шапка", "чёрная кепка", "ушанка"]

static func recolor(root: Node, from: Color, to: Color) -> void:
	var all := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		all.append(root)
	for mi in all:
		var m = mi.material_override
		if m is StandardMaterial3D and m.albedo_color.is_equal_approx(from):
			mi.material_override = fur_mat(to) if m.albedo_texture != null else mat(to)

# куртка и шапка на горилле из gorilla(). own: одежда видна только в «своей» камере-слое головы
static func dress(g: Dictionary, jacket: int, hat: int, own := false) -> void:
	var nodes: Array = [g["root"], g["head"]] + g["arms"]
	for n in nodes:
		var old = n.get_node_or_null("Clothes")
		if old:
			n.remove_child(old)
			old.queue_free()
	if jacket > 0:
		var col: Color = COATS[(jacket - 1) % COATS.size()]
		var c := node(g["root"])
		c.name = "Clothes"
		part(c, "ball", Vector3(0, -0.3, 0.06), Vector3(0.44, 0.48, 0.38), col)
		part(c, "box", Vector3(0, -0.3, -0.12), Vector3(0.03, 0.4, 0.012), col.lightened(0.35))
		for arm in g["arms"]:
			var s := node(arm)
			s.name = "Clothes"
			var side := signf(arm.position.x)
			capsule(s, Vector3(side * 0.07, -0.2, 0), 0.085, 0.42, col).rotation.z = side * 0.3
	if hat > 0:
		var h := node(g["head"])
		h.name = "Clothes"
		var parts: Array = []
		if hat == 1 or hat == 2:
			var col2 := Color(0.85, 0.15, 0.2) if hat == 1 else Color(0.15, 0.35, 0.85)
			parts.append(part(h, "ball", Vector3(0, 0.12, 0.03), Vector3(0.34, 0.24, 0.34), col2))
			parts.append(part(h, "ball", Vector3(0, 0.25, 0.03), Vector3.ONE * 0.08, Color.WHITE))
			parts.append(part(h, "cyl", Vector3(0, 0.05, 0.03), Vector3(0.345, 0.05, 0.345), col2.lightened(0.3)))
		elif hat == 3:
			parts.append(part(h, "ball", Vector3(0, 0.1, 0.03), Vector3(0.33, 0.2, 0.33), Color(0.1, 0.1, 0.12)))
			parts.append(part(h, "box", Vector3(0, 0.085, -0.17), Vector3(0.22, 0.02, 0.14), Color(0.1, 0.1, 0.12)))
		else:
			var fur := Color(0.45, 0.3, 0.18)
			parts.append(part(h, "ball", Vector3(0, 0.13, 0.03), Vector3(0.36, 0.22, 0.36), fur))
			for x in [-0.17, 0.17]:
				parts.append(part(h, "box", Vector3(x, 0.02, 0.04), Vector3(0.06, 0.2, 0.14), fur))
		if own:
			for p in parts:
				p.layers = 2
