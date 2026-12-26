extends "res://scenes/duel_fighter_view.gd"
## In-place gait and combat poses sampled from the Duel's state, not a second timeline.

const Humanoid := preload("res://scenes/humanoid_skin.gd")
const Gait: AnimationLibrary = preload("res://assets/gait.tres")
const B := Humanoid.Bone

# Shared keys: ready, loaded, crest, follow-through, checked. Offsets are in the
# fighter's frame (forward is -Z); wrists orient the props independently of elbows.
enum Key { READY, LOAD, CREST, FOLLOW, CHECK }
const CHEST := [Vector3.ZERO, Vector3(0.06, -0.74, -0.17), Vector3(-0.29, 0.39, 0.10),
	Vector3(-0.34, 0.83, 0.18), Vector3(-0.10, 0.14, 0.025)]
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
	var planted_at: Vector3
	var heading: float

var _stance_depth := 0.28
var _plant_axe := false
var _hip_turn := 0.0
var _running_step := 0.125
var _left_leg := LegPose.new()
var _right_leg := LegPose.new()
var _swing_leg: LegPose
var _step_target: Vector3
var _step_heading: float
var _step_elapsed: float
var _step_duration: float
var _step_height: float
var _last_step: LegPose
var _feet_ready: bool
var _last_origin: Vector3
var _travel: Vector3
var _balance: Vector2
var _carry: Vector2
var _gait_lean: Vector2
var _step_bob: float
var _attack_step_id: int = -1
var _travel_swing: int = -1
var _landing_rate: float = 1.0
var _landing_target: float = 1.0

var _idle: Animation = Gait.get_animation(&"idle")
var _walk: Animation = Gait.get_animation(&"walk")
var _skeleton := Skeleton3D.new()
var _idle_time: float
var _walk_time: float
var _walk_weight: float
var _interrupt: float
var _unwind: float
var _chain_entry: float = -1.0
var _chain_progress: float
var _hit_age: float = 1.0
var _guard: float
var _shield_load := 0.0
var _shield_drive := 0.0
var _shield_transfer := 0.0
var _collapse: float
var _fall_from: Array[Transform3D] = []
var _swing_id: int
var _contact_at: float = -1.0
var _check_blend: float
var _torso_turn: Vector3
var _from: int = Key.READY
var _to: int = Key.READY
var _mix: float


func build(coat: Color, marking: Color, rival: bool) -> void:
	add_child(_skeleton)
	Humanoid.build(_skeleton, coat, rival)
	_build_props(coat, marking, rival)
	_attach(_axe, B.AXE_HAND)
	_attach(_shield, B.SHIELD_HAND)
	_shield.position = Vector3(-0.025, 0.025, -0.085)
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
	_torso_turn = Vector3.ZERO
	_walk_time = 0.0
	_walk_weight = 0.0
	_feet_ready = false
	_plant_axe = false
	_hip_turn = 0.0
	_swing_leg = null
	_last_step = null
	_travel = Vector3.ZERO
	_balance = Vector2.ZERO
	_carry = Vector2.ZERO
	_gait_lean = Vector2.ZERO
	_step_bob = 0.0
	_attack_step_id = -1
	_travel_swing = -1
	_landing_rate = 1.0
	_landing_target = 1.0
	_hit_age = 1.0
	_guard = 0.0
	_collapse = 0.0
	_fall_from.clear()
	_swing_id = 0
	_contact_at = -1.0


func pose(fighter: Rules.Fighter, delta: float, settled: bool) -> void:
	var alive: bool = fighter.hp > 0.0
	_shield.visible = fighter.shield > 0.0
	if not alive:
		_pose_defeat(delta)
		_update_pulse(delta)
		return
	var motion: Vector2 = fighter.motion if not settled else Vector2.ZERO
	var attack_step: bool = fighter.stepped_this_tick and absf(motion.x) < 0.10 and motion.length_squared() > 0.005
	# From rest, widen the stance under the strike. A moving fighter keeps
	# the existing airborne boot and world-space support instead.
	if fighter.swing_id != _swing_id:
		_plant_axe = fighter.attack == Rules.Attack.AXE and motion.is_zero_approx() and _swing_leg == null
	if settled or not motion.is_zero_approx() or fighter.phase not in [Rules.Phase.WINDUP, Rules.Phase.ACTIVE]:
		_plant_axe = false
	_step_gait(motion, delta, fighter.swing_id if attack_step else -1)
	# The rules drop guard immediately, but the shove keeps the angle the
	# fighter was actually carrying, through extension and retraction.
	var holding_shield := fighter.attack != Rules.Attack.AXE and fighter.phase in [Rules.Phase.WINDUP, Rules.Phase.ACTIVE, Rules.Phase.RECOVERY]
	if not holding_shield or settled:
		_guard = lerpf(_guard, float(fighter.guarding and not settled), 1.0 - exp(-26.0 * delta))
	var braced: bool = _flashed_impact in [Rules.Impact.BLOCK, Rules.Impact.BREAK]
	var recoil: float = smoothstep(0.0, 0.175, _pulse_time) if braced else 0.0
	# Only a fresh swing with achieved step travel gets the traveling pose.
	if fighter.stepped_this_tick and fighter.chain_from < 0.0:
		_travel_swing = fighter.swing_id
	var traveling := _travel_swing == fighter.swing_id
	# The belt reverses first, then the shoulders, then the hand. All three
	# sample the same keys and reunite at the end of the contact window.
	_sample_action(fighter, settled, 0.078 if traveling else 0.064)
	var weight := _sample_key(WEIGHT)
	_hip_turn = _sample_key(CHEST).y * 0.64
	if traveling:
		# Bias the belt over the actual support ankle. Fade with achieved
		# velocity so a clipped advance is a weight shift, not a phantom lunge.
		var carry := clampf(_travel.length() / 1.4, 0.0, 1.0)
		var transfer := clampf(absf(weight.z) / 0.15, 0.0, 1.0)
		weight.x += _balance.x * 0.42 * carry * transfer
		weight.z *= lerpf(0.56, 1.0, carry)
	_sample_action(fighter, settled, 0.058 if traveling else 0.042)
	var turn := _sample_key(CHEST)
	_sample_action(fighter, settled, 0.022 if traveling else 0.0)
	var flinch: float = _reaction(_hit_age, 0.24) if fighter.phase != Rules.Phase.INTERRUPTED else _interrupt
	_sample_shield(fighter, settled)
	if fighter.attack != Rules.Attack.AXE:
		# Push off the rear leg before extending the arm. Negative pitch brings
		# the top of the spine toward local -Z, the fighter's forward direction.
		var rim := fighter.attack == Rules.Attack.SLAM
		weight = Vector3(0.032, -0.055, 0.035) * _shield_load
		weight += Vector3(-0.025, -0.052, -0.16 if rim else -0.11) * _shield_transfer
		turn = Vector3(-0.08, 0.20 if rim else 0.03, 0.04) * _shield_load
		turn += Vector3(-0.52 if rim else -0.23, -0.58 if rim else -0.28, 0.045) * _shield_transfer
		_hip_turn = turn.y * 0.52
	_pose_body(recoil, flinch, delta, weight, turn, fighter)
	_hit_age += delta
	_update_pulse(delta)


func _sample_shield(fighter: Rules.Fighter, settled: bool) -> void:
	_shield_load = 0.0
	_shield_drive = 0.0
	_shield_transfer = 0.0
	if settled or fighter.attack == Rules.Attack.AXE:
		return
	match fighter.phase:
		Rules.Phase.WINDUP, Rules.Phase.ACTIVE:
			var age := fighter.elapsed + (Rules.WINDUP if fighter.phase == Rules.Phase.ACTIVE else 0.0)
			_shield_transfer = smoothstep(Rules.WINDUP * 0.32, Rules.WINDUP + 0.008, age)
			_shield_drive = smoothstep(Rules.WINDUP * 0.53, Rules.WINDUP + 0.022, age)
			_shield_load = smoothstep(0, Rules.WINDUP * 0.38, age) * (1.0 - _shield_transfer)
		Rules.Phase.RECOVERY:
			_shield_drive = 1.0 - smoothstep(0, fighter.recovery * 0.88, fighter.elapsed)
			_shield_transfer = 1.0 - smoothstep(0.025, fighter.recovery, fighter.elapsed)


func _pose_defeat(delta: float) -> void:
	# Capture the actual last swing/brace instead of snapping to a standing idle.
	if _fall_from.is_empty():
		for bone: int in _skeleton.get_bone_count():
			_fall_from.append(_skeleton.get_bone_global_pose(bone))
	_collapse = minf(KNEEL_TIME, _collapse + delta)
	var sink := smoothstep(0.03, 0.83, _collapse)
	var fold := smoothstep(0.12, 1.03, _collapse)
	var hips := _fall_from[B.HIPS].origin.lerp(KNEEL_HIPS, sink)
	var hip_basis := _fall_from[B.HIPS].basis.slerp(Basis.from_euler(Vector3(-0.09, 0.06, 0.04)), sink)
	_set_pose(B.HIPS, hips, hip_basis)
	var chest_basis := _fall_from[B.CHEST].basis.slerp(Basis.from_euler(Vector3(-0.55, 0.10, 0.11)), fold)
	var chest := hips + (_fall_from[B.CHEST].origin - _fall_from[B.HIPS].origin).lerp(Vector3(-0.025, 0.22, -0.095), fold)
	_set_pose(B.CHEST, chest, chest_basis)
	var bow := smoothstep(0.21, KNEEL_TIME, _collapse)
	_set_pose(B.HEAD, chest + (_fall_from[B.HEAD].origin - _fall_from[B.CHEST].origin).lerp(chest_basis * Vector3.UP * 0.38, bow),
		_fall_from[B.HEAD].basis.slerp(Basis.from_euler(Vector3(-0.85, 0.17, 0.10)), bow))
	for thigh: int in [B.LEFT_THIGH, B.RIGHT_THIGH]:
		var rear := thigh == B.RIGHT_THIGH
		var tuck := smoothstep(0.02 if rear else 0.0, 0.76 if rear else 0.40, _collapse)
		var ankle := _fall_from[thigh + 2].origin.lerp(KNEEL_REAR if rear else KNEEL_FRONT, tuck)
		ankle.y += sin(PI * tuck) * (0.075 if rear else 0.035)
		var start: Vector3 = hips + hip_basis * (Humanoid.REST[thigh] - Humanoid.REST[B.HIPS])
		var pole := _fall_from[thigh + 1].origin.lerp(hip_basis * Vector3(0.22 if rear else -0.22, 0.08 if rear else 0.43, -0.44), tuck)
		_limb(thigh, start, ankle, pole, Vector3.DOWN, _fall_from[thigh + 2].basis.slerp(
			Basis.from_euler(Vector3(-0.38 if rear else 0.0, 0.0, 0.0)), tuck))
	for upper: int in [B.AXE_ARM, B.SHIELD_ARM]:
		var axe := upper == B.AXE_ARM
		var loose := smoothstep(0.08 if axe else 0.16, 1.04 if axe else KNEEL_TIME, _collapse)
		var hand := (_fall_from[upper + 2].origin - _fall_from[B.CHEST].origin).lerp(
			Vector3(0.34, -0.26, -0.13) if axe else Vector3(-0.31, -0.14, -0.29), loose)
		var elbow := (_fall_from[upper + 1].origin - _fall_from[B.CHEST].origin).lerp(
			Vector3(0.47 if axe else -0.48, -0.06, 0.08), loose)
		_arm(upper, chest, chest_basis, hand, elbow, _fall_from[upper + 2].basis.slerp(
			Basis.from_euler(Vector3(-1.30, -0.14, -0.32) if axe else Vector3(-0.25, 0.25, 0.19)), loose))


func flash(impact: Rules.Impact) -> void:
	super.flash(impact)
	if impact == Rules.Impact.CUT:
		_hit_age = 0.0


func _step_gait(motion: Vector2, delta: float, attack_step_id: int) -> void:
	_idle_time = fposmod(_idle_time + delta, _idle.length)
	var origin: Vector3 = global_position
	# Narrow a wide guard into a running gait. Travel itself supplies the
	# fore/aft separation while the support boot is planted in world space.
	var pace: float = clampf(motion.length() / Rules.PLAYER_SPEED, 0.0, 1.0)
	var depth := lerpf(_stance_depth, 0.28, smoothstep(0.1, 0.75, pace))
	var left_home: Vector3 = to_global(Vector3(-0.18, 0.096, -0.02 - 0.5 * depth))
	if _plant_axe:
		left_home += global_basis * Vector3(-0.045, 0.0, -0.099)
	var right_home: Vector3 = to_global(Vector3(0.18, 0.096, -0.02 + 0.5 * depth))
	var heading: float = global_rotation.y
	if not _feet_ready:
		_left_leg.planted_at = left_home
		_right_leg.planted_at = right_home
		_left_leg.heading = heading
		_right_leg.heading = heading
		_last_origin = origin
		_feet_ready = true
	# Use rendered travel, including the arc while circling. The planted boot stays
	# in world space as the fighter anchor translates and turns underneath the rig.
	var velocity: Vector3 = ((origin - _last_origin) / maxf(delta, 0.001)).limit_length(4.5)
	_last_origin = origin
	_travel = _travel.lerp(velocity, 1.0 - exp(-22.0 * delta))
	var speed: float = _travel.length()
	var moving: bool = motion.length_squared() > 0.005
	var local_travel: Vector3 = global_basis.inverse() * _travel / Rules.PLAYER_SPEED
	_gait_lean = _gait_lean.lerp(Vector2(local_travel.x, local_travel.z), 1.0 - exp(-16.0 * delta))
	# Use the simulated speed for step duration so an abrupt start doesn't
	# commit the rig to a slow step while the anchor is already at full speed.
	var cadence: float = lerpf(0.23, _running_step, pace)
	var lead: Vector3 = _travel * cadence * 0.40 if moving else Vector3.ZERO
	# Carry an airborne boot into the swing rather than restarting the gait.
	var attack_step: bool = attack_step_id >= 0
	var new_attack_step: bool = attack_step and attack_step_id != _attack_step_id
	if new_attack_step and _swing_leg != null:
		# Same boot and same path. Ease an early/mid-flight step into a longer
		# transfer; leave a boot already descending into its plant alone.
		if _step_elapsed < 0.65 * _step_duration:
			_landing_target = 0.67
		_attack_step_id = attack_step_id
		new_attack_step = false
	if _swing_leg == null and (not attack_step or new_attack_step):
		var left_error: float = _left_leg.planted_at.distance_to(left_home + lead)
		var right_error: float = _right_leg.planted_at.distance_to(right_home + lead)
		if new_attack_step or maxf(left_error, right_error) > (0.145 if moving else 0.055):
			_swing_leg = _left_leg if left_error >= right_error else _right_leg
			if new_attack_step:
				_attack_step_id = attack_step_id
			elif moving and _last_step == _swing_leg and minf(left_error, right_error) > 0.11:
				_swing_leg = _right_leg if _swing_leg == _left_leg else _left_leg
			_landing_target = 1.0
			_landing_rate = 1.0
			_step_elapsed = 0.0
			_step_duration = Rules.STEP_TIME if new_attack_step else (cadence if moving else 0.19)
			if _plant_axe:
				_step_duration = Rules.WINDUP
			_step_height = lerpf(0.07, 0.145, clampf(speed / Rules.PLAYER_SPEED, 0.0, 1.0)) if moving else 0.055
			var home: Vector3 = left_home if _swing_leg == _left_leg else right_home
			_step_target = home + (_travel * _step_duration * 1.24 if moving else Vector3.ZERO)
			_step_heading = heading
	var lift: float = 0.0
	var progress: float = 0.0
	if _swing_leg != null:
		_landing_rate = lerpf(_landing_rate, _landing_target if attack_step else 1.0, 1.0 - exp(-28.0 * delta))
		var rate := lerpf(1.0, _landing_rate, sin(PI * _step_elapsed / _step_duration) ** 2)
		# A first step can begin at walking speed and reach a sprint before
		# touchdown. Shorten the remaining flight without rewinding the pose.
		if moving and not attack_step and cadence < _step_duration:
			_step_elapsed *= cadence / _step_duration
			_step_duration = cadence
		_step_elapsed += delta * rate
		progress = minf(1.0, _step_elapsed / _step_duration)
		if progress < 0.7:
			var home: Vector3 = left_home if _swing_leg == _left_leg else right_home
			var landing_lead: Vector3 = _travel * _step_duration * (1.24 - progress) if moving else Vector3.ZERO
			_step_target = _step_target.lerp(home + landing_lead, 1.0 - exp(-26.0 * delta))
			_step_heading = lerp_angle(_step_heading, heading, 1.0 - exp(-26.0 * delta))
		# Zero vertical speed at lift-off and touchdown. Keep the boot from
		# swinging like a rigid pendulum through short corrective steps.
		lift = sin(PI * progress) ** 2 * _step_height
		if progress >= 1.0:
			_swing_leg.planted_at = _step_target
			_swing_leg.heading = _step_heading
			_last_step = _swing_leg
			_swing_leg = null
	_place_leg(_left_leg, -1.0, progress, lift, heading)
	_place_leg(_right_leg, 1.0, progress, lift, heading)
	var support: Vector3 = (_left_leg.ankle + _right_leg.ankle) * 0.5
	if _swing_leg != null:
		var planted: Vector3 = _right_leg.ankle if _swing_leg == _left_leg else _left_leg.ankle
		support = support.lerp(planted, 0.50 * sin(PI * progress))
	_balance = _balance.lerp(Vector2(support.x, support.z).limit_length(0.25), 1.0 - exp(-20.0 * delta))
	_carry = _carry.lerp(_balance, 1.0 - exp(-10.0 * delta))
	_step_bob = lerpf(_step_bob, lift, 1.0 - exp(-23.0 * delta))
	_walk_weight = lerpf(_walk_weight, smoothstep(0.05, 2.0, speed), 1.0 - exp(-15.0 * delta))
	_walk_time = fposmod(_walk_time + delta * minf(speed / 1.8, 2.1), _walk.length)


func _place_leg(leg: LegPose, side: float, progress: float, lift: float, heading: float) -> void:
	var at: Vector3 = leg.planted_at
	var yaw: float = leg.heading
	var pitch: float = 0.0
	if leg == _swing_leg:
		var mix: float = smoothstep(0.0, 1.0, progress)
		at = at.lerp(_step_target, mix) + Vector3.UP * lift
		yaw = lerp_angle(yaw, _step_heading, mix)
		pitch = -0.19 * sin(TAU * progress)
	leg.ankle = to_local(at)
	leg.knee = Vector3(side * 0.18, 0.49, leg.ankle.z - 0.24)
	leg.foot = Basis.from_euler(Vector3(pitch, angle_difference(heading, yaw), 0.0))


# Lead is bounded below (windup + active)/PI so no channel runs backwards.
func _action_age(age: float, lead: float) -> float:
	var beat := clampf(age / (Rules.WINDUP + Rules.ACTIVE), 0.0, 1.0)
	return age + lead * sin(PI * beat)


func _sample_action(fighter: Rules.Fighter, settled: bool, lead: float) -> void:
	_key(Key.READY, Key.READY, 0.0)
	_interrupt = 0.0
	_unwind = 0.0
	_chain_entry = -1.0
	_chain_progress = 0.0
	_check_blend = 0.0
	if settled:
		return
	if fighter.swing_id != _swing_id:
		_swing_id = fighter.swing_id
		_contact_at = -1.0
	var stopped: bool = fighter.impact in [Rules.Impact.BLOCK, Rules.Impact.BREAK]
	match fighter.phase:
		Rules.Phase.WINDUP:
			_windup(_action_age(fighter.elapsed, lead), fighter.chain_from, fighter.recovery)
		Rules.Phase.ACTIVE:
			var sweep: float = _release(_action_age(Rules.WINDUP + fighter.elapsed, lead) - Rules.WINDUP)
			if stopped:
				if _contact_at < 0.0:
					_contact_at = fighter.elapsed
				sweep = _release(_action_age(Rules.WINDUP + _contact_at, lead) - Rules.WINDUP)
				_check_blend = smoothstep(_contact_at, minf(Rules.ACTIVE, _contact_at + 0.075), fighter.elapsed)
			if sweep < 0.5:
				_key(Key.LOAD, Key.CREST, 2.0 * sweep)
			else:
				_key(Key.CREST, Key.FOLLOW, 2.0 * sweep - 1.0)
		Rules.Phase.RECOVERY:
			_key(Key.CHECK if stopped else Key.FOLLOW, Key.READY,
				smoothstep(0.0, fighter.recovery, fighter.elapsed))
		Rules.Phase.INTERRUPTED:
			_windup(_action_age(fighter.interrupted_at, lead), fighter.chain_from, fighter.recovery)
			_unwind = smoothstep(0.0, Rules.STAGGER, fighter.elapsed)
			_interrupt = _reaction(fighter.elapsed, Rules.STAGGER)


func _windup(elapsed: float, chain_from: float, previous_recovery: float) -> void:
	var load_end: float = Rules.WINDUP * 0.81
	if elapsed < load_end:
		_key(Key.READY, Key.LOAD, smoothstep(0.0, load_end, elapsed))
		if chain_from >= 0.0:
			_chain_entry = smoothstep(0.0, previous_recovery, chain_from)
			_chain_progress = clampf(elapsed / load_end, 0.0, 1.0)
	else:
		var sweep := _release(elapsed - Rules.WINDUP)
		if sweep < 0.5:
			_key(Key.LOAD, Key.CREST, 2.0 * sweep)
		else:
			_key(Key.CREST, Key.FOLLOW, 2.0 * sweep - 1.0)


func _release(active_elapsed: float) -> float:
	return smoothstep(-Rules.WINDUP * 0.19, Rules.ACTIVE, active_elapsed)


func _reaction(age: float, duration: float) -> float:
	return smoothstep(0.0, 0.045, age) * (1.0 - smoothstep(0.045, duration, age))


func _key(from: int, to: int, mix: float) -> void:
	_from = from
	_to = to
	_mix = mix


func _pose_body(recoil: float, flinch: float, delta: float, weight: Vector3, turn: Vector3, fighter: Rules.Fighter) -> void:
	var idle_hip: Vector3 = _idle.position_track_interpolate(0, _idle_time)
	var walk_hip: Vector3 = _walk.position_track_interpolate(0, _walk_time)
	var hips := Vector3(idle_hip.x * (1.0 - _walk_weight) + 0.55 * _balance.x + 0.045 * _gait_lean.x,
		lerpf(idle_hip.y, walk_hip.y, _walk_weight * 0.30) + 0.26 * _step_bob - 0.031 * _guard - 0.07 * flinch,
		0.045 - 0.044 * _guard + 0.046 * recoil + 0.12 * flinch + 0.33 * _balance.y) + weight
	var stride_twist: float = (_carry.x * 2.6 + (_right_leg.ankle.z - _left_leg.ankle.z - _stance_depth) * 0.66) * _walk_weight
	var hip_basis := Basis.from_euler(Vector3(-0.05 * _gait_lean.y,
		_hip_turn + 0.23 * stride_twist, -0.48 * _balance.x - 0.07 * _gait_lean.x))
	_torso_turn = _torso_turn.lerp(turn, 1.0 - exp(-34.0 * delta))
	var chest_basis := Basis.from_euler(_torso_turn + Vector3(-0.11 * recoil + 0.09 * _guard - 0.29 * flinch - 0.13 * _gait_lean.y,
		-0.29 * stride_twist + 0.16 * _guard - 0.23 * flinch, -0.61 * _carry.x - 0.13 * _gait_lean.x + 0.19 * flinch))
	# Drop the pelvis to support extended steps rather than lifting a planted boot
	# when the ankle target would otherwise be beyond the leg's reach.
	hips.y = minf(hips.y, minf(_max_hip_height(B.LEFT_THIGH, hips, hip_basis, _left_leg.ankle),
		_max_hip_height(B.RIGHT_THIGH, hips, hip_basis, _right_leg.ankle)))
	var chest: Vector3 = hips + Vector3(turn.z * 0.13, 0.25, -turn.x * 0.23)
	# Bend from the pelvis: the chest and neck follow the same spine axis.
	var bend := _shield_transfer if fighter.attack != Rules.Attack.AXE else smoothstep(0.0, 0.27, -turn.x)
	chest = chest.lerp(hips + chest_basis.y * 0.25, bend)
	_set_pose(B.HIPS, hips, hip_basis)
	_set_pose(B.CHEST, chest, chest_basis)
	_set_pose(B.HEAD, chest + chest_basis * Vector3(0.0, 0.38, 0.0),
		Basis.from_euler(Vector3(turn.x * 0.26 - 0.16 * flinch, turn.y * 0.32, turn.z * 0.24)))
	_pose_leg(B.LEFT_THIGH, hips, hip_basis, _left_leg)
	_pose_leg(B.RIGHT_THIGH, hips, hip_basis, _right_leg)

	var axe_hand: Vector3 = _sample_key(AXE_HAND)
	var orbit: float = sin(PI * _chain_progress) * (1.0 - _unwind)
	# Bow the hand path away from the straight chord between load and contact.
	if _from == Key.LOAD:
		axe_hand += Vector3(0.12, 0.09, -0.07) * sin(PI * _mix) * (1.0 - _check_blend)
	axe_hand += Vector3(0.25 * orbit + 0.038 * _guard + 0.08 * flinch,
		0.046 * _guard - 0.15 * flinch - 0.085 * orbit, stride_twist * 0.19 + 0.15 * flinch + 0.11 * orbit)
	var wrist_from := Basis.from_euler(AXE_WRIST[_from])
	if _chain_entry >= 0.0:
		wrist_from = Basis.from_euler(AXE_WRIST[Key.FOLLOW]).slerp(wrist_from, _chain_entry)
	var axe_wrist: Basis = wrist_from.slerp(Basis.from_euler(AXE_WRIST[_to]), _mix)
	axe_wrist = axe_wrist.slerp(Basis.from_euler(AXE_WRIST[Key.CHECK]), _check_blend)
	axe_wrist = axe_wrist.slerp(Basis.from_euler(AXE_WRIST[Key.READY]), _unwind)
	axe_wrist *= Basis.from_euler(Vector3(0.0, -0.45 * orbit, 0.65 * orbit))
	var extent := attack_extension(fighter)
	if fighter.attack != Rules.Attack.AXE:
		axe_hand = AXE_HAND[Key.READY] + Vector3(0.08, -0.10, 0.48) * _shield_transfer
		axe_wrist = Basis.from_euler(AXE_WRIST[Key.READY])
	elif fighter.axe_count % 2 == 0:
		axe_hand += Vector3(0.14, -0.22, 0.0) * extent
		axe_wrist *= Basis.from_euler(Vector3(0, 0, 0.42 * extent))
	_arm(B.AXE_ARM, chest, chest_basis, axe_hand, Vector3(0.57, -0.20 + 0.39 * maxf(0.0, axe_hand.y), 0.07), axe_wrist)
	var shield_hand := Vector3(-0.29, 0.035 + 0.045 * absf(stride_twist), -0.39 - 0.05 * stride_twist)
	shield_hand = shield_hand.lerp(Vector3(-0.18, 0.185, -0.46), _guard)
	shield_hand += Vector3(-0.025, -0.055, 0.115) * recoil + Vector3(-0.09, -0.06, 0.11) * flinch
	var shield_wrist := Basis.from_euler(Vector3(lerpf(0.14, -0.06, _guard) - 0.18 * recoil,
		lerpf(0.38, 0.12, _guard), -0.10 - 0.12 * recoil))
	if fighter.attack == Rules.Attack.AXE:
		# The off hand draws in as the axe shoulder comes through.
		shield_hand += Vector3(-0.13, -0.045, 0.25) * maxf(0.0, _torso_turn.y)
	elif fighter.attack == Rules.Attack.SHOVE:
		# Flat face, straight path. Only the elbow opens as the shoulder drives.
		shield_hand.z -= 0.32 * _shield_drive
		shield_hand.y += 0.065 * _shield_drive
	elif fighter.attack == Rules.Attack.SLAM:
		# Turn about the vertical axis during the shoulder lead, presenting
		# the side rim before extending. Never tip the disc down like a lid.
		shield_hand += Vector3(-0.12, 0.015, 0.055) * _shield_load
		shield_hand = shield_hand.lerp(Vector3(-0.15, 0.30, -0.91), _shield_drive)
		shield_wrist = shield_wrist.slerp(Basis(Vector3.UP, -1.36), _shield_transfer)
	if fighter.guard_open > 0.0:
		var open := smoothstep(0.0, 0.13, fighter.guard_open) * smoothstep(0.0, 0.065, Rules.GUARD_OPEN - fighter.guard_open)
		shield_hand = shield_hand.lerp(Vector3(-0.68, -0.14, 0.04), open)
		shield_wrist = shield_wrist.slerp(Basis.from_euler(Vector3(-0.54, 1.3, 0.48)), open)
	_arm(B.SHIELD_ARM, chest, chest_basis, shield_hand, Vector3(-0.54, -0.15, -0.035), shield_wrist)


func _sample_key(keys: Array) -> Vector3:
	var start: Vector3 = keys[_from]
	if _chain_entry >= 0.0:
		var follow: Vector3 = keys[Key.FOLLOW]
		start = follow.lerp(start, _chain_entry)
	return start.lerp(keys[_to], _mix).lerp(keys[Key.CHECK], _check_blend).lerp(keys[Key.READY], _unwind)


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
