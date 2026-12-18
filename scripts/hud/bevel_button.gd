extends Button
class_name BevelButton

## The amber Close mirrors the cyan Back plate and draws a cross instead of an arrow.
@export var is_close: bool = false

const BACK: Color = Color("#57e6f4")
const CLOSE: Color = Color("#ffbb65")
const SIDE: float = 52.0
const STROKE: float = 2.55

var _highlight: float = 0.0
var _target: float = 0.0

func _ready() -> void:
	# Keep the native hit area, focus neighbors, tooltips and activation. Only replace the face.
	flat = true
	var blank: StyleBoxEmpty = StyleBoxEmpty.new()
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		add_theme_stylebox_override(state, blank)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_process(false)

func _gui_input(event: InputEvent) -> void:
	# ui_accept is gamepad-only; keyboard activation stays local to this focused button.
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or disabled:
		return
	var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		accept_event()
		if not key.echo:
			pressed.emit()

func _process(delta: float) -> void:
	_highlight = move_toward(_highlight, _target, delta / 0.16)
	queue_redraw()
	if _highlight == _target:
		set_process(false)

func _draw() -> void:
	_target = 1.0 if not disabled and (has_focus() or is_hovered()) else 0.0
	if _target != _highlight:
		set_process(true)
	var accent: Color = CLOSE if is_close else BACK
	if disabled:
		accent = accent.darkened(0.6)
	var extent: float = minf(size.x, size.y) / SIDE
	if get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]:
		extent *= 0.94
	# The press effect scales the drawing around the center, never the clickable rectangle.
	draw_set_transform(size * 0.5, 0.0, Vector2(-extent if is_close else extent, extent))
	_draw_plate(accent)
	_draw_symbol(accent.lerp(Color.WHITE, 0.48 + _highlight * 0.52))

func _draw_plate(accent: Color) -> void:
	var rim: PackedVector2Array = [
		Vector2(-16, -25.5), Vector2(25.5, -25.5), Vector2(25.5, 16),
		Vector2(16, 25.5), Vector2(-25.5, 25.5), Vector2(-25.5, -16)
	]
	var top: Color = Color("#101a25").lerp(accent, 0.13 + _highlight * 0.18)
	var base: Color = Color("#050e17").lerp(accent, 0.08 + _highlight * 0.13)
	draw_polygon(rim, PackedColorArray([top, top, base, base, base, top]))
	# A slanted reflection across just the upper glass.
	var sheen: Color = Color(1, 1, 1, 0.08)
	var clear: Color = Color(1, 1, 1, 0)
	draw_polygon(PackedVector2Array([rim[0], rim[1], Vector2(25.5, -8), Vector2(-25.5, 5), rim[5]]),
		PackedColorArray([sheen, sheen, clear, clear, sheen]))
	rim.append(rim[0])
	var glint: Color = accent.lerp(Color.WHITE, 0.32)
	var edge: Color = accent.lerp(Color("#112030"), 0.59 - _highlight * 0.36)
	if _highlight > 0.0:
		for width: float in [12.0, 7.0, 4.0]:
			draw_polyline(rim, Color(accent, _highlight * 0.32 / width), width, true)
	draw_polyline_colors(rim, PackedColorArray([glint, edge, edge, accent, edge, accent, glint]), 1.2, true)
	var rail: Vector2 = Vector2(0, 9.5 + _highlight * 5.0)
	var mid: Vector2 = Vector2(-24.5, 0)
	var halo: PackedVector2Array = [mid - rail - Vector2(0, 7), mid - rail * 0.6, mid + rail * 0.6, mid + rail + Vector2(0, 7)]
	for width: float in [16.0, 11.0, 7.0, 5.0]:
		var light: Color = Color(accent, 0.8 / width)
		draw_polyline_colors(halo, PackedColorArray([clear, light, light, clear]), width, true)
	draw_line(mid - rail, mid + rail, accent, 3.0, true)

func _draw_symbol(ink: Color) -> void:
	if is_close:
		_stroke(Vector2(-7.5, -7.5), Vector2(7.5, 7.5), ink)
		_stroke(Vector2(-7.5, 7.5), Vector2(7.5, -7.5), ink)
	else:
		var tip: Vector2 = Vector2(-10.25, 0)
		_stroke(tip, Vector2(-2, -8.25), ink)
		_stroke(tip, Vector2(-2, 8.25), ink)
		_stroke(tip, -tip, ink)

func _stroke(start: Vector2, end: Vector2, ink: Color) -> void:
	draw_line(start, end, ink, STROKE, true)
	draw_circle(start, STROKE * 0.5, ink, true, -1.0, true)
	draw_circle(end, STROKE * 0.5, ink, true, -1.0, true)
