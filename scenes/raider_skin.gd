extends "res://scenes/humanoid_skin.gd"
## The illustrated raiders, sculpted in the bind pose of the shared combat rig.
const INK := Color("24203e")
const GOLD := Color("ffbc3e")
const IVORY := Color("fff1bc")
const PEACH := Color("ffa065")
const BOOT := Color("6b3440")
const SEA := Color("0ec8bf")
const FIRE := Color("ff502d")
const IRON := Color("8397b8")
const H := Bone.HEAD
var surface := SurfaceTool.new()

static func cel(color := Color.WHITE, width := 0.013) -> ShaderMaterial:
	var fill := ShaderMaterial.new()
	fill.shader = preload("res://scenes/cel.gdshader")
	fill.set_shader_parameter("paint", color)
	if width > 0:
		var outline := ShaderMaterial.new()
		outline.shader = preload("res://scenes/contour.gdshader")
		outline.set_shader_parameter("width", width)
		fill.next_pass = outline
	return fill

func dress(rig: Skeleton3D, rival: bool) -> void:
	bind_skeleton(rig)
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coat := FIRE if rival else SEA
	_tunic(coat, rival)
	_face(rival)
	for side: int in [-1, 1]:
		_sleeve(Bone.AXE_ARM if side == 1 else Bone.SHIELD_ARM, side, coat)
		_boot(Bone.RIGHT_THIGH if side == 1 else Bone.LEFT_THIGH)
	surface.generate_normals()
	surface.index()
	var skin := MeshInstance3D.new()
	skin.mesh = surface.commit()
	skin.material_override = cel()
	skin.skin = rig.create_skin_from_rest_transforms()
	skin.skeleton = NodePath("..")
	skin.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.7), Vector3(3, 3.4, 3.4))
	rig.add_child(skin)

# Sections specify a center and radius. Elliptical sections give ribbons, tapered
# brow ridges, swept locks and curved horns a silhouette from either side.
func _sweep(bone: int, color: Color, axis: Vector3, sections: Array[Vector4], depth := 1.0, sides := 10) -> void:
	var rings: Array[Ring] = []
	for s in sections:
		rings.append(Ring.new(Vector3(s.x, s.y, s.z), s.w, s.w * depth, bone))
	_tube(surface, rings, color, axis.normalized(), sides)

func _oval(bone: int, color: Color, center: Vector3, size: Vector3, slant := 0.0) -> void:
	var rings: Array[Ring] = []
	for i in range(9):
		var a := PI * i / 8.0
		var offset := Vector3(slant, size.y, 0) * -cos(a)
		rings.append(Ring.new(center + offset, size.x * sin(a), size.z * sin(a), bone))
	_tube(surface, rings, color, Vector3.UP, 14)

func _tunic(coat: Color, rival: bool) -> void:
	var hips := Bone.HIPS
	var chest := Bone.CHEST
	_tube(surface, [Ring.new(Vector3.UP * 0.75, 0.32, 0.24, hips),
		Ring.new(Vector3.UP * 0.84, 0.32, 0.24, hips), Ring.new(Vector3.UP * 1.0, 0.245, 0.19, hips),
		Ring.new(Vector3.UP * 1.12, 0.27, 0.20, hips, chest, 0.7),
		Ring.new(Vector3.UP * 1.33, 0.34, 0.23, chest), Ring.new(Vector3.UP * 1.44, 0.29, 0.15, chest),
		Ring.new(Vector3.UP * 1.5, 0.07, 0.07, chest)], coat, Vector3.UP, 16)
	_sweep(hips, GOLD, Vector3.UP, [Vector4(0,0.765,0,0.33), Vector4(0,0.81,0,0.33)], 0.75, 16)
	_sweep(hips, INK, Vector3.UP, [Vector4(0,0.92,0,0.297),Vector4(0,1.04,0,0.275)], 0.78, 16)
	_oval(hips, GOLD, Vector3(0,0.98,-0.22), Vector3(0.10,0.077,0.038))
	_oval(chest, INK if rival else IVORY, Vector3(0,1.414,0), Vector3(0.393,0.139,0.285))
	for i in range(9):
		var a := TAU * i / 9
		_sweep(chest, Color("503452") if rival else IVORY, Vector3.UP, [
			Vector4(0.37*sin(a),1.22+0.07*cos(a*3),0.29*cos(a),0),
			Vector4(0.29*sin(a),1.38,0.204*cos(a),0.106),Vector4(0.21*sin(a),1.5,0.13*cos(a),0.055)])

func _sleeve(arm: int, side: int, coat: Color) -> void:
	var axis := Vector3.RIGHT * side
	var elbow := arm + 1
	var hand := arm + 2
	_tube(surface, [Ring.new(REST[arm] - axis*0.095, 0.09, 0.09, Bone.CHEST, arm, 0.4),
		Ring.new(REST[arm] + axis*0.075, 0.163, 0.16, arm),
		Ring.new(REST[elbow] - axis*0.055, 0.111, 0.103, arm),
		Ring.new(REST[elbow], 0.092, 0.09, arm, elbow, 0.5),
		Ring.new(REST[elbow] + axis*0.125, 0.103, 0.10, elbow),
		Ring.new(REST[hand], 0.064, 0.066, hand)], coat, axis, 12)
	_tube(surface, [Ring.new(REST[elbow]+axis*0.10,0.114,0.113,elbow),
		Ring.new(REST[hand]-axis*0.07,0.087,0.086,elbow)], BOOT, axis, 12)
	_tube(surface, [Ring.new(REST[elbow]+axis*0.09,0.121,0.12,elbow),
		Ring.new(REST[elbow]+axis*0.13,0.12,0.12,elbow)], GOLD, axis, 12)
	_oval(hand, PEACH, REST[hand], Vector3(0.111,0.113,0.102))
	_oval(hand, PEACH, REST[hand]+Vector3(0,0.055,-0.06), Vector3(0.08,0.052,0.055))

func _boot(thigh: int) -> void:
	var shin := thigh + 1
	var foot := shin + 1
	var x: float = REST[foot].x
	_tube(surface, [Ring.new(REST[thigh],0.136,0.14,thigh),
		Ring.new(REST[thigh]+Vector3.DOWN*0.18,0.152,0.146,thigh),
		Ring.new(REST[shin],0.11,0.113,thigh,shin,0.5),
		Ring.new(REST[shin]+Vector3.DOWN*0.2,0.105,0.102,shin)], Color("423756"),Vector3.DOWN,12)
	_sweep(shin, BOOT, Vector3.UP, [Vector4(x,0.07,0,0.099),Vector4(x,0.32,0,0.122),Vector4(x,0.36,0,0.125)])
	_sweep(shin, Color("b75636"), Vector3.UP, [Vector4(x,0.28,0,0.135),Vector4(x,0.38,0,0.145)])
	_sweep(shin, GOLD, Vector3.UP, [Vector4(x,0.255,0,0.127),Vector4(x,0.285,0,0.134)])
	_oval(foot, BOOT, Vector3(x,0.099,-0.076), Vector3(0.136,0.105,0.211))
	_oval(foot, INK, Vector3(x,0.041,-0.084), Vector3(0.144,0.046,0.22))

func _face(rival: bool) -> void:
	var beard := Color("ce3926") if rival else INK
	_oval(H, PEACH, Vector3(0,1.69,-0.045), Vector3(0.238,0.249,0.226))
	_oval(H, beard, Vector3(0,1.528,-0.127), Vector3(0.222,0.166,0.166))
	for s: int in [-1,1]:
		_oval(H, PEACH, Vector3(s*0.232,1.663,-0.009),Vector3(0.064,0.086,0.054))
		_oval(H, IVORY, Vector3(s*0.123,1.717,-0.222),Vector3(0.089,0.053,0.054),s*0.017)
		_oval(H, INK, Vector3(s*0.125,1.716,-0.271),Vector3(0.037,0.046,0.021))
		_sweep(H, INK, Vector3.RIGHT*s, [Vector4(s*0.024,1.74,-0.273,0.019),
			Vector4(s*0.135,1.765,-0.25,0.038),Vector4(s*0.225,1.809,-0.168,0.006)])
		_sweep(H, beard, Vector3.UP, [Vector4(s*0.093,1.32,-0.21,0),
			Vector4(s*0.112,1.478,-0.181,0.10),Vector4(s*0.159,1.59,-0.125,0.075),Vector4(s*0.21,1.71,-0.09,0.038)])
		_sweep(H, FIRE if rival else Color("393857"), Vector3.RIGHT*s, [Vector4(0,1.603,-0.288,0.037),
			Vector4(s*0.087,1.591,-0.273,0.058),Vector4(s*0.205,1.535,-0.232,0.002)])
	_oval(H, IVORY, Vector3(0,1.528,-0.285),Vector3(0.095,0.033,0.019),0.025)
	_sweep(H, PEACH, Vector3.UP, [Vector4(0,1.601,-0.303,0.039),Vector4(0,1.645,-0.316,0.073),Vector4(0,1.754,-0.237,0.028)],1.05,7)
	if rival:
		_helm()
	else:
		_hair()

func _helm() -> void:
	_sweep(H, IRON, Vector3.UP, [Vector4(0,1.796,0,0.272),Vector4(0,1.922,0,0.247),
		Vector4(0,2.0,0,0.165),Vector4(0,2.041,0,0.001)],1.07,16)
	_sweep(H, GOLD, Vector3.UP, [Vector4(0,1.79,-0.004,0.289),Vector4(0,1.86,-0.004,0.288)],1.06,16)
	_sweep(H, GOLD, Vector3.UP, [Vector4(0,1.734,-0.295,0.036),Vector4(0,1.866,-0.268,0.048),
		Vector4(0,1.99,-0.166,0.044),Vector4(0,2.056,0,0.035)])
	for s: int in [-1,1]:
		_oval(H, GOLD, Vector3(s*0.257,1.844,0),Vector3(0.068,0.103,0.11))
		_sweep(H, IVORY, Vector3(s,0.75,0), [Vector4(s*0.281,1.852,0,0.087),
			Vector4(s*0.396,1.896,0.01,0.081), Vector4(s*0.467,1.986,0.025,0.045),Vector4(s*0.466,2.121,0,0)])

func _hair() -> void:
	_oval(H, INK, Vector3(0,1.854,0.034),Vector3(0.277,0.206,0.288))
	for i in range(5):
		var x := (i - 2) * 0.080
		_sweep(H, Color("373558"),Vector3.UP,[Vector4(x,1.84,-0.107,0.092),
			Vector4(x,1.98,-0.093,0.103),Vector4(x+0.046,2.175-absf(x)*0.71,0.095+i*0.044,0)],1.62)
	_sweep(H, SEA, Vector3.UP, [Vector4(0,1.794,0,0.22),Vector4(0,1.794,0,0.30),
		Vector4(0,1.88,0,0.303),Vector4(0,1.88,0,0.23)],1.12,16)
	for s: int in [-1,1]:
		_oval(H,GOLD,Vector3(s*0.252,1.599,-0.034),Vector3(0.04,0.051,0.04))
		_sweep(H,SEA,Vector3(0,0.15,1),[Vector4(0,1.83,0.266,0.049), Vector4(s*0.09,1.77,0.414,0.053),
			Vector4(s*0.14,1.77+s*0.09,0.603,0.042),Vector4(s*0.151,1.768+s*0.13,0.724,0.001)],0.52,6)
