extends VectorCanvas
class_name FoundrySurface

signal needs_focus

## Shared 1600 × 900 layout. Keep native focus, hit testing and keyboard input
## on the same transform as the illustrations, including in a paused viewport.
const FRAME: Vector2 = Vector2(1600, 900)
const MUTED: Color = Color("#97b2c7")
const OK: Color = Color("#76f3c1")
const EDGE: Color = Color("#37596f")
const PANEL: Color = Color("#091827")
const GOLD: Color = Color("#ffca81")
const GAP: float = 20.0
const PAGE_SIZE: int = 4
const LEFT: float = 56.0
const WIDTH: float = 1488.0
const FOOT: float = 796.0
const ARROWS: Dictionary[Key, Side] = {KEY_UP: SIDE_TOP, KEY_DOWN: SIDE_BOTTOM, KEY_LEFT: SIDE_LEFT, KEY_RIGHT: SIDE_RIGHT}
const TABS: Array[String] = ["Defense", "Weapons", "Flight", "Drones", "Economy", "Logistics"]

var content: Control = Control.new()
var dialog: Panel
var _veil: ColorRect
var _return_focus: Control
var _station: bool
var _context: Label
var _title: Label
var _balance: Label

static func build(layer: CanvasLayer, close_button: Button, font: Font, station: bool) -> FoundrySurface:
	var dim: ColorRect = ColorRect.new()
	dim.name = "FoundryBackdrop"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color("#030b15d9" if station else "#020b1668")
	dim.theme = Theme.new()
	dim.theme.default_font = font
	layer.add_child(dim)
	var surface: FoundrySurface = FoundrySurface.new()
	surface.name = "Foundry"
	surface._station = station
	dim.add_child(surface)
	surface.add_child(surface.content)
	surface.content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface._header(close_button)
	dim.resized.connect(surface._fit)
	surface._fit()
	return surface

func _fit() -> void:
	var space: Vector2 = get_viewport_rect().size if top_level else get_parent_control().size
	var factor: float = maxf(0.01, minf(space.x / FRAME.x, space.y / FRAME.y))
	scale = Vector2.ONE * factor
	size = FRAME
	position = (space - FRAME * factor) * 0.5
	if _veil != null:
		_veil.position = -position / factor
		_veil.size = space / factor

func _header(close_button: Button) -> void:
	_context = label(content, Rect2(109, 31, 980, 32), "", 20, CYAN, Face.SPACED)
	_title = label(content, Rect2(LEFT, 61, 1030, 62), "", 46, WHITE, Face.BOLD)
	var tint: Color = LIME if _station else GOLD
	label(content, Rect2(1090, 31, 356, 32), "NANOBOTS" if _station else "FLUX ANCHORS", 19, tint, Face.SPACED, HORIZONTAL_ALIGNMENT_RIGHT)
	_balance = label(content, Rect2(1110, 59, 336, 56), "", 38, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	close_button.reparent(content, false)
	position_header_button(close_button, LEFT + WIDTH, 74)

## Foundry and Bridge share a 900p canvas. Match Information's 52 px square at 720p.
static func position_header_button(button: Button, right: float, center_y: float) -> void:
	var side: float = BevelButton.SIDE * FRAME.y / 720.0
	button.focus_mode = Control.FOCUS_ALL
	position_control(button, Rect2(right - side, center_y - side * 0.5, side, side))

func header(context: String, title: String, amount: int) -> void:
	_context.text = context
	_title.text = title
	_balance.text = digits(amount) + (" NB" if _station else " FA")
	queue_redraw()

func _draw() -> void:
	if _balance == null:
		return
	shade(Rect2(0, 0, FRAME.x, 325), Color("#020915bd"), Color("#010a1700"), true)
	shade(Rect2(0, 584, FRAME.x, 316), Color("#020b1700"), Color("#020917ce"), true)
	for i: int in range(3):
		slash(56 + i * 14, 37, 9, 18, 7, CYAN if i == 0 else WHITE)
	var balance_width: float = face(Face.BOLD).get_string_size(_balance.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	symbol(&"nb" if _station else &"locator", 1418 - balance_width, 85, 33, LIME if _station else AMBER)
	draw_rect(Rect2(0, FOOT, FRAME.x, FRAME.y - FOOT), Color("#051321f5"))
	draw_line(Vector2(0, FOOT), Vector2(FRAME.x, FOOT), Color(EDGE, 0.9), 2)
	if _station:
		for y: float in [139.0, 198.0]:
			draw_line(Vector2(LEFT, y), Vector2(LEFT + WIDTH, y), EDGE, 1.5)
		caption("Choose one upgrade or weapon", LEFT, 168, 24, WHITE, Face.BOLD)
	else:
		draw_rect(Rect2(LEFT, 149, WIDTH, 69), Color("#04111edc"))
		draw_line(Vector2(LEFT, 218), Vector2(LEFT + WIDTH, 218), EDGE, 1.5)

static func position_control(node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size

## Both menus use the same centered grid; cards can grow for smaller pools.
static func layout_cards(cards: Array[FoundryCard], page: int, y: float, height: float, max_width: float) -> void:
	var first: int = page * PAGE_SIZE
	var count: int = mini(PAGE_SIZE, cards.size() - first)
	var width: float = minf(max_width, (WIDTH + GAP) / maxi(1, count) - GAP)
	var x: float = (FRAME.x - width * count - GAP * (count - 1)) * 0.5
	for i: int in range(cards.size()):
		var card: FoundryCard = cards[i]
		card.visible = i >= first and i < first + count
		if card.visible:
			position_control(card, Rect2(x + (i - first) * (width + GAP), y, width, height))

static func label(parent: Control, rect: Rect2, text: String, px: int, tint: Color = WHITE, style: Face = Face.BODY, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var result: Label = Label.new()
	parent.add_child(result)
	result.text = text
	result.clip_text = true
	style_label(result, px, tint, style, align)
	result.add_theme_constant_override("outline_size", 0)
	position_control(result, rect)
	return result

static func paragraph(parent: Control, rect: Rect2, text: String, px: int = 23) -> Label:
	var result: Label = label(parent, rect, text, px, SOFT)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return result

static func box(fill: Color, stroke: Color, width: int = 2) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = stroke
	style.set_border_width_all(width)
	style.set_content_margin_all(0)
	return style

static func dress(b: Button, px: int, primary: bool = false, clear: bool = false) -> void:
	b.add_theme_font_override("font", face(Face.BOLD))
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_constant_override("outline_size", 0)
	b.clip_text = true
	b.add_theme_stylebox_override("normal", box(Color.TRANSPARENT, Color.TRANSPARENT) if clear else box(AMBER if primary else Color("#10263a"), GOLD if primary else EDGE))
	b.add_theme_stylebox_override("disabled", box(Color("#0a1724"), Color("#27394a")))
	b.add_theme_stylebox_override("hover", box(Color(AMBER, 0.10) if clear else (Color("#ffe1a8") if primary else Color("#24475c")), AMBER))
	b.add_theme_stylebox_override("pressed", box(WHITE if primary else Color("#385e76"), WHITE))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT if primary else Color(AMBER, 0.15), WHITE if primary else AMBER, 3))
	for key: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, INK if primary else WHITE)
	b.add_theme_color_override("font_disabled_color", MUTED)

static func button(parent: Control, rect: Rect2, text: String, action: Callable, primary: bool = false, px: int = 22) -> Button:
	var b: Button = Button.new()
	parent.add_child(b)
	b.text = text
	dress(b, px, primary)
	position_control(b, rect)
	b.pressed.connect(action)
	return b

static func style_slider(slider: HSlider) -> void:
	var track: StyleBoxFlat = box(Color("#203c51"), EDGE, 1)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", box(CYAN, CYAN, 0))
	slider.add_theme_stylebox_override("grabber_area_highlight", box(AMBER, AMBER, 0))
	slider.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, AMBER))
	var thumb: GradientTexture2D = GradientTexture2D.new()
	thumb.width = 13
	thumb.height = 31
	thumb.gradient = Gradient.new()
	thumb.gradient.colors = [WHITE, SOFT]
	slider.add_theme_icon_override("grabber", thumb)
	slider.add_theme_icon_override("grabber_highlight", thumb)

static func picture(parent: Control, rect: Rect2, part: String) -> TextureRect:
	var pic: TextureRect = TextureRect.new()
	parent.add_child(pic)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.texture = FoundryParts.icon(part)
	position_control(pic, rect)
	return pic

# The project maps ui_accept and ui_left/right/up/down to controller inputs
# only. Give keyboard users the same focused buttons without global remaps.
func _input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or not is_visible_in_tree():
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	if focused == null or not is_ancestor_of(focused) or focused.disabled:
		return
	var key: Key = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
	if key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		if not key_event.echo:
			focused.pressed.emit()
		return
	if ARROWS.has(key):
		get_viewport().set_input_as_handled()
		var neighbor: Control = focused.find_valid_focus_neighbor(ARROWS[key])
		if neighbor != null and is_ancestor_of(neighbor):
			neighbor.grab_focus()

## Geometric navigation handles the rows. Tab always cycles within this layer.
static func cycle(buttons: Array[Button]) -> void:
	var active: Array[Button] = []
	for b: Button in buttons:
		if b.visible and not b.disabled:
			active.append(b)
	for i: int in range(active.size()):
		var b: Button = active[i]
		b.focus_previous = b.get_path_to(active[i - 1])
		b.focus_next = b.get_path_to(active[(i + 1) % active.size()])

func popup(title: String, dimensions: Vector2, accent: Color = AMBER) -> Panel:
	if dialog == null:
		_return_focus = get_viewport().gui_get_focus_owner()
		content.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		_veil = ColorRect.new()
		_veil.color = Color("#01070fcc")
		add_child(_veil)
		_fit()
	else:
		remove_child(dialog)
		dialog.queue_free()
	dialog = Panel.new()
	add_child(dialog)
	position_control(dialog, Rect2((FRAME - dimensions) * 0.5, dimensions))
	var bg: StyleBoxFlat = box(PANEL, accent, 0)
	bg.border_width_top = 4
	dialog.add_theme_stylebox_override("panel", bg)
	label(dialog, Rect2(34, 20, dimensions.x - 72, 55), title, 31, WHITE, Face.BOLD)
	return dialog

func dismiss(restore_focus: bool = true) -> void:
	if dialog == null:
		return
	remove_child(dialog)
	dialog.queue_free()
	dialog = null
	remove_child(_veil)
	_veil.queue_free()
	_veil = null
	content.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if restore_focus:
		if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree() and not (_return_focus is Button and (_return_focus as Button).disabled):
			_return_focus.grab_focus()
		else:
			needs_focus.emit()
	_return_focus = null

func confirm(title: String, body: String, action: String, run: Callable) -> void:
	var panel: Panel = popup(title, Vector2(820, 328))
	paragraph(panel, Rect2(36, 80, 748, 130), body, 24)
	var cancel: Button = button(panel, Rect2(36, 230, 300, 62), "Cancel", dismiss)
	var accept: Button = button(panel, Rect2(358, 230, 426, 62), action, func() -> void:
		dismiss()
		run.call()
	, true)
	cycle([cancel, accept])
	cancel.grab_focus()
