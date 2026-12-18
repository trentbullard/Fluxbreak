extends MarginContainer
class_name TargetNameplate

const AUXILIARY_COLOR: Color = Color(0.2, 0.95, 1.0, 1.0)
const NAME_SIZE: int = 16
const LONG_NAME_SIZE: int = 14
const NO_READING: int = -1

@onready var _auxiliary: HBoxContainer = $HBox
@onready var _indicator: ColorRect = $HBox/StateIndicator
@onready var _auxiliary_label: Label = $HBox/Label
@onready var _combat: Control = $Combat
@onready var _identity: HBoxContainer = $Combat/Identity
@onready var _name_label: Label = $Combat/Identity/Name
@onready var _distance_label: Label = $Combat/Header/Distance
@onready var _hull_row: ColorRect = $Combat/Hull
@onready var _shield_row: ColorRect = $Combat/Shield
@onready var _hull_caption: Label = $Combat/Hull/Caption
@onready var _shield_caption: Label = $Combat/Shield/Caption

var _shield_ratio: float = 0.0
var _hull_ratio: float = 0.0
var _hull_points: int = NO_READING
var _shield_points: int = NO_READING

func _ready() -> void:
	reset_display()

func show_combat(unit_name: String, distance_text: String,
		hull: float, max_hull: float, shield: float, max_shield: float) -> void:
	var has_shield: bool = is_finite(max_shield) and max_shield > 0.0
	if not _combat.visible or _shield_row.visible != has_shield:
		_auxiliary.hide()
		_indicator.hide()
		_shield_row.visible = has_shield
		var last_row: ColorRect = _shield_row if has_shield else _hull_row
		_combat.custom_minimum_size.y = last_row.get_rect().end.y
		_combat.show()
	if _name_label.text != unit_name:
		# Reserve the range column even for long boss names. Only measure on identity changes.
		var font: Font = _name_label.get_theme_font("font")
		var width: float = font.get_string_size(unit_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
		_name_label.add_theme_font_size_override("font_size", LONG_NAME_SIZE if width > _identity.size.x else NAME_SIZE)
		_name_label.text = unit_name
	_distance_label.text = distance_text
	_set_fills(_resource_ratio(hull, max_hull), _resource_ratio(shield, max_shield))
	_set_readings(_current_points(hull), _current_points(shield) if has_shield else NO_READING)

func show_auxiliary(text: String, indicator_color: Color, show_indicator: bool = true) -> void:
	if _combat.visible:
		reset_display()
	_auxiliary.show()
	_auxiliary_label.text = text
	_indicator.color = indicator_color
	_indicator.visible = show_indicator

func reset_display() -> void:
	scale = Vector2.ONE
	pivot_offset = Vector2.ZERO
	_combat.hide()
	_auxiliary.show()
	_indicator.hide()
	_indicator.color = AUXILIARY_COLOR
	_auxiliary_label.text = ""
	_name_label.text = ""
	_distance_label.text = ""
	_set_fills(0.0, 0.0)
	_set_readings(NO_READING, NO_READING)
	# Detached pooled controls retain their old size until a container sorts them.
	size = get_combined_minimum_size()

func _set_fills(hull: float, shield: float) -> void:
	# All rows share the glass material; only a changed bar updates its own uniform.
	if hull != _hull_ratio:
		_hull_ratio = hull
		_hull_row.set_instance_shader_parameter(&"fill_ratio", hull)
	if shield != _shield_ratio:
		_shield_ratio = shield
		_shield_row.set_instance_shader_parameter(&"fill_ratio", shield)

func _resource_ratio(value: float, capacity: float) -> float:
	if not is_finite(value) or not is_finite(capacity) or capacity <= 0.0:
		return 0.0
	return clampf(value / capacity, 0.0, 1.0)

func _current_points(value: float) -> int:
	# Don't show zero while a fraction of a point remains.
	return ceili(value) if is_finite(value) and value > 0.0 else 0

func _set_readings(hull: int, shield: int) -> void:
	# Whole points can change independently of the fill ratio. Only format changes.
	if hull != _hull_points:
		_hull_points = hull
		_hull_caption.text = "" if hull == NO_READING else str(hull)
	if shield != _shield_points:
		_shield_points = shield
		_shield_caption.text = "" if shield == NO_READING else str(shield)
