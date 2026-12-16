extends Control
class_name FireGroupBadge

## The glyph carries the meaning. Color is a secondary cue shared with the editor.
const FONT: Font = preload("res://assets/fonts/Oxanium/Oxanium-Medium.ttf")
const ACCENTS: Array[Color] = [
	Color("6de5ff"), Color("ffc36e"), Color("7ef0b2"), Color("c2a4ff"), Color("ff91a5"),
	Color("e1f37d"), Color("90b8ff"), Color("ff9c74"), Color("65efdd"), Color("f5a3e7"),
]
const INK: Color = Color("061622")

var group_id: int = FireControlState.FIRST_GROUP:
	set(value):
		if group_id == value:
			return
		group_id = value
		queue_redraw()

static func accent(id: int) -> Color:
	if id < FireControlState.FIRST_GROUP or id > ACCENTS.size():
		return Color("bccbd8")
	return ACCENTS[id - FireControlState.FIRST_GROUP]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var side: float = minf(size.x, size.y)
	var center: Vector2 = size * 0.5
	var color: Color = accent(group_id)
	if group_id == FireControlState.NO_GROUP:
		# Flat padlock, not a disabled-looking weapon or a font-dependent emoji.
		var shackle: Vector2 = center - Vector2(0.0, side * 0.16)
		draw_arc(shackle, side * 0.21, PI, TAU, 18, color, 2.0, true)
		for direction: int in [-1, 1]:
			var end: Vector2 = shackle + Vector2(direction * side * 0.21, 0.0)
			draw_line(end, end + Vector2(0.0, side * 0.14), color, 2.0, true)
		draw_rect(Rect2(center - Vector2(0.35, 0.06) * side, Vector2(0.7, 0.48) * side), color)
		draw_circle(center + Vector2(0.0, side * 0.15), side * 0.075, INK, true, -1.0, true)
		return
	var origin: Vector2 = center - Vector2.ONE * side * 0.5
	draw_colored_polygon(PackedVector2Array([
		origin, origin + Vector2(side, 0), origin + Vector2(side, side - 5),
		origin + Vector2(side - 5, side), origin + Vector2(0, side),
	]), color)
	var font_size: int = roundi(side * 0.84)
	var baseline: float = center.y + (FONT.get_ascent(font_size) - FONT.get_descent(font_size)) * 0.5
	draw_string(FONT, Vector2(origin.x, roundf(baseline)), FireControlState.group_letter(group_id), HORIZONTAL_ALIGNMENT_CENTER, side, font_size, INK)
