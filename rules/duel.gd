extends RefCounted
## One Holme bout. Inputs are logical actions; the scene only presents this simulation.

const SHORE_RADIUS: float = 5.6
const FOOT_LIMIT: float = SHORE_RADIUS - 0.28
const MIN_GAP: float = 1.42
const PLAYER_SPEED: float = 3.65
const RIVAL_SPEED: float = 2.65
const REACH: float = 2.47
const WINDUP: float = 0.235
const ACTIVE: float = 0.17
const STEP_DISTANCE: float = 0.30
const STEP_TIME: float = WINDUP + 0.04
const PLAYER_RECOVERY: float = 0.32
const RIVAL_RECOVERY: float = 0.68
const CHAIN_AFTER: float = 0.17
const MAX_HP: float = 100.0
const MAX_SHIELD: float = 100.0
const PLAYER_START := Vector2(0.0, 2.1)
const RIVAL_START := Vector2(0.0, -1.4)

const STAGGER: float = 0.24

enum Phase { READY, WINDUP, ACTIVE, RECOVERY, INTERRUPTED }
enum Impact { NONE, MISS, BLOCK, BREAK, CUT }
enum Result { LIVE, VICTORY, DEFEAT }

class Fighter:
	var at: Vector2
	var motion: Vector2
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
	var footwork_scale: float = 1.0
	var prepared_guard: bool
	var interrupted_at: float
	var cut_id: int
	# Recovery time at takeoff, or -1 for a fresh swing. The view uses this to
	# begin the next windup at the previous swing's exact recovery pose.
	var chain_from: float = -1.0
	var step_distance: float
	var step_coasting: bool
	var stepped_this_tick: bool

	func start_swing(toward: Vector2, follow_through: float = -1.0) -> void:
		step_distance = 0.0
		combo = combo + 1 if follow_through >= 0.0 else 1
		chain_from = follow_through
		aim = toward.normalized()
		guarding = false
		prepared_guard = false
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
var _guard_window: float
var _seen_windup: float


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
	_rival_wait = 0.28
	_rival_side = _rng.randf_range(-0.45, 0.45)
	_guard_window = 0.0
	_seen_windup = 0.0


func step(move: Vector2, swing: bool, guard: bool, dt: float) -> void:
	if result != Result.LIVE:
		return
	for fighter: Fighter in [player, rival]:
		fighter.hp = maxf(0.0, fighter.hp - fighter.bleed * dt)
		fighter.lockout = maxf(0.0, fighter.lockout - dt)
	if _finish_if_needed():
		return

	# Decide from the existing visible state before applying this tick's player actions.
	var rival_move: Vector2 = _decide_rival(dt)
	if player.phase == Phase.READY:
		player.guarding = guard and player.shield > 0.0
		if swing and player.lockout <= 0.0:
			_start_fresh_swing(player, rival, move)
	elif swing and not (guard and player.shield > 0.0) and _can_chain(player, rival):
		player.start_swing(rival.at - player.at, player.elapsed)
	for fighter: Fighter in [player, rival]:
		fighter.brace_strain = move_toward(fighter.brace_strain, float(fighter.guarding),
			dt * (0.32 if fighter.guarding else 0.60))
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


func _can_chain(fighter: Fighter, opponent: Fighter) -> bool:
	return (fighter.phase == Phase.RECOVERY and fighter.elapsed >= CHAIN_AFTER and fighter.lockout <= 0.0
		and fighter.impact in [Impact.CUT, Impact.MISS] and fighter.combo < (3 if opponent.hp <= 25.0 else 2))


func _decide_rival(dt: float) -> Vector2:
	if player.phase == Phase.WINDUP:
		_seen_windup += dt
	else:
		_seen_windup = 0.0
	_guard_window = maxf(0.0, _guard_window - dt)
	var distance: float = rival.at.distance_to(player.at)
	if _reset_time > 0.0:
		_reset_time = maxf(0.0, _reset_time - dt)
		return Vector2(_rival_side, clampf((2.95 - distance) * 1.8, -0.25, 0.85))
	if rival.phase != Phase.READY:
		if _can_chain(rival, player) and distance <= REACH + 0.12:
			rival.start_swing(player.at - rival.at, rival.elapsed)
		elif rival.phase == Phase.RECOVERY and rival.elapsed >= CHAIN_AFTER:
			_reset_time = 1.15
		return Vector2(_rival_side, 0.0)

	# Look for the visible tell. Once raised, don't drop guard mid-strike just
	# because the window for starting a guarded response has expired.
	var raising: bool = ((rival.prepared_guard and _guard_window > 0.0) or rival.swing_id % 3 == 0) and _seen_windup >= 0.12
	var holding: bool = rival.guarding and player.phase in [Phase.WINDUP, Phase.ACTIVE]
	rival.guarding = rival.shield > 0.0 and (raising or holding)
	if rival.guarding:
		return Vector2.ZERO

	var press: float = clampf((distance - 2.05) * 3.4, 0.0, 1.0)
	if distance <= 2.24 and rival.lockout <= 0.0:
		_rival_wait -= dt
		if _rival_wait <= 0.0:
			_start_fresh_swing(rival, player, Vector2(0.0, -press))
			_rival_wait = _rng.randf_range(0.23, 0.43)
			_rival_side = -signf(_rival_side) * _rng.randf_range(0.35, 0.60)
			return Vector2.ZERO
	return Vector2(_rival_side * (1.0 - press), -press)


func _start_fresh_swing(fighter: Fighter, opponent: Fighter, intent: Vector2) -> void:
	fighter.start_swing(opponent.at - fighter.at)
	if step_swings_enabled:
		fighter.step_distance = STEP_DISTANCE * clampf(-intent.y, 0.0, 1.0)
		fighter.step_coasting = fighter.motion.y < -0.1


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
	if fighter.phase == Phase.INTERRUPTED:
		fighter.footwork_scale = 0.0
		return
	if fighter.phase != Phase.READY:
		var displacement: Vector2 = _step_travel(fighter, opponent, dt)
		if not displacement.is_zero_approx():
			fighter.at += displacement
			fighter.stepped_this_tick = true
		if not step_swings_enabled:
			return
		if fighter.stepped_this_tick:
			intent.y = maxf(0.0, intent.y) # Don't double-count the committed forward step.
	var pace: float = 1.0
	match fighter.phase:
		Phase.WINDUP: pace = 0.50
		Phase.ACTIVE: pace = 0.30
		Phase.RECOVERY: pace = lerpf(0.45, 1.0, smoothstep(0.0, fighter.recovery, fighter.elapsed))
	fighter.footwork_scale = move_toward(fighter.footwork_scale, pace, 5.0 * dt)
	if intent.is_zero_approx():
		_record_motion(fighter, (fighter.at - old) / dt, radial)
		return
	var offset: Vector2 = fighter.at - opponent.at
	var distance: float = offset.length()
	var travel: Vector2 = intent.limit_length() * speed * fighter.footwork_scale * dt
	if fighter.guarding:
		travel *= 0.68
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
				attacker.recovery = 0.22 if attacker.impact in [Impact.BLOCK, Impact.BREAK] else recovery
				if attacker.combo >= (3 if target.hp <= 25.0 else 2):
					# Leave room to move or brace between bursts, not another animation lock.
					attacker.lockout = maxf(attacker.lockout, attacker.recovery + 0.34)
				attacker.phase = Phase.RECOVERY
				attacker.elapsed -= ACTIVE
			elif attacker.impact == Impact.NONE:
				var offset: Vector2 = target.at - attacker.at
				var phase: float = attacker.elapsed / ACTIVE
				var crest: float = sin(PI * phase)
				var reach_now: float = lerpf(1.10, REACH, crest)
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
	if target.guarding and target.shield > 0.0:
		attacker.step_distance = 0.0
		target.shield = maxf(0.0, target.shield - lerpf(27.0, 42.0, target.brace_strain) * quality)
		if target.shield == 0.0:
			target.guarding = false
			_report(attacker, Impact.BREAK)
		else:
			_report(attacker, Impact.BLOCK)
		# A stopped swing takes less time to retract, but longer before it can attack again.
		attacker.lockout = 0.82
		if attacker == rival:
			attacker.prepared_guard = _rng.randf() < 0.78
			_guard_window = 1.10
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
