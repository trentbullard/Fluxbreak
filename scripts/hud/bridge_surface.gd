extends FoundrySurface
class_name BridgeSurface

## Pause and All stats share a 1600 × 900 frame. Keep modal editors at
## viewport scale; the instrument rails stay fixed while their lists scroll.
const LEFT_PANEL: Rect2 = Rect2(44, 136, 556, 636)
const RIGHT_PANEL: Rect2 = Rect2(1036, 136, 520, 636)
const ICE: Color = Color("#70dfff")
const RED: Color = Color("#ff7771")
const DIVIDER: Color = Color("#274256")
const WASH: Color = Color("#091c2df9")

@onready var _help: Label = $RunHelp

var expanded: bool = false
var ship_name: String
var pilot_name: String
var _stage_name: String
var _mode: String
var _wave: String
var _time: String
var _score: String
var _ship: Ship

func _ready() -> void:
	# PauseMenu handles both columns and confirmations as one focus ring.
	set_process_input(false)
	theme = Theme.new()
	theme.default_font = face(Face.BODY)
	theme.default_font_size = 21
	add_child(content)
	content.size = FRAME
	content.mouse_filter = MOUSE_FILTER_IGNORE
	style_label(_help, 21, SOFT)
	_help.add_theme_constant_override("outline_size", 0)
	for child: Node in $CenterContainer/VBox.get_children():
		var action: Button = child as Button
		if action != null:
			action.custom_minimum_size = Vector2(368, 70)
			action.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_style_action(action, action.name == &"Resume", 80, 0)
	var fire: Button = $FireControl
	_style_action(fire, false, 0, 22)
	var normal: StyleBoxFlat = box(Color("#0c3041"), CYAN, 1)
	normal.content_margin_right = 22
	fire.add_theme_stylebox_override("normal", normal)
	style_label($FireControl/Title, 24, CYAN, Face.BOLD)
	$CenterContainer/VBox/Rule.draw.connect(_draw_rule)
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	super._fit()
	$Dim.position = -position / scale
	$Dim.size = get_viewport_rect().size / scale
	queue_redraw()

func refresh(ship: Ship) -> void:
	_ship = ship
	var definition: ShipDef = ship.ship_override if ship != null and ship.ship_override != null else GameFlow.get_selected_ship()
	ship_name = definition.get_display_name_or_default() if definition != null else "Ship"
	var pilot: PilotDef = ship.pilot_override if ship != null and ship.pilot_override != null else GameFlow.selected_pilot
	pilot_name = pilot.get_display_name_or_default() if pilot != null else "Pilot"
	var stage: StageDef = GameFlow.get_current_stage()
	_stage_name = stage.get_display_name_or_default() if stage != null else ""
	_mode = VectorHeader.run_mode_text(GameFlow.get_active_run_definition())
	_help.text = stage.combat_hint.replace("\n", " ") if stage != null else ""
	_help.add_theme_font_size_override("font_size", 21)
	while _help.get_minimum_size().y > 78 and _help.get_theme_font_size("font_size") > 16:
		_help.add_theme_font_size_override("font_size", _help.get_theme_font_size("font_size") - 1)
	_help.visible = not _help.text.is_empty() and not expanded
	var wave: int = RunState.get_stage_wave_index()
	if RunState.run_state == RunState.State.DOWNTIME:
		wave += 1
	_wave = "%02d" % maxi(wave, 1)
	_time = VectorHeader.elapsed_time(GameFlow.get_run_elapsed_seconds())
	_score = digits(RunState.run_score)
	queue_redraw()

func show_overview(enabled: bool) -> void:
	expanded = enabled
	for node: Control in [$CenterContainer, $StatPanel, $RunModifiersPanel, $FireControl, content]:
		node.visible = not enabled
	_help.visible = not enabled and not _help.text.is_empty()
	queue_redraw()

func ask_to_leave(title: String, action: String, callback: Callable) -> void:
	confirm(title, "This will end your current %s run." % _mode.to_lower(), action, callback)

static func style_scroll(scroll: ScrollContainer) -> void:
	scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	scroll.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, AMBER, 2))
	scroll.draw_focus_border = true
	scroll.get_h_scroll_bar().focus_mode = FOCUS_NONE
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.focus_mode = FOCUS_NONE
	var track: StyleBoxFlat = box(Color("#10293d"), EDGE, 0)
	track.set_content_margin_all(6)
	bar.add_theme_stylebox_override("scroll", track)
	for key: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(key, box(STEEL if key == "grabber" else CYAN, EDGE, 0))

static func tabs(parent: Control, rect: Rect2, choices: Array[String], handler: Callable) -> Array[Button]:
	var result: Array[Button] = []
	var pitch: float = (rect.size.x + 8.0) / choices.size()
	for i: int in choices.size():
		var area: Rect2 = Rect2(rect.position.x + i * pitch, rect.position.y, pitch - 8, rect.size.y)
		var tab: Button = button(parent, area, choices[i], handler.bind(i))
		tab.name = choices[i].to_pascal_case() + "Tab"
		tab.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tab.toggle_mode = true
		var base: StyleBoxFlat = box(Color("#071522"), EDGE, 0)
		base.border_width_bottom = 3
		tab.add_theme_stylebox_override("normal", base)
		tab.add_theme_color_override("font_color", SOFT)
		var selected: StyleBoxFlat = box(Color("#12364b"), CYAN, 0)
		selected.border_width_bottom = 3
		tab.add_theme_stylebox_override("pressed", selected)
		tab.add_theme_stylebox_override("hover_pressed", selected)
		tab.add_theme_color_override("font_pressed_color", CYAN)
		result.append(tab)
	return result

static func select_tab(buttons: Array[Button], index: int) -> void:
	for i: int in buttons.size():
		buttons[i].set_pressed_no_signal(i == index)

static func clear_list(parent: Control) -> void:
	for node: Node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()

static func text_cell(parent: Control, value: String, px: int, color: Color, bold: bool = false) -> Label:
	var cell: Label = Label.new()
	cell.text = value
	cell.size_flags_vertical = SIZE_SHRINK_CENTER
	cell.add_theme_font_size_override("font_size", px)
	cell.add_theme_color_override("font_color", color)
	cell.mouse_filter = MOUSE_FILTER_IGNORE
	if bold:
		cell.add_theme_font_override("font", face(Face.BOLD))
	parent.add_child(cell)
	return cell

func _style_action(action: Button, primary: bool, left: int, right: int) -> void:
	dress(action, 25, primary)
	action.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if not primary:
		action.add_theme_stylebox_override("normal", box(Color("#091b2bea"), Color("#426881"), 1))
	for key: String in ["normal", "hover", "pressed", "disabled"]:
		var style: StyleBox = action.get_theme_stylebox(key)
		style.content_margin_left = left
		style.content_margin_right = right
	action.draw.connect(_draw_action.bind(action))

func _draw_rule() -> void:
	var rule_node: Control = $CenterContainer/VBox/Rule
	rule_node.draw_line(Vector2(0, 9), Vector2(rule_node.size.x, 9), EDGE, 1.0)

func _draw_action(action: Button) -> void:
	var center: Vector2 = Vector2(40, action.size.y * 0.5)
	var ink: Color = INK if action.name == &"Resume" else WHITE
	action.draw_set_transform(center)
	match action.name:
		&"Resume":
			action.draw_polyline(PackedVector2Array([Vector2(-9,-12),Vector2(12,0),Vector2(-9,12),Vector2(-9,-12)]), ink, 2, true)
			action.draw_rect(Rect2(260, -14, 48, 28), Color(INK, 0.4), false, 1.6)
			action.draw_string(face(Face.BOLD), Vector2(260, 6), "ESC", HORIZONTAL_ALIGNMENT_CENTER, 48, 16, INK)
		&"CameraSettings":
			for y: int in [-9, 0, 9]:
				var x: int = 6 if y == 0 else -5
				action.draw_line(Vector2(-13,y), Vector2(x-3,y), ink, 2)
				action.draw_line(Vector2(x+3,y), Vector2(13,y), ink, 2)
				action.draw_circle(Vector2(x,y), 3, ink, false, 2, true)
		&"Restart":
			action.draw_arc(Vector2.ZERO, 11, -2.4, 3.5, 32, ink, 2, true)
			action.draw_polyline(PackedVector2Array([Vector2(-10,-14),Vector2(-10,-5),Vector2(-1,-5)]), ink, 2, true)
		&"MainMenu":
			action.draw_polyline(PackedVector2Array([Vector2(-11,-1),Vector2(0,-11),Vector2(11,-1),Vector2(11,11),Vector2(3,11),Vector2(3,3),Vector2(-3,3),Vector2(-3,11),Vector2(-11,11),Vector2(-11,-1)]), ink, 2, true)
		&"Quit":
			action.draw_polyline(PackedVector2Array([Vector2(0,-11),Vector2(-11,-11),Vector2(-11,11),Vector2(0,11)]), ink, 2, true)
			action.draw_line(Vector2(-3,0), Vector2(12,0), ink, 2)
			action.draw_polyline(PackedVector2Array([Vector2(6,-6),Vector2(12,0),Vector2(6,6)]), ink, 2, true)
		&"FireControl":
			action.draw_circle(Vector2.ZERO, 11, CYAN, false, 2, true)
			for dir: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
				action.draw_line(dir*7, dir*15, CYAN, 2)
	action.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var bg: Rect2 = $Dim.get_rect()
	if expanded:
		draw_rect(bg, Color("#020c18a6"))
	shade(Rect2(bg.position, Vector2(bg.size.x, 340 - bg.position.y)), Color("#010915ff"), Color("#02091400"), true)
	shade(Rect2(bg.position.x, 610, bg.size.x, bg.end.y - 610), Color("#02091400"), Color("#020914fc"), true)
	for i: int in 3:
		slash(44 + i * 13, 30, 8, 15, 6, CYAN if i == 0 else WHITE)
	rule(44, 111, 1512)
	var context: String = ship_name + " / " + pilot_name if expanded else _mode + " / " + _stage_name
	caption(context.to_upper(), 100, 38, 19, CYAN, Face.SPACED, HORIZONTAL_ALIGNMENT_LEFT, 850)
	caption("All stats" if expanded else "Flight paused", 44, 78, 44, WHITE, Face.BOLD)
	if expanded:
		return
	_readout("WAVE", _wave, 1110, 120)
	_readout("RUN TIME", _time, 1320, 182)
	_readout("SCORE", _score, 1556, 210, AMBER)
	_panel(LEFT_PANEL, CYAN)
	_panel(RIGHT_PANEL, AMBER)
	_path([69,190,81,163,93,190,81,184,69,190], CYAN, 2.3)
	draw_line(Vector2(81,167), Vector2(81,184), CYAN, 2.0)
	caption(ship_name, 108, 177, 29, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_LEFT, 306)
	if is_instance_valid(_ship):
		_vital("Hull", 218, _ship.hull, _ship.eff_max_hull, RED)
		_vital("Shield", 249, _ship.shield, _ship.eff_max_shield, ICE)
	caption("Run effects", 1058, 177, 29, WHITE, Face.BOLD)
	caption("WAVE " + _wave, 1534, 177, 18, MUTED, Face.SPACED, HORIZONTAL_ALIGNMENT_RIGHT)
	if _help.visible:
		draw_rect(Rect2(44, 791, 1512, 82), Color("#0c1c2cfa"))
		draw_rect(Rect2(44, 791, 5, 82), AMBER)
		caption("SECTOR INTEL", 71, 832, 18, AMBER, Face.SPACED, HORIZONTAL_ALIGNMENT_LEFT, 164)

func _panel(rect: Rect2, tint: Color) -> void:
	plaque(rect, WASH, Color("#2e5269"), 16)
	draw_rect(Rect2(rect.position + Vector2(16, -1), Vector2(124, 4)), tint)

func _readout(title: String, value: String, x: float, span: float, tint: Color = WHITE) -> void:
	caption(title, x, 42, 17, MUTED, Face.SPACED, HORIZONTAL_ALIGNMENT_RIGHT)
	caption(value, x, 80, 31, tint, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT, span)

func _vital(title: String, y: float, value: float, maximum: float, tint: Color) -> void:
	caption(title, 66, y, 22, tint, Face.BOLD)
	caption(str(roundi(maxf(0, value))), 578, y, 22, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT, 62)
	var fraction: float = clampf(value / maxf(1.0, maximum), 0.0, 1.0)
	for i: int in 5:
		var x: float = 158 + 70 * i
		slash(x, y - 7, 68, 14, 4, Color("#253e52"))
		var w: float = 68 * clampf(fraction * 5 - i, 0.0, 1.0)
		if w > 0.0:
			slash(x, y - 7, w, 14, 4, tint)
			slash(x + 3, y - 7, w, 5, 1, Color(WHITE, 0.34))
