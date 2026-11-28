extends SceneTree
## Run with --headless --path . --script res://tools/duel_step_swing_test.gd.

const Rules := preload("res://rules/duel.gd")
const TICK: float = 1.0 / 60.0
const ADVANCE := Vector2.UP

var _failed: bool


func _initialize() -> void:
	var planted: Dictionary = _timeline(false, Vector2.ZERO)
	var baseline: Dictionary = _timeline(false, ADVANCE)
	var stepping: Dictionary = _timeline(true, ADVANCE)
	_check(planted == baseline and not baseline.has("motion"), "A/B baseline plants even with W held")
	_check(_timeline(true, Vector2.ZERO) == planted, "Neutral swing still plants and misses outside reach")
	_check(_timeline(true, Vector2.DOWN).has("motion"), "Retreat can overlap windup")
	_check(stepping.has("motion") and stepping.motion == stepping.accepted and stepping.impact == Rules.Impact.CUT,
		"A simultaneous advance starts moving on acceptance and can bring a swing into range")
	_check(stepping.event > stepping.motion and stepping.ready == baseline.ready,
		"Displacement precedes contact without changing ordinary recovery eligibility")
	print("Accepted / first motion / outcome / ready ticks: planted ", baseline, "; stepping ", stepping)
	_check_stride_and_chain()
	_check_limits_and_aim()
	_check_interruption()
	_check_checked_step(100.0, Rules.Impact.BLOCK)
	_check_checked_step(1.0, Rules.Impact.BREAK)
	_check_rival()
	if not _failed:
		print("Duel step swing tests passed")
	quit(int(_failed))


func _bout(gap: float) -> Rules:
	var duel := Rules.new()
	duel.player.at = Vector2(0.0, gap)
	duel.rival.at = Vector2.ZERO
	duel.rival.phase = Rules.Phase.INTERRUPTED
	duel.rival.elapsed = -5.0 # Isolate the mover; no rival steering in this fixture.
	return duel


func _timeline(enabled: bool, intent: Vector2) -> Dictionary:
	var duel := _bout(2.65)
	duel.step_swings_enabled = enabled
	var start: Vector2 = duel.player.at
	var ticks: Dictionary = {}
	for tick: int in range(1, 60):
		duel.step(intent if tick == 1 else Vector2.ZERO, tick == 1, false, TICK)
		if duel.player.swing_id == 1 and not ticks.has("accepted"):
			ticks.accepted = tick
		if not duel.player.at.is_equal_approx(start) and not ticks.has("motion"):
			ticks.motion = tick
		if duel.event_id > 0 and not ticks.has("event"):
			ticks.event = tick
			ticks.impact = duel.last_impact
			_check(duel.player.at.distance_to(start) <= 0.3001, "Contact never grants travel beyond the step cap")
		if duel.player.phase == Rules.Phase.READY:
			ticks.ready = tick
			break
	return ticks


func _check_stride_and_chain() -> void:
	var duel := _bout(3.6)
	duel.step(ADVANCE, false, false, TICK)
	var start: Vector2 = duel.player.at
	duel.step(ADVANCE, true, false, TICK)
	_check(start.distance_to(duel.player.at) > 0.02, "A running step carries speed into windup")
	for tick: int in range(40):
		duel.step(ADVANCE, true, false, TICK)
		if duel.player.swing_id == 2:
			break
	_check(duel.player.swing_id == 2 and start.distance_to(duel.player.at) > 0.30,
		"Held advance continues through recovery into the chain")
	var chained_at: Vector2 = duel.player.at
	for tick: int in range(20):
		duel.step(Vector2.RIGHT, false, false, TICK)
	_check(duel.player.at.distance_to(chained_at) > 0.20, "Can circle during a chained swing")


func _check_limits_and_aim() -> void:
	var duel := _bout(Rules.MIN_GAP + 0.05)
	duel.step(ADVANCE, true, false, TICK)
	for tick: int in range(20):
		duel.step(Vector2.ZERO, false, false, TICK)
		_check(duel.player.at.distance_to(duel.rival.at) >= Rules.MIN_GAP - 0.0001, "Step respects minimum gap")
	duel = _bout(Rules.FOOT_LIMIT)
	duel.step(ADVANCE, true, false, TICK)
	duel.rival.at.x += 1.0
	for tick: int in range(18):
		duel.step(Vector2.RIGHT, false, false, TICK)
	_check(absf(duel.player.at.x) > 0.1 and duel.player.at.length() <= Rules.FOOT_LIMIT
		and duel.player.aim.is_equal_approx(Vector2.UP), "Can orbit inside shore limits without homing the attack")


func _check_interruption() -> void:
	var duel := _bout(2.0)
	duel.step(ADVANCE, true, false, TICK)
	duel.rival.start_swing(duel.player.at - duel.rival.at)
	duel.rival.phase = Rules.Phase.ACTIVE
	duel.rival.elapsed = Rules.ACTIVE * 0.5 - TICK
	duel.step(ADVANCE, false, false, TICK)
	_check(duel.player.phase == Rules.Phase.INTERRUPTED, "Cut interrupts the advancing windup")
	var stopped_at: Vector2 = duel.player.at
	for tick: int in range(12):
		duel.step(ADVANCE, false, false, TICK)
	_check(duel.player.at.is_equal_approx(stopped_at), "Interruption stops remaining travel")


func _check_checked_step(shield: float, impact: Rules.Impact) -> void:
	var duel := _bout(1.95)
	duel.rival.guarding = true
	duel.rival.shield = shield
	duel.step(ADVANCE, true, false, TICK)
	for tick: int in range(22):
		if duel.event_id > 0:
			break
		duel.step(Vector2.ZERO, false, false, TICK)
	var stopped_at: Vector2 = duel.player.at
	_check(duel.last_impact == impact and stopped_at.y > 1.65, "Shield contact checks the step before full travel")
	for tick: int in range(12):
		duel.step(Vector2.ZERO, false, false, TICK)
	_check(duel.player.at.is_equal_approx(stopped_at), "No forced travel after shield contact")


func _check_rival() -> void:
	for gap: float in [2.22, 2.0]:
		var duel := Rules.new()
		for tick: int in range(18):
			# Hold the scenario's starting gap steady while the AI decides.
			duel.player.at = duel.rival.at + Vector2.DOWN * gap
			var before: Vector2 = duel.rival.at
			duel.step(Vector2.ZERO, false, false, TICK)
			if duel.rival.swing_id == 1:
				var committed: bool = gap > 2.05
				_check((duel.rival.at.y > before.y) == committed,
					"Rival carries forward approach, but does not receive free travel inside its preferred range")
				break
		_check(duel.rival.swing_id == 1, "Rival started the expected swing")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr("FAIL: ", message)
