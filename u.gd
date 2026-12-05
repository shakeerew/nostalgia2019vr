extends RefCounted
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
			s.radial_segments = 24
			s.rings = 12
			m = s
		else:
			var c := CylinderMesh.new()
			c.top_radius = 0.0 if kind == "cone" else 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 20
			c.rings = 0
			m = c
		meshes[kind] = m
	return meshes[kind]

static func capsule(parent: Node, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 20
	m.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi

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

# Горилла без ног. Возвращает корень и части для анимации.
static func gorilla(parent: Node, fur: Color, own := false) -> Dictionary:
	var root := node(parent)
	var skin := fur.lerp(Color(0.75, 0.6, 0.5), 0.45)
	capsule(root, Vector3(0, -0.45, 0.08), 0.15, 0.56, fur)
	part(root, "ball", Vector3(0, -0.28, 0.07), Vector3(0.48, 0.24, 0.27), fur)
	var head := node(root)
	var bits := [
		part(head, "ball", Vector3(0, 0, 0.02), Vector3(0.36, 0.38, 0.34), fur),
		part(head, "ball", Vector3(0, -0.01, -0.11), Vector3(0.27, 0.24, 0.12), skin),
		part(head, "ball", Vector3(0, -0.08, -0.15), Vector3(0.19, 0.12, 0.12), skin),
		part(head, "box", Vector3(0, 0.07, -0.16), Vector3(0.24, 0.035, 0.05), fur),
	]
	for x in [-0.065, 0.065]:
		bits.append(part(head, "ball", Vector3(x, 0.03, -0.165), Vector3.ONE * 0.045, Color.BLACK))
		bits.append(part(head, "ball", Vector3(x * 0.4, -0.06, -0.21), Vector3.ONE * 0.022, Color.BLACK))
		bits.append(part(head, "ball", Vector3(x * 2.8, 0.02, 0.02), Vector3(0.07, 0.11, 0.07), skin))
	var arms := []
	if own:
		for b in bits:
			b.layers = 2  # свою голову видит только камера телефона
	else:
		for side in [-1.0, 1.0]:
			var arm := node(root, Vector3(side * 0.34, -0.3, 0.05))
			capsule(arm, Vector3(side * 0.03, -0.26, 0), 0.055, 0.58, fur)
			part(arm, "ball", Vector3(side * 0.06, -0.6, -0.03), Vector3(0.12, 0.11, 0.14), skin)
			arms.append(arm)
	return {"root": root, "head": head, "arms": arms}
