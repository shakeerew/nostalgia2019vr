extends RefCounted
const FX = preload("res://fx.gd")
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
	var l := Label3D.new()
	l.text = t
	l.font_size = 64
	l.outline_size = 10
	l.pixel_size = height / 64.0
	l.modulate = color
	l.position = pos
	l.rotation_degrees.y = rot_y
	parent.add_child(l)
	return l

# Горилла без ног (свой дизайн). Возвращает корень и части для анимации.
static func gorilla(parent: Node, fur: Color, own := false) -> Dictionary:
	var root := node(parent)
	var skin := Color(0.23, 0.19, 0.19).lerp(fur, 0.15)
	var hair := fur_mat(fur)
	capsule(root, Vector3(0, -0.47, 0.07), 0.115, 0.52, fur).material_override = hair
	var chest := part(root, "ball", Vector3(0, -0.3, 0.07), Vector3(0.42, 0.22, 0.22), fur)
	chest.material_override = hair
	part(root, "cyl", Vector3(0, -0.2, 0.05), Vector3(0.22, 0.05, 0.2), Color(0.85, 0.1, 0.12))
	part(root, "box", Vector3(0.05, -0.28, -0.06), Vector3(0.06, 0.15, 0.025), Color(0.85, 0.1, 0.12))
	var head := node(root)
	var skull := part(head, "ball", Vector3(0, 0, 0.02), Vector3(0.3, 0.33, 0.3), fur)
	skull.material_override = hair
	var crest := capsule(head, Vector3(0, 0.16, 0.04), 0.045, 0.2, fur)
	crest.material_override = hair
	crest.rotation.x = PI / 2
	var bits := [skull, crest,
		part(head, "box", Vector3(0, 0.0, -0.11), Vector3(0.19, 0.12, 0.06), skin),
		part(head, "box", Vector3(0, 0.065, -0.14), Vector3(0.23, 0.045, 0.05), skin.darkened(0.3)),
		part(head, "ball", Vector3(0, -0.075, -0.13), Vector3(0.18, 0.11, 0.13), skin),
		part(head, "box", Vector3(0, -0.095, -0.19), Vector3(0.09, 0.012, 0.015), Color.BLACK),
	]
	for x in [-0.052, 0.052]:
		bits.append(part(head, "ball", Vector3(x, 0.025, -0.14), Vector3(0.04, 0.028, 0.02), Color(1.0, 0.75, 0.2)))
		bits.append(part(head, "ball", Vector3(x, 0.025, -0.151), Vector3.ONE * 0.017, Color.BLACK))
		bits.append(part(head, "ball", Vector3(x * 0.4, -0.055, -0.19), Vector3.ONE * 0.018, Color.BLACK))
		bits.append(part(head, "ball", Vector3(x * 3.0, 0.02, 0.03), Vector3(0.05, 0.08, 0.05), skin))
	var arms := []
	if own:
		for b in bits:
			b.layers = 2  # свою голову видит только камера телефона
	else:
		for side in [-1.0, 1.0]:
			var arm := node(root, Vector3(side * 0.22, -0.3, 0.06))
			var limb := capsule(arm, Vector3(side * 0.09, -0.27, 0), 0.052, 0.64, fur)
			limb.material_override = hair
			limb.rotation.z = side * 0.32
			part(arm, "ball", Vector3(side * 0.18, -0.57, -0.01), Vector3(0.1, 0.13, 0.075), skin)
			for k in range(3):
				capsule(arm, Vector3(side * (0.158 + k * 0.022), -0.635, -0.012), 0.016, 0.095, skin)
			arms.append(arm)
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 16.0 if mi.scale.x < 0.12 else 55.0
	return {"root": root, "head": head, "arms": arms}
