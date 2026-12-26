extends Node3D
## Scene adapter: arrival, input, and presentation around the fixed-step Duel.

const Rules := preload("res://rules/duel.gd")
const FeelTrace := preload("res://tools/feel_trace.gd")
const FighterView := preload("res://scenes/duel_fighter_view.gd")
const RigidView := preload("res://scenes/fighter_view.gd")
const SkinnedView := preload("res://scenes/skinned_fighter_view.gd")
const InkView := preload("res://scenes/ink_fighter_view.gd")
const DuelHUD := preload("res://scenes/duel_hud.gd")
const MeshKit := preload("res://scenes/mesh_kit.gd")
const WATER := preload("res://scenes/holme_water.gdshader")
const CAMERA_ANGLE: float = 1.39
const CAMERA_RESPONSE: float = 12.0
const ARRIVAL_SECONDS: float = 0.88
const LANDING := Vector2(0.0, 4.85)

@onready var player_anchor: Node3D = $Player
@onready var rival_anchor: Node3D = $Rival
@onready var camera: Camera3D = $Camera
@onready var hud: DuelHUD = $HUD

var duel := Rules.new()
var arrived: bool
var camera_bearing: float
var camera_gap: float
var _arrival_time: float
var _prev_player: Vector2
var _prev_rival: Vector2
var _player_view: FighterView
var _rival_view: FighterView
var _event_timer: float
var _event_message: String
var _swing_request: float
var _shield_request: float
var _trace: FeelTrace


func _ready() -> void:
	duel.step_swings_enabled = "--planted-swings" not in OS.get_cmdline_user_args()
	if uses_ink():
		_make_ring()
		_player_view = InkView.new()
		_rival_view = InkView.new()
	else:
		_make_shore()
		_player_view = RigidView.new() if uses_rigid_fighters() else SkinnedView.new()
		_rival_view = RigidView.new() if uses_rigid_fighters() else SkinnedView.new()
	player_anchor.add_child(_player_view)
	rival_anchor.add_child(_rival_view)
	_player_view.build(Color("3a7c91"), Color("e4e0cb"), false)
	_rival_view.build(Color("9d5140"), Color("e6bb82"), true)
	hud.rematch_requested.connect(_rematch)
	duel.player.at = LANDING
	_reset_view()


static func uses_ink() -> bool:
	return not uses_rigid_fighters() and "--skinned-fighters" not in OS.get_cmdline_user_args()


static func uses_rigid_fighters() -> bool:
	return "--rigid-fighters" in OS.get_cmdline_user_args()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"rematch", false):
		_rematch()
	elif arrived and duel.result == Rules.Result.LIVE and event.is_action_pressed(&"swing", false):
		_swing_request = 0.19
	elif arrived and duel.result == Rules.Result.LIVE and event.is_action_pressed(&"shield_attack", false):
		_shield_request = 0.19


func _physics_process(delta: float) -> void:
	_prev_player = duel.player.at
	_prev_rival = duel.rival.at
	if not arrived:
		_arrival_time += delta
		duel.player.at = LANDING.lerp(Rules.PLAYER_START, smoothstep(0.0, ARRIVAL_SECONDS, _arrival_time))
		duel.player.motion = Vector2(0.0, (duel.player.at.y - _prev_player.y) / delta)
		if _arrival_time >= ARRIVAL_SECONDS:
			arrived = true
			duel.player.motion = Vector2.ZERO
			hud.start()
			_start_trace()
		return
	if duel.result != Rules.Result.LIVE:
		return

	var previous_event: int = duel.event_id
	var previous_swing: int = duel.player.swing_id
	var player_cuts: int = duel.player.cut_id
	var rival_cuts: int = duel.rival.cut_id
	var movement: Vector2 = Input.get_vector(&"circle_left", &"circle_right", &"advance", &"retreat")
	var axe := Input.is_action_pressed(&"swing")
	var shield := Input.is_action_pressed(&"shield_attack")
	duel.step(movement, _swing_request > 0.0 or axe, _shield_request > 0.0 or shield, delta)
	if _trace:
		_trace.sample(duel, movement, axe, shield, _swing_request, _shield_request)
	if duel.player.swing_id != previous_swing:
		_swing_request = 0.0
		_shield_request = 0.0
	else:
		_shield_request = maxf(0.0, _shield_request - delta)
		_swing_request = maxf(0.0, _swing_request - delta)
	if duel.player.cut_id != player_cuts:
		_player_view.flash(Rules.Impact.CUT)
	if duel.rival.cut_id != rival_cuts:
		_rival_view.flash(Rules.Impact.CUT)
	if duel.event_id != previous_event:
		_show_impact()
	if duel.result != Rules.Result.LIVE:
		duel.player.motion = Vector2.ZERO
		duel.rival.motion = Vector2.ZERO
		hud.finish(duel.result)
		_stop_trace()


func _start_trace() -> void:
	if "--trace-feel" in OS.get_cmdline_user_args():
		_trace = FeelTrace.new()
		if not _trace.begin():
			_trace = null


func _stop_trace() -> void:
	if _trace:
		_trace.finish()
		_trace = null


func _exit_tree() -> void:
	_stop_trace()


func _process(delta: float) -> void:
	if _trace:
		_trace.frame()
	var fraction: float = Engine.get_physics_interpolation_fraction()
	_place_fighters(_prev_player.lerp(duel.player.at, fraction), _prev_rival.lerp(duel.rival.at, fraction), delta)
	var offset: Vector3 = player_anchor.position - rival_anchor.position
	var blend: float = 1.0 - exp(-CAMERA_RESPONSE * delta)
	camera_bearing = lerp_angle(camera_bearing, atan2(offset.x, offset.z) + CAMERA_ANGLE, blend)
	camera_gap = lerpf(camera_gap, offset.length(), blend)
	_place_camera()
	_event_timer = maxf(0.0, _event_timer - delta)
	if arrived:
		hud.present(duel, _event_message if _event_timer > 0.0 else "")


func _rematch() -> void:
	if not arrived or duel.result == Rules.Result.LIVE:
		return
	duel.rematch()
	_swing_request = 0.0
	_shield_request = 0.0
	_event_timer = 0.0
	_event_message = ""
	_reset_view()
	hud.start()
	hud.present(duel, "")
	_start_trace()


func _reset_view() -> void:
	_prev_player = duel.player.at
	_prev_rival = duel.rival.at
	camera_bearing = CAMERA_ANGLE
	camera_gap = duel.player.at.distance_to(duel.rival.at)
	_player_view.reset_pose()
	_rival_view.reset_pose()
	_place_fighters(duel.player.at, duel.rival.at, 1.0)
	_place_camera()


func _place_fighters(player_at: Vector2, rival_at: Vector2, delta: float) -> void:
	player_anchor.position = Vector3(player_at.x, 0.0, player_at.y)
	rival_anchor.position = Vector3(rival_at.x, 0.0, rival_at.y)
	var toward: Vector2 = rival_at - player_at
	_face(player_anchor, duel.player, toward, delta)
	_face(rival_anchor, duel.rival, -toward, delta)
	var settled: bool = duel.result != Rules.Result.LIVE
	_player_view.pose(duel.player, delta, settled)
	_rival_view.pose(duel.rival, delta, settled)


func _face(anchor: Node3D, fighter: Rules.Fighter, toward: Vector2, delta: float) -> void:
	if duel.result == Rules.Result.LIVE and fighter.phase in [Rules.Phase.WINDUP, Rules.Phase.ACTIVE]:
		toward = fighter.aim
	var facing: float = atan2(-toward.x, -toward.y)
	anchor.rotation.y = lerp_angle(anchor.rotation.y, facing, 1.0 - exp(-24.0 * delta))


func _place_camera() -> void:
	var focus: Vector3 = player_anchor.position.lerp(rival_anchor.position, 0.48) + Vector3.UP * 1.05
	var distance: float = 2.85 + camera_gap * 0.53
	var height: float = 0.91 + camera_gap * 0.13
	camera.position = focus + Vector3.BACK.rotated(Vector3.UP, camera_bearing) * distance
	camera.position.y += height
	camera.look_at(focus)


func _show_impact() -> void:
	var was_player: bool = duel.last_attacker == duel.player
	var name_text: String = "Your" if was_player else "Rival's"
	match duel.last_impact:
		Rules.Impact.PUSH: _event_message = "Shield shove" if duel.last_attacker.attack == Rules.Attack.SHOVE else "Shield slam"
		Rules.Impact.MISS: _event_message = "%s swing missed" % name_text
		Rules.Impact.BLOCK: _event_message = "Rival blocked" if was_player else "You blocked  ·  Your opening"
		Rules.Impact.BREAK: _event_message = "Rival shield broke" if was_player else "Your shield broke  ·  Blow stopped"
		Rules.Impact.CUT:
			var victim: Rules.Fighter = duel.rival if was_player else duel.player
			if victim.phase == Rules.Phase.INTERRUPTED and is_zero_approx(victim.elapsed):
				_event_message = "Rival's swing interrupted" if was_player else "Your swing interrupted"
			else:
				_event_message = "Rival cut  ·  Bleeding" if was_player else "You were cut  ·  Bleeding"
	if duel.last_impact != Rules.Impact.CUT:
		var target: FighterView = _rival_view if was_player else _player_view
		target.flash(duel.last_impact)
	_event_timer = 0.68


func _make_ring() -> void:
	var sky := CanvasLayer.new()
	sky.layer = -1
	add_child(sky)
	var fjord := TextureRect.new()
	fjord.texture = preload("res://assets/sundfall.svg")
	fjord.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fjord.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.add_child(fjord)
	fjord.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var environment: Environment = $Environment.environment.duplicate()
	environment.background_mode = Environment.BG_CANVAS
	environment.background_canvas_max_layer = -1
	$Environment.environment = environment
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 12.8
	ground.mesh = plane
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = preload("res://assets/ring.svg")
	ground.material_override = paint
	add_child(ground)


func _make_shore() -> void:
	var radius: float = Rules.SHORE_RADIUS
	var water: MeshInstance3D = MeshKit.box(self, Vector3(160, 0.2, 160),
		Vector3(0, -0.36, 0), Color.WHITE)
	var surface := ShaderMaterial.new()
	surface.shader = WATER
	water.material_override = surface
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preload("res://scenes/skerry_mesh.gd").build(self, radius)
	# Inlaid shore markers do not obstruct footwork.
	for index: int in range(30):
		var angle: float = TAU * index / 30.0
		var point: Vector3 = Vector3.BACK.rotated(Vector3.UP, angle) * Rules.FOOT_LIMIT
		var marker: MeshInstance3D = MeshKit.box(
			self, Vector3(0.37, 0.016, 0.095), point, Color("a9a393")
		)
		marker.rotation.y = angle
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var foam_at: Vector3 = Vector3.BACK.rotated(Vector3.UP, angle + 0.03) * (radius + 0.69)
		foam_at.y = -0.25
		var foam: MeshInstance3D = MeshKit.box(self, Vector3(0.64 + 0.20 * sin(index * 5), 0.012, 0.06),
			foam_at, Color("80a2a6"))
		foam.rotation.y = angle
		foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scatter := RandomNumberGenerator.new()
	scatter.seed = 41
	for index: int in range(54):
		var angle: float = scatter.randf_range(0.0, TAU)
		var r: float = scatter.randf_range(0.8, radius - 0.55)
		var at: Vector3 = Vector3.BACK.rotated(Vector3.UP, angle) * r + Vector3.UP * 0.012
		var streak := Vector3(scatter.randf_range(0.09, 0.42), 0.012, scatter.randf_range(0.03, 0.12))
		var stone: MeshInstance3D = MeshKit.box(self, streak, at, Color("4c5d64").lerp(
			Color("6a7372"), scatter.randf()))
		stone.rotation.y = angle
		stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Low outer skerries frame the Holme without entering the combat sightlines.
	for index: int in range(13):
		var angle: float = scatter.randf_range(0.0, TAU)
		var at: Vector3 = Vector3.BACK.rotated(Vector3.UP, angle) * scatter.randf_range(7.5, 16.0)
		at.y = -0.30
		var skerry: MeshInstance3D = MeshKit.cylinder(self, scatter.randf_range(0.5, 1.3),
			scatter.randf_range(0.20, 0.75), at, Color("39484f"), 6, 0.48)
		skerry.rotation.y = angle
		skerry.scale.z = 0.60
