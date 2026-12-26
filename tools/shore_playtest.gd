extends SceneTree
## Rendered Windows scenario. Commands go through the project's real input map and UI.
## Reads simulation state only to observe cues and check outcomes; never forces a result.

const SHORE := preload("res://scenes/shore.tscn")
const Shore := preload("res://scenes/shore.gd")
const Rules := preload("res://rules/duel.gd")
const CAPTURES := "user://shore-playtest/duel"

var shore: Shore
var duel: Rules
var passed: bool = true
var _widest_gap: float
var _observed_player: Rules.Fighter
var _previous_camera_bearing: float
var _framing_failure: bool
var _max_camera_step: float
var _last_frame_usec: int
var _frame_times := PackedFloat32Array()
var _captures: Dictionary[String, Image] = {}
var _capture_dir: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("The Duel playtest requires a rendered window; don't use --headless.")
		quit(1)
		return
	var view: String = "ink" if Shore.uses_ink() else ("rigid" if Shore.uses_rigid_fighters() else "skinned")
	_capture_dir = CAPTURES.path_join(Time.get_datetime_string_from_system().replace(":", "-") + "-" + view)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_capture_dir)) != OK:
		printerr("Could not create capture directory")
		quit(1)
		return
	_open_shore()
	process_frame.connect(_observe_frame)
	var completed: bool = await _scenario()
	if completed:
		_open_shore()
		completed = await _until(func() -> bool: return shore.arrived, "New bout for chain test") and await _chain()
	process_frame.disconnect(_observe_frame)
	_check(not _framing_failure, "Kept both fighters and overhead axe space in frame")
	_check(_max_camera_step < 0.25, "Camera did not jump sides while circling")
	print("Fighters: ", view)
	print("Render: ", OS.get_name(), " / ", DisplayServer.get_name(), " / ",
		RenderingServer.get_current_rendering_method(), " / ", root.size)
	_frame_times.sort()
	if not _frame_times.is_empty():
		print("Observed %d frames, p95 %.1f ms / max %.1f ms (readback included); widest live gap %.2f m" % [
			_frame_times.size(), _frame_times[floori((_frame_times.size() - 1) * 0.95)],
			_frame_times[-1], _widest_gap
		])
	for file_name: String in _captures:
		_check(_captures[file_name].save_png(_capture_dir.path_join(file_name + ".png")) == OK,
			"Saved " + file_name)
	print("Captures: ", ProjectSettings.globalize_path(_capture_dir))
	quit(0 if completed and passed else 1)


func _open_shore() -> void:
	if is_instance_valid(shore):
		shore.free()
	shore = SHORE.instantiate() as Shore
	root.add_child(shore)
	current_scene = shore
	duel = shore.duel
	_previous_camera_bearing = shore.camera_bearing


func _scenario() -> bool:
	await create_timer(0.62).timeout
	_check(not shore.arrived and duel.player.at.distance_to(Shore.LANDING) > 0.15, "In-engine walking arrival")
	_check(duel.rival.at == Rules.RIVAL_START and duel.rival.hp == Rules.MAX_HP, "Rival waits during arrival")
	await _capture("01-arrival")
	if not await _until(func() -> bool: return shore.arrived, "Arrival hands off to Duel"):
		return false
	await _capture("02-live")

	# The opening is player advantage, not guaranteed damage. Repeat a few ordinary
	# replies if the rival doesn't choose its optional guarded response right away.
	var reply_guarded: bool = false
	for exchange: int in range(3):
		var event: int = duel.event_id
		if not await _until(func() -> bool: return duel.event_id > event, "Opening rival attack"):
			return false
		if not _check(duel.last_attacker == duel.rival and duel.last_impact == Rules.Impact.BLOCK,
				"Passive guard blocks the covered blow (impact %s, guarding %s, gap %.2f)" % [
					Rules.Impact.keys()[duel.last_impact], duel.player.guarding, _gap()]):
			return false
		_check(duel.player.hp == Rules.MAX_HP and duel.player.shield < Rules.MAX_SHIELD, "Block costs shield, not HP")
		if exchange == 0:
			await _capture("03-player-block")
		event = duel.event_id
		await _tap_mouse(MOUSE_BUTTON_LEFT)
		if not await _until(func() -> bool: return duel.event_id > event, "Reply resolves"):
			return false
		_check(duel.last_attacker == duel.player, "Player's reply resolves before a repeat rival attack")
		if duel.last_impact == Rules.Impact.BLOCK:
			reply_guarded = true
			await _capture("04-rival-guards-reply")
			break
	# The choice is deliberately non-deterministic; the report says whether it was observed.
	print("Rival guarded a reply: ", reply_guarded)

	# Win by reading the raised axe, stepping back just enough, then closing into the recovery.
	var punished: int = 0
	for exchange: int in range(7):
		if duel.result != Rules.Result.LIVE:
			break
		if not await _until(func() -> bool: return (duel.rival.phase == Rules.Phase.WINDUP
				or duel.result != Rules.Result.LIVE), "Rival telegraphs another swing"):
			return false
		if duel.result != Rules.Result.LIVE:
			break
		_key(KEY_S, true)
		if exchange == 0:
			await _until(func() -> bool: return (duel.rival.phase == Rules.Phase.WINDUP
				and duel.rival.elapsed >= Rules.WINDUP * 0.65), "Rival raises axe")
			await _capture("05-windup-step-back")
		var spaced: bool = await _until(func() -> bool: return (_gap() >= 2.88
			or duel.rival.phase == Rules.Phase.RECOVERY or duel.result != Rules.Result.LIVE), "Retreat out of range")
		_key(KEY_S, false)
		if not spaced:
			return false
		if not await _until(func() -> bool: return (duel.rival.phase == Rules.Phase.RECOVERY
				or duel.result != Rules.Result.LIVE), "Swing finishes or bleed decides the bout"):
			return false
		if duel.result != Rules.Result.LIVE:
			break
		if not _check(duel.rival.impact == Rules.Impact.MISS, "Short retreat causes a clean miss"):
			return false
		if exchange == 0:
			await _capture("06-whiff-recovery")
		_key(KEY_W, true)
		var closed: bool = await _until(func() -> bool: return _gap() <= 2.30 or duel.result != Rules.Result.LIVE,
			"W closes into reach")
		_key(KEY_W, false)
		if not closed or duel.result != Rules.Result.LIVE:
			break
		var before: float = duel.rival.bleed
		await _tap_mouse(MOUSE_BUTTON_LEFT)
		if not await _until(func() -> bool: return duel.rival.bleed > before or duel.result != Rules.Result.LIVE,
				"Punish lands before the rival can swing again"):
			return false
		punished += 1
		if punished == 1:
			await _capture("07-punish-and-bleed")
	if not _check(duel.result == Rules.Result.VICTORY and duel.rival.hp == 0.0, "Victory at zero rival HP"):
		return false
	await create_timer(0.47).timeout
	await _capture("08-victory")
	if not await _rematch(false, "09-rematch-from-victory"):
		return false

	# Force space during approach, then orbit an already committed rival at the edge.
	var start_distance: float = _camera_distance()
	_key(KEY_S, true)
	if not await _until(func() -> bool: return duel.player.at.length() >= Rules.FOOT_LIMIT - 0.002, "Retreat reaches the marked shore"):
		return false
	var edge: Vector2 = duel.player.at
	_check(shore.camera_gap > 3.7 and _camera_distance() > start_distance + 0.1,
		"Automatic camera pulls back with the gap")
	await _capture("10-wide-at-shore")
	await create_timer(0.20).timeout
	_key(KEY_S, false)
	_check(duel.player.at.distance_to(edge) < 0.20 and duel.result == Rules.Result.LIVE, "Outward travel stops without a forfeit")
	if not await _until(func() -> bool: return duel.rival.phase == Rules.Phase.WINDUP, "Rival telegraphs at the shoreline"):
		return false
	var orbit_start: Vector2 = duel.player.at
	var rival_orbit_start: Vector2 = duel.rival.at
	var orbit_gap: float = _gap()
	var offset: Vector2 = orbit_start - duel.rival.at
	var step: float = Rules.PLAYER_SPEED * 0.21 / orbit_gap
	var left: Vector2 = duel.rival.at + offset.rotated(step)
	var right: Vector2 = duel.rival.at + offset.rotated(-step)
	var circle_key: Key = KEY_D if right.length_squared() < left.length_squared() else KEY_A
	_key(circle_key, true)
	await create_timer(0.21).timeout
	_key(circle_key, false)
	_check(duel.player.at.distance_to(orbit_start) > 0.65, "Circle moves along the shoreline")
	_check(absf(_gap() - orbit_gap) < 0.025 + duel.rival.at.distance_to(rival_orbit_start),
		"Pure circling does not independently change the gap")
	_check(duel.player.at.length() <= Rules.FOOT_LIMIT + 0.002, "Circling stays inside the Holme")
	await _capture("11-circling-at-shore")

	# Stay passive until the shield breaks; subsequent blows should cut.
	for swing: int in range(7):
		if duel.player.shield <= 0.0:
			break
		var hp: float = duel.player.hp
		var bleed: float = duel.player.bleed
		var shield: float = duel.player.shield
		if not await _until(func() -> bool: return duel.player.shield < shield, "Shield absorbs another impact"):
			return false
		_check(absf(duel.player.hp - hp) < 0.10 and duel.player.bleed == bleed, "A blocked blow does not add a cut")
	if not _check(duel.player.shield == 0.0 and duel.last_impact == Rules.Impact.BREAK
			and duel.result == Rules.Result.LIVE, "Breaking blow is stopped; Duel continues"):
		return false
	await _capture("12-shield-break")
	var bleed_start: float = duel.player.bleed
	if not await _until(func() -> bool: return duel.player.bleed > bleed_start, "Broken shield can't block while passive"):
		return false
	var first_bleed: float = duel.player.bleed
	await _capture("13-post-break-cut")
	var first_hp: float = duel.player.hp
	var player_swing: int = duel.player.swing_id
	await _tap_mouse(MOUSE_BUTTON_LEFT)
	if not await _until(func() -> bool: return duel.player.swing_id > player_swing, "Player can still swing after shield break"):
		return false
	await create_timer(0.21).timeout
	_check(duel.player.hp < first_hp and duel.player.bleed == first_bleed, "HP drains between cuts")
	if not await _until(func() -> bool: return duel.player.bleed > first_bleed, "New cut adds to the bleed rate"):
		return false
	await _capture("14-bleed-stacks")
	if not await _until(func() -> bool: return duel.result == Rules.Result.DEFEAT, "Defeat at zero player HP", 28.0):
		return false
	_check(duel.player.hp == 0.0, "No non-HP loss condition")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await create_timer(0.40).timeout
	await _capture("15a-knees-buckle")
	await create_timer(0.80).timeout
	await _capture("15-defeat")
	if not await _rematch(true, "16-rematch-from-defeat"):
		return false
	return await _over_retreat()


func _chain() -> bool:
	# Try the buffer in open space so the rival cannot interrupt the setup.
	_key(KEY_S, true)
	var spaced: bool = await _until(func() -> bool: return _gap() >= 4.15, "Space for a two-swing chain")
	_key(KEY_S, false)
	if not spaced:
		return false
	var swing: int = duel.player.swing_id
	var before: Vector2 = duel.player.at
	_key(KEY_W, true)
	_mouse(MOUSE_BUTTON_LEFT, true)
	var accepted: bool = await _until(func() -> bool: return duel.player.swing_id == swing + 1,
		"Simultaneous W and LMB starts a swing")
	_key(KEY_W, false)
	if not accepted:
		return false
	if not await _until(func() -> bool: return (duel.player.phase == Rules.Phase.WINDUP
		and duel.player.elapsed >= Rules.WINDUP * 0.60), "Reach the moving windup pose"):
		return false
	if duel.step_swings_enabled:
		await _capture("19-advance-swing")
	if not await _until(func() -> bool: return duel.player.phase == Rules.Phase.RECOVERY,
			"First swing reaches follow-through"):
		return false
	var after: Vector2 = duel.player.at
	_check(absf(before.distance_to(after) - (0.30 if duel.step_swings_enabled else 0.0)) < 0.015,
		"One attack step (or none in the planted A/B) even after releasing W")
	var repeated := await _until(func() -> bool: return duel.player.swing_id == swing + 2 and duel.player.chain_from >= 0.0,
			"Held LMB starts another swing from follow-through")
	_mouse(MOUSE_BUTTON_LEFT, false)
	if not repeated:
		return false
	await _until(func() -> bool: return (duel.player.phase == Rules.Phase.WINDUP
		and duel.player.elapsed >= Rules.WINDUP * 0.38), "Second swing carries around")
	await _capture("18-circular-chain")
	_check(duel.player.at.is_equal_approx(after), "The second swing does not get another step")
	if not await _until(func() -> bool: return duel.player.phase == Rules.Phase.READY, "Chain recovers"):
		return false
	_mouse(MOUSE_BUTTON_RIGHT, true)
	var repeated_shield := await _until(func() -> bool: return duel.player.swing_id >= swing + 4 and duel.player.attack != Rules.Attack.AXE,
		"Held RMB repeats shield attacks while the axe arm rests")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	return repeated_shield


func _over_retreat() -> bool:
	# A third bout checks wider framing without teleporting either fighter. Leave the
	# rival committed to a miss, then keep retreating until the opening is wasted.
	_key(KEY_W, true)
	var approached: bool = await _until(func() -> bool: return _gap() < 2.17, "Advance to draw a swing")
	_key(KEY_W, false)
	if not approached or not await _until(func() -> bool: return duel.rival.phase == Rules.Phase.WINDUP,
			"Rival commits before the long retreat"):
		return false
	_key(KEY_S, true)
	var wide: bool = await _until(func() -> bool: return _gap() > 5.35, "Fighters separate during the long retreat")
	if wide:
		_check(duel.rival.phase == Rules.Phase.RECOVERY and duel.rival.impact == Rules.Impact.MISS,
			"Rival remains committed during the long retreat's miss recovery")
		await _capture("17-wide-miss-recovery")
		wide = await _until(func() -> bool: return shore.camera_gap > 5.55, "Camera follows the widening gap")
	_key(KEY_S, false)
	if not wide:
		return false
	_key(KEY_W, true)
	var returned: bool = await _until(func() -> bool: return _gap() < 2.30, "Advance back into range")
	_key(KEY_W, false)
	return returned and _check(duel.rival.phase != Rules.Phase.RECOVERY,
		"Over-retreat gives up the recovery opening")


func _rematch(with_mouse: bool, capture_name: String) -> bool:
	var old_player: Rules.Fighter = duel.player
	var rematch_button: Button = shore.hud.find_child("Rematch", true, false) as Button
	_check(rematch_button.is_visible_in_tree(), "Result offers rematch")
	if with_mouse:
		var pointer: Vector2 = (root.get_final_transform() * rematch_button.get_global_rect().get_center())
		await _tap_mouse(MOUSE_BUTTON_LEFT, pointer)
	else:
		_key(KEY_ENTER, true)
		await process_frame
		_key(KEY_ENTER, false)
	if not await _until(func() -> bool: return old_player != duel.player, "Rematch through real input"):
		return false
	_check(shore.arrived and duel.result == Rules.Result.LIVE, "Rematch skips arrival")
	_check(duel.player.at.is_equal_approx(Rules.PLAYER_START)
		and duel.rival.at.distance_to(Rules.RIVAL_START) < 0.25, "New Duel starts at the starting positions")
	for fighter: Rules.Fighter in [duel.player, duel.rival]:
		_check(fighter.hp == Rules.MAX_HP and fighter.shield == Rules.MAX_SHIELD and fighter.bleed == 0.0,
			"Fresh HP and shield; no bleed")
	_previous_camera_bearing = shore.camera_bearing
	await _capture(capture_name)
	return true


func _gap() -> float:
	return duel.player.at.distance_to(duel.rival.at)


func _until(condition: Callable, message: String, seconds: float = 5.0) -> bool:
	var deadline: int = Time.get_ticks_msec() + roundi(seconds * 1000)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _check(condition.call(), message)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _mouse(button: MouseButton, down: bool, pointer: Vector2 = Vector2(90, 400)) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = pointer
	event.global_position = pointer
	event.pressed = down
	Input.parse_input_event(event)


func _tap_mouse(button: MouseButton, pointer: Vector2 = Vector2(90, 400)) -> void:
	_mouse(button, true, pointer)
	await process_frame
	_mouse(button, false, pointer)


func _camera_distance() -> float:
	return shore.camera.position.distance_to(shore.player_anchor.position.lerp(
		shore.rival_anchor.position, 0.48) + Vector3.UP * 1.05)


func _observe_frame() -> void:
	var now: int = Time.get_ticks_usec()
	if _last_frame_usec != 0:
		_frame_times.append((now - _last_frame_usec) / 1000.0)
	_last_frame_usec = now
	var camera: Camera3D = shore.camera
	if shore.arrived:
		_widest_gap = maxf(_widest_gap, _gap())
	if _observed_player == duel.player:
		var step: float = absf(angle_difference(_previous_camera_bearing, shore.camera_bearing))
		_max_camera_step = maxf(_max_camera_step, step)
	_observed_player = duel.player
	_previous_camera_bearing = shore.camera_bearing
	var view: Rect2 = root.get_visible_rect()
	for fighter: Node3D in [shore.player_anchor, shore.rival_anchor]:
		for height: float in [0.0, 2.38]:
			var point: Vector3 = fighter.global_position + Vector3.UP * height
			if camera.is_position_behind(point) or not view.has_point(camera.unproject_position(point)):
				_framing_failure = true


func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if _check(not image.is_empty(), "Captured " + file_name):
		_captures[file_name] = image


func _check(condition: bool, message: String) -> bool:
	if not condition:
		passed = false
		printerr("FAIL: ", message)
	else:
		print("OK: ", message)
	return condition
