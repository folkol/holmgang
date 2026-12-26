extends RefCounted
## One Holme bout. Inputs are logical actions; the scene only presents this simulation.

const SHORE_RADIUS: float = 5.6
const FOOT_LIMIT: float = SHORE_RADIUS - 0.28
const MIN_GAP: float = 1.42
const PLAYER_SPEED: float = 5.35
const RIVAL_SPEED: float = 3.95
const REACH: float = 2.47
const WINDUP: float = 8.0 / 60.0
const ACTIVE: float = 8.0 / 60.0
const STEP_DISTANCE: float = 0.30
const STEP_TIME: float = WINDUP + 0.04
const PLAYER_RECOVERY: float = 0.19
const RIVAL_RECOVERY: float = 0.46
const CHAIN_AFTER: float = 0.08
const MAX_HP: float = 100.0
const MAX_SHIELD: float = 100.0
const PLAYER_START := Vector2(0.0, 2.1)
const RIVAL_START := Vector2(0.0, -1.4)

const STAGGER: float = 0.24

enum Phase { READY, WINDUP, ACTIVE, RECOVERY, INTERRUPTED }
enum Impact { NONE, MISS, BLOCK, BREAK, CUT, PUSH }
enum Attack { AXE, SHOVE, SLAM }
const SHOVE_RANGE := 1.85
const AXE_COST := 34.0
const SHOVE_COST := 28.0
const SLAM_COST := 42.0
const ARM_REGEN := 48.0
enum Result { LIVE, VICTORY, DEFEAT }

class Fighter:
	var at: Vector2
	var motion: Vector2
	var stride: Vector2 # Local steering velocity, separate from committed steps and recoil.
	var recoil: Vector2
	var hp: float = MAX_HP
	var shield: float = MAX_SHIELD
	var bleed: float
	var guarding: bool
	var brace_strain: float
	var phase: Phase = Phase.READY
	var elapsed: float
	var recovery: float
	var lockout: float
	var aim: Vector2
	var impact: Impact = Impact.NONE
	var swing_id: int
	var combo: int
	var attack := Attack.AXE
	var axe_energy := 100.0
	var shield_energy := 100.0
	var axe_count := 0
	var resting_axe := false
	var resting_shield := false

	func can_pay(kind: Attack) -> bool:
		if kind == Attack.AXE:
			return not resting_axe and axe_energy >= AXE_COST
		return shield > 0 and not resting_shield and shield_energy >= (SHOVE_COST if kind == Attack.SHOVE else SLAM_COST)

	func rest_arms(dt: float) -> void:
		if phase == Phase.READY or attack != Attack.AXE:
			axe_energy = minf(100.0, axe_energy + ARM_REGEN * dt)
		if phase == Phase.READY or attack == Attack.AXE:
			shield_energy = minf(100.0, shield_energy + ARM_REGEN * dt)
		if axe_energy >= 75.0:
			resting_axe = false
		if shield_energy >= 75.0:
			resting_shield = false

	var footwork_scale: float = 1.0
	var interrupted_at: float
	var cut_id: int
	# Recovery time at takeoff, or -1 for a fresh swing. The view uses this to
	# begin the next windup at the previous swing's exact recovery pose.
	var chain_from: float = -1.0
	var step_distance: float
	var step_coasting: bool
	var stepped_this_tick: bool

	func start_swing(toward: Vector2, follow_through: float = -1.0, kind := Attack.AXE) -> void:
		attack = kind
		if attack == Attack.AXE:
			axe_count += 1
			axe_energy -= AXE_COST
			resting_axe = axe_energy < AXE_COST
		else:
			shield_energy -= SHOVE_COST if attack == Attack.SHOVE else SLAM_COST
			resting_shield = shield_energy < SHOVE_COST
		step_distance = 0.0
		combo = combo + 1 if follow_through >= 0.0 else 1
		chain_from = follow_through
		aim = toward.normalized()
		guarding = false
		elapsed = 0.0
		phase = Phase.WINDUP
		impact = Impact.NONE
		swing_id += 1


var step_swings_enabled: bool = true
var player: Fighter
var rival: Fighter
var result: Result
var event_id: int
var last_impact: Impact
var last_attacker: Fighter
var _rng := RandomNumberGenerator.new()
var _rival_wait: float
var _rival_side: float
var _reset_time: float


func _init() -> void:
	_rng.randomize()
	rematch()


func rematch() -> void:
	player = Fighter.new()
	rival = Fighter.new()
	player.at = PLAYER_START
	rival.at = RIVAL_START
	result = Result.LIVE
	event_id = 0
	last_impact = Impact.NONE
	last_attacker = null
	_reset_time = 0.0
	_rival_wait = 0.18
	_rival_side = _rng.randf_range(-0.45, 0.45)


func step(move: Vector2, swing: bool, shield_attack: bool, dt: float) -> void:
	if result != Result.LIVE:
		return
	for fighter: Fighter in [player, rival]:
		fighter.rest_arms(dt)
		fighter.hp = maxf(0.0, fighter.hp - fighter.bleed * dt)
		fighter.lockout = maxf(0.0, fighter.lockout - dt)
	if _finish_if_needed():
		return

	# Decide from the existing visible state before applying this tick's player actions.
	var rival_move: Vector2 = _decide_rival(dt)
	var kind := Attack.AXE if swing else (Attack.SHOVE if player.at.distance_to(rival.at) <= SHOVE_RANGE else Attack.SLAM)
	var pressing := swing or shield_attack
	if player.phase == Phase.READY:
		player.guarding = not pressing and player.shield > 0 and not player.resting_shield
		if pressing and player.can_pay(kind) and player.lockout <= 0.0:
			_start_fresh_swing(player, rival, move, kind)
	elif swing and _can_chain(player, rival):
		player.start_swing(rival.at - player.at, player.elapsed)
	for fighter: Fighter in [player, rival]:
		fighter.brace_strain = 1.0 - fighter.shield_energy / 100.0
	_move(player, rival, move, PLAYER_SPEED, dt)
	_move(rival, player, rival_move, RIVAL_SPEED, dt)

	# Sample both contacts before applying either. A landed blow does not erase a trade.
	var player_quality: float = _advance_swing(player, rival, PLAYER_RECOVERY, dt)
	var rival_quality: float = _advance_swing(rival, player, RIVAL_RECOVERY, dt)
	if player_quality > 0.0:
		_contact(player, rival, player_quality)
	if rival_quality > 0.0:
		_contact(rival, player, rival_quality)
	_finish_if_needed()


func _finish_if_needed() -> bool:
	if player.hp <= 0.0:
		result = Result.DEFEAT  # A simultaneous loss is not a victory.
	elif rival.hp <= 0.0:
		result = Result.VICTORY
	return result != Result.LIVE


func _can_chain(fighter: Fighter, _opponent: Fighter) -> bool:
	return (fighter.phase == Phase.RECOVERY and fighter.elapsed >= CHAIN_AFTER and fighter.lockout <= 0.0
		and fighter.impact in [Impact.CUT, Impact.MISS] and fighter.attack == Attack.AXE and fighter.can_pay(Attack.AXE))


func _decide_rival(dt: float) -> Vector2:
	var distance: float = rival.at.distance_to(player.at)
	if rival.phase == Phase.READY:
		rival.guarding = rival.shield > 0 and not rival.resting_shield
	if _reset_time > 0.0:
		_reset_time = maxf(0.0, _reset_time - dt)
		return Vector2(_rival_side, clampf((2.95 - distance) * 1.8, -0.25, 0.85))
	if rival.phase != Phase.READY:
		# Commit at the chain beat. Don't ambush someone closing on a whiff late in recovery.
		if _can_chain(rival, player) and rival.elapsed < CHAIN_AFTER + dt and distance <= REACH + 0.12:
			rival.start_swing(player.at - rival.at, rival.elapsed)
		elif rival.phase == Phase.RECOVERY and rival.elapsed >= minf(0.30, rival.recovery - 0.04):
			_reset_time = 0.62
		return Vector2(_rival_side, 0.0)

	# Wait behind the passive shield rather than starting into a visible attack.
	if rival.guarding and player.phase in [Phase.WINDUP, Phase.ACTIVE]:
		return Vector2.ZERO

	var press: float = clampf((distance - 2.05) * 3.4, 0.0, 1.0)
	if distance <= 2.24 and rival.lockout <= 0.0 and rival.can_pay(Attack.AXE):
		_rival_wait -= dt
		if _rival_wait <= 0.0:
			_start_fresh_swing(rival, player, Vector2(0.0, -press))
			_rival_wait = _rng.randf_range(0.14, 0.29)
			_rival_side = -signf(_rival_side) * _rng.randf_range(0.35, 0.60)
			return Vector2.ZERO
	return Vector2(_rival_side * (1.0 - press), -press)


func _start_fresh_swing(fighter: Fighter, opponent: Fighter, intent: Vector2, kind := Attack.AXE) -> void:
	fighter.start_swing(opponent.at - fighter.at, -1.0, kind)
	if step_swings_enabled:
		fighter.step_distance = STEP_DISTANCE * clampf(-intent.y, 0.0, 1.0)
		fighter.step_coasting = fighter.motion.y < -0.1
		if fighter.step_distance > 0.0:
			# The push-off replaces radial momentum, including a retreat feint.
			fighter.stride.y = 0.0


func _step_travel(fighter: Fighter, opponent: Fighter, dt: float) -> Vector2:
	if fighter.step_distance <= 0.0 or fighter.phase not in [Phase.WINDUP, Phase.ACTIVE]:
		return Vector2.ZERO
	var age: float = fighter.elapsed + (WINDUP if fighter.phase == Phase.ACTIVE else 0.0)
	var start: float = clampf(age / STEP_TIME, 0.0, 1.0)
	var end: float = clampf((age + dt) / STEP_TIME, 0.0, 1.0)
	var fraction: float = smoothstep(0.0, 1.0, end) - smoothstep(0.0, 1.0, start)
	if fighter.step_coasting:
		fraction = (1.0 - start) ** 2 - (1.0 - end) ** 2
	var distance: float = fighter.step_distance * fraction
	var heading: Vector2 = fighter.aim
	var along: float = fighter.at.dot(heading)
	var shore_exit: float = -along + sqrt(maxf(0.0, along * along + FOOT_LIMIT * FOOT_LIMIT - fighter.at.length_squared()))
	var offset: Vector2 = opponent.at - fighter.at
	var ahead: float = offset.dot(heading)
	# Clip at the first intersection with the gap circle, not merely at the
	# end point. The rival may have circled away from the original aim.
	var gap_discriminant: float = ahead * ahead + MIN_GAP * MIN_GAP - offset.length_squared()
	if ahead > 0.0 and gap_discriminant > 0.0:
		distance = minf(distance, ahead - sqrt(gap_discriminant))
	return heading * maxf(0.0, minf(distance, shore_exit))


func _move(fighter: Fighter, opponent: Fighter, intent: Vector2, speed: float, dt: float) -> void:
	fighter.motion = Vector2.ZERO
	fighter.stepped_this_tick = false
	var old: Vector2 = fighter.at
	var radial: Vector2 = (old - opponent.at).normalized()
	# A planted or staggered fighter still receives shield knockback.
	if not fighter.recoil.is_zero_approx():
		var push := fighter.recoil * (1.0 - exp(-24.0 * dt))
		fighter.recoil -= push
		var pushed := (old + push).limit_length(FOOT_LIMIT)
		if pushed.distance_to(opponent.at) >= MIN_GAP:
			fighter.at = pushed
			_record_motion(fighter, (pushed - old) / dt, radial)
	if fighter.phase == Phase.INTERRUPTED:
		fighter.footwork_scale = 0.0
		fighter.stride = Vector2.ZERO
		return
	if fighter.phase != Phase.READY:
		var displacement: Vector2 = _step_travel(fighter, opponent, dt)
		if not displacement.is_zero_approx():
			fighter.at += displacement
			fighter.stepped_this_tick = true
		if not step_swings_enabled:
			fighter.stride = Vector2.ZERO
			return
		if fighter.stepped_this_tick:
			fighter.stride.y = maxf(0.0, fighter.stride.y)
			intent.y = maxf(0.0, intent.y) # Don't double-count the committed forward step.
	var pace: float = 1.0
	match fighter.phase:
		Phase.WINDUP: pace = 0.76
		Phase.ACTIVE: pace = 0.52
		Phase.RECOVERY: pace = lerpf(0.65, 1.0, smoothstep(0.0, fighter.recovery, fighter.elapsed))
	fighter.footwork_scale = move_toward(fighter.footwork_scale, pace, 9.0 * dt)
	var acceleration := 112.0 if intent.dot(fighter.stride) <= 0.0 else 76.0
	fighter.stride = fighter.stride.move_toward(intent.limit_length() * speed * fighter.footwork_scale, acceleration * dt)
	if fighter.stride.is_zero_approx():
		_record_motion(fighter, (fighter.at - old) / dt, radial)
		return
	var offset: Vector2 = fighter.at - opponent.at
	var distance: float = offset.length()
	var travel: Vector2 = fighter.stride * dt
	# World XZ uses the opposite rotation sign to Vector2's angle.
	var angle: float = -travel.x / distance
	var radius: float = maxf(MIN_GAP, distance + travel.y)
	var desired: Vector2 = opponent.at + offset.normalized().rotated(angle) * radius
	if desired.length_squared() > FOOT_LIMIT * FOOT_LIMIT:
		if is_zero_approx(travel.y):
			# Stop at the edge of the feasible orbit, not by shrinking the gap.
			var lo: float = 0.0
			var hi: float = 1.0
			for iteration: int in range(12):
				var t: float = (lo + hi) * 0.5
				var point: Vector2 = opponent.at + offset.rotated(angle * t)
				if point.length_squared() <= FOOT_LIMIT * FOOT_LIMIT:
					lo = t
				else:
					hi = t
			desired = opponent.at + offset.rotated(angle * lo)
		else:
			# Reject outward motion while preserving the component along the shore.
			desired = desired.limit_length(FOOT_LIMIT)
	if desired.distance_to(opponent.at) >= MIN_GAP - 0.0001:
		fighter.at = desired
	_record_motion(fighter, (fighter.at - old) / dt, offset.normalized())


func _record_motion(fighter: Fighter, velocity: Vector2, radial: Vector2) -> void:
	fighter.motion = Vector2(velocity.dot(Vector2(radial.y, -radial.x)), velocity.dot(radial))


func _advance_swing(attacker: Fighter, target: Fighter, recovery: float, dt: float) -> float:
	attacker.elapsed += dt
	match attacker.phase:
		Phase.WINDUP:
			if attacker.elapsed >= WINDUP:
				attacker.phase = Phase.ACTIVE
				attacker.elapsed -= WINDUP
		Phase.ACTIVE:
			if attacker.elapsed >= ACTIVE:
				if attacker.impact == Impact.NONE:
					_report(attacker, Impact.MISS)
				attacker.recovery = 0.15 if attacker.impact in [Impact.BLOCK, Impact.BREAK] else recovery
				attacker.phase = Phase.RECOVERY
				attacker.elapsed -= ACTIVE
			elif attacker.impact == Impact.NONE:
				var offset: Vector2 = target.at - attacker.at
				var phase: float = attacker.elapsed / ACTIVE
				var crest: float = sin(PI * phase)
				var reach_now: float = lerpf(1.10, SHOVE_RANGE + 0.12 if attacker.attack == Attack.SHOVE else REACH, crest)
				var distance: float = offset.length()
				if distance <= reach_now and attacker.aim.dot(offset / distance) >= 0.52:
					var spacing: float = smoothstep(MIN_GAP, 2.17, distance)
					return lerpf(0.51, 1.0, crest) * lerpf(0.68, 1.0, spacing)
		Phase.RECOVERY, Phase.INTERRUPTED:
			var duration: float = STAGGER if attacker.phase == Phase.INTERRUPTED else attacker.recovery
			if attacker.elapsed >= duration:
				attacker.phase = Phase.READY
				attacker.elapsed = 0.0
	return 0.0


func _contact(attacker: Fighter, target: Fighter, quality: float) -> void:
	if attacker.attack != Attack.AXE:
		var slam := attacker.attack == Attack.SLAM
		var outward := (target.at - attacker.at).normalized()
		target.recoil = outward * (0.35 if slam else 0.65)
		var met_guard := target.guarding
		if met_guard and slam:
			target.shield = maxf(0.0, target.shield - 20.0 * quality)
			target.guarding = false
		elif slam:
			target.hp = maxf(0.0, target.hp - 7.0 * quality)
		_report(attacker, Impact.BREAK if slam and target.shield == 0 and met_guard else Impact.PUSH)
		return
	if target.guarding and target.shield > 0.0:
		target.shield_energy = maxf(0.0, target.shield_energy - 18.0)
		target.resting_shield = target.shield_energy < SHOVE_COST
		attacker.step_distance = 0.0
		target.shield = maxf(0.0, target.shield - lerpf(27.0, 42.0, target.brace_strain) * quality)
		if target.shield == 0.0:
			target.guarding = false
			_report(attacker, Impact.BREAK)
		else:
			_report(attacker, Impact.BLOCK)
		# A stopped swing takes less time to retract, but longer before it can attack again.
		attacker.lockout = 0.40
	else:
		# Reserve decisive wounds for a centered contact near the swing crest.
		# The same unbraced opponent can take a graze without a critical-hit roll.
		var alignment: float = attacker.aim.dot((target.at - attacker.at).normalized())
		var depth: float = smoothstep(0.96, 0.995, quality) * smoothstep(0.94, 0.995, alignment)
		target.hp = maxf(0.0, target.hp - lerpf(15.0 * quality, 72.0, depth))
		target.bleed += lerpf(0.05 * quality, 8.0, depth)
		target.cut_id += 1
		# Both swings have advanced this tick. Do not cancel one that has already
		# entered ACTIVE, or extend the stagger on a second cut.
		if target.phase == Phase.WINDUP:
			target.step_distance = 0.0
			target.interrupted_at = target.elapsed
			target.phase = Phase.INTERRUPTED
			target.elapsed = 0.0
		_report(attacker, Impact.CUT)


func _report(attacker: Fighter, impact: Impact) -> void:
	attacker.impact = impact
	last_attacker = attacker
	last_impact = impact
	event_id += 1
