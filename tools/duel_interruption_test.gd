extends SceneTree
## Run with --headless --script res://tools/duel_interruption_test.gd.

const Rules := preload("res://rules/duel.gd")
const TICK: float = 1.0 / 60.0

var _failures: int


func _initialize() -> void:
	_check_interrupt(true)
	_check_interrupt(false)
	_check_active_boundary()
	_check_trade()
	_check_no_cut()
	if _failures == 0:
		print("Duel interruption tests passed")
	quit(int(_failures > 0))


func _bout() -> Rules:
	var duel := Rules.new()
	duel.player.at = Vector2(0.0, 1.0)
	duel.rival.at = Vector2(0.0, -1.0)
	return duel


func _prime_contact(attacker: Rules.Fighter, victim: Rules.Fighter) -> void:
	attacker.start_swing(victim.at - attacker.at)
	attacker.phase = Rules.Phase.ACTIVE
	attacker.elapsed = Rules.ACTIVE * 0.5 - TICK


func _check_interrupt(player_attacks: bool) -> void:
	var duel := _bout()
	var attacker: Rules.Fighter = duel.player if player_attacks else duel.rival
	var victim: Rules.Fighter = duel.rival if player_attacks else duel.player
	_prime_contact(attacker, victim)
	victim.start_swing(attacker.at - victim.at)
	victim.elapsed = 0.08
	duel.step(Vector2.ZERO, false, false, TICK)
	_check(victim.phase == Rules.Phase.INTERRUPTED and is_equal_approx(victim.interrupted_at, 0.08 + TICK),
		"Direct cut interrupts early windup and records its pose time")
	_check(victim.cut_id == 1 and attacker.cut_id == 0 and duel.event_id == 1,
		"Only the original attack contacts")
	# Force another contact to exercise the rule independently of attack cadence.
	_prime_contact(attacker, victim)
	duel.step(Vector2.ZERO, true, false, TICK)
	_check(victim.cut_id == 2 and is_equal_approx(victim.elapsed, TICK), "Second cut doesn't restart stagger")
	var old_swing: int = victim.swing_id
	for tick: int in range(ceilf(Rules.STAGGER / TICK) - 1):
		duel.step(Vector2.ZERO, not player_attacks, true, TICK)
	_check(victim.phase == Rules.Phase.READY and victim.swing_id == old_swing and attacker.cut_id == 0,
		"Canceled swing never hits or restarts while staggered; fighter returns to ready")


func _check_active_boundary() -> void:
	var duel := _bout()
	_prime_contact(duel.player, duel.rival)
	duel.rival.start_swing(duel.player.at - duel.rival.at)
	duel.rival.elapsed = Rules.WINDUP - TICK * 0.5
	duel.step(Vector2.ZERO, false, false, TICK)
	_check(duel.rival.cut_id == 1 and duel.rival.phase == Rules.Phase.ACTIVE,
		"Cut on the tick windup ends does not cancel the active swing")


func _check_trade() -> void:
	var duel := _bout()
	_prime_contact(duel.player, duel.rival)
	_prime_contact(duel.rival, duel.player)
	duel.step(Vector2.ZERO, false, false, TICK)
	_check(duel.player.cut_id == 1 and duel.rival.cut_id == 1 and duel.event_id == 2,
		"Two same-tick contacts still trade")


func _check_no_cut() -> void:
	var duel := _bout()
	duel.player.start_swing(duel.rival.at - duel.player.at)
	duel.player.bleed = 5.0
	duel.step(Vector2.ZERO, false, false, TICK)
	_check(duel.player.hp < Rules.MAX_HP and duel.player.phase == Rules.Phase.WINDUP and duel.player.cut_id == 0,
		"Bleed damage does not interrupt windup")
	duel = _bout()
	_prime_contact(duel.rival, duel.player)
	duel.step(Vector2.ZERO, false, false, TICK)
	_check(duel.last_impact == Rules.Impact.BLOCK and duel.player.cut_id == 0,
		"Shield block is not a cut")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
