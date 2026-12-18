extends VectorCanvas
class_name WeaponChip

const HEIGHT: float = 42.0
const NAME_X: float = 80.0
const RIGHT_PAD: float = 7.0
const CELL_HEIGHT: float = 22.0
const CELL_SPAN: float = 85.0
const SLOTS_PER_ROW: int = 16

## Weapon glyph and beam readout, keyed to the fire group.
@export var accent_color: Color = CYAN
## Glass backing at the leading edge of a weapon row.
@export var panel_color: Color = Color("#102739b3")
## Divider below the row.
@export var border_color: Color = Color(STEEL, 0.39)
## Highlight along a deployed drone's charge level.
@export var line_color: Color = CYAN

@onready var _content_margin: Control = $ContentMargin
@onready var _badge: FireGroupBadge = $ContentMargin/VBox/TopRow/Icon
@onready var _name_label: Label = $ContentMargin/VBox/TopRow/NameLabel
@onready var _charge_label: Label = $ContentMargin/VBox/ChargeLabel

var _weapon: WeaponDef
var _glyph: StringName = &"pulse"
var _levels: PackedFloat32Array = []
var _states: PackedInt32Array = []
var _cells: Rect2
var _beam_ramp: float = -1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_label(_name_label, 18, WHITE)
	style_label(_charge_label, 16, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	resized.connect(_layout)
	_layout()

func configure(weapon: WeaponDef, display_name: String) -> void:
	if _weapon == weapon and _name_label.text == display_name:
		return
	_weapon = weapon
	_levels.clear()
	_states.clear()
	set_charge_text("")
	_name_label.text = display_name
	if weapon is DroneBayWeaponDef:
		_glyph = &"drone"
	elif weapon is BeamWeaponDef:
		_glyph = &"beam"
	elif weapon.weapon_id.begins_with("laser"):
		_glyph = &"laser"
	else:
		_glyph = &"pulse"
	_charge_label.modulate = Color.WHITE if _glyph == &"drone" else accent_color
	_layout()

func set_fire_group(group_id: int) -> void:
	var tint: Color = FireGroupBadge.accent(group_id)
	if _badge.group_id == group_id and accent_color == tint:
		return
	_badge.group_id = group_id
	accent_color = tint
	_charge_label.modulate = Color.WHITE if _glyph == &"drone" else tint
	queue_redraw()

func set_charge_text(value: String, beam_ramp: float = -1.0) -> void:
	if _beam_ramp != beam_ramp:
		_beam_ramp = beam_ramp
		queue_redraw()
	if _charge_label.text != value:
		_charge_label.text = value
		_charge_label.visible = not value.is_empty()
		_layout()

func set_drone_bay(bay: DroneBayWeaponRuntime) -> void:
	var count: int = bay.get_slot_count() if bay != null else 0
	var changed: bool = _levels.size() != count
	if changed:
		_levels.resize(count)
		_states.resize(count)
	for slot: int in range(count):
		var level: float = bay.get_slot_charge_fraction(slot)
		var state: int = bay.get_slot_state(slot)
		if not is_equal_approx(_levels[slot], level) or state != _states[slot]:
			_levels[slot] = level
			_states[slot] = state
			changed = true
	set_charge_text("%d/%d" % [bay.get_active_drone_count(), count] if count > 0 else "")
	if changed:
		queue_redraw()

func _layout() -> void:
	var end: float = size.x - RIGHT_PAD
	var status_width: float = face(Face.BOLD).get_string_size(_charge_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var label_end: float = end
	if _charge_label.visible:
		status_width = maxf(27.0, status_width)
		place(_charge_label, end - status_width, 21, status_width + 1)
		label_end -= status_width + 9
	_cells = Rect2()
	if not _levels.is_empty():
		_cells = Rect2(label_end - CELL_SPAN, 10, CELL_SPAN, CELL_HEIGHT)
		label_end = _cells.position.x - 8.0
	var available: float = label_end - NAME_X
	var px: int = 18
	while px > 14 and face(Face.BODY).get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > available:
		px -= 1
	_name_label.add_theme_font_size_override("font_size", px)
	place(_name_label, NAME_X, 21, available)
	queue_redraw()

func _draw() -> void:
	shade(Rect2(Vector2.ZERO, size), panel_color, Color("#09131ec7"))
	draw_line(Vector2(0, size.y), size, border_color, 1.0, true)
	symbol(_glyph, 58, 21, 23, accent_color)
	if _beam_ramp >= 0.0:
		# Match the ten rear graduations even when a wing mount is off camera.
		var start: float = size.x - RIGHT_PAD - 88.0
		for i: int in 10:
			var tick: Rect2 = Rect2(start + 9.0 * i, 34, 7, 4)
			draw_rect(tick, Color("#35495e"))
			tick.size.x *= clampf(_beam_ramp * 10.0 - i, 0.0, 1.0)
			if tick.size.x > 0.0:
				draw_rect(tick, accent_color)
	var count: int = _levels.size()
	if count == 0:
		return
	# Right-pack small bays. Beyond the usual eight, narrow the cells and
	# then wrap inside the same 22px channel, never the weapon list.
	var columns: int = mini(count, SLOTS_PER_ROW)
	var rows: int = ceili(float(count) / columns)
	var gap: float = 4.0 if columns <= 3 else (3.0 if columns <= 8 else 2.0)
	var width: float = minf(13.0, floorf((_cells.size.x + gap) / columns - gap))
	var height: float = (_cells.size.y + 2.0) / rows - 2.0
	for i: int in range(count):
		var x: float = _cells.end.x - width - (columns - 1 - i % columns) * (width + gap)
		var y: float = _cells.position.y + floorf(float(i) / columns) * (height + 2.0)
		_draw_cell(Rect2(x, y, width, height), _levels[i], _states[i])

func _draw_cell(area: Rect2, level: float, state: int) -> void:
	var charging: bool = state == DroneBayWeaponRuntime.DRONE_STATE_CHARGING
	var color: Color = line_color
	if charging:
		color = AMBER
	elif state == DroneBayWeaponRuntime.DRONE_STATE_DOCKED:
		color = SOFT
	elif state == DroneBayWeaponRuntime.DRONE_STATE_RETURNING:
		color = STEEL
	draw_rect(area, Color("#243b4f"))
	var fill: float = roundf(area.size.y * level)
	if fill > 0.0:
		var top: Vector2 = Vector2(area.position.x, area.end.y - fill)
		shade(Rect2(top, Vector2(area.size.x, fill)), color, color.darkened(0.34), true)
		draw_rect(Rect2(top, Vector2(area.size.x, 1.0)), color.lightened(0.54))
		if charging:
			var y: float = area.end.y - 1.0
			while y - 3.0 > top.y:
				draw_line(Vector2(top.x + 0.6, y), Vector2(area.end.x - 0.6, y - 3.0), Color("#562601b9"), 1.35, true)
				y -= 4.0
	if state == DroneBayWeaponRuntime.DRONE_STATE_RETURNING:
		draw_line(area.position, area.end, SOFT, 1.25, true)
	elif charging and fill < 1.0:
		draw_rect(Rect2(area.position.x, area.end.y - 1, area.size.x, 1), AMBER)
