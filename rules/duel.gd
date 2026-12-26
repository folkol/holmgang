extends RefCounted
## One Holme bout. Inputs are logical actions; the scene only presents this simulation.

const SHORE_RADIUS: float = 5.6
const FOOT_LIMIT: float = SHORE_RADIUS - 0.28
const MIN_GAP: float = 1.42
const PLAYER_SPEED: float = 4.85
const BACKPEDAL_SPEED := 3.15
const ORBIT_GAP := 3.5
const ENTRY_GAP := 3.18
const DRIVE_DISTANCE := 0.98
const PLAYER_LUNGE := 1.22
const RIM_STEP := 0.48
const RIM_REACH := 2.31
const RUSH_WINDUP := 0.25
const GUARD_OPEN := 0.46
const RIVAL_SPEED: float = 3.95
const REACH: float = 2.47
const WINDUP: float = 10.0 / 60.0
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
	var guard_open: float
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
	var approach_speed: float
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
var _retreat_time := 0.0
var _opening := true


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
	_reset_time = 1.15
	_retreat_time = 0.0
	_opening = true
	_rival_wait = 0.18
	_rival_side = _rng.randf_range(0.35, 0.55) * (-1 if _rng.randi() % 2 else 1)


func step(move: Vector2, swing: bool, shield_attack: bool, dt: float) -> void:
	if result != Result.LIVE:
		return
	for fighter: Fighter in [player, rival]:
		fighter.rest_arms(dt)
		fighter.hp = maxf(0.0, fighter.hp - fighter.bleed * dt)
		fighter.lockout = maxf(0.0, fighter.lockout - dt)
		fighter.guard_open = maxf(0.0, fighter.guard_open - dt)
	if _finish_if_needed():
		return

	# Decide from the existing visible state before applying this tick's player actions.
	var rival_move: Vector2 = _decide_rival(dt)
	var kind := Attack.AXE if swing else (Attack.SHOVE if player.at.distance_to(rival.at) <= SHOVE_RANGE else Attack.SLAM)
	var pressing := swing or shield_attack
	if player.phase == Phase.READY:
		player.guarding = not pressing and player.shield > 0 and not player.resting_shield
		if pressing and player.can_pay(kind) and player.lockout <= 0.0:
			_player_attack(kind, move)
	elif swing and _can_chain(player, rival):
		player.start_swing(rival.at - player.at, player.elapsed)
	elif pressing and player.phase == Phase.RECOVERY and player.elapsed >= CHAIN_AFTER and player.can_pay(kind):
		# Switch arms during retraction. A checked axe can still set up a shove;
		# a landed rim strike gives the axe a brief window through guard.
		var after_rim := player.attack == Attack.SLAM and swing and player.impact in [Impact.PUSH, Impact.BREAK]
		var after_axe := player.attack == Attack.AXE and not swing and player.impact in [Impact.BLOCK, Impact.BREAK, Impact.CUT]
		if after_rim or after_axe:
			_player_attack(kind, move)
	for fighter: Fighter in [player, rival]:
		fighter.brace_strain = 1.0 - fighter.shield_energy / 100.0
	# One quick backstep, then a slower backward shuffle. A single released
	# frame doesn't refresh the burst. Circling keeps its lateral speed.
	_retreat_time = clampf(_retreat_time + dt * (move.y if move.y > 0 else -1.0), 0.0, 0.36)
	if move.y > 0:
		var retreat_speed := lerpf(PLAYER_SPEED, BACKPEDAL_SPEED, smoothstep(0.22, 0.36, _retreat_time))
		move.y *= retreat_speed / PLAYER_SPEED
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


func _player_attack(kind: Attack, move: Vector2) -> void:
	player.start_swing(rival.at - player.at, -1.0, kind)
	var forward := clampf(-move.y, 0.0, 1.0)
	if kind == Attack.SLAM:
		_commit_step(player, lerpf(RIM_STEP, PLAYER_LUNGE, forward))
	elif kind == Attack.AXE:
		var gap := player.at.distance_to(rival.at)
		var lunge := lerpf(STEP_DISTANCE, PLAYER_LUNGE, smoothstep(2.65, ORBIT_GAP, gap))
		_commit_step(player, forward * lunge)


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
		rival.guarding = rival.shield > 0 and not rival.resting_shield and rival.guard_open <= 0.0
	if rival.phase == Phase.READY and rival.guarding and player.phase in [Phase.WINDUP, Phase.ACTIVE]:
		return Vector2.ZERO # Brace rather than reacting to input before the windup.
	if _opening and (distance < 2.6 or rival.phase != Phase.READY):
		_opening = false
		_reset_time = 0.0
	if _reset_time > 0.0 and rival.phase in [Phase.READY, Phase.RECOVERY]:
		_reset_time = maxf(0.0, _reset_time - dt)
		# Break contact first. Don't chase a retreating opponent through the reset.
		if rival.guard_open > 0.0:
			return Vector2.ZERO
		return Vector2(_rival_side, clampf((ORBIT_GAP - distance) * 1.6, -0.16, 0.96))
	_opening = false
	if rival.phase != Phase.READY:
		# Commit at the chain beat. Don't ambush someone closing on a whiff late in recovery.
		if _can_chain(rival, player) and rival.elapsed < CHAIN_AFTER + dt and distance <= REACH:
			_rival_swing(STEP_DISTANCE, rival.elapsed)
		elif rival.phase == Phase.RECOVERY and rival.elapsed >= minf(0.24, rival.recovery - 0.04):
			_reset_time = _rng.randf_range(1.05, 1.55)
		return Vector2.ZERO # Finish the committed step without steering after the target.

	if not rival.can_pay(Attack.AXE) or rival.lockout > 0.0:
		return Vector2(_rival_side, clampf(ORBIT_GAP - distance, 0.0, 0.8))
	if distance > ENTRY_GAP:
		return Vector2(0, -1)
	# Launch from outside axe reach. The opponent can read the turn from
	# circling to closing, then leave the line or counter the committed rush.
	if distance < REACH:
		_rival_wait -= dt
		if _rival_wait > 0.0:
			return Vector2(_rival_side, 0.0)
	_rival_swing(clampf(distance - 2.18, STEP_DISTANCE, DRIVE_DISTANCE))
	_rival_wait = _rng.randf_range(0.14, 0.24)
	_rival_side = -signf(_rival_side) * _rng.randf_range(0.35, 0.60)
	return Vector2.ZERO


func _rival_swing(distance: float, follow_through := -1.0) -> void:
	var aim := player.at - rival.at
	if distance > STEP_DISTANCE:
		# Lead an established orbit, but never correct once the load begins.
		# Reversing or stepping off line after the tell beats this prediction.
		var tangent := Vector2(aim.y, -aim.x).normalized()
		aim += tangent * player.motion.x * (RUSH_WINDUP + 0.045)
	rival.start_swing(aim, follow_through)
	_commit_step(rival, distance)


func _commit_step(fighter: Fighter, distance: float) -> void:
	if distance > 0.0:
		fighter.step_distance = distance
		fighter.approach_speed = maxf(0.0, -fighter.motion.y)
		# Replace radial momentum, including a retreat feint, with the push-off.
		fighter.stride.y = 0.0


# Stretch just the rival's long load. The rig and committed step sample the
# same normalized phase clock; short swings and actual blade speed stay fast.
func _action_delta(fighter: Fighter, dt: float) -> float:
	if fighter == rival and fighter.phase == Phase.WINDUP and fighter.step_distance > STEP_DISTANCE:
		return dt * WINDUP / RUSH_WINDUP
	return dt


func _step_travel(fighter: Fighter, opponent: Fighter, dt: float) -> Vector2:
	if fighter.step_distance <= 0.0 or fighter.phase not in [Phase.WINDUP, Phase.ACTIVE]:
		return Vector2.ZERO
	var age: float = fighter.elapsed + (WINDUP if fighter.phase == Phase.ACTIVE else 0.0)
	var start: float = clampf(age / STEP_TIME, 0.0, 1.0)
	var end: float = clampf((age + dt) / STEP_TIME, 0.0, 1.0)
	# Cubic Hermite: enter at approach speed, land at rest. Limit the initial
	# tangent so even a short partial step can't overshoot and slide backwards.
	var tangent := minf(fighter.approach_speed * STEP_TIME, 3.0 * fighter.step_distance)
	var distance := fighter.step_distance * (smoothstep(0.0, 1.0, end) - smoothstep(0.0, 1.0, start))
	distance += tangent * (end * (1.0 - end) ** 2 - start * (1.0 - start) ** 2)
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
		var push := fighter.recoil * (1.0 - exp(-14.0 * dt))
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
		var displacement: Vector2 = _step_travel(fighter, opponent, _action_delta(fighter, dt))
		if not displacement.is_zero_approx():
			fighter.at += displacement
			fighter.stepped_this_tick = true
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
	attacker.elapsed += _action_delta(attacker, dt)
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
				var reach := REACH
				if attacker.attack == Attack.SHOVE:
					reach = SHOVE_RANGE + 0.12
				elif attacker.attack == Attack.SLAM:
					reach = RIM_REACH
				var reach_now := lerpf(1.10, reach, crest)
				if attacker.step_distance > STEP_DISTANCE and absf(attacker.aim.cross(offset)) > 0.39:
					return 0.0 # A long thrust covers a lane, not the entire arc.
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
		target.recoil = outward * (0.58 if slam else 1.16)
		# Make the shove a real disengage, not a few frames of displacement
		# that the opponent immediately walks through.
		if target == rival:
			_opening = false
			_reset_time = 0.98 if slam else 1.25
		target.stride.y = maxf(0.0, target.stride.y)
		if target.phase == Phase.WINDUP:
			_interrupt(target)
		var met_guard := target.guarding
		if met_guard and slam:
			target.guard_open = GUARD_OPEN
			target.shield = maxf(0.0, target.shield - 38.0 * quality)
			target.guarding = false
		elif slam:
			target.hp = maxf(0.0, target.hp - lerpf(14.0, 29.0, quality))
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
		var centered := smoothstep(0.89, 0.985, alignment)
		var depth := smoothstep(0.96, 0.995, quality) * centered
		var damage := lerpf(15.0 * quality, 16.0 + 26.0 * quality, centered)
		target.hp = maxf(0.0, target.hp - lerpf(damage, 72.0, depth))
		target.bleed += lerpf(quality * (0.05 + 0.95 * centered), 8.0, depth)
		target.cut_id += 1
		# Both swings have advanced this tick. Do not cancel one that has already
		# entered ACTIVE, or extend the stagger on a second cut.
		if target.phase == Phase.WINDUP:
			_interrupt(target)
		_report(attacker, Impact.CUT)


func _interrupt(target: Fighter) -> void:
	target.step_distance = 0.0
	target.interrupted_at = target.elapsed
	target.phase = Phase.INTERRUPTED
	target.elapsed = 0.0


func _report(attacker: Fighter, impact: Impact) -> void:
	attacker.impact = impact
	last_attacker = attacker
	last_impact = impact
	event_id += 1
