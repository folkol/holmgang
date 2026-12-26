extends RefCounted
## Low-poly garments on one bind skeleton. Joint rings share weights across bends.

const View := preload("res://scenes/duel_fighter_view.gd")

enum Bone { HIPS, CHEST, HEAD, AXE_ARM, AXE_FOREARM, AXE_HAND, SHIELD_ARM, SHIELD_FOREARM, SHIELD_HAND,
	LEFT_THIGH, LEFT_SHIN, LEFT_FOOT, RIGHT_THIGH, RIGHT_SHIN, RIGHT_FOOT }
const NAMES := ["hips", "chest", "head", "axe_arm", "axe_forearm", "axe_hand",
	"shield_arm", "shield_forearm", "shield_hand", "left_thigh", "left_shin", "left_foot",
	"right_thigh", "right_shin", "right_foot"]
const PARENTS := [-1, Bone.HIPS, Bone.CHEST, Bone.CHEST, Bone.AXE_ARM, Bone.AXE_FOREARM,
	Bone.CHEST, Bone.SHIELD_ARM, Bone.SHIELD_FOREARM, Bone.HIPS, Bone.LEFT_THIGH, Bone.LEFT_SHIN,
	Bone.HIPS, Bone.RIGHT_THIGH, Bone.RIGHT_SHIN]
const REST := [Vector3(0, 0.87, 0), Vector3(0, 1.12, 0), Vector3(0, 1.50, 0),
	Vector3(0.235, 1.39, 0), Vector3(0.555, 1.39, 0), Vector3(0.885, 1.39, 0),
	Vector3(-0.235, 1.39, 0), Vector3(-0.555, 1.39, 0), Vector3(-0.885, 1.39, 0),
	Vector3(-0.115, 0.88, 0), Vector3(-0.115, 0.48, 0), Vector3(-0.115, 0.095, 0),
	Vector3(0.115, 0.88, 0), Vector3(0.115, 0.48, 0), Vector3(0.115, 0.095, 0)]

class Ring:
	var center: Vector3
	var radius: Vector2
	var bones: PackedInt32Array
	var weights: PackedFloat32Array

	func _init(at: Vector3, width: float, depth: float, bone: int, other: int = 0, mix: float = 0.0) -> void:
		center = at
		radius = Vector2(width, depth)
		bones = PackedInt32Array([bone, other, 0, 0])
		weights = PackedFloat32Array([1.0 - mix, mix, 0.0, 0.0])


static func bind_skeleton(skeleton: Skeleton3D) -> void:
	for bone: int in REST.size():
		var parent: int = PARENTS[bone]
		var origin: Vector3 = REST[bone] if parent < 0 else REST[bone] - REST[parent]
		skeleton.add_bone(NAMES[bone])
		skeleton.set_bone_parent(bone, parent)
		skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, origin))
	skeleton.reset_bone_poses()


static func build(skeleton: Skeleton3D, coat: Color, rival: bool) -> void:
	bind_skeleton(skeleton)
	var body := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body(body, coat, rival)
	for arm: int in [Bone.AXE_ARM, Bone.SHIELD_ARM]:
		_arm(body, arm, coat, rival)
	for thigh: int in [Bone.LEFT_THIGH, Bone.RIGHT_THIGH]:
		_leg(body, thigh)
	body.generate_normals()
	body.index()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	material.albedo_texture = preload("res://assets/surfaces/wool.png")
	body.set_material(material)
	var mesh := MeshInstance3D.new()
	mesh.name = "Garments"
	mesh.mesh = body.commit()
	mesh.skin = skeleton.create_skin_from_rest_transforms()
	mesh.skeleton = NodePath("..")
	# Bind-pose bounds are a T-pose; include the whole swing and collapse.
	mesh.custom_aabb = AABB(Vector3(-1.3, -0.3, -1.6), Vector3(2.6, 2.8, 3.2))
	skeleton.add_child(mesh)


static func _body(body: SurfaceTool, coat: Color, rival: bool) -> void:
	_tube(body, [
		Ring.new(Vector3(0, 0.82, 0), 0.259, 0.205, Bone.HIPS),
		Ring.new(Vector3(0, 0.86, 0), 0.266, 0.211, Bone.HIPS),
		Ring.new(Vector3(0, 0.95, 0), 0.246, 0.164, Bone.HIPS),
		Ring.new(Vector3(0, 1.10, 0), 0.205, 0.15, Bone.HIPS, Bone.CHEST, 0.60),
		Ring.new(Vector3(0, 1.31, 0), 0.255 if rival else 0.225, 0.163, Bone.CHEST),
		Ring.new(Vector3(0, 1.41, 0), 0.265 if rival else 0.215, 0.128, Bone.CHEST),
		Ring.new(Vector3(0, 1.47, 0), 0.095, 0.080, Bone.CHEST),
	], coat, Vector3.UP, 12, true)
	var edging := Color("c79859") if rival else Color("dfc383")
	_tube(body, [Ring.new(Vector3.UP * 0.844, 0.267, 0.213, Bone.HIPS),
		Ring.new(Vector3.UP * 0.868, 0.268, 0.214, Bone.HIPS)], edging, Vector3.UP, 12)
	_tube(body, [Ring.new(Vector3(0, 1.646, 0.006), 0.138, 0.124, Bone.HEAD),
		Ring.new(Vector3(0, 1.673, 0.007), 0.14, 0.126, Bone.HEAD)], edging, Vector3.UP, 10)
	_tube(body, [
		Ring.new(Vector3(0, 0.948, 0), 0.253, 0.172, Bone.HIPS),
		Ring.new(Vector3(0, 0.993, 0), 0.247, 0.168, Bone.HIPS, Bone.CHEST, 0.17),
	], View.LEATHER, Vector3.UP, 12)
	_tube(body, [
		Ring.new(Vector3(0, 1.43, 0), 0.080, 0.078, Bone.CHEST),
		Ring.new(Vector3(0, 1.51, -0.022), 0.085, 0.082, Bone.HEAD),
		Ring.new(Vector3(0, 1.54, -0.024), 0.105, 0.097, Bone.HEAD),
		Ring.new(Vector3(0, 1.65, -0.006), 0.125, 0.108, Bone.HEAD),
		Ring.new(Vector3(0, 1.73, -0.006), 0.095, 0.080, Bone.HEAD),
		Ring.new(Vector3(0, 1.77, -0.006), 0.005, 0.005, Bone.HEAD),
	], View.SKIN, Vector3.UP, 10)
	_tube(body, [
		Ring.new(Vector3(0, 1.64, 0.006), 0.135, 0.12, Bone.HEAD),
		Ring.new(Vector3(0, 1.70, 0.009), 0.137, 0.123, Bone.HEAD),
		Ring.new(Vector3(0, 1.77, 0.015), 0.106, 0.088, Bone.HEAD),
		Ring.new(Vector3(0, 1.89 if rival else 1.79, 0.019), 0.005, 0.005, Bone.HEAD),
	], View.STEEL.darkened(0.35) if rival else View.LEATHER, Vector3.UP, 10)
	_tube(body, [Ring.new(Vector3(0, 1.568, -0.101), 0.03, 0.032, Bone.HEAD),
		Ring.new(Vector3(0, 1.62, -0.098), 0.018, 0.016, Bone.HEAD)], View.SKIN, Vector3.UP, 6)
	if not rival:
		_tube(body, [Ring.new(Vector3(0, 1.56, 0.10), 0.028, 0.025, Bone.HEAD),
			Ring.new(Vector3(0, 1.62, 0.118), 0.061, 0.049, Bone.HEAD),
			Ring.new(Vector3(0, 1.67, 0.105), 0.044, 0.038, Bone.HEAD)], View.LEATHER, Vector3.UP, 8)
	if rival:
		_tube(body, [Ring.new(Vector3(0, 1.475, -0.08), 0.042, 0.032, Bone.HEAD),
			Ring.new(Vector3(0, 1.555, -0.049), 0.11, 0.084, Bone.HEAD),
			Ring.new(Vector3(0, 1.581, -0.036), 0.115, 0.086, Bone.HEAD)], Color("684632"), Vector3.UP, 10)
		_tube(body, [
			Ring.new(Vector3(0, 1.29, 0.02), 0.28, 0.158, Bone.CHEST),
			Ring.new(Vector3(0, 1.37, 0.02), 0.335, 0.177, Bone.CHEST),
			Ring.new(Vector3(0, 1.45, 0.015), 0.235, 0.134, Bone.CHEST),
			Ring.new(Vector3(0, 1.49, 0.005), 0.094, 0.085, Bone.CHEST),
		], Color("604942"), Vector3.UP, 12)


static func _arm(body: SurfaceTool, upper: int, coat: Color, rival: bool) -> void:
	var elbow: int = upper + 1
	var hand: int = upper + 2
	var outward: Vector3 = Vector3.RIGHT if upper == Bone.AXE_ARM else Vector3.LEFT
	_tube(body, [
		Ring.new(REST[upper] - outward * 0.075, 0.08, 0.08, Bone.CHEST, upper, 0.25),
		Ring.new(REST[upper] + outward * 0.06, 0.119 if rival else 0.098, 0.091, upper),
		Ring.new(REST[elbow] - outward * 0.085, 0.080, 0.073, upper),
		Ring.new(REST[elbow], 0.071, 0.064, upper, elbow, 0.50),
		Ring.new(REST[elbow] + outward * 0.09, 0.075, 0.067, elbow),
		Ring.new(REST[hand] - outward * 0.055, 0.049, 0.048, elbow, hand, 0.18),
	], coat, outward, 10, true)
	_tube(body, [Ring.new(REST[elbow] + outward * 0.15, 0.075, 0.068, elbow),
		Ring.new(REST[hand] - outward * 0.065, 0.056, 0.054, elbow)], Color("784a34"), outward, 10)
	_tube(body, [
		Ring.new(REST[hand] - outward * 0.062, 0.049, 0.049, elbow, hand, 0.18),
		Ring.new(REST[hand], 0.066, 0.061, hand),
		Ring.new(REST[hand] + outward * 0.062, 0.053, 0.052, hand),
		Ring.new(REST[hand] + outward * 0.083, 0.010, 0.010, hand),
	], View.SKIN, outward, 10)


static func _leg(body: SurfaceTool, thigh: int) -> void:
	var knee: int = thigh + 1
	var foot: int = thigh + 2
	_tube(body, [
		Ring.new(REST[thigh] + Vector3.UP * 0.052, 0.126, 0.125, Bone.HIPS, thigh, 0.25),
		Ring.new(REST[thigh] + Vector3.DOWN * 0.11, 0.126, 0.123, thigh),
		Ring.new(REST[knee] + Vector3.UP * 0.08, 0.100, 0.096, thigh),
		Ring.new(REST[knee], 0.092, 0.083, thigh, knee, 0.5),
		Ring.new(REST[knee] + Vector3.DOWN * 0.10, 0.087, 0.087, knee),
		Ring.new(REST[foot], 0.071, 0.076, foot, knee, 0.46),
	], Color("4a4240"), Vector3.DOWN, 10)
	for drop: float in [0.14, 0.19]:
		_tube(body, [Ring.new(REST[knee] + Vector3.DOWN * drop, 0.092, 0.092, knee),
			Ring.new(REST[knee] + Vector3.DOWN * (drop + 0.027), 0.091, 0.091, knee)],
			Color("a88662"), Vector3.DOWN, 10)
	var boot: Vector3 = REST[foot]
	_tube(body, [
		Ring.new(boot + Vector3.UP * 0.16, 0.087, 0.091, knee),
		Ring.new(boot + Vector3.UP * 0.055, 0.077, 0.083, knee, foot, 0.46),
		Ring.new(boot + Vector3(0, -0.018, -0.049), 0.082, 0.139, foot),
		Ring.new(boot + Vector3(0, -0.079, -0.067), 0.087, 0.158, foot),
		Ring.new(boot + Vector3(0, -0.094, -0.067), 0.082, 0.149, foot),
		Ring.new(boot + Vector3(0, -0.095, -0.067), 0.001, 0.001, foot),
	], View.LEATHER, Vector3.DOWN, 10)


static func _tube(body: SurfaceTool, rings: Array[Ring], color: Color, axis: Vector3, sides: int, woven: bool = false) -> void:
	var across: Vector3 = axis.cross(Vector3.BACK).normalized()
	var deep: Vector3 = axis.cross(across)
	body.set_color(color)
	var uv_axis := axis * 3.0 if woven else Vector3.ZERO
	for row: int in rings.size() - 1:
		for side: int in sides:
			_vertex(body, rings[row], side, sides, across, deep, uv_axis)
			_vertex(body, rings[row + 1], side, sides, across, deep, uv_axis)
			_vertex(body, rings[row], side + 1, sides, across, deep, uv_axis)
			_vertex(body, rings[row], side + 1, sides, across, deep, uv_axis)
			_vertex(body, rings[row + 1], side, sides, across, deep, uv_axis)
			_vertex(body, rings[row + 1], side + 1, sides, across, deep, uv_axis)


static func _vertex(body: SurfaceTool, ring: Ring, side: int, sides: int, across: Vector3, deep: Vector3, uv_axis: Vector3) -> void:
	var angle: float = TAU * (side % sides) / sides
	body.set_uv(Vector2.ZERO if uv_axis == Vector3.ZERO else Vector2(2.0 * side / sides, uv_axis.dot(ring.center)))
	body.set_bones(ring.bones)
	body.set_weights(ring.weights)
	body.add_vertex(ring.center + across * (cos(angle) * ring.radius.x) + deep * (sin(angle) * ring.radius.y))
