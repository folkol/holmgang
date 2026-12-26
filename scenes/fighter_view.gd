extends "res://scenes/duel_fighter_view.gd"
## A shared rigid-part humanoid rig. Legs sample retargeted locomotion; the upper
## body is posed from the simulation so the tell never drives the hit window.

const Gait: AnimationLibrary = preload("res://assets/gait.tres")

var _rig := Node3D.new()
var _upper := Node3D.new()
var _arms: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []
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
	_build_props(coat, marking, rival)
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



func reset_pose() -> void:
	super.reset_pose()
	_collapse = 0.0
	_swing = 0.0
	_extension = 0.0
	_guard = 0.0
	_stride = 0.0
	_idle_time = 0.0
	_walk_time = 0.0
	_strafe_yaw = 0.0
	_last_strafe_yaw = 0.0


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
	_collapse = minf(KNEEL_TIME, _collapse + delta) if not alive else 0.0
	var sink := smoothstep(0.03, 0.83, _collapse)
	var pelvis: Vector3 = _joint(0).lerp(KNEEL_HIPS, sink)
	_upper.position = pelvis
	_upper.position.z *= 0.35
	for side: int in range(2):
		var first: int = 1 + side * 4
		var hip: Vector3 = _joint(first)
		var knee: Vector3 = _joint(first + 1)
		var ankle: Vector3 = _joint(first + 2)
		var toe: Vector3 = _joint(first + 3)
		if not alive:
			var rear := side == 1
			var tuck := smoothstep(0.02 if rear else 0.0, 0.76 if rear else 0.40, _collapse)
			hip = hip.lerp(KNEEL_HIPS + Vector3.RIGHT * (0.14 if rear else -0.14), sink)
			knee = knee.lerp(Vector3(0.18, 0.10, 0.045) if rear else Vector3(-0.20, 0.48, -0.34), sink)
			var foot := KNEEL_REAR if rear else KNEEL_FRONT
			ankle = ankle.lerp(foot, tuck)
			toe = toe.lerp(foot + Vector3(0, -0.06 if rear else -0.02, -0.17), tuck)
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
		Rules.Phase.WINDUP: sweep = _windup_sweep(fighter, fighter.elapsed)
		Rules.Phase.ACTIVE:
			var progress: float = fighter.elapsed / Rules.ACTIVE
			sweep = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, progress))
			extension = smoothstep(0.0, 0.25, progress) * (1.0 - smoothstep(0.53, 1.0, progress))
		Rules.Phase.RECOVERY: sweep = 1.0 - smoothstep(0.10, 1.0, fighter.elapsed / fighter.recovery)
		Rules.Phase.INTERRUPTED:
			sweep = _windup_sweep(fighter, fighter.interrupted_at) * (1.0 - smoothstep(0.0, Rules.STAGGER, fighter.elapsed))
	_swing = lerpf(_swing, 0.0 if settled else sweep, 1.0 - exp(-32.0 * delta))
	_extension = lerpf(_extension, 0.0 if settled else extension, 1.0 - exp(-55.0 * delta))
	var axe := fighter.attack == Rules.Attack.AXE
	var extent := attack_extension(fighter) if not settled else 0.0
	_pose_upper(_swing if axe else 0.0, _guard, _extension if axe else 0.0,
		extent if axe and fighter.axe_count % 2 == 0 else 0.0, extent if not axe else 0.0, fighter.attack == Rules.Attack.SLAM)
	if not settled and fighter.phase == Rules.Phase.INTERRUPTED:
		var recoil: float = smoothstep(0.0, 0.045, fighter.elapsed) * (1.0 - smoothstep(0.045, Rules.STAGGER, fighter.elapsed))
		_upper.rotation.x -= 0.29 * recoil
		_upper.position.z += 0.12 * recoil
	_shield.visible = fighter.shield > 0.0
	var fold := smoothstep(0.12, KNEEL_TIME, _collapse)
	_upper.rotation = _upper.rotation.lerp(Vector3(-0.52, 0.12, 0.13), fold)
	_axe.rotation.x = lerpf(_axe.rotation.x, -0.86, fold)
	_update_pulse(delta)


func _windup_sweep(fighter: Rules.Fighter, elapsed: float) -> float:
	var from: float = 0.0
	if fighter.chain_from >= 0.0:
		from = 1.0 - smoothstep(0.10, 1.0, fighter.chain_from / fighter.recovery)
	return lerpf(from, -1.0, smoothstep(0.0, Rules.WINDUP, elapsed))


func _joint(track: int) -> Vector3:
	var idle: Vector3 = Gait.get_animation(&"idle").position_track_interpolate(track, _idle_time)
	var walk: Vector3 = Gait.get_animation(&"walk").position_track_interpolate(track, _walk_time)
	return idle.lerp(walk.rotated(Vector3.UP, _strafe_yaw), _stride)


func _pose_upper(sweep: float, guard: float, extension: float, low: float, push: float, slam: bool) -> void:
	var draw_back: float = maxf(0.0, -sweep)
	var follow: float = maxf(0.0, sweep)
	_upper.rotation = Vector3(-0.06 * draw_back + 0.24 * follow + 0.06 * guard,
		-0.44 * draw_back + 0.52 * follow, -0.10 * draw_back + 0.14 * follow)
	_upper.position.z -= 0.13 * extension
	var hand: Vector3 = Vector3(0.42, 0.17, -0.23).lerp(Vector3(0.64, 0.85, 0.08), draw_back)
	hand = hand.lerp(Vector3(-0.14, 0.10, -0.63), follow)
	hand = hand.lerp(Vector3(0.20, 0.49, -0.66), extension)
	hand += Vector3(0.14, -0.22, 0) * low
	var elbow: Vector3 = Vector3(0.43, 0.28, 0.02).lerp(Vector3(0.56, 0.63, 0.02), draw_back)
	elbow = elbow.lerp(Vector3(0.24, 0.25, -0.35), follow)
	elbow = elbow.lerp(Vector3(0.32, 0.43, -0.33), extension)
	_segment(_arms[0], Vector3(0.30, 0.50, 0), elbow, 0.19, 0.18)
	_segment(_arms[1], elbow, hand, 0.15, 0.15)
	_axe.position = hand
	_axe.rotation = Vector3(-0.38 + 0.54 * draw_back - 0.95 * follow,
		0.14 - draw_back * 0.35, -0.23 - 0.22 * draw_back + 1.15 * follow).lerp(
		Vector3(-1.46, 0.12, 0.08), extension)

	var shield_hand: Vector3 = Vector3(-0.28, 0.26, -0.41).lerp(Vector3(-0.18, 0.36, -0.52), guard)
	shield_hand += Vector3(0.12, 0.17 if slam else 0.05, -0.29) * push
	var shield_elbow: Vector3 = Vector3(-0.44, 0.24, 0.02).lerp(Vector3(-0.43, 0.30, -0.24), guard)
	_segment(_arms[2], Vector3(-0.30, 0.50, 0), shield_elbow, 0.19, 0.18)
	_segment(_arms[3], shield_elbow, shield_hand, 0.15, 0.15)
	_shield.position = shield_hand + Vector3(-0.03, 0.03, -0.06)
	_shield.rotation = Vector3(lerpf(0.16, 0.0, guard), lerpf(0.36, 0.15, guard), -0.12)


func _segment(mesh: MeshInstance3D, from: Vector3, to: Vector3, x: float, z: float) -> void:
	var axis: Vector3 = to - from
	mesh.position = (from + to) * 0.5
	mesh.basis = Basis(Quaternion(Vector3.UP, axis.normalized())).scaled_local(
		Vector3(x, axis.length() + 0.072, z)
	)
