extends Node3D
# Живность и небо: собаки, птицы, облака, сугробы.
const U = preload("res://u.gd")
const FX = preload("res://fx.gd")

var world: Node3D
var dogs: Array = []
var birds: Array = []
var clouds: Node3D
var clock := 0.0

func _ready() -> void:
	var colors := [Color(0.55, 0.35, 0.18), Color(0.9, 0.85, 0.75), Color(0.2, 0.18, 0.17), Color(0.75, 0.5, 0.2)]
	var spots := [Vector3(-9, 0, -6), Vector3(10, 0, 14), Vector3(-30, 0, 26), Vector3(30, 0, -6), Vector3(-55, 0, 40),
		Vector3(60, 0, 40), Vector3(0, 0, 150), Vector3(-60, 0, 152), Vector3(75, 0, 24), Vector3(-80, 0, -45),
		Vector3(670, 0, 10), Vector3(730, 0, 15), Vector3(700, 0, 45), Vector3(660, 0, -20), Vector3(740, 0, -20), Vector3(700, 0, 90)]
	for i in range(spots.size()):
		_dog(spots[i], colors[i % 4], i)
	for i in range(18):
		var b := U.node(self)
		U.part(b, "ball", Vector3.ZERO, Vector3(0.14, 0.12, 0.28), Color(0.2, 0.22, 0.28))
		U.part(b, "cone", Vector3(0, 0, -0.17), Vector3(0.06, 0.1, 0.06), Color(1, 0.65, 0.1)).rotation.x = -PI / 2
		var wings := []
		for side in [-1.0, 1.0]:
			var w := U.node(b)
			U.part(w, "box", Vector3(side * 0.2, 0, 0), Vector3(0.38, 0.015, 0.14), Color(0.3, 0.33, 0.4))
			wings.append(w)
		birds.append({"node": b, "wings": wings, "center": Vector3(700 + (i % 6) * 25.0 - 60, 8.0 + (i % 5) * 2.0, (i % 3) * 40.0 - 30), "phase": i * 1.1}) if i >= 14 else birds.append({"node": b, "wings": wings, "center": Vector3((i % 6) * 35.0 - 88, 8.0 + (i % 5) * 2.0, (i % 3) * 40.0 - 30), "phase": i * 1.3})
	clouds = U.node(self)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var puffs := MultiMesh.new()
	puffs.transform_format = MultiMesh.TRANSFORM_3D
	puffs.mesh = U.shape("ball")
	puffs.instance_count = 84
	for i in range(14):
		var c := Vector3(rng.randf_range(-170, 170), rng.randf_range(48, 62), rng.randf_range(-170, 170))
		for k in range(6):
			var s := rng.randf_range(7, 13)
			puffs.set_instance_transform(i * 6 + k, Transform3D(Basis.from_scale(Vector3(s, s * 0.45, s * 0.8)), c + Vector3(k * 4.5 - 11, rng.randf_range(-1, 1), rng.randf_range(-3, 3))))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = puffs
	mi.material_override = U.mat(Color(1, 1, 1, 0.75), true)
	clouds.add_child(mi)
	_drifts()

func _drifts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2019
	var made := 0
	while made < 220:
		var p := Vector3(rng.randf_range(-150, 150), 0, rng.randf_range(-150, 190))
		var s := rng.randf_range(0.8, 2.6)
		if world.is_free(p, s):
			world.st("ball", p, Vector3(s, s * 0.35, s * 0.75), Color(0.97, 0.98, 1.0), false, false, "snow")
			made += 1

func _dog(pos: Vector3, color: Color, i: int) -> void:
	var d := U.node(self, pos)
	U.capsule(d, Vector3(0, 0.36, 0.02), 0.13, 0.56, color).rotation.x = PI / 2
	U.part(d, "ball", Vector3(0, 0.55, -0.3), Vector3(0.24, 0.23, 0.24), color)
	U.part(d, "box", Vector3(0, 0.51, -0.44), Vector3(0.11, 0.09, 0.14), color.lightened(0.2))
	U.part(d, "ball", Vector3(0, 0.54, -0.52), Vector3.ONE * 0.05, Color.BLACK)
	for x in [-0.07, 0.07]:
		U.part(d, "cone", Vector3(x, 0.69, -0.28), Vector3(0.08, 0.13, 0.06), color.darkened(0.3))
		U.part(d, "ball", Vector3(x * 0.7, 0.59, -0.41), Vector3.ONE * 0.03, Color.BLACK)
	var legs := []
	for x in [-0.09, 0.09]:
		for z in [-0.17, 0.2]:
			var leg := U.node(d, Vector3(x, 0.3, z))
			U.capsule(leg, Vector3(0, -0.15, 0), 0.037, 0.3, color)
			legs.append(leg)
	var tail := U.node(d, Vector3(0, 0.43, 0.28))
	U.capsule(tail, Vector3(0, 0.1, 0.04), 0.028, 0.24, color).rotation.x = 0.4
	for mi in d.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 50.0
	dogs.append({"node": d, "home": pos, "legs": legs, "tail": tail, "phase": i * 1.9, "bark": 0.0})

func _process(delta: float) -> void:
	clock = fposmod(world.now(), 100000.0)
	var me: Vector3 = world.player.camera.global_position
	for d in dogs:
		var node: Node3D = d["node"]
		var near := node.position.distance_to(me) < 3.0
		var a: float = clock * 0.35 + d["phase"]
		var goal: Vector3 = d["home"] + Vector3(cos(a) * 2.5, 0, sin(a) * 2.0)
		var ahead: Vector3 = Vector3(-sin(a) * 2.5, 0, cos(a) * 2.0)
		var to: Vector3 = (me - node.position) if near else ahead
		to.y = 0
		if to.length() > 0.1:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(delta * 5, 1))
		node.position = goal
		for i in range(4):
			d["legs"][i].rotation.x = 0.0 if near else sin(clock * 9 + (PI if i in [1, 2] else 0.0)) * 0.5
		d["tail"].rotation.z = sin(clock * (14 if near else 5)) * 0.6
		d["bark"] -= delta
		if near and d["bark"] <= 0:
			d["bark"] = 3.0
			FX.play(self, "bark", node.position + Vector3(0, 0.5, 0))
	for b in birds:
		var a: float = clock * 0.4 + b["phase"]
		var node: Node3D = b["node"]
		node.position = b["center"] + Vector3(cos(a) * 12, sin(a * 3) * 0.8, sin(a) * 12)
		node.rotation.y = atan2(sin(a), -cos(a))
		for i in range(2):
			b["wings"][i].rotation.z = sin(clock * 10 + b["phase"]) * 0.6 * (1 if i == 1 else -1)
	clouds.position.x = fposmod(clock * 0.8 + 60, 120) - 60
