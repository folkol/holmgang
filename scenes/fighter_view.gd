extends Node3D
## A shared rigid-part humanoid rig. Legs sample retargeted locomotion; the upper
## body is posed from the simulation so the tell never drives the hit window.

const Rules := preload("res://rules/duel.gd")
const MeshKit := preload("res://scenes/mesh_kit.gd")
const Gait: AnimationLibrary = preload("res://assets/gait.tres")
const STEEL := Color("bccbd0")
const LEATHER := Color("2c292b")
const SKIN := Color("cf9a73")

var _rig := Node3D.new()
var _upper := Node3D.new()
var _axe := Node3D.new()
var _shield := Node3D.new()
var _arms: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []
var _pulse: MeshInstance3D
var _pulse_time: float
var _collapse: float
var _swing: float
var _extension: float
var _guard: float
var _stride: float
var _idle_time: float
var _walk_time: float
var _strafe_yaw: float
var _last_strafe_yaw: float


func build(coat: Color, marking: Color, rival: bool) -> void:
	add_child(_rig)
	_rig.add_child(_upper)
	_upper.add_child(_axe)
	_upper.add_child(_shield)
	MeshKit.box(_upper, Vector3(0.63, 0.49, 0.35), Vector3(0, 0.33, 0), coat)
	MeshKit.box(_upper, Vector3(0.53, 0.30, 0.36), Vector3(0, 0.02, 0.01), coat.darkened(0.18))
	MeshKit.box(_upper, Vector3(0.54, 0.10, 0.39), Vector3(0, 0.10, 0), LEATHER)
	MeshKit.box(_upper, Vector3(0.11, 0.11, 0.04), Vector3(0.09, 0.10, -0.21), STEEL)
	var sash: MeshInstance3D = MeshKit.box(
		_upper, Vector3(0.09, 0.49, 0.035), Vector3(0.07, 0.35, 0.19), coat.lightened(0.37)
	)
	sash.rotation.z = -0.42
	MeshKit.box(_upper, Vector3(0.33, 0.37, 0.29), Vector3(0, 0.71, -0.01), SKIN)
	if rival:
		MeshKit.box(_upper, Vector3(0.77, 0.15, 0.37), Vector3(0, 0.54, 0.06), Color("604942"))
		MeshKit.box(_upper, Vector3(0.28, 0.24, 0.19), Vector3(0, 0.55, -0.115), Color("513630"))
		MeshKit.cylinder(_upper, 0.195, 0.12, Vector3(0, 0.90, -0.015), LEATHER, 8, 0.62)
	else:
		MeshKit.box(_upper, Vector3(0.34, 0.13, 0.30), Vector3(0, 0.85, -0.01), LEATHER)
		MeshKit.box(_upper, Vector3(0.36, 0.055, 0.32), Vector3(0, 0.80, -0.01), coat.lightened(0.40))
		MeshKit.box(_upper, Vector3(0.12, 0.25, 0.12), Vector3(0, 0.65, 0.17), LEATHER)

	for side: int in range(2):
		_arms.append(MeshKit.box(_upper, Vector3.ONE, Vector3.ZERO, coat))
		_arms.append(MeshKit.box(_upper, Vector3.ONE, Vector3.ZERO, SKIN))
		_legs.append(MeshKit.box(_rig, Vector3.ONE, Vector3.ZERO, LEATHER))
		_legs.append(MeshKit.box(_rig, Vector3.ONE, Vector3.ZERO, Color("4a4240")))
		_legs.append(MeshKit.box(_rig, Vector3.ONE, Vector3.ZERO, LEATHER))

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


func reset_pose() -> void:
	_pulse_time = 0.0
	_collapse = 0.0
	_swing = 0.0
	_extension = 0.0
	_guard = 0.0
	_stride = 0.0
	_idle_time = 0.0
	_walk_time = 0.0
	_strafe_yaw = 0.0
	_last_strafe_yaw = 0.0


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


func pose(fighter: Rules.Fighter, delta: float, settled: bool) -> void:
	var alive: bool = fighter.hp > 0.0
	var motion: Vector2 = fighter.motion if alive else Vector2.ZERO
	var blend: float = 1.0 - exp(-17.0 * delta)
	var speed: float = motion.length()
	if speed > 0.05:
		_last_strafe_yaw = -atan2(motion.x, absf(motion.y) + 0.05) * 0.86
		var reverse: float = -1.0 if motion.y > absf(motion.x) * 0.35 else 1.0
		var rate: float = clampf(speed / 1.9, 0.55, 1.90)
		_walk_time = fposmod(_walk_time + delta * reverse * rate, Gait.get_animation(&"walk").length)
	_strafe_yaw = lerpf(_strafe_yaw, _last_strafe_yaw, blend)
	_stride = lerpf(_stride, smoothstep(0.03, 1.4, speed), blend)
	_idle_time = fposmod(_idle_time + delta, Gait.get_animation(&"idle").length)
	var pelvis: Vector3 = _joint(0)
	_upper.position = pelvis
	_upper.position.z *= 0.35
	for side: int in range(2):
		var first: int = 1 + side * 4
		var hip: Vector3 = _joint(first)
		var knee: Vector3 = _joint(first + 1)
		var ankle: Vector3 = _joint(first + 2)
		var toe: Vector3 = _joint(first + 3)
		_segment(_legs[side * 3], hip, knee, 0.20, 0.21)
		_segment(_legs[side * 3 + 1], knee, ankle, 0.16, 0.18)
		var foot_at: Vector3 = ankle.lerp(toe, 0.45)
		var heading: Vector3 = (toe - ankle).normalized()
		var boot: MeshInstance3D = _legs[side * 3 + 2]
		boot.position = foot_at
		boot.basis = Basis.looking_at(heading, Vector3.UP).scaled_local(Vector3(0.19, 0.13, 0.29))

	_guard = lerpf(_guard, 1.0 if fighter.guarding and not settled else 0.0, blend)
	var sweep: float = 0.0
	var extension: float = 0.0
	match fighter.phase:
		Rules.Phase.WINDUP: sweep = -smoothstep(0.0, 0.23, fighter.elapsed)
		Rules.Phase.ACTIVE:
			var progress: float = fighter.elapsed / Rules.ACTIVE
			sweep = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, progress))
			extension = smoothstep(0.0, 0.25, progress) * (1.0 - smoothstep(0.53, 1.0, progress))
		Rules.Phase.RECOVERY: sweep = 1.0 - smoothstep(0.10, 1.0, fighter.elapsed / fighter.recovery)
	_swing = lerpf(_swing, 0.0 if settled else sweep, 1.0 - exp(-32.0 * delta))
	_extension = lerpf(_extension, 0.0 if settled else extension, 1.0 - exp(-55.0 * delta))
	_pose_upper(_swing, _guard, _extension)
	_shield.visible = fighter.shield > 0.0
	_collapse = move_toward(_collapse, 0.0 if alive else 1.0, delta * 2.4)
	_rig.rotation.x = -smoothstep(0.0, 1.0, _collapse) * 1.49
	_rig.position.y = 0.22 * _collapse
	_pulse_time = maxf(0.0, _pulse_time - delta)
	_pulse.visible = _pulse_time > 0.0


func _joint(track: int) -> Vector3:
	var idle: Vector3 = Gait.get_animation(&"idle").position_track_interpolate(track, _idle_time)
	var walk: Vector3 = Gait.get_animation(&"walk").position_track_interpolate(track, _walk_time)
	return idle.lerp(walk.rotated(Vector3.UP, _strafe_yaw), _stride)


func _pose_upper(sweep: float, guard: float, extension: float) -> void:
	var draw_back: float = maxf(0.0, -sweep)
	var follow: float = maxf(0.0, sweep)
	_upper.rotation = Vector3(-0.06 * draw_back + 0.24 * follow + 0.06 * guard,
		-0.44 * draw_back + 0.52 * follow, -0.10 * draw_back + 0.14 * follow)
	_upper.position.z -= 0.13 * extension
	var hand: Vector3 = Vector3(0.42, 0.17, -0.23).lerp(Vector3(0.64, 0.85, 0.08), draw_back)
	hand = hand.lerp(Vector3(-0.14, 0.10, -0.63), follow)
	hand = hand.lerp(Vector3(0.20, 0.49, -0.66), extension)
	var elbow: Vector3 = Vector3(0.43, 0.28, 0.02).lerp(Vector3(0.56, 0.63, 0.02), draw_back)
	elbow = elbow.lerp(Vector3(0.24, 0.25, -0.35), follow)
	elbow = elbow.lerp(Vector3(0.32, 0.43, -0.33), extension)
	_segment(_arms[0], Vector3(0.30, 0.50, 0), elbow, 0.19, 0.18)
	_segment(_arms[1], elbow, hand, 0.15, 0.15)
	_axe.position = hand
	_axe.rotation = Vector3(-0.38 + 0.54 * draw_back - 0.95 * follow,
		0.14 - draw_back * 0.35, -0.23 - 0.22 * draw_back + 1.15 * follow).lerp(
		Vector3(-1.46, 0.12, 0.08), extension)

	var shield_hand: Vector3 = Vector3(-0.43, 0.12, -0.20).lerp(Vector3(-0.18, 0.36, -0.52), guard)
	var shield_elbow: Vector3 = Vector3(-0.44, 0.24, 0.02).lerp(Vector3(-0.43, 0.30, -0.24), guard)
	_segment(_arms[2], Vector3(-0.30, 0.50, 0), shield_elbow, 0.19, 0.18)
	_segment(_arms[3], shield_elbow, shield_hand, 0.15, 0.15)
	_shield.position = shield_hand + Vector3(-0.03, 0.03, -0.06)
	_shield.rotation = Vector3(lerpf(0.37, 0.0, guard), lerpf(0.80, 0.39, guard), -0.12)


func _segment(mesh: MeshInstance3D, from: Vector3, to: Vector3, x: float, z: float) -> void:
	var axis: Vector3 = to - from
	mesh.position = (from + to) * 0.5
	mesh.basis = Basis(Quaternion(Vector3.UP, axis.normalized())).scaled_local(
		Vector3(x, axis.length() + 0.072, z)
	)
