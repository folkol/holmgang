extends SceneTree
## Test spacing at human reaction delays, not just perfect first-frame input.
const Rules := preload("res://rules/duel.gd")
const DT := 1.0 / 60.0
var failed := false

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	failed = failed or not ok

func bout() -> Rules:
	var duel := Rules.new()
	duel._rng.seed = 29
	duel.rematch()
	return duel

func _initialize() -> void:
	var duel := bout()
	for tick in 50:
		duel.step(Vector2.RIGHT, false, false, DT)
	var gap := duel.player.at.distance_to(duel.rival.at)
	check(duel.rival.swing_id == 0 and gap > 3.0 and gap < 4.0, "Orbit outside reach for 0.83s: %.2fm" % gap)
	for direction: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		duel = bout()
		var reaction_ticks := 0
		for tick in 210:
			if duel.rival.swing_id > 0: reaction_ticks += 1
			duel.step(direction if reaction_ticks >= 11 else Vector2.ZERO, false, false, DT)
			if duel.event_id > 0: break
		check(duel.last_impact == Rules.Impact.MISS, "Dodge committed entry at 183ms: %s" % direction)
	duel = bout()
	for tick in 160:
		duel.step(Vector2.RIGHT, false, false, DT)
		if duel.event_id > 0: break
	check(duel.last_impact == Rules.Impact.BLOCK, "Predictable circling alone does not evade every rush")
	duel = bout()
	for tick in 24:
		duel.step(Vector2.UP, true, false, DT)
		if duel.event_id > 0: break
	check(duel.last_attacker == duel.player and duel.last_impact == Rules.Impact.BLOCK, "W + axe enters from the opening distance")
	for kind in [Rules.Attack.AXE, Rules.Attack.SLAM, Rules.Attack.SHOVE]:
		duel = bout()
		duel.rival.at = Vector2.ZERO
		duel.player.at = Vector2.DOWN * (1.6 if kind == Rules.Attack.SHOVE else 2.15)
		duel.rival.phase = Rules.Phase.INTERRUPTED
		duel.rival.elapsed = -2.0
		for tick in 22:
			duel.step(Vector2.ZERO, kind == Rules.Attack.AXE, kind != Rules.Attack.AXE, DT)
			if duel.event_id > 0: break
		var damage := 100 - duel.rival.hp
		match kind:
			Rules.Attack.AXE: check(damage >= 30, "Centered axe: %.1f damage" % damage)
			Rules.Attack.SLAM: check(damage >= 18 and duel.rival.bleed == 0, "Rim: %.1f damage without bleed" % damage)
			Rules.Attack.SHOVE: check(damage == 0 and duel.rival.recoil.length() >= 0.9, "Shove opens %.2fm" % duel.rival.recoil.length())
	duel = bout()
	duel.player.at = duel.rival.at + Vector2.DOWN * 3.12
	for tick in 46:
		var follow := duel.event_id > 0
		duel.step(Vector2.UP if tick == 0 or follow else Vector2.ZERO, follow, not follow, DT)
		if duel.event_id >= 2: break
	check(duel.rival.shield > 0 and duel.rival.shield < 100 and duel.rival.cut_id == 1,
		"Lunging rim strike opens an intact guard for a quick axe follow-up")
	quit(int(failed))
