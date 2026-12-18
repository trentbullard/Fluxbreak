extends Control
class_name VectorCanvas

## Shared drawing vocabulary for the flight instruments. Layout coordinates
## are logical pixels; only the two edge docks scale with the viewport.
const DESIGN_SIZE: Vector2 = Vector2(1920, 1080)
const TYPEFACE: FontFile = preload("res://assets/fonts/Oxanium/Oxanium-Medium.ttf")
const INK: Color = Color("#040e1a")
const WHITE: Color = Color("#f3faff")
const SOFT: Color = Color("#b4c9da")
const STEEL: Color = Color("#61819b")
const CYAN: Color = Color("#73e6ff")
const AMBER: Color = Color("#ffc16a")
const LIME: Color = Color("#d4f687")
const HOT: Color = Color("#ff6256")

enum Face { BODY, BOLD, SPACED }
static var _fonts: Array[FontVariation] = []
static var _glow: GradientTexture2D

static func face(style: Face) -> FontVariation:
	if _fonts.is_empty():
		for weight: float in [0.32, 0.62, 0.47]:
			var variation: FontVariation = FontVariation.new()
			variation.base_font = TYPEFACE
			variation.variation_embolden = weight
			_fonts.append(variation)
		_fonts[Face.SPACED].spacing_glyph = 2
	return _fonts[style]

static func digits(value: int) -> String:
	var result: String = str(absi(value))
	for i: int in range(result.length() - 3, 0, -3):
		result = result.insert(i, ",")
	return ("-" if value < 0 else "") + result

func fit_dock(height: float, bottom: bool) -> void:
	var viewport: Vector2 = get_viewport_rect().size
	var factor: float = maxf(0.01, minf(viewport.x / DESIGN_SIZE.x, viewport.y / DESIGN_SIZE.y))
	scale = Vector2.ONE * factor
	size = Vector2(viewport.x / factor, height)
	position = Vector2(0, -height * factor if bottom else 0.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

static func style_label(label: Label, px: int, color: Color, style: Face = Face.BODY, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	label.label_settings = null
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.add_theme_font_override("font", face(style))
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(INK, 0.92))
	label.add_theme_constant_override("outline_size", 2)

static func place(label: Label, x: float, mid_y: float, width: float, height: float = 32.0) -> void:
	label.position = Vector2(x, mid_y - height * 0.5)
	label.size = Vector2(width, height)

func caption(value: String, x: float, y: float, px: int, color: Color, style: Face = Face.BODY, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, max_width: float = 0.0) -> void:
	var font: FontVariation = face(style)
	var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if max_width > 0.0 and width > max_width:
		px = maxi(10, floori(px * max_width / width))
		width = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= width
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= width * 0.5
	var baseline: Vector2 = Vector2(roundf(x), roundf(y + (font.get_ascent(px) - font.get_descent(px)) * 0.5))
	draw_string_outline(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, Color(INK, 0.9))
	draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func glow(center: Vector2, span: Vector2, tint: Color) -> void:
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.gradient = Gradient.new()
		_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 256
		_glow.height = 96
	draw_texture_rect(_glow, Rect2(center - span * 0.5, span), false, tint)

func shade(area: Rect2, start: Color, finish: Color, vertical: bool = false) -> void:
	var corners: PackedVector2Array = [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
	draw_polygon(corners, PackedColorArray([start, start, finish, finish] if vertical else [start, finish, finish, start]))

func slash(x: float, y: float, w: float, h: float, tilt: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x + tilt, y), Vector2(x + tilt + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), color)

func rule(x: float, y: float, width: float, right: bool = false) -> void:
	draw_line(Vector2(x, y), Vector2(x + width, y), Color(STEEL, 0.72), 1.0, true)
	draw_rect(Rect2(x + width - 44 if right else x, y - 1, 44, 2.5), CYAN)
	for offset: float in [51.0, 58.0]:
		var mark: float = x + width - offset if right else x + offset
		draw_line(Vector2(mark - 1.3, y + 3), Vector2(mark + 1.3, y - 3), Color(CYAN, 0.8), 1.8, true)

func plaque(area: Rect2, fill: Color, edge: Color, bevel: float) -> void:
	var a: Vector2 = area.position
	var b: Vector2 = area.end
	var points: PackedVector2Array = [
		Vector2(a.x + bevel, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - bevel),
		Vector2(b.x - bevel, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + bevel), Vector2(a.x + bevel, a.y)
	]
	draw_colored_polygon(points, fill)
	draw_polyline(points, edge, 1.5, true)

func _path(coords: Array[int], color: Color, weight: float = 0.0) -> void:
	var points: PackedVector2Array = []
	for index: int in range(0, coords.size(), 2):
		points.append(Vector2(coords[index], coords[index + 1]))
	if weight > 0.0:
		draw_polyline(points, color, weight, true)
	else:
		draw_colored_polygon(points, color)

func symbol(kind: StringName, x: float, y: float, side: float, color: Color) -> void:
	draw_set_transform(Vector2(x, y), 0.0, Vector2.ONE * side / 24.0)
	match kind:
		&"hull":
			_path([-10,-7,-6,-7,-4,-10,4,-10,6,-7,10,-7,8,3,0,10,-8,3,-10,-7], color, 2.0)
			_path([-6,-3,6,-3,5,1,0,5,-5,1], color)
		&"shield":
			_path([0,-11,10,-7,9,2,5,8,0,11,-5,8,-9,2,-10,-7,0,-11], color, 1.9)
			_path([0,-7,6,-4,5,2,0,7], color)
		&"nb":
			for center: Vector2 in [Vector2(0,-6), Vector2(-6,4.5), Vector2(6,4.5)]:
				var hexagon: PackedVector2Array = []
				for i: int in range(7):
					hexagon.append(center + Vector2.from_angle(PI / 6.0 + i * TAU / 6.0) * 5.35)
				draw_polyline(hexagon, color, 1.8, true)
		&"plus":
			draw_rect(Rect2(-9, -2.5, 18, 5), color)
			draw_rect(Rect2(-2.5, -9, 5, 18), color)
		&"locator":
			_path([0,-11,11,0,0,11,-11,0,0,-11], color, 1.6)
			_path([0,-5,5,0,0,5,-5,0], color)
		&"enemy":
			_path([-10,-8,0,-2,10,-8,7,2,0,9,-7,2], color)
		&"target":
			_path([-10,-2,-6,-8,3,-10,10,-4,8,6,0,10,-8,6,-10,-2], color, 1.4)
			_path([-5,-3,1,-6,5,-2], color, 1.4)
		&"time":
			draw_arc(Vector2.ZERO, 9.4, 0, TAU, 32, color, 1.75, true)
			_path([0,-6,0,0,5,2], color, 2.0)
		&"pulse":
			_path([-12,3,-8,-3,3,-3,10,0,3,3], color)
			_path([-5,-7,4,-7], color, 1.7)
			_path([-9,7,-1,7], color, 1.7)
		&"beam":
			_path([-11,-6,-5,-6,1,0,-5,6,-11,6], color, 2.0)
			_path([-6,0,11,0], color, 2.4)
			_path([6,-5,11,0,6,5], color, 1.6)
		&"laser":
			for i: int in [-4, 4]:
				_path([-12,i,-7,i-2,4,i-2,11,i,4,i+2,-7,i+2], color)
		&"drone":
			_path([-10,6,-11,-5,-7,-8,-4,-2,4,-2,7,-8,11,-5,10,6,4,4,0,9,-4,4,-10,6], color, 1.8)
			draw_rect(Rect2(-2, 0.5, 4, 3), color)
		&"warn":
			_path([0,-11,11,9,-11,9,0,-11], color, 2.0)
			draw_rect(Rect2(-1.2, -4, 2.4, 6), color)
			draw_rect(Rect2(-1.2, 4, 2.4, 2.4), color)
	draw_set_transform(Vector2.ZERO)
