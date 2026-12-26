extends SceneTree
## Timed retreats can repeatedly evade. Running to the shore still leaves you cornered.
const Rules := preload("res://rules/duel.gd")
const DT := 1.0 / 60.0
var failed := false

func _initialize() -> void:
	for seed_value in [7, 29, 151]:
		_chase(seed_value, true)
		_chase(seed_value, false)
		_repeat_bait(seed_value)
	quit(int(failed))

func _repeat_bait(seed_value: int) -> void:
	var duel := Rules.new()
	duel._rng.seed = seed_value
	duel.rematch()
	var impacts: Array[int] = []
	for tick in range(300):
		var retreat := duel.rival.phase in [Rules.Phase.WINDUP, Rules.Phase.ACTIVE]
		duel.step(Vector2.DOWN if retreat else Vector2.ZERO, false, false, DT)
		if duel.event_id > impacts.size():
			impacts.append(duel.last_impact)
		if impacts.size() == 2:
			break
	print("Repeat bait seed %d: %s" % [seed_value, impacts.map(func(i): return Rules.Impact.keys()[i])])
	if impacts != [Rules.Impact.MISS, Rules.Impact.MISS] or duel.player.at.length() >= Rules.FOOT_LIMIT - 0.01:
		failed = true

func _chase(seed_value: int, retreat_now: bool) -> void:
	var duel := Rules.new()
	duel._rng.seed = seed_value
	duel.rematch()
	duel.player.shield = 0.0
	var start := Vector2.ZERO
	var aim := Vector2.ZERO
	var travel := 0.0
	var had_space := false
	for tick in range(240):
		var retreat := retreat_now or duel.rival.swing_id > 0
		if duel.rival.swing_id == 0:
			start = duel.rival.at
		duel.step(Vector2.DOWN if retreat else Vector2.ZERO, false, false, DT)
		if duel.rival.swing_id > 0:
			if aim.is_zero_approx():
				aim = duel.rival.aim
			travel = (duel.rival.at - start).dot(aim)
		had_space = had_space or duel.player.at.distance_to(duel.rival.at) > 4.5
		if duel.event_id:
			break
	var label := "held retreat" if retreat_now else "retreat on windup"
	print("%s seed %d: %s, forward travel %.2fm, shore remaining %.2fm" % [label, seed_value,
		Rules.Impact.keys()[duel.last_impact], travel, Rules.FOOT_LIMIT - duel.player.at.length()])
	var expected := Rules.Impact.CUT if retreat_now else Rules.Impact.MISS
	var at_edge := duel.player.at.length() >= Rules.FOOT_LIMIT - 0.01
	if duel.last_impact != expected or travel < 0.20 or at_edge != retreat_now or (retreat_now and not had_space):
		failed = true
