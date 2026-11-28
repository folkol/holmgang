@abstract
extends Node3D
## Presentation shared by the two comparison views. Combat never reads the pose.

const Rules := preload("res://rules/duel.gd")
const MeshKit := preload("res://scenes/mesh_kit.gd")
const STEEL := Color("bccbd0")
const LEATHER := Color("2c292b")
const SKIN := Color("cf9a73")

var _axe := Node3D.new()
var _shield := Node3D.new()
var _pulse: MeshInstance3D
var _pulse_time: float
var _flashed_impact: Rules.Impact


@abstract func build(coat: Color, marking: Color, rival: bool) -> void
@abstract func pose(fighter: Rules.Fighter, delta: float, settled: bool) -> void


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
	for layer: Vector3 in [Vector3(0.445, 0.10, 0), Vector3(0.405, 0.11, 0.013)]:
		var disc: MeshInstance3D = MeshKit.cylinder(_shield, layer.x, layer.y,
			Vector3(0, 0, -layer.z), STEEL.darkened(0.20) if layer.z == 0.0 else coat.darkened(0.23))
		disc.rotation.x = PI / 2.0
	for face: float in [-1.0, 1.0]:
		var stripe := Vector3(0.64, 0.12, 0.02) if rival else Vector3(0.12, 0.65, 0.02)
		MeshKit.box(_shield, stripe, Vector3(0, 0, face * 0.077), marking)
	var boss: MeshInstance3D = MeshKit.cylinder(_shield, 0.13, 0.10,
		Vector3(0, 0, -0.095), STEEL, 12, 0.65)
	boss.rotation.x = -PI / 2.0
	MeshKit.box(_axe, Vector3(0.064, 0.80, 0.065), Vector3(0, 0.22, 0), Color("684838"))
	var head: MeshInstance3D = MeshKit.box(_axe, Vector3(0.31, 0.20, 0.082), Vector3(0.10, 0.53, 0), STEEL)
	head.rotation.z = -0.16
	MeshKit.box(_axe, Vector3(0.08, 0.25, 0.090), Vector3(0.23, 0.51, 0), Color("e9e4ca"))

	_pulse = MeshKit.cylinder(self, 0.64, 0.025, Vector3.UP * 0.018, STEEL)
	_pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pulse.visible = false


func _update_pulse(delta: float) -> void:
	_pulse_time = maxf(0.0, _pulse_time - delta)
	_pulse.visible = _pulse_time > 0.0
