extends Button
class_name FireControlSelector

## One focus stop per row, with separate pointer targets for both arrows.
signal stepped(direction: int)

const WIDTH: float = 220.0

func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, 32.0)
	# Keep the full focus outline inside scroll clipping, even at an edge.
	var focus: StyleBoxFlat = get_theme_stylebox("focus").duplicate() as StyleBoxFlat
	focus.set_expand_margin_all(0)
	add_theme_stylebox_override("focus", focus)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_add_arrow("Previous", -1)
	_add_arrow("Next", 1)
	pressed.connect(_step.bind(1))

func _add_arrow(id: String, direction: int) -> void:
	var arrow: Button = Button.new()
	arrow.name = id
	arrow.focus_mode = Control.FOCUS_NONE
	arrow.flat = true
	arrow.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	arrow.accessibility_name = id
	add_child(arrow)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE if direction < 0 else Control.PRESET_RIGHT_WIDE)
	arrow.offset_left = 1.0 if direction < 0 else -41.0
	arrow.offset_right = 41.0 if direction < 0 else -1.0
	arrow.offset_top = 1.0
	arrow.offset_bottom = -1.0
	arrow.draw.connect(_draw_arrow.bind(arrow, direction))
	arrow.pressed.connect(_step.bind(direction))

func _draw_arrow(arrow: Button, direction: int) -> void:
	var center: Vector2 = arrow.size * 0.5
	var edge: float = 0.0 if direction > 0 else arrow.size.x
	var color: Color = Color.WHITE if arrow.is_hovered() else Color("80ddef")
	arrow.draw_line(Vector2(edge, 5.0), Vector2(edge, arrow.size.y - 5.0), Color("315561"))
	arrow.draw_polyline(PackedVector2Array([
		center + Vector2(-3 * direction, -6),
		center + Vector2(3 * direction, 0),
		center + Vector2(-3 * direction, 6),
	]), color, 2.0, true)

func _step(direction: int) -> void:
	grab_focus()
	stepped.emit(direction)
