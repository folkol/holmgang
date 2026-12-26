extends SceneTree
## Run with --headless --path . --script res://tools/duel_tempo_test.gd.

const Rules := preload("res://rules/duel.gd")
const TICK: float = 1.0 / 60.0

var _failed: bool


func _initialize() -> void:
	_check(_retreat(0) == Rules.Impact.MISS, "Early retreat still draws a miss")
	_check(_retreat(10) == Rules.Impact.CUT, "Late retreat from close range no longer escapes")
	_check_chain(Rules.Impact.CUT)
	_check_chain(Rules.Impact.MISS)
	_check_no_chain(Rules.Impact.BLOCK)
	_check_no_chain(Rules.Impact.BREAK)
	_check_burst(100.0, 2)
	_check_burst(24.0, 2)
	_check_rival_resets()
	_check_wounds()
	_check(is_equal_approx(_shield_wear(180), _shield_wear(1)), "Passive carriage alone doesn't tire the shield arm")
	_check_shield_inputs()
	if not _failed:
		print("Duel tempo tests passed")
	quit(int(_failed))


func _strike(gap: float, angle: float, brace: bool, existing_bleed: float = 0.0) -> Rules:
	var duel := Rules.new()
	duel.rival.at = Vector2.ZERO
	duel.player.at = Vector2.DOWN * gap
	duel.player.shield = Rules.MAX_SHIELD if brace else 0.0
	duel.player.bleed = existing_bleed
	duel.rival.start_swing(Vector2.DOWN.rotated(angle))
	for tick: int in range(25):
		duel.step(Vector2.ZERO, false, false, TICK)
		if duel.event_id > 0:
			break
	return duel


func _check_wounds() -> void:
	var ordinary := _strike(1.8, 0.0, false, 3.0)
	_check(ordinary.player.hp < 70.0 and ordinary.player.bleed > 3.5 and ordinary.player.bleed <= 4.0,
		"A centered close cut costs over 30 HP and stacks bleeding")
	var glancing := _strike(2.45, 0.5, false)
	_check(glancing.player.cut_id == 1 and glancing.player.bleed > 0.0 and glancing.player.bleed <= 0.05,
		"Off-center crest contact stays light")
	var four_cut_hp: float = Rules.MAX_HP - 4.0 * (Rules.MAX_HP - glancing.player.hp)
	_check(four_cut_hp / (4.0 * maxf(glancing.player.bleed, 0.0001)) >= 180.0,
		"Four glancing cuts from full health leave at least three minutes of bleed time")
	var blocked := _strike(2.45, 0.0, true)
	_check(blocked.last_impact == Rules.Impact.BLOCK and blocked.player.hp == Rules.MAX_HP
		and blocked.player.bleed == 0.0, "Brace still stops a clean hit")
	var clean := _strike(2.45, 0.0, false)
	_check(clean.player.hp > 0.0 and clean.player.bleed >= 7.0, "Single clean contact creates a deep wound")
	# Isolate the wound from the rival's faster pursuit at the shore.
	clean.rival.phase = Rules.Phase.INTERRUPTED
	clean.rival.elapsed = -5.0
	for tick: int in range(240):
		clean.step(Vector2.DOWN, false, false, TICK)
	_check(clean.result == Rules.Result.DEFEAT and clean.player.cut_id == 1,
		"One clean hit can end a full-health bout within four seconds without another cut")


func _retreat(delay_ticks: int) -> Rules.Impact:
	var duel := Rules.new()
	duel.player.shield = 0.0
	duel.player.at = Vector2(0.0, 1.75)
	duel.rival.at = Vector2.ZERO
	duel.rival.start_swing(duel.player.at - duel.rival.at)
	for tick: int in range(40):
		duel.step(Vector2.DOWN if tick >= delay_ticks else Vector2.ZERO, false, false, TICK)
		if duel.event_id > 0:
			if duel.last_impact == Rules.Impact.CUT:
				_check((tick + 1) * TICK <= 0.34, "Close contact arrives within 340 ms")
			return duel.last_impact
	return Rules.Impact.NONE


func _recovering(impact: Rules.Impact) -> Rules:
	var duel := Rules.new()
	duel.player.start_swing(duel.rival.at - duel.player.at)
	duel.player.phase = Rules.Phase.RECOVERY
	duel.player.recovery = Rules.PLAYER_RECOVERY
	duel.player.impact = impact
	duel.player.elapsed = Rules.CHAIN_AFTER - TICK * 0.5
	return duel


func _check_chain(impact: Rules.Impact) -> void:
	var duel := _recovering(impact)
	duel.step(Vector2.ZERO, true, false, TICK)
	_check(duel.player.swing_id == 1, "Cannot skip the committed part of recovery")
	var entry: float = duel.player.elapsed
	duel.step(Vector2.ZERO, true, false, TICK)
	_check(duel.player.swing_id == 2 and duel.player.phase == Rules.Phase.WINDUP
		and is_equal_approx(duel.player.chain_from, entry), "Cut or miss can lead into a fresh windup from its recovery pose")


func _check_no_chain(impact: Rules.Impact) -> void:
	var duel := _recovering(impact)
	# Even without a lockout, a checked axe has no follow-through to chain.
	duel.step(Vector2.ZERO, true, false, TICK)
	duel.step(Vector2.ZERO, true, false, TICK)
	_check(duel.player.swing_id == 1, "A block or break cannot chain")


func _check_burst(target_hp: float, count: int) -> void:
	var duel := Rules.new()
	duel.rival.hp = target_hp
	duel.rival.phase = Rules.Phase.INTERRUPTED
	duel.rival.elapsed = -8.0
	for tick: int in range(160):
		duel.step(Vector2.RIGHT, true, false, TICK)
		if duel.player.phase == Rules.Phase.READY and duel.player.combo == count:
			_check(duel.player.swing_id == count and duel.player.resting_axe and duel.player.lockout == 0.0,
				"Burst ends with a mobile pause rather than a third unrestricted chain")
			_check(duel.player.motion.length() > 1.0, "Can circle during the pause")
			return
	_check(false, "Expected burst to finish")


func _shield_wear(held_ticks: int) -> float:
	var duel := Rules.new()
	duel.rival.phase = Rules.Phase.INTERRUPTED
	duel.rival.elapsed = -8.0
	for tick: int in range(held_ticks):
		duel.step(Vector2.ZERO, false, false, TICK)
	_check(duel.player.shield == Rules.MAX_SHIELD, "Brace alone doesn't damage shield")
	duel.rival.at = duel.player.at + Vector2.UP * 2.0
	duel.rival.start_swing(Vector2.DOWN)
	for tick: int in range(24):
		duel.step(Vector2.ZERO, false, false, TICK)
		if duel.last_impact == Rules.Impact.BLOCK:
			return Rules.MAX_SHIELD - duel.player.shield
	_check(false, "Brace stops contact")
	return 0.0


func _check_rival_resets() -> void:
	var duel := Rules.new()
	duel.player.shield = 0.0
	var first_burst: bool = false
	var widest: float = 0.0
	for tick: int in range(360):
		duel.step(Vector2.ZERO, false, false, TICK)
		if duel.rival.combo == 2:
			first_burst = true
		if first_burst:
			widest = maxf(widest, duel.player.at.distance_to(duel.rival.at))
			if duel.rival.swing_id == 3:
				_check(widest > Rules.REACH and duel.rival.combo == 1, "Rival makes space then starts a fresh exchange")
				return
	_check(false, "Rival should exchange, reset and re-enter")


func _check_shield_inputs() -> void:
	for gap: float in [1.6, 2.2, 3.0]:
		var duel := Rules.new()
		duel.player.at = Vector2.DOWN * gap
		duel.rival.at = Vector2.ZERO
		duel.rival.phase = Rules.Phase.INTERRUPTED
		duel.rival.elapsed = -8.0
		for tick: int in 120:
			duel.step(Vector2.ZERO, false, true, TICK)
			if duel.event_id > 0: break
		_check(duel.player.attack == (Rules.Attack.SHOVE if gap < Rules.SHOVE_RANGE else Rules.Attack.SLAM), "Distance selects shield action")
		_check(duel.player.axe_energy == 100 and duel.player.shield_energy < 100, "Only shield arm pays")
		_check(duel.last_impact == (Rules.Impact.PUSH if gap < Rules.REACH else Rules.Impact.MISS) and duel.rival.bleed == 0, "Shield contact respects reach without cutting")
	var both := Rules.new()
	both.step(Vector2.ZERO, true, true, TICK)
	_check(both.player.attack == Rules.Attack.AXE and not both.player.guarding, "Both buttons attack with axe priority")
	for tick: int in 300:
		both.step(Vector2.DOWN, true, false, TICK)
	_check(both.player.swing_id > 2, "Held attack resumes after arm recovery")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr("FAIL: ", message)
