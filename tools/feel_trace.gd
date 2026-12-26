extends RefCounted
## Opt-in local play trace. Only logical duel inputs; no device events.
const Rules := preload("res://rules/duel.gd")
var file: FileAccess
var tick := 0
var frames: Array[float] = []
var started := 0
var previous_frame := 0

func begin() -> bool:
	var path := "user://feel-%d.csv" % Time.get_unix_time_from_system()
	file = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_error("Could not open " + path)
		return false
	print("Recording duel: ", ProjectSettings.globalize_path(path))
	file.store_line("tick,wall_ms,frame,move_x,move_y,axe_held,shield_held,axe_buffer_ms,shield_buffer_ms,side_mps,radial_mps,gap_m,phase,swing,attack,impact,lock_ms,axe,guard,axe_rest,guard_rest,cuts,hp,bleed,rival_phase,rival_hp")
	started = Time.get_ticks_usec()
	return true

func frame() -> void:
	var now := Time.get_ticks_usec()
	if previous_frame:
		frames.append((now - previous_frame) / 1000.0)
	previous_frame = now

func sample(duel: Rules, move: Vector2, axe: bool, shield: bool, axe_buffer: float, shield_buffer: float) -> void:
	var p := duel.player
	file.store_csv_line(PackedStringArray([tick, (Time.get_ticks_usec() - started) / 1000.0, frames.size(),
		move.x, move.y, int(axe), int(shield), roundi(axe_buffer * 1000), roundi(shield_buffer * 1000),
		p.motion.x, p.motion.y, p.at.distance_to(duel.rival.at), Rules.Phase.keys()[p.phase], p.swing_id,
		Rules.Attack.keys()[p.attack], Rules.Impact.keys()[p.impact], roundi(p.lockout * 1000),
		p.axe_energy, p.shield_energy, int(p.resting_axe), int(p.resting_shield), p.cut_id, p.hp, p.bleed,
		Rules.Phase.keys()[duel.rival.phase], duel.rival.hp]))
	tick += 1

func finish() -> void:
	file.close()
	if frames.size() > 0:
		frames.sort()
		print("Feel: %d ticks, %d rendered intervals, p95 %.2f ms, worst %.2f ms" % [
			tick, frames.size(), frames[floori(0.95 * (frames.size() - 1))], frames[-1]])
