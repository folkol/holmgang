extends SceneTree
## Deterministic action probes, in simulation time (not hardware latency).
const Rules := preload("res://rules/duel.gd")
const DT := 1.0 / 60.0
var failed := false

func dummy(gap: float) -> Rules:
	var duel := Rules.new()
	duel.player.at = Vector2.DOWN * gap
	duel.rival.at = Vector2.ZERO
	duel.rival.phase = Rules.Phase.INTERRUPTED
	duel.rival.elapsed = -10.0
	return duel

func measure(label: String, value: float, low: float, high: float) -> void:
	var ok := value >= low and value <= high
	print("%s %s: %.1f (%.1f–%.1f)" % ["PASS" if ok else "FAIL", label, value, low, high])
	failed = failed or not ok

func _initialize() -> void:
	var duel := dummy(2.0)
	var starts: Array[int] = []
	var contact := -1
	for tick in range(240):
		var before := duel.player.swing_id
		duel.step(Vector2.ZERO, true, false, DT)
		if before != duel.player.swing_id:
			starts.append(tick)
		if duel.rival.cut_id > 0 and contact < 0:
			contact = tick + 1
	measure("axe to cut at 2m (ms)", contact * DT * 1000, 100, 200)
	if starts.size() < 3:
		quit(1)
		return
	measure("second swing (ms)", starts[1] * DT * 1000, 280, 400)
	measure("exhausted start-to-start (ms)", (starts[2] - starts[1]) * DT * 1000, 900, 1600)
	duel = dummy(3.5)
	var peak_change := 0.0
	var reverse := -1
	for tick in range(30):
		var speed := duel.player.motion.x
		duel.step(Vector2.RIGHT if tick < 15 else Vector2.LEFT, false, false, DT)
		peak_change = maxf(peak_change, absf(duel.player.motion.x - speed))
		if tick == 5:
			measure("speed after 100ms (m/s)", duel.player.motion.x, 4.5, 6.5)
		if duel.player.motion.x < 0 and reverse < 0:
			reverse = tick - 14
	measure("reversal (ms)", reverse * DT * 1000, 30, 85)
	measure("largest lateral speed change per tick (m/s)", peak_change, 0, 2.5)
	_probe_shove()
	_probe_block()
	quit(int(failed))

func _probe_shove() -> void:
	var duel := dummy(1.65)
	var peak := 0.0
	for tick in range(25):
		var before := duel.rival.at
		duel.step(Vector2.ZERO, false, tick == 0, DT)
		peak = maxf(peak, before.distance_to(duel.rival.at))
	measure("peak shove displacement per tick (cm)", peak * 100, 10, 25)
	measure("shove travel (cm)", duel.rival.at.length() * 100, 105, 117)

func _probe_block() -> void:
	var duel := dummy(2.0)
	duel.rival.guarding = true
	var blocked := -1
	var ready := -1
	for tick in range(60):
		duel.step(Vector2.ZERO, blocked < 0 or ready >= 0, false, DT)
		if blocked < 0 and duel.last_impact == Rules.Impact.BLOCK:
			blocked = tick
		if ready < 0 and duel.player.guarding:
			ready = tick
		if duel.player.swing_id == 2:
			measure("block to guard (ms)", (ready - blocked) * DT * 1000, 180, 300)
			measure("block to next attack (ms)", (tick - blocked) * DT * 1000, 350, 450)
			return
	printerr("FAIL: could not guard and re-engage after a block")
	failed = true
