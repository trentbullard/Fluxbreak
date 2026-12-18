extends VectorCanvas
class_name FoundryCard

## Artwork and abbreviated labels only. Prices, tier limits and descriptions
## always come from the live definitions and the two purchase controllers.
const PALETTE: Dictionary[String, Color] = {
	"plate": Color("#71f4c2"), "field": Color("#6ccfff"), "battery": Color("#ffc26e"),
	"core": Color("#c39bff"), "jet": CYAN, "magnet": Color("#ffbc6b"), "drone": Color("#67f0db"), "gun": Color("#ffac70")
}
const OFFER_PARTS: Dictionary[String, String] = {
	"salvage_magnet": "magnet", "systems_optimization": "core", "vectoring_thrusters": "jet",
	"reinforced_bulkheads": "plate", "adaptive_shield_matrix": "field", "emergency_shield_relays": "battery",
	"precision_targeting_suite": "core", "targeting_link_array": "field", "overcharged_capacitors": "battery",
	"drone_command_mesh": "drone", "drone_redundancy_matrix": "drone", "drone_exciter_stabilization": "drone",
	"flux_cascade": "field", "phase_lock_stabilizer": "core", "coherence_relay": "battery"
}
var inspect: Button
var left: Button
var right: Button
var title: Label
var tier: Label
var part: String
var accent: Color
var description: String
var cost: int
var owned: int
var pending: int
var unit: String
var maximum: int
var bonus_from: String
var bonus_to: String
var first_tier_hint: bool
var _station: bool
var _picture: TextureRect
var _effect_label: String
var _stats: PackedStringArray

func setup(station: bool, rect: Rect2, inspect_action: Callable, left_action: Callable, right_action: Callable) -> void:
	_station = station
	FoundrySurface.position_control(self, rect)
	inspect = FoundrySurface.button(self, Rect2(), "", inspect_action)
	FoundrySurface.dress(inspect, 20, false, true)
	_picture = FoundrySurface.picture(inspect, Rect2(), "plate")
	tier = FoundrySurface.label(self, Rect2(), "", 19, CYAN, Face.BOLD)
	title = FoundrySurface.paragraph(self, Rect2(), "", 28)
	style_label(title, 28, WHITE, Face.BOLD)
	title.add_theme_constant_override("outline_size", 0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	left = FoundrySurface.button(self, Rect2(), "−", left_action, false, 28)
	right = FoundrySurface.button(self, Rect2(), "", right_action)
	for b: Button in [left, right, inspect]:
		b.focus_entered.connect(queue_redraw)
		b.focus_exited.connect(queue_redraw)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var width: float = size.x - 44.0
	var title_y: float = size.y - (268.0 if _station else 275.0)
	var art_top: float = 13 if _station else 51
	FoundrySurface.position_control(inspect, Rect2(14, art_top, size.x - 28, title_y - art_top))
	FoundrySurface.position_control(_picture, Rect2(14, 10, inspect.size.x - 28, inspect.size.y - (24 if _station else 48)))
	FoundrySurface.position_control(title, Rect2(22, title_y, width, 76))
	FoundrySurface.position_control(tier, Rect2(54, 14, width - 26, 33))
	tier.visible = not _station
	var both_y: float = size.y - 82.0
	var main_width: float = width - 72
	FoundrySurface.position_control(left, Rect2(22, both_y, main_width if _station else 64.0, 60))
	FoundrySurface.position_control(right, Rect2(22 + (main_width if _station else 64.0) + 8, both_y, 64.0 if _station else main_width, 60))
	_fit_title()
	queue_redraw()

func _fit_title() -> void:
	var px: int = 28 if _station else 30
	title.add_theme_font_size_override("font_size", px)
	while px > 18 and title.get_line_count() > 2:
		px -= 1
		title.add_theme_font_size_override("font_size", px)

func describe(display_name: String, details: String, illustration: String, effect_label: String = "") -> void:
	part = illustration
	accent = PALETTE[part]
	_picture.texture = FoundryParts.icon(part)
	title.text = display_name
	description = details
	_effect_label = effect_label
	inspect.tooltip_text = "Inspect " + display_name
	_fit_title()
	queue_redraw()

## Logistics use the tier count directly. Fire groups include the free group A.
func set_tiers(current: int, staged: int, limit: int, next_price: int, available: int, upgrade: MetaUpgradeDef = null) -> void:
	var capacity: bool = upgrade != null and upgrade.id == MetaUpgradeDef.FIRE_GROUP_CAPACITY_ID
	var free: int = 1 if capacity else 0
	owned = current + free
	pending = staged + free
	maximum = limit + free
	cost = next_price
	unit = "GROUPS" if capacity else ("USES" if upgrade == null else "TIER")
	var change: String = "%d → " % owned if owned != pending else ""
	tier.text = "%s  %s%d/%d" % [unit, change, pending, maximum]
	if capacity:
		tier.text += "   A" if pending == 1 else "   A–" + FireControlState.group_letter(pending)
	var tint: Color = accent if owned == pending else (AMBER if pending > owned else FoundrySurface.OK)
	tier.add_theme_color_override("font_color", tint)
	first_tier_hint = owned == 0 and pending == 0 and (upgrade == null or upgrade.id != MetaUpgradeDef.DRONE_COMMAND_LINK_ID)
	bonus_from = _bonus_at(upgrade, owned) if owned != pending else ""
	bonus_to = _bonus_at(upgrade, 1 if first_tier_hint else pending)
	# Keep focus on this card if a step disables the button just pressed.
	# Moving directly to the opposite step would make another press undo it.
	var stop_adding: bool = staged == limit or next_price > available
	if (left.has_focus() and staged == 0) or (right.has_focus() and stop_adding):
		inspect.grab_focus()
	left.disabled = staged == 0
	left.tooltip_text = "Undo tier" if pending > owned else "Stage a refund"
	right.disabled = stop_adding
	right.text = "MAX" if staged == limit else "+   %s FA" % digits(next_price)
	right.tooltip_text = "Maximum tier" if staged == limit else ("Next tier" if not right.disabled else "%s FA short" % digits(next_price - available))
	queue_redraw()

static func _bonus_at(upgrade: MetaUpgradeDef, count: int) -> String:
	if upgrade == null or upgrade.id == MetaUpgradeDef.FIRE_GROUP_CAPACITY_ID:
		return str(count)
	if upgrade.id == MetaUpgradeDef.DRONE_COMMAND_LINK_ID:
		return "Unlocked" if count > 0 else "Locked"
	# Match StatAggregator.add_meta_upgrade. Paired stats such as min/max
	# damage share one per-tier effect; don't sum them or compound tiers.
	for modifier: StatModifier in upgrade.modifiers_per_tier:
		if modifier == null or not modifier.enabled or modifier.op not in [StatTypes.Op.ADD, StatTypes.Op.MULT]:
			continue
		var percent: bool = modifier.op == StatTypes.Op.MULT
		var step: float = (modifier.value - 1.0) * 100.0 if percent else modifier.value
		var amount: float = snappedf(step * count, 0.01)
		var prefix: String = "+" if amount > 0 else ("−" if amount < 0 else "")
		return prefix + String.num(absf(amount), 2).trim_suffix(".0") + ("%" if percent else "")
	return ""

func set_offer(upgrade: Upgrade, price: int, balance: int, bans: int, family: String) -> void:
	describe(upgrade.display_name, upgrade.descripton, OFFER_PARTS.get(family, "core"))
	cost = price
	_stats = upgrade.descripton.split(",", false)
	left.add_theme_font_size_override("font_size", 23)
	left.text = "Buy   %s NB" % digits(price)
	left.disabled = price > balance
	left.tooltip_text = "%s NB short" % digits(price - balance) if left.disabled else "Buy " + upgrade.display_name
	right.text = "⊘"
	right.add_theme_font_size_override("font_size", 32)
	right.disabled = bans <= 0
	right.tooltip_text = "Blacklist %s for this run, all tiers (%d left)" % [family.capitalize(), bans]

static func draw_meter(canvas: VectorCanvas, rect: Rect2, color: Color, installed: int, target: int, count: int) -> void:
	var pitch: float = rect.size.x / maxi(count, 1)
	var h: float = rect.size.y
	for i: int in range(count):
		var x: float = rect.position.x + i * pitch
		var y: float = rect.position.y
		var w: float = pitch - 5
		var added: bool = i >= installed and i < target
		var refund: bool = i >= target and i < installed
		var tint: Color = AMBER if added else (FoundrySurface.OK if refund else color)
		canvas.slash(x, y, w, h, 4, Color("#253b50"))
		if i >= maxi(installed, target):
			continue
		canvas.slash(x, y, w, h, 4, tint.darkened(0.18))
		canvas.slash(x + 1, y, w, h * 0.65, 3, tint)
		canvas.slash(x + 3, y, w, h * 0.24, 1, tint.lightened(0.55))
		if added or refund:
			var offset: float = 3
			while offset < w - 3:
				canvas.draw_line(Vector2(x + offset, y + h), Vector2(x + offset + 4, y), Color(INK, 0.44), 4)
				offset += 9
		if refund:
			canvas.draw_line(Vector2(x + 1, y + h * 0.5), Vector2(x + w, y + h * 0.5), INK, 3)

func add_details(panel: Panel) -> void:
	var studio: VectorCanvas = VectorCanvas.new()
	panel.add_child(studio)
	studio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	studio.draw.connect(_draw_details.bind(studio))
	FoundrySurface.picture(panel, Rect2(141, 89, 496, 200), part)
	FoundrySurface.paragraph(panel, Rect2(36, 323, panel.size.x - 72, 102), description, 23)

## The review owns the readout because its source card may be on a hidden tab.
func add_review_bonus(panel: Panel, area: Rect2) -> void:
	if bonus_to.is_empty():
		return
	var readout: VectorCanvas = VectorCanvas.new()
	panel.add_child(readout)
	FoundrySurface.position_control(readout, area)
	readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	readout.accessibility_name = "%s: installed %s, staged %s" % [_effect_label, bonus_from, bonus_to]
	FoundrySurface.label(readout, Rect2(0, 0, area.size.x, 33), _effect_label, 21, SOFT, Face.BODY, HORIZONTAL_ALIGNMENT_RIGHT)
	readout.draw.connect(_draw_bonus.bind(readout, area.size.x, 52.0))

func _draw_details(studio: VectorCanvas) -> void:
	var mid: float = 389
	studio.glow(Vector2(mid, 202), Vector2(645, 272), Color(accent, 0.22))
	_platform(studio, Vector2(mid, 288), 435)
	if not _station:
		_draw_bonus(studio, 742, 450)
		draw_meter(studio, Rect2(36, 485, 706, 15), accent, owned, pending, maximum)

func _platform(canvas: VectorCanvas, center: Vector2, span: float) -> void:
	canvas.draw_set_transform(center, 0, Vector2(1, 0.18))
	for radius: float in [0.30, 0.35, 0.38]:
		canvas.draw_arc(Vector2.ZERO, span * radius, 0.0, TAU, 64, Color(accent, 0.42 if radius == 0.35 else 0.22), 2, true)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if part.is_empty():
		return
	var active: bool = inspect.has_focus() or left.has_focus() or right.has_focus()
	var frame: PackedVector2Array = [Vector2.ZERO, Vector2(size.x - 26, 0), Vector2(size.x, 26), size, Vector2(0, size.y), Vector2.ZERO]
	var top: Color = FoundrySurface.PANEL.lerp(accent, 0.12)
	draw_polygon(frame, PackedColorArray([top, top, top, INK, INK, top]))
	draw_polyline(frame, AMBER if active else FoundrySurface.EDGE, 2.0, true)
	draw_rect(Rect2(0, 0, size.x * (0.55 if active else 0.26), 5), AMBER if active else accent)
	if not _station:
		var glyph: StringName = &"locator"
		match part:
			"field": glyph = &"shield"
			"plate": glyph = &"hull"
			"gun": glyph = &"laser"
			"drone": glyph = &"drone"
			"jet": glyph = &"pulse"
		symbol(glyph, 33, 31, 22, accent)
		if tier.text.length() < 14:
			for i: int in range(5):
				slash(size.x - 73 + 7 * i, 24, 3, 14, 6, Color(accent, 0.55))
	var center: Vector2 = inspect.position + inspect.size * 0.5
	glow(center, inspect.size, Color(accent, 0.21))
	var floor_y: float = inspect.get_rect().end.y - (13 if _station else 30)
	_platform(self, Vector2(center.x, floor_y), minf(size.x, 525))
	var lens: Vector2 = Vector2(size.x - 32, floor_y - 7)
	draw_arc(lens, 7, 0, TAU, 24, SOFT, 2, true)
	draw_line(lens + Vector2(5, 5), lens + Vector2(12, 12), SOFT, 2, true)
	symbol(&"plus", lens.x, lens.y, 9, SOFT)
	if _station:
		_draw_stats()
	else:
		var end: float = _draw_bonus(self, size.x - 22, size.y - 159)
		caption(_effect_label, 22, size.y - 159, 22, SOFT, Face.BODY, HORIZONTAL_ALIGNMENT_LEFT, end - 22)
		draw_line(Vector2(22, size.y - 135), Vector2(size.x - 22, size.y - 135), Color(FoundrySurface.EDGE, 0.7))
		draw_meter(self, Rect2(22, size.y - 119, size.x - 44, 14), accent, owned, pending, maximum)

## Work inward from the right edge so changing digit counts never move the label.
func _draw_bonus(canvas: VectorCanvas, x: float, y: float) -> float:
	if bonus_to.is_empty():
		return x
	var tint: Color = tier.get_theme_color("font_color")
	if first_tier_hint:
		x = _draw_piece(canvas, x, y, "at tier 1", 19, SOFT)
	x = _draw_piece(canvas, x, y, bonus_to, 28, tint, Face.BOLD)
	if not bonus_from.is_empty():
		x = _draw_piece(canvas, x, y, "→", 23, tint)
		x = _draw_piece(canvas, x, y, bonus_from, 22, SOFT)
	return x

static func _draw_piece(canvas: VectorCanvas, x: float, y: float, text: String, px: int, tint: Color, style: Face = Face.BODY) -> float:
	var width: float = face(style).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	canvas.caption(text, x - width, y, px, tint, style)
	return x - width - 8

func _draw_stats() -> void:
	var spacing: float = 98.0 / maxi(1, _stats.size())
	for i: int in range(_stats.size()):
		var stat: String = _stats[i].strip_edges()
		var value: String = stat.get_slice(" ", 0)
		var y: float = size.y - 187 + (i + 0.5) * spacing
		if not value.trim_suffix("%").trim_suffix("m").is_valid_float():
			caption(stat, 22, y, 22, SOFT, Face.BODY, HORIZONTAL_ALIGNMENT_LEFT, size.x - 44)
			continue
		var text: String = stat.trim_prefix(value).strip_edges()
		value = value.replace("+.", "+0.").replace("-.", "-0.")
		# Convert authored multipliers such as 130% pickup range to +30%.
		if value.ends_with("%") and not value.begins_with("+") and not value.begins_with("-") and value.trim_suffix("%").is_valid_int():
			value = "%+d%%" % (value.to_int() - 100)
		caption(text, 22, y, 22, SOFT, Face.BODY, HORIZONTAL_ALIGNMENT_LEFT, size.x - 148)
		caption(value, size.x - 22, y, 22, accent, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT, 94)
