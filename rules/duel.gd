extends RefCounted
## One Holme bout. Inputs are logical actions; the scene only presents this simulation.

const SHORE_RADIUS: float = 5.6
const FOOT_LIMIT: float = SHORE_RADIUS - 0.28
const MIN_GAP: float = 1.42
const PLAYER_SPEED: float = 3.65
const RIVAL_SPEED: float = 2.65
const REACH: float = 2.47
const WINDUP: float = 0.40
const ACTIVE: float = 0.24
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
	var phase: Phase = Phase.READY
	var elapsed: float
	var recovery: float
	var lockout: float
	var aim: Vector2
	var impact: Impact = Impact.NONE
	var swing_id: int
	var prepared_guard: bool
	var interrupted_at: float
	var cut_id: int

	func start_swing(toward: Vector2) -> void:
		aim = toward.normalized()
		guarding = false
		prepared_guard = false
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
			player.start_swing(rival.at - player.at)
	_move(player, rival, move, PLAYER_SPEED, dt)
	_move(rival, player, rival_move, RIVAL_SPEED, dt)

	# Sample both contacts before applying either. A landed blow does not erase a trade.
	var player_quality: float = _advance_swing(player, rival, 0.44, dt)
	var rival_quality: float = _advance_swing(rival, player, 0.73, dt)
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


func _decide_rival(dt: float) -> Vector2:
	if player.phase == Phase.WINDUP:
		_seen_windup += dt
	else:
		_seen_windup = 0.0
	_guard_window = maxf(0.0, _guard_window - dt)
	if rival.phase != Phase.READY:
		return Vector2.ZERO

	# Look for the visible tell. Once raised, don't drop guard mid-strike just
	# because the window for starting a guarded response has expired.
	var raising: bool = rival.prepared_guard and _guard_window > 0.0 and _seen_windup >= 0.12
	var holding: bool = rival.guarding and player.phase in [Phase.WINDUP, Phase.ACTIVE]
	rival.guarding = rival.shield > 0.0 and (raising or holding)
	if rival.guarding:
		return Vector2.ZERO

	var distance: float = rival.at.distance_to(player.at)
	var press: float = clampf((distance - 2.05) * 3.4, 0.0, 1.0)
	if distance <= 2.24 and rival.lockout <= 0.0:
		_rival_wait -= dt
		if _rival_wait <= 0.0:
			rival.start_swing(player.at - rival.at)
			_rival_wait = _rng.randf_range(0.23, 0.43)
			_rival_side = _rng.randf_range(-0.55, 0.55)
			return Vector2.ZERO
	return Vector2(_rival_side * (1.0 - press), -press)


func _move(fighter: Fighter, opponent: Fighter, intent: Vector2, speed: float, dt: float) -> void:
	fighter.motion = Vector2.ZERO
	if fighter.phase != Phase.READY or intent.is_zero_approx():
		return
	var old: Vector2 = fighter.at
	var offset: Vector2 = old - opponent.at
	var distance: float = offset.length()
	var travel: Vector2 = intent.limit_length() * speed * dt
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
	var velocity: Vector2 = (fighter.at - old) / dt
	var radial: Vector2 = offset.normalized()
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
		target.shield = maxf(0.0, target.shield - 38.0 * quality)
		if target.shield == 0.0:
			target.guarding = false
			_report(attacker, Impact.BREAK)
		else:
			_report(attacker, Impact.BLOCK)
		# A stopped swing takes less time to retract, but longer before it can attack again.
		attacker.lockout = 1.14
		if attacker == rival:
			attacker.prepared_guard = _rng.randf() < 0.78
			_guard_window = 1.10
	else:
		target.hp = maxf(0.0, target.hp - 29.0 * quality)
		target.bleed += 2.5 * quality
		target.cut_id += 1
		# Both swings have advanced this tick. Do not cancel one that has already
		# entered ACTIVE, or extend the stagger on a second cut.
		if target.phase == Phase.WINDUP:
			target.interrupted_at = target.elapsed
			target.phase = Phase.INTERRUPTED
			target.elapsed = 0.0
		_report(attacker, Impact.CUT)


func _report(attacker: Fighter, impact: Impact) -> void:
	attacker.impact = impact
	last_attacker = attacker
	last_impact = impact
	event_id += 1
