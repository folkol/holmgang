extends "res://scenes/duel_fighter_view.gd"
## In-place gait and combat poses sampled from the Duel's state, not a second timeline.

const Humanoid := preload("res://scenes/humanoid_skin.gd")
const Gait: AnimationLibrary = preload("res://assets/gait.tres")
const B := Humanoid.Bone

# Shared keys: ready, loaded, crest, follow-through, checked. Offsets are in the
# fighter's frame (forward is -Z); wrists orient the props independently of elbows.
enum Key { READY, LOAD, CREST, FOLLOW, CHECK }
const CHEST := [Vector3.ZERO, Vector3(0.04, -0.49, -0.16), Vector3(0.21, 0.22, 0.13),
	Vector3(0.30, 0.58, 0.19), Vector3(-0.04, 0.14, 0.025)]
const WEIGHT := [Vector3.ZERO, Vector3(0.055, -0.044, 0.076), Vector3(0.01, -0.078, -0.15),
	Vector3(-0.051, -0.068, -0.105), Vector3(0.027, -0.026, 0.018)]
const AXE_HAND := [Vector3(0.39, 0.015, -0.27), Vector3(0.54, 0.55, 0.12), Vector3(0.23, 0.22, -0.603),
	Vector3(0.10, -0.13, -0.42), Vector3(0.30, 0.26, -0.43)]
const AXE_WRIST := [Vector3(-0.42, 0.0, -0.31), Vector3(0.72, -0.21, -0.22), Vector3(-1.42, 0.15, 0.10),
	Vector3(-1.35, 0.04, 0.36), Vector3(-0.53, 0.02, -0.21)]

class LegPose:
	var ankle: Vector3
	var knee: Vector3
	var foot: Basis

var _left_leg := LegPose.new()
var _right_leg := LegPose.new()

var _idle: Animation = Gait.get_animation(&"idle")
var _walk: Animation = Gait.get_animation(&"walk")
var _skeleton := Skeleton3D.new()
var _idle_time: float
var _walk_time: float
var _side_time: float
var _walk_weight: float
var _side_weight: float
var _side_direction: float = 1.0
var _guard: float
var _collapse: float
var _swing_id: int
var _contact_at: float = -1.0
var _from: int = Key.READY
var _to: int = Key.READY
var _mix: float


func build(coat: Color, marking: Color, rival: bool) -> void:
	add_child(_skeleton)
	Humanoid.build(_skeleton, coat, rival)
	_attach(_axe, B.AXE_HAND)
	_attach(_shield, B.SHIELD_HAND)
	_shield.position = Vector3(-0.025, 0.025, -0.085)
	_build_props(coat, marking, rival)
	if not rival:
		# The follow camera sees the back of the player's shield. Put a second
		# vertical mark toward the exposed edge so the shoulder can't hide both.
		MeshKit.box(_shield, Vector3(0.075, 0.49, 0.02), Vector3(-0.235, 0, 0.077), marking)


func _attach(prop: Node3D, bone: int) -> void:
	var socket := BoneAttachment3D.new()
	_skeleton.add_child(socket)
	socket.bone_idx = bone
	socket.add_child(prop)


func reset_pose() -> void:
	super.reset_pose()
	_idle_time = 0.0
	_walk_time = 0.0
	_side_time = 0.0
	_walk_weight = 0.0
	_side_weight = 0.0
	_side_direction = 1.0
	_guard = 0.0
	_collapse = 0.0
	_swing_id = 0
	_contact_at = -1.0


func pose(fighter: Rules.Fighter, delta: float, settled: bool) -> void:
	var alive: bool = fighter.hp > 0.0
	var motion: Vector2 = fighter.motion if alive and not settled else Vector2.ZERO
	_step_gait(motion, delta)
	_guard = move_toward(_guard, float(fighter.guarding and not settled), delta / 0.075)
	var braced: bool = _flashed_impact in [Rules.Impact.BLOCK, Rules.Impact.BREAK]
	var recoil: float = smoothstep(0.0, 0.175, _pulse_time) if braced else 0.0
	_sample_action(fighter, settled)
	_pose_body(recoil)
	_shield.visible = fighter.shield > 0.0
	_collapse = move_toward(_collapse, float(not alive), delta * 2.4)
	_skeleton.rotation.x = -smoothstep(0.0, 1.0, _collapse) * 1.49
	_skeleton.position.y = _collapse * 0.19
	_update_pulse(delta)


func _step_gait(motion: Vector2, delta: float) -> void:
	_idle_time = fposmod(_idle_time + delta, _idle.length)
	var speed: float = motion.length()
	var stride: float = smoothstep(0.05, 1.25, speed)
	var lateral: float = absf(motion.x) / (absf(motion.x) + absf(motion.y)) if speed > 0.05 else 0.0
	_walk_weight = move_toward(_walk_weight, stride * (1.0 - lateral), delta * 13.0)
	_side_weight = move_toward(_side_weight, stride * lateral, delta * 13.0)
	if absf(motion.y) > 0.05:
		# Walk is in place in both directions. Cadence scales with actual travel.
		_walk_time = fposmod(_walk_time - delta * clampf(motion.y / 1.1, -3.2, 3.2), _walk.length)
	if absf(motion.x) > 0.05:
		# Mirror the loop through zero on reversal rather than snapping the feet.
		_side_direction = move_toward(_side_direction, signf(motion.x), delta * 20.0)
		_side_time = fposmod(_side_time + delta * minf(absf(motion.x) / 0.98, 3.4), 1.0)


func _sample_action(fighter: Rules.Fighter, settled: bool) -> void:
	_key(Key.READY, Key.READY, 0.0)
	if settled:
		return
	if fighter.swing_id != _swing_id:
		_swing_id = fighter.swing_id
		_contact_at = -1.0
	var stopped: bool = fighter.impact in [Rules.Impact.BLOCK, Rules.Impact.BREAK]
	match fighter.phase:
		Rules.Phase.WINDUP:
			_key(Key.READY, Key.LOAD, smoothstep(0.0, Rules.WINDUP * 0.71, fighter.elapsed))
		Rules.Phase.ACTIVE:
			if stopped or fighter.impact == Rules.Impact.CUT:
				if _contact_at < 0.0:
					_contact_at = fighter.elapsed
				var travel: float = minf(0.062 if stopped else 0.115, Rules.ACTIVE - _contact_at)
				_key(Key.CREST, Key.CHECK if stopped else Key.FOLLOW,
					smoothstep(0.0, travel, fighter.elapsed - _contact_at))
			elif fighter.elapsed < Rules.ACTIVE * 0.48:
				_key(Key.LOAD, Key.CREST, smoothstep(0.0, Rules.ACTIVE * 0.48, fighter.elapsed))
			else:
				_key(Key.CREST, Key.FOLLOW, smoothstep(Rules.ACTIVE * 0.48, Rules.ACTIVE, fighter.elapsed))
		Rules.Phase.RECOVERY:
			_key(Key.CHECK if stopped else Key.FOLLOW, Key.READY,
				smoothstep(0.0, fighter.recovery, fighter.elapsed))


func _key(from: int, to: int, mix: float) -> void:
	_from = from
	_to = to
	_mix = mix


func _pose_body(recoil: float) -> void:
	var idle_hip: Vector3 = _idle.position_track_interpolate(0, _idle_time)
	var walk_hip: Vector3 = _walk.position_track_interpolate(0, _walk_time)
	var lean: float = sin(_side_time * TAU) * _side_direction * _side_weight
	var weight: Vector3 = WEIGHT[_from].lerp(WEIGHT[_to], _mix)
	var hips := Vector3(lerpf(idle_hip.x, walk_hip.x, _walk_weight) + 0.045 * lean,
		lerpf(idle_hip.y, walk_hip.y, _walk_weight) - 0.025 * _side_weight - 0.031 * _guard,
		0.045 - 0.044 * _guard + 0.046 * recoil) + weight
	var turn: Vector3 = CHEST[_from].lerp(CHEST[_to], _mix)
	var stride_twist: float = sin(TAU * _walk_time / _walk.length) * _walk_weight
	var hip_basis := Basis.from_euler(Vector3(0.0, turn.y * 0.43 + 0.14 * stride_twist, -lean * 0.09))
	var chest_basis := Basis.from_euler(turn + Vector3(-0.11 * recoil + 0.09 * _guard + 0.07 * _walk_weight,
		-0.15 * stride_twist + 0.16 * _guard, -0.10 * lean))
	_sample_leg(_left_leg, 1, -1.0)
	_sample_leg(_right_leg, 5, 1.0)
	# Drop the pelvis to support extended steps rather than lifting a planted boot
	# when the ankle target would otherwise be beyond the leg's reach.
	hips.y = minf(hips.y, minf(_max_hip_height(B.LEFT_THIGH, hips, hip_basis, _left_leg.ankle),
		_max_hip_height(B.RIGHT_THIGH, hips, hip_basis, _right_leg.ankle)))
	var chest: Vector3 = hips + Vector3(turn.z * 0.13, 0.25, -turn.x * 0.23)
	_set_pose(B.HIPS, hips, hip_basis)
	_set_pose(B.CHEST, chest, chest_basis)
	_set_pose(B.HEAD, chest + chest_basis * Vector3(0.0, 0.38, 0.0),
		Basis.from_euler(Vector3(turn.x * 0.26, turn.y * 0.32, turn.z * 0.24)))
	_pose_leg(B.LEFT_THIGH, hips, hip_basis, _left_leg)
	_pose_leg(B.RIGHT_THIGH, hips, hip_basis, _right_leg)

	var axe_hand: Vector3 = AXE_HAND[_from].lerp(AXE_HAND[_to], _mix)
	axe_hand += Vector3(0.038 * _guard, 0.046 * _guard, stride_twist * 0.065)
	var axe_wrist: Basis = Basis.from_euler(AXE_WRIST[_from]).slerp(Basis.from_euler(AXE_WRIST[_to]), _mix)
	_arm(B.AXE_ARM, chest, chest_basis, axe_hand, Vector3(0.57, -0.20 + 0.39 * maxf(0.0, axe_hand.y), 0.07), axe_wrist)
	var shield_hand := Vector3(-0.46, -0.20, -0.145 + 0.05 * stride_twist)
	shield_hand = shield_hand.lerp(Vector3(-0.18, 0.185, -0.46), _guard)
	shield_hand += Vector3(-0.025, -0.055, 0.115) * recoil
	var shield_wrist := Basis.from_euler(Vector3(lerpf(0.32, -0.06, _guard) - 0.18 * recoil,
		lerpf(0.94, 0.22, _guard), -0.10 - 0.12 * recoil))
	_arm(B.SHIELD_ARM, chest, chest_basis, shield_hand, Vector3(-0.54, -0.15, -0.035), shield_wrist)


func _sample_leg(leg: LegPose, track: int, side: float) -> void:
	var idle_ankle: Vector3 = _idle.position_track_interpolate(track + 2, _idle_time)
	var walk_ankle: Vector3 = _walk.position_track_interpolate(track + 2, _walk_time)
	var idle_knee: Vector3 = _idle.position_track_interpolate(track + 1, _idle_time)
	var walk_knee: Vector3 = _walk.position_track_interpolate(track + 1, _walk_time)
	var phase: float = fposmod(_side_time + (0.0 if side > 0.0 else 0.5), 1.0)
	# Alternate stance and swing. During stance the boot moves opposite the travel.
	var arc: float = clampf((phase - 0.55) / 0.45, 0.0, 1.0)
	var x: float = lerpf(0.26, -0.26, phase / 0.55) if phase < 0.55 else lerpf(-0.26, 0.26, smoothstep(0.0, 1.0, arc))
	var side_ankle := Vector3(side * 0.285 + _side_direction * x, 0.103 + 0.14 * sin(PI * arc), side * 0.065)
	var ankle: Vector3 = idle_ankle + (walk_ankle - idle_ankle) * _walk_weight + (side_ankle - idle_ankle) * _side_weight
	var knee: Vector3 = idle_knee + (walk_knee - idle_knee) * _walk_weight
	knee = knee.lerp(Vector3(side * 0.17 + _side_direction * x * 0.23, 0.51, -0.185), _side_weight)
	var idle_toe: Vector3 = _idle.position_track_interpolate(track + 3, _idle_time)
	var walk_toe: Vector3 = _walk.position_track_interpolate(track + 3, _walk_time)
	var heading: Vector3 = (idle_toe - idle_ankle).lerp(walk_toe - walk_ankle, _walk_weight)
	heading = heading.lerp(Vector3(side * 0.04, -0.088, -0.149), _side_weight)
	# Toe markers slope down even in the rest pose; subtract that slope.
	var pitch: float = atan2(heading.y, Vector2(heading.x, heading.z).length()) + 0.53
	leg.foot = Basis.from_euler(Vector3(pitch, atan2(-heading.x, -heading.z), 0.0))
	# Keep the low heel/toe of pitched boots above the ground plane.
	ankle.y = maxf(ankle.y, 0.096 + maxf(0.13 * sin(pitch), -0.21 * sin(pitch)))
	leg.ankle = ankle
	leg.knee = knee


func _max_hip_height(thigh: int, hips: Vector3, hip_basis: Basis, ankle: Vector3) -> float:
	var hip_offset: Vector3 = hip_basis * (Humanoid.REST[thigh] - Humanoid.REST[B.HIPS])
	var separation: Vector3 = hips + hip_offset - ankle
	var reach: float = Humanoid.REST[thigh].distance_to(Humanoid.REST[thigh + 2]) - 0.015
	var height: float = sqrt(maxf(0.0, reach * reach - separation.x * separation.x - separation.z * separation.z))
	return ankle.y + height - hip_offset.y


func _pose_leg(thigh: int, hips: Vector3, hip_basis: Basis, leg: LegPose) -> void:
	var start: Vector3 = hips + hip_basis * (Humanoid.REST[thigh] - Humanoid.REST[B.HIPS])
	_limb(thigh, start, leg.ankle, leg.knee, Vector3.DOWN, leg.foot)


func _arm(upper: int, chest: Vector3, chest_basis: Basis, hand: Vector3, pole: Vector3, wrist: Basis) -> void:
	var start: Vector3 = chest + chest_basis * (Humanoid.REST[upper] - Humanoid.REST[B.CHEST])
	var rest_axis: Vector3 = Vector3.RIGHT if upper == B.AXE_ARM else Vector3.LEFT
	_limb(upper, start, chest + hand, chest + pole, rest_axis, wrist)


func _limb(bone: int, start: Vector3, end: Vector3, pole: Vector3, rest_axis: Vector3, tip_basis: Basis) -> void:
	# Two-bone solve keeps the mesh from growing or shrinking as poses blend.
	var first: float = Humanoid.REST[bone].distance_to(Humanoid.REST[bone + 1])
	var second: float = Humanoid.REST[bone + 1].distance_to(Humanoid.REST[bone + 2])
	var axis: Vector3 = (end - start).normalized()
	var reach: float = clampf(start.distance_to(end), absf(first - second) + 0.01, first + second - 0.005)
	var across: Vector3 = (pole - start).slide(axis).normalized()
	var along: float = (first * first - second * second + reach * reach) / (2.0 * reach)
	var joint: Vector3 = start + along * axis + sqrt(maxf(0.0, first * first - along * along)) * across
	var tip: Vector3 = start + axis * reach
	_set_pose(bone, start, Basis(Quaternion(rest_axis, (joint - start).normalized())))
	_set_pose(bone + 1, joint, Basis(Quaternion(rest_axis, (tip - joint).normalized())))
	_set_pose(bone + 2, tip, tip_basis)


func _set_pose(bone: int, at: Vector3, basis: Basis) -> void:
	_skeleton.set_bone_global_pose(bone, Transform3D(basis, at))
