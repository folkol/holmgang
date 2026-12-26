@abstract
extends Node3D
## Presentation shared by the two comparison views. Combat never reads the pose.

const Rules := preload("res://rules/duel.gd")
const MeshKit := preload("res://scenes/mesh_kit.gd")
const STEEL := Color("bccbd0")
const LEATHER := Color("2c292b")
const SKIN := Color("cf9a73")

# Defeat ends in a supported half-kneel, not a rotation about the feet.
const KNEEL_HIPS := Vector3(0.022, 0.455, 0.04)
const KNEEL_FRONT := Vector3(-0.19, 0.096, -0.34)
const KNEEL_REAR := Vector3(0.18, 0.136, 0.45)
const KNEEL_TIME := 1.14

var _axe: Node3D
var _shield: Node3D
var _pulse: MeshInstance3D
var _pulse_time: float
var _flashed_impact: Rules.Impact


@abstract func build(coat: Color, marking: Color, rival: bool) -> void
@abstract func pose(fighter: Rules.Fighter, delta: float, settled: bool) -> void


func attack_extension(fighter: Rules.Fighter) -> float:
	match fighter.phase:
		Rules.Phase.WINDUP: return 0.35 * smoothstep(0.0, Rules.WINDUP, fighter.elapsed)
		Rules.Phase.ACTIVE: return lerpf(0.35, 1.0, smoothstep(0.0, Rules.ACTIVE * 0.5, fighter.elapsed))
		Rules.Phase.RECOVERY: return 1.0 - smoothstep(0.0, fighter.recovery, fighter.elapsed)
	return 0.0


func reset_pose() -> void:
	_pulse_time = 0.0
	_flashed_impact = Rules.Impact.NONE


func flash(impact: Rules.Impact) -> void:
	var color: Color
	match impact:
		Rules.Impact.BLOCK: color = Color("b7dded")
		Rules.Impact.BREAK: color = Color("ffdc86")
		Rules.Impact.CUT: color = Color("ed806d")
		_: return
	var material := _pulse.material_override as StandardMaterial3D
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	_pulse_time = 0.20
	_flashed_impact = impact


func _build_props(coat: Color, marking: Color, rival: bool) -> void:
	_axe = Node3D.new()
	_shield = Node3D.new()
	for layer: Vector3 in [Vector3(0.445, 0.10, 0), Vector3(0.405, 0.11, 0.013)]:
		var disc: MeshInstance3D = MeshKit.cylinder(_shield, layer.x, layer.y,
			Vector3(0, 0, -layer.z), STEEL.darkened(0.20) if layer.z == 0.0 else coat.darkened(0.23))
		disc.rotation.x = PI / 2.0
		if layer.z != 0.0:
			(disc.material_override as StandardMaterial3D).albedo_texture = preload("res://assets/surfaces/ash.png")
	# The chase camera sees the shield back: bare boards and cross battens, not steel.
	var back := MeshKit.cylinder(_shield, 0.409, 0.013, Vector3.BACK * 0.055, Color("9b7356"))
	back.rotation.x = PI / 2.0
	(back.material_override as StandardMaterial3D).albedo_texture = preload("res://assets/surfaces/ash.png")
	for height: float in [-0.19, 0.19]:
		MeshKit.box(_shield, Vector3(0.66, 0.042, 0.012), Vector3(0, height, 0.065), Color("66503f"))
	for offset: float in [-0.24, -0.09, 0.09, 0.24]:
		var chord: float = 2.0 * sqrt(0.4 * 0.4 - offset * offset)
		MeshKit.box(_shield, Vector3(0.009, chord, 0.005), Vector3(offset, 0, -0.069), coat.darkened(0.5))
	for pin: int in 8:
		var angle: float = pin * TAU / 8.0 + PI / 8.0
		MeshKit.cylinder(_shield, 0.022, 0.018, Vector3(cos(angle)*0.38, sin(angle)*0.38, -0.069),
			Color("c49b61"), 8, 0.72).rotation.x = -PI / 2.0
	for face: float in [-1.0, 1.0]:
		var stripe := Vector3(0.64, 0.12, 0.02) if rival else Vector3(0.12, 0.65, 0.02)
		MeshKit.box(_shield, stripe, Vector3(0, 0, face * 0.077), marking)
	var boss: MeshInstance3D = MeshKit.cylinder(_shield, 0.13, 0.10,
		Vector3(0, 0, -0.095), STEEL, 12, 0.65)
	boss.rotation.x = -PI / 2.0
	var haft := MeshKit.cylinder(_axe, 0.032, 0.77, Vector3.UP * 0.205, Color("ad7950"), 8, 0.82)
	(haft.material_override as StandardMaterial3D).albedo_texture = preload("res://assets/surfaces/ash.png")
	for wrap: int in 4:
		MeshKit.cylinder(_axe, 0.034, 0.021, Vector3.UP * (-0.14 + 0.046 * wrap), LEATHER, 8).rotation.z = 0.12
	_axe_head()

	_pulse = MeshKit.cylinder(self, 0.64, 0.025, Vector3.UP * 0.018, STEEL)
	_pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pulse.visible = false


func _axe_head() -> void:
	# Sections run from the poll through the eye into a flared beard and bright bevel.
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := PackedVector3Array()
	for section: Vector4 in [Vector4(-0.046, 0.495, 0.568, 0.025), Vector4(0.034, 0.49, 0.571, 0.035),
		Vector4(0.098, 0.49, 0.572, 0.019), Vector4(0.17, 0.405, 0.586, 0.011), Vector4(0.193, 0.397, 0.59, 0.002)]:
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			ring.append(Vector3(section.x, section.y if corner.x < 0 else section.z, corner.y * section.w))
		blade.set_color(Color("e4e6d8") if section.x > 0.18 else Color("889aa0"))
		if last.is_empty() or section.x > 0.18:
			for i: int in ([0, 1, 2, 0, 2, 3] if last.is_empty() else [0, 2, 1, 0, 3, 2]):
				blade.add_vertex(ring[i])
		if not last.is_empty():
			for i: int in 4:
				var j := (i + 1) % 4
				for point: Vector3 in [last[i], ring[i], ring[j], last[i], ring[j], last[j]]:
					blade.add_vertex(point)
		last = ring
	blade.generate_normals()
	var head := MeshKit.make(_axe, blade.commit(), Vector3.ZERO, Color.WHITE)
	# Mount the bevel into the release arc, not sideways along the wrist's +X.
	head.rotation.y = deg_to_rad(110.0)
	var iron := head.material_override as StandardMaterial3D
	iron.vertex_color_use_as_albedo = true
	iron.metallic = 0.32
	iron.roughness = 0.55


func _update_pulse(delta: float) -> void:
	_pulse_time = maxf(0.0, _pulse_time - delta)
	_pulse.visible = _pulse_time > 0.0
