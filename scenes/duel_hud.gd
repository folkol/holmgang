extends CanvasLayer

signal rematch_requested

const Rules := preload("res://rules/duel.gd")
const INK := Color("211d39f5")
const PALE := Color("fff2ce")
const MUTED := Color("d0cdea")
const GOLD := Color("ffbf55")
const PLAYER_TINT := Color("4be8d6")
const RIVAL_TINT := Color("ff8260")

class Readout:
	var panel: PanelContainer
	var hp: Label
	var blood: Label
	var axe: ProgressBar
	var offhand: ProgressBar
	var shield: Label
	var hp_bar: ProgressBar
	var shield_bar: ProgressBar

var _player: Readout
var _rival: Readout
var _banner: PanelContainer
var _kicker: Label
var _title: Label
var _subtitle: Label
var _rematch: Button
var _footer: Label
const CONTROLS := "W / S  In / out   ·   A / D  Circle   ·   LMB  Axe   ·   RMB  Shove / rim   ·   W + attack  Lunge   ·   Release  Block"
const MOTION_CREDIT := "Motion adapted from Open Motion Project · ACCAD/The Ohio State University · CC BY 3.0\naccad.osu.edu/research/motion-lab/mocap-system-and-data · creativecommons.org/licenses/by/3.0/"
var _event: PanelContainer
var _caption: Label


func _ready() -> void:
	var surface := Control.new()
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_player = _fighter_card(surface, "YOU  /  TIDEWALKER", PLAYER_TINT, false)
	_rival = _fighter_card(surface, "RIVAL", RIVAL_TINT, true)

	_banner = _panel(surface, Vector2(0.5, 0.0), Rect2(-187, 25, 374, 0))
	var intro: VBoxContainer = _column(_banner)
	_kicker = _label(intro, "H O L M G A N G", 13, GOLD, true)
	_title = _label(intro, "The Holme", 34, PALE, true)
	_subtitle = _label(intro, "A duel to settle a dispute.", 16, MUTED, true)
	_rematch = Button.new()
	_rematch.name = "Rematch"
	_rematch.text = "Rematch  [Enter]"
	_rematch.custom_minimum_size.y = 36
	_rematch.focus_mode = Control.FOCUS_NONE
	_rematch.pressed.connect(func() -> void: rematch_requested.emit())
	intro.add_child(_rematch)

	_event = _panel(surface, Vector2(0.5, 1.0), Rect2(-233, -118, 466, 0))
	_caption = _label(_event, "", 19, PALE, true)
	var footer: PanelContainer = _panel(surface, Vector2(0.5, 1.0), Rect2(-320, -51, 640, 36))
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	footer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_footer = _label(footer, CONTROLS, 15, MUTED, true)
	arrival()


func arrival() -> void:
	_show_readouts(false)
	_banner.show()
	_rematch.hide()
	_event.hide()


func start() -> void:
	_footer.text = CONTROLS
	_footer.add_theme_font_size_override("font_size", 15)
	_show_readouts(true)
	_banner.hide()
	_event.hide()


func finish(result: Rules.Result) -> void:
	var won: bool = result == Rules.Result.VICTORY
	_title.text = "Victory" if won else "Defeat"
	_subtitle.text = "Your rival can fight no more." if won else "Your strength gives out."
	_banner.show()
	_rematch.show()
	_footer.add_theme_font_size_override("font_size", 12)
	_footer.text = MOTION_CREDIT


func present(duel: Rules, message: String) -> void:
	_update_card(_player, duel.player)
	_update_card(_rival, duel.rival)
	_caption.text = message
	_event.visible = not message.is_empty()


func _show_readouts(show_cards: bool) -> void:
	_player.panel.visible = show_cards
	_rival.panel.visible = show_cards


func _fighter_card(parent: Control, title: String, tint: Color, right: bool) -> Readout:
	var card := Readout.new()
	var anchor := Vector2(1.0 if right else 0.0, 0.0)
	card.panel = _panel(parent, anchor, Rect2(-278 if right else 24, 25, 254, 0))
	var column: VBoxContainer = _column(card.panel)
	var frame := card.panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	frame.border_color = tint
	frame.border_width_top = 5
	frame.skew.x = 0.065 if right else -0.065
	_label(column, title, 18, tint)
	card.hp = _label(column, "", 15, PALE)
	card.hp_bar = _bar(column, tint)
	card.shield = _label(column, "", 15, PALE)
	card.shield_bar = _bar(column, GOLD)
	var arms := HBoxContainer.new()
	column.add_child(arms)
	card.axe = _arm(arms, "AXE")
	card.offhand = _arm(arms, "GUARD")
	card.blood = _label(column, "", 14, Color("ffac9e"))
	return card


func _arm(row: HBoxContainer, title: String) -> ProgressBar:
	_label(row, title, 12, MUTED)
	var bar := _bar(row, PALE)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bar


func _update_card(card: Readout, fighter: Rules.Fighter) -> void:
	card.axe.value = fighter.axe_energy
	card.offhand.value = fighter.shield_energy if fighter.shield > 0 else 0.0
	card.axe.modulate = RIVAL_TINT if fighter.resting_axe else Color.WHITE
	card.offhand.modulate = RIVAL_TINT if fighter.resting_shield else Color.WHITE
	card.hp.text = "HP  %d / %d" % [ceili(fighter.hp), Rules.MAX_HP]
	card.hp_bar.value = fighter.hp
	card.shield.text = "SHIELD  %d%%" % ceili(fighter.shield) if fighter.shield > 0.0 else "SHIELD  BROKEN"
	if fighter.shield > 0.0 and fighter.guard_open > 0.0:
		card.shield.text += "  ·  OPEN"
	elif fighter.shield > 0.0 and fighter.brace_strain >= 0.68:
		card.shield.text += "  ·  TIRED"
	card.shield_bar.value = fighter.shield
	card.blood.text = "BLEED  −%.2f HP/s" % fighter.bleed if fighter.bleed > 0.0 else "NO BLEED"
	card.blood.modulate.a = 1.0 if fighter.bleed > 0.0 else 0.65


func _panel(parent: Control, anchor: Vector2, rect: Rect2) -> PanelContainer:
	var panel := PanelContainer.new()
	var style: StyleBoxFlat = _style(INK)
	style.border_color = Color("78638d")
	style.shadow_color = Color("191831b0")
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 3)
	style.set_corner_radius_all(6)
	style.border_width_top = 2
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override(&"panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	panel.anchor_left = anchor.x
	panel.anchor_right = anchor.x
	panel.anchor_top = anchor.y
	panel.anchor_bottom = anchor.y
	panel.offset_left = rect.position.x
	panel.offset_right = rect.end.x
	panel.offset_top = rect.position.y
	panel.offset_bottom = rect.end.y
	return panel


func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 3)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(column)
	return column


func _label(parent: Control, text: String, size: int, color: Color, centered: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_font_size_override(&"font_size", size)
	parent.add_child(label)
	return label


func _bar(parent: Control, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 9
	bar.step = 0.1
	bar.add_theme_stylebox_override(&"background", _style(Color("514363")))
	bar.add_theme_stylebox_override(&"fill", _style(color))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bar)
	return bar


func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	return style
