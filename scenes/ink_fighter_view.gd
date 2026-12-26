extends "res://scenes/duel_fighter_view.gd"
## Paper actors anchored to the projected feet. Units are illustration pixels.
const ART := preload("res://assets/raiders.svg")
const OUTLINE := Color("191831")
const AXE := Rect2(320, 0, 96, 192)
const FIST := Rect2(416, 96, 64, 64)
const BOOT := Rect2(416, 0, 96, 80)
const SHIELD := Rect2(256, 192, 128, 128)
var paper := Node2D.new()
var enemy: bool
var actor: Rules.Fighter
var clock := 0.0
var cycle := 0.0
var velocity := Vector2.ZERO
var brace := 0.0
var fall := 0.0
var age := 0.0
var settle := 0.0

func build(_coat: Color, _marking: Color, rival: bool) -> void:
	enemy = rival
	add_child(paper)
	paper.draw.connect(_paint)

func reset_pose() -> void:
	super.reset_pose()
	fall = 0.0
	settle = 0.0
	velocity = Vector2.ZERO
	brace = 0.0
	cycle = 0.0
	clock = 0.0

func flash(impact: Rules.Impact) -> void:
	if impact != Rules.Impact.MISS:
		_flashed_impact = impact
		_pulse_time = 0.19

func pose(fighter: Rules.Fighter, delta: float, settled: bool) -> void:
	actor = fighter
	if settled:
		settle = minf(1.0, settle + delta * 4.0)
	clock += delta
	velocity = velocity.lerp(fighter.motion, 1.0 - exp(-32.0 * delta))
	cycle += velocity.length() * delta * 3.65
	brace = move_toward(brace, 1.0 if fighter.guarding and not settled else 0.0, delta * 10.0)
	_pulse_time = maxf(0.0, _pulse_time - delta)
	if fighter.hp <= 0.0:
		fall = minf(1.0, fall + delta * 2.4)
	age = maxf(0.0, fighter.elapsed - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second)
	paper.queue_redraw()

func _part(region: Rect2, pivot: Vector2, at: Vector2, angle: float, size: Vector2) -> void:
	paper.draw_set_transform(at, angle, size)
	paper.draw_texture_rect_region(ART, Rect2(-pivot, region.size), Rect2(region.position * 2, region.size * 2))
	paper.draw_set_transform(Vector2.ZERO)

func _limb(points: PackedVector2Array, color: Color, width: float) -> void:
	for border: float in [8.0, 0.0]:
		var tint := OUTLINE if border else color
		paper.draw_polyline(points, tint, width + border, true)
		for p in points:
			paper.draw_circle(p, (width + border) * 0.5, tint, true, -1, true)

func _leg(side: float, hip: Vector2, run: float, drop: float) -> void:
	# Short shuffles when circling; reverse the stride continuously through a pivot.
	var step := side * cos(cycle) * run * clampf(velocity.y / 3.0 - 0.25, -1.0, 1.0)
	var lift := maxf(0.0, side * sin(cycle)) * run
	var foot := Vector2(side * 40 + step * 34, -9 - lift * 29)
	var knee := hip.lerp(foot, 0.51) + Vector2(16 + side * 11 + lift * 10, -5)
	knee.y = lerpf(knee.y, -12, drop)
	_limb([hip, knee, foot + Vector2.UP * 13], Color("4d3e61") if side < 0 else Color("292744"), 23)
	_part(BOOT, Vector2(34, 60), foot, 0.35 * lift, Vector2(0.56, 0.57))

func _paint() -> void:
	if not actor:
		return
	var camera := get_viewport().get_camera_3d()
	var feet := camera.unproject_position(global_position)
	var scale_px := feet.distance_to(camera.unproject_position(global_position + Vector3.UP * 2.0)) / 250.0
	paper.position = feet
	paper.scale = Vector2(-1 if enemy else 1, 1) * scale_px
	paper.z_index = int(feet.y)
	paper.draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.2))
	paper.draw_circle(Vector2.ZERO, 83, Color("57274472"), true, -1, true)
	paper.draw_set_transform(Vector2.ZERO)
	var drop := smoothstep(0, 1, fall)
	var run := minf(1.0, velocity.length() / 4.5)
	var bounce := sin(clock * 10 + (1.6 if enemy else 0.0))
	var sting := sin(PI * pow(1.0 - _pulse_time / 0.19, 0.62))
	var load := 0.0
	var strike := 0.0
	var sweep := 0.0
	var axe := actor.attack == Rules.Attack.AXE
	if settle < 1.0:
		match actor.phase:
			Rules.Phase.WINDUP:
				load = smoothstep(0, Rules.WINDUP * 0.75, age)
				if actor.chain_from >= 0.0:
					strike = (1.0 - smoothstep(0, actor.recovery, actor.chain_from)) * (1.0 - load)
				# Start the release before the active frames so the blade, not
				# just the hit spark, reaches the opponent at first contact.
				sweep = smoothstep(-0.035, 0.046, age - Rules.WINDUP)
				load *= 1.0 - sweep
				strike += sweep
			Rules.Phase.ACTIVE:
				sweep = smoothstep(-0.035, 0.046, age)
				load = 1.0 - sweep
				strike = sweep
			Rules.Phase.RECOVERY:
				strike = 1.0 - smoothstep(0, actor.recovery, age)
			Rules.Phase.INTERRUPTED:
				load = smoothstep(0, Rules.WINDUP, actor.interrupted_at) * (1.0 - smoothstep(0, Rules.STAGGER, age))
	var carry := 1.0 - smoothstep(0.0, 1.0, settle)
	load *= carry
	strike *= carry
	sweep *= carry
	var hip := Vector2(-velocity.y * 1.6 + strike * 12 - load * 6, -78 + bounce * 3 - run * absf(sin(cycle)) * 9 + drop * 49 + load * 7)
	var lean := 0.11 - velocity.y * 0.034 + strike * 0.35 - load * 0.32 - sting * 0.42 + drop * 0.72
	var shoulder := hip + Vector2(0, -57).rotated(lean)
	var guard := shoulder + Vector2(47 + brace * 12, 24 - brace * 21 + actor.brace_strain * 15)
	if not axe:
		guard += Vector2(62 * strike - 21 * load, -20 * strike)
	guard.y += drop * 25
	_leg(1, hip, run, drop)
	_leg(-1, hip, run, drop)
	_limb([shoulder, guard], Color("ae5436"), 20)
	_part(FIST, Vector2(32, 32), guard, 0, Vector2.ONE * 0.58)
	if actor.shield > 0:
		_part(SHIELD, Vector2(64, 64), guard, -0.18 + sting * 0.38, Vector2(0.52 + brace * 0.12, 0.83))
	_part(Rect2(128 if enemy else 0, 160, 128, 128), Vector2(61, 93), hip, lean, Vector2(0.81, 0.92))
	var head := shoulder + Vector2(13, -47).rotated(lean * 0.6)
	_part(Rect2(160 if enemy else 0, 0, 160, 160), Vector2(80, 80), head, lean * 0.35 - sting * 0.24 + drop * 0.6, Vector2.ONE * 0.71)
	var hand := shoulder + Vector2(-57, 29 + bounce * 4 + run * sin(cycle) * 9)
	var angle := -0.43 + bounce * 0.07
	if axe:
		var high := actor.axe_count % 2 == 1
		hand += Vector2(-13, -77 if high else -49) * load + Vector2(139, -13 if high else -46) * strike
		angle += -0.68 * load + (2.34 if high else 1.83) * strike
		if sweep > 0.0:
			var fade := 1.0 - smoothstep(Rules.ACTIVE * 0.36, Rules.ACTIVE, age if actor.phase == Rules.Phase.ACTIVE else 0.0)
			var end := -2.35 + sweep * 2.5
			paper.draw_arc(shoulder, 143, end - 1.65 * sweep, end, 24, Color(1, 0.83, 0.39, fade * 0.6), 17, true)
			paper.draw_arc(shoulder, 154, end - 2.1 * sweep, end, 32, Color(1, 1, 0.88, fade), 5, true)
	var elbow := shoulder.lerp(hand, 0.56) + Vector2(-12, 27 - strike * 24)
	_limb([shoulder, elbow, hand], Color("e48655"), 19)
	_limb([shoulder, shoulder.lerp(elbow, 0.61)], Color("be3233" if enemy else "168598"), 26)
	_part(AXE, Vector2(44, 142), hand, angle, Vector2(0.77, 0.81))
	_part(FIST, Vector2(32, 32), hand, angle * 0.55, Vector2.ONE * 0.64)
	if _pulse_time > 0:
		_burst(shoulder + Vector2(49, 1), sting)

func _burst(center: Vector2, strength: float) -> void:
	var color := Color("ff5343") if _flashed_impact == Rules.Impact.CUT else Color("ffcf48")
	for i in 11:
		var direction := Vector2.RIGHT.rotated(i * TAU / 11)
		var normal := direction.orthogonal() * 8 * strength
		var base := center + direction * (1.0 - _pulse_time / 0.19) * 68
		paper.draw_colored_polygon([base - normal, base + normal, base + direction * strength * (56 if i % 2 else 32)], color if i % 2 else Color.WHITE)
