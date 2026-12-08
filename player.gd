extends CharacterBody3D
# Передвижение руками с инерцией и руки с тремя пальцами.
const U = preload("res://u.gd")
const FX = preload("res://fx.gd")
const GRAVITY := 8.0
const MAX_SPEED := 9.5
const BOOST := 1.35
const REACH := 0.07
const ARM_LENGTH := 1.35
const SPAWN := Vector3(0, 0.1, 2)

var origin: XROrigin3D
var camera: XRCamera3D
var shape_node: CollisionShape3D
var torso: Dictionary
var fur_now := Color(0.17, 0.14, 0.13)
var skin_now := Color(0.42, 0.31, 0.27)
var hands: Array = []
var history: Array = []
var was_touching := false
var frozen := false
var turned := false
var driving := false

func _ready() -> void:
	position = SPAWN
	collision_layer = 2
	collision_mask = 5
	floor_stop_on_slope = false
	floor_snap_length = 0.0
	shape_node = CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.25
	shape_node.shape = s
	add_child(shape_node)
	origin = XROrigin3D.new()
	add_child(origin)
	camera = XRCamera3D.new()
	camera.position.y = 1.2
	camera.cull_mask = 0xFFFFF & ~2
	camera.far = 650.0
	origin.add_child(camera)
	var fur := Color(0.17, 0.14, 0.13)
	for i in range(2):
		var tracker := "left_hand" if i == 0 else "right_hand"
		var grip := XRController3D.new()
		grip.tracker = tracker
		grip.pose = &"grip"
		origin.add_child(grip)
		var aim := XRController3D.new()
		aim.tracker = tracker
		aim.pose = &"aim"
		origin.add_child(aim)
		var side := -1.0 if i == 0 else 1.0
		grip.position = Vector3(side * 0.3, 0.8, -0.3)
		aim.position = grip.position
		var model := U.node(get_parent_node_3d())
		var skin := Color(0.42, 0.31, 0.27)
		U.part(model, "ball", Vector3(0, 0, -0.005), Vector3(0.105, 0.056, 0.12), skin)
		U.part(model, "ball", Vector3(0, 0.009, 0.01), Vector3(0.11, 0.058, 0.12), fur)
		U.capsule(model, Vector3(0, 0, 0.065), 0.034, 0.11, fur).rotation.x = PI / 2
		var index := _finger(model, Vector3(-side * 0.024, 0, -0.04), side * 0.05)
		var middle := _finger(model, Vector3(side * 0.024, 0, -0.04), -side * 0.05)
		var thumb := _finger(model, Vector3(-side * 0.036, -0.008, 0.018), side * 0.75)
		var arm := U.part(get_parent_node_3d(), "cyl", Vector3.ZERO, Vector3.ONE, fur)
		arm.mesh = U.shape("cyl")
		hands.append({"side": side, "grip": grip, "aim": aim, "model": model, "arm": arm,
			"fingers": [thumb, index, middle], "curl": [0.0, 0.0, 0.0],
			"touch": false, "anchor": Vector3.ZERO, "normal": Vector3.UP,
			"grip_down": false, "trigger_down": false, "held": null})
	torso = U.gorilla(get_parent_node_3d(), fur, true)
	for h in hands:
		h["arm"].material_override = U.fur_mat(fur)

# шерсть, куртка и шапка (стиль из телефона)
func set_style(skin: int, jacket: int, hat: int) -> void:
	var c: Color = U.SKINS[skin % U.SKINS.size()]
	var s := c.lerp(Color(0.5, 0.38, 0.33), 0.3)
	var roots: Array = [torso["root"]]
	for h in hands:
		roots += [h["model"], h["arm"]]
	for r in roots:
		U.recolor(r, fur_now, c)
		U.recolor(r, skin_now, s)
	fur_now = c
	skin_now = s
	U.dress(torso, jacket, hat, true)

func _finger(parent: Node3D, pos: Vector3, yaw: float) -> Array:
	var skin := Color(0.42, 0.31, 0.27)
	var a := U.node(parent, pos)
	a.rotation.y = yaw
	U.capsule(a, Vector3(0, 0, -0.024), 0.0185, 0.086, skin).rotation.x = PI / 2
	var b := U.node(a, Vector3(0, 0, -0.052))
	U.part(b, "ball", Vector3.ZERO, Vector3.ONE * 0.0368, skin)
	U.capsule(b, Vector3(0, 0, -0.022), 0.0172, 0.078, skin).rotation.x = PI / 2
	return [a, b]

# виртуальная рука длиннее настоящей, считается от плеча
func hand_pos(h: Dictionary) -> Vector3:
	var head := camera.global_position
	var right := camera.global_basis.x
	right.y = 0
	var shoulder: Vector3 = head + right.normalized() * (h["side"] * 0.2) + Vector3(0, -0.22, 0)
	var real: Vector3 = h["grip"].global_position
	return shoulder + (real - shoulder) * ARM_LENGTH

func fingertip(h: Dictionary) -> Vector3:
	return h["model"].to_global(Vector3(-h["side"] * 0.028, 0, -0.14))

func buzz(h: Dictionary, power := 0.4, time := 0.06) -> void:
	h["grip"].trigger_haptic_pulse("haptic", 0.0, power, time, 0.0)

func reset_motion() -> void:
	velocity = Vector3.ZERO
	history.clear()
	was_touching = false
	for h in hands:
		h["touch"] = false

func _physics_process(delta: float) -> void:
	if frozen:
		return
	shape_node.position = to_local(camera.global_position) + Vector3(0, -0.5, 0)
	_snap_turn()
	var space := get_world_3d().direct_space_state
	var move := Vector3.ZERO
	var count := 0
	for h in hands:
		var grip: XRController3D = h["grip"]
		var p := hand_pos(h)
		if not grip.get_has_tracking_data():
			h["touch"] = false
			continue
		if h["touch"]:
			var diff: Vector3 = h["anchor"] - p
			# рука уходит от поверхности: сразу отпускаем, чтобы не тянуло вниз
			if diff.dot(h["normal"]) < -0.004 or diff.length() > 0.6:
				h["touch"] = false
			else:
				move += diff
				count += 1
		else:
			var from := camera.global_position
			var q := PhysicsRayQueryParameters3D.create(from, p + (p - from).normalized() * REACH, 5)
			var hit := space.intersect_ray(q)
			if hit:
				h["touch"] = true
				h["normal"] = hit.normal
				h["anchor"] = hit.position + hit.normal * REACH
				move += h["anchor"] - p
				count += 1
				buzz(h, 0.3, 0.04)
				FX.play(get_parent_node_3d(), "step", h["anchor"], -8.0)
	if count > 0:
		velocity = (move / count / delta).limit_length(MAX_SPEED)
		move_and_slide()
		history.append(velocity)
		if history.size() > 6:
			history.pop_front()
		was_touching = true
	else:
		if was_touching:
			# толчок: берём самую быструю часть последнего взмаха
			var sum := Vector3.ZERO
			for v in history:
				sum += v
			var avg: Vector3 = sum / maxi(history.size(), 1)
			if avg.length() > 0.8:
				velocity = (avg * BOOST).limit_length(MAX_SPEED)
			history.clear()
			was_touching = false
		velocity.y -= GRAVITY * delta
		move_and_slide()
		_bounce()
		if is_on_floor():
			velocity.x = move_toward(velocity.x, 0, 6 * delta)
			velocity.z = move_toward(velocity.z, 0, 6 * delta)
	if position.y < -20:  # подземная парковка на -12 м
		position = SPAWN
		reset_motion()

func _bounce() -> void:
	var feet := camera.global_position + Vector3(0, -0.75, 0)
	for area in get_parent_node_3d().trampolines:
		if area.has_point(feet) and velocity.y <= 0.5 and is_on_floor():
			velocity.y = 8.5
			FX.play(get_parent_node_3d(), "open", feet, -8.0)

# Поворот правым стиком на 30 градусов вокруг головы
func _snap_turn() -> void:
	var x: float = hands[1]["grip"].get_vector2("primary").x
	if absf(x) < 0.4:
		turned = false
	elif absf(x) > 0.7 and not turned:
		turned = true
		var pivot := camera.global_position
		var angle := -signf(x) * PI / 6
		global_position = pivot + (global_position - pivot).rotated(Vector3.UP, angle)
		rotate_y(angle)
		for h in hands:
			h["touch"] = false
		velocity = velocity.rotated(Vector3.UP, angle)
		history.clear()

func _process(delta: float) -> void:
	var head := camera.global_position
	var root: Node3D = torso["root"]
	root.global_position = head
	root.rotation.y = lerp_angle(root.rotation.y, camera.global_rotation.y, minf(delta * 10, 1))
	torso["head"].global_basis = camera.global_basis
	for h in hands:
		var grip: XRController3D = h["grip"]
		var pos: Vector3 = h["anchor"] if h["touch"] else hand_pos(h)
		var model: Node3D = h["model"]
		model.global_position = pos
		var s: float = h["side"]
		model.global_basis = grip.global_basis.orthonormalized() * Basis(Vector3(0, 0, s), Vector3(s, 0, 0), Vector3(0, 1, 0))
		var thumb_on := grip.is_button_pressed("by_button") or grip.is_button_pressed("ax_button")
		var want := [1.0 if thumb_on else 0.0, grip.get_float("trigger"), grip.get_float("grip")]
		for i in range(3):
			h["curl"][i] = lerpf(h["curl"][i], want[i], minf(delta * 18, 1))
			var f: Array = h["fingers"][i]
			f[0].rotation.x = -h["curl"][i] * 1.2
			f[1].rotation.x = -h["curl"][i] * 1.4
		var shoulder := root.to_global(Vector3(h["side"] * 0.28, -0.32, 0.08))
		var dir := model.to_global(Vector3(0, 0, 0.07)) - shoulder
		if dir.length() > 0.05:
			var y := dir.normalized()
			var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			h["arm"].global_transform = Transform3D(Basis(x * 0.085, dir, x.cross(y) * 0.085), shoulder + dir * 0.5)
