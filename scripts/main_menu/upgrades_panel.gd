# upgrades_panel.gd (Godot 4.7.2)
# Full-screen overlay panel for browsing and purchasing meta upgrades.
# Uses a staged pending-changes flow: players stage changes with [+]/[-] buttons,
# then confirm via Apply or discard via Reset/Close.
extends CanvasLayer
class_name UpgradesPanel

signal closed

@export_group("Upgrades")
## Shared catalog used by both the main menu and runtime meta upgrade wiring.
@export var meta_upgrade_catalog: MetaUpgradeCatalog = preload("res://content/data/meta_upgrades/meta_upgrade_catalog.tres")
## List of meta upgrades to display in the panel.
## Used as a fallback when no catalog is assigned.
@export var meta_upgrades: Array[MetaUpgradeDef] = []

@export_group("Display")
## Font used for all panel UI text.
@export var menu_font: FontFile = preload("res://assets/fonts/Oxanium/Oxanium-Regular.ttf")
## Font used for upgrade description sub-text.
@export var desc_font: FontFile = preload("res://assets/fonts/Chakra_Petch/ChakraPetch-Light.ttf")

@onready var btn_close: Button = $Close

# Category, module and short effect for the authored catalog. The definition is
# still the source of the numeric bonus, full description, prices and caps.
const GROUPS: Array[Dictionary] = [
	{"composite_hull_materials": ["plate", "Max hull"], "energy_field_calibration": ["field", "Max shield"],
	 "redundant_shield_capacitors": ["battery", "Shield regen"], "ablative_response_network": ["core", "Damage taken"]},
	{"fire_group_capacity": ["core", "Fire groups"], "combat_ai_optimization": ["gun", "Weapon damage"],
	 "deep_space_sensor_array": ["field", "Effective range"], "quantum_targeting_computer": ["battery", "Critical chance"]},
	{"flux_infused_fuel_chemistry": ["jet", "Top speed"], "neuroadaptive_stabilizers": ["core", "G tolerance"],
	 "asynchronous_docking_coprocessor": ["magnet", "Docking time"], "maintenance_swarm_calibration": ["drone", "Hull repaired"]},
	{"drone_command_link": ["core", "Bay grouping"], "auxiliary_bay_compartment": ["drone", "Starting drones"]},
	{"galactic_trade_certificates": ["plate", "Station prices"], "flux_condenser": ["core", "Anchor yield"],
	 "xray_amplifier": ["field", "Nanobot drops"], "trawl_field_projector": ["magnet", "Pickup radius"]},
	{"refresh_stock": ["field", "Refreshes per run"], "blacklist": ["core", "Blacklists per run"]}
]
const TAB_ICONS: Array[StringName] = [&"shield", &"target", &"pulse", &"drone", &"nb", &"locator"]
const PAGE_SIZE: int = FoundrySurface.PAGE_SIZE
var _surface: FoundrySurface
var _tabs: Array[Button] = []
var _tab_icons: VectorCanvas = VectorCanvas.new()
var _rows: Array[Dictionary] = []
var _tab: int = 0
var _page: int = 0
var _previous: Button
var _next: Button
var _pending_cost_label: Label
var _summary: Label
var _after: Label
var _apply_btn: Button
var _reset_btn: Button
var _review: Button
var _row_data: Array[Dictionary] = []
var _logistics_row_data: Array[Dictionary] = []
var _pending_levels: Dictionary = {}
var _pending_logistics_levels: Dictionary = {}

func _ready() -> void:
	layer = 4
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_surface = FoundrySurface.build(self, btn_close, menu_font, false)
	_surface.needs_focus.connect(_focus_available_action)
	btn_close.pressed.connect(_request_close)
	var body: Control = _surface.content
	for index: int in range(GROUPS.size()):
		var tab: Button = FoundrySurface.button(body, Rect2(56 + index * 248, 149, 248, 69), "", _select_tab.bind(index))
		FoundrySurface.dress(tab, 22, false, true)
		tab.tooltip_text = FoundrySurface.TABS[index]
		var text: Label = FoundrySurface.label(tab, Rect2(67, 2, 176, 65), tab.tooltip_text, 23, VectorCanvas.SOFT, VectorCanvas.Face.BOLD)
		tab.draw.connect(_draw_tab.bind(tab, text, index))
		_tabs.append(tab)
	body.add_child(_tab_icons)
	_tab_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_icons.draw.connect(_draw_tab_icons)
	_previous = FoundrySurface.button(body, Rect2(3, 429, 47, 77), "‹", _move_page.bind(-1))
	_next = FoundrySurface.button(body, Rect2(1550, 429, 47, 77), "›", _move_page.bind(1))
	_summary = FoundrySurface.label(body, Rect2(57, 810, 280, 32), "", 19, VectorCanvas.SOFT, VectorCanvas.Face.SPACED)
	_pending_cost_label = FoundrySurface.label(body, Rect2(57, 841, 283, 49), "", 27, VectorCanvas.AMBER, VectorCanvas.Face.BOLD)
	_review = FoundrySurface.button(body, Rect2(340, 820, 155, 57), "Review  ›", _review_pending)
	_after = FoundrySurface.label(body, Rect2(528, 819, 514, 60), "", 22, VectorCanvas.SOFT)
	_reset_btn = FoundrySurface.button(body, Rect2(1080, 817, 170, 63), "Reset", _on_reset_pressed)
	_apply_btn = FoundrySurface.button(body, Rect2(1270, 817, 274, 63), "Apply changes", _on_apply_pressed, true)
	for upgrade: MetaUpgradeDef in _get_meta_upgrades():
		if upgrade == null:
			continue
		var category: int = 2
		for index: int in range(GROUPS.size() - 1):
			if GROUPS[index].has(upgrade.id):
				category = index
				break
		var row: Dictionary = _make_card(upgrade.id, upgrade.display_name, upgrade.description, category,
			_on_plus_pressed.bind(upgrade.id), _on_minus_pressed.bind(upgrade.id))
		row["upgrade"] = upgrade
		_row_data.append(row)
	for definition: LogisticsDef in GameFlow.get_all_logistics():
		var row: Dictionary = _make_card(definition.id, definition.display_name, definition.description, 5,
			_on_logistics_plus_pressed.bind(definition.id), _on_logistics_minus_pressed.bind(definition.id))
		row["logistics"] = definition
		_logistics_row_data.append(row)
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.order) < int(b.order))
	for index: int in range(_tabs.size()):
		_tabs[index].disabled = not _rows.any(func(row: Dictionary) -> bool: return row.category == index)

func _make_card(id: String, title: String, details: String, category: int, plus: Callable, minus: Callable) -> Dictionary:
	var card: FoundryCard = FoundryCard.new()
	_surface.content.add_child(card)
	var data: Array = GROUPS[category].get(id, ["core", "Inspect details"])
	var order: int = GROUPS[category].keys().find(id)
	var row: Dictionary = {"id": id, "card": card, "category": category, "order": category * 100 + (99 if order < 0 else order)}
	card.setup(false, Rect2(0, 0, 357, 514), _inspect.bind(card), minus, plus)
	card.describe(title, details, data[0], data[1])
	row["tier_label"] = card.tier
	row["plus_btn"] = card.right
	row["minus_btn"] = card.left
	_rows.append(row)
	return row

func _draw_tab(tab: Button, text: Label, index: int) -> void:
	var chosen: bool = index == _tab
	var tint: Color = VectorCanvas.CYAN if chosen else VectorCanvas.SOFT
	if text.get_theme_color("font_color") != tint:
		text.add_theme_color_override("font_color", tint)
	if chosen:
		tab.draw_rect(Rect2(0, 0, 248, 69), Color(tint, 0.12))
		tab.draw_rect(Rect2(0, 66, 248, 3), tint)
	if tab.get_meta("pending", false):
		var dot: Vector2 = Vector2(225, 14)
		tab.draw_colored_polygon([dot + Vector2.UP * 6, dot + Vector2.RIGHT * 6, dot + Vector2.DOWN * 6, dot + Vector2.LEFT * 6], VectorCanvas.AMBER)

func _draw_tab_icons() -> void:
	for index: int in range(_tabs.size()):
		var tint: Color = VectorCanvas.CYAN if index == _tab else VectorCanvas.SOFT
		_tab_icons.symbol(TAB_ICONS[index], 56 + index * 248 + 42, 183, 27, tint)

func show_panel() -> void:
	FoundryParts.prepare(self)
	_surface.dismiss(false)
	_load_pending_levels()
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_select_tab(int(_rows[0].category) if not _rows.is_empty() else 0)
	_focus_available_action()

func _select_tab(index: int) -> void:
	_tab = index
	_tab_icons.queue_redraw()
	_page = 0
	_refresh_display()

func _move_page(direction: int) -> void:
	_page += direction
	_refresh_display()
	_focus_available_action()

func _load_pending_levels() -> void:
	_pending_levels = GameFlow.get_current_meta_upgrade_levels()
	_pending_logistics_levels = GameFlow.get_current_logistics_levels()

func _refresh_display() -> void:
	var current: Dictionary = GameFlow.get_current_meta_upgrade_levels()
	var logistics: Dictionary = GameFlow.get_current_logistics_levels()
	var amount: int = _calculate_pending_cost(current, logistics)
	var remaining: int = GameFlow.flux_anchors - amount
	_surface.header("HANGAR  /  PERMANENT", "Upgrades & Logistics", GameFlow.flux_anchors)
	var entries: Array[FoundryCard] = []
	var changes: int = 0
	for tab: Button in _tabs:
		tab.set_meta("pending", false)
		tab.queue_redraw()
	for row: Dictionary in _rows:
		var card: FoundryCard = row.card
		var id: String = row.id
		if row.has("upgrade"):
			var upgrade: MetaUpgradeDef = row.upgrade
			var tier: int = int(_pending_levels.get(id, 0))
			card.set_tiers(int(current.get(id, 0)), tier, upgrade.max_tiers, upgrade.get_tier_cost(tier + 1), remaining, upgrade)
		else:
			var definition: LogisticsDef = row.logistics
			var tier: int = int(_pending_logistics_levels.get(id, 0))
			card.set_tiers(int(logistics.get(id, 0)), tier, definition.max_tiers, definition.get_tier_cost(tier + 1), remaining)
		if card.pending != card.owned:
			changes += absi(card.pending - card.owned)
			_tabs[row.category].set_meta("pending", true)
		if row.category == _tab:
			entries.append(card)
		else:
			card.hide()
	_apply_btn.disabled = changes == 0 or remaining < 0
	_reset_btn.disabled = changes == 0
	_review.visible = changes != 0
	_summary.text = "PERMANENT" if changes == 0 else "%d PENDING %s" % [changes, "TIER" if changes == 1 else "TIERS"]
	_pending_cost_label.text = "No changes" if changes == 0 else _price_text(amount)
	_pending_cost_label.add_theme_color_override("font_color", VectorCanvas.SOFT if changes == 0 else (FoundrySurface.OK if amount < 0 else VectorCanvas.AMBER))
	_after.text = "%s FA after applying" % VectorCanvas.digits(remaining) if changes else ""
	_arrange(entries)

func _price_text(amount: int) -> String:
	return "%s FA%s" % [VectorCanvas.digits(absi(amount)), " refund" if amount < 0 else ""]

func _arrange(entries: Array[FoundryCard]) -> void:
	FoundrySurface.layout_cards(entries, _page, 246, 518, 500)
	var controls: Array[Button] = _tabs.duplicate()
	_previous.visible = _page > 0
	_next.visible = entries.size() > (_page + 1) * PAGE_SIZE
	controls.append(_previous)
	for card: FoundryCard in entries:
		if card.visible:
			controls.append_array([card.inspect, card.left, card.right])
	controls.append_array([_next, _review, _reset_btn, _apply_btn, btn_close])
	FoundrySurface.cycle(controls)
	if visible and _surface.dialog == null:
		var focused: Button = get_viewport().gui_get_focus_owner() as Button
		if focused == null or focused.disabled or not focused.is_visible_in_tree():
			_focus_available_action()

func _inspect(card: FoundryCard, step: int = 0) -> void:
	var panel: Panel = _surface.popup(card.title.text, Vector2(780, 672), card.accent)
	card.add_details(panel)
	var tier: String = "%s %d/%d installed" % [card.unit.capitalize(), card.owned, card.maximum]
	if card.pending != card.owned:
		tier += "  →  %d/%d pending" % [card.pending, card.maximum]
	FoundrySurface.label(panel, Rect2(36, 432, 448, 36), tier, 22, card.accent, VectorCanvas.Face.BOLD)
	for row: Dictionary in _rows:
		if row.card == card:
			FoundrySurface.label(panel, Rect2(36, 513, 450, 38), "Queued for this upgrade", 22, VectorCanvas.SOFT)
			var tint: Color = FoundrySurface.OK if row.amount < 0 else VectorCanvas.WHITE
			FoundrySurface.label(panel, Rect2(484, 513, 260, 38), _price_text(row.amount), 22, tint, VectorCanvas.Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
			break
	var back: Button = FoundrySurface.button(panel, Rect2(36, 571, 180, 62), "Back", _surface.dismiss)
	var minus: Button = FoundrySurface.button(panel, Rect2(244, 571, 78, 62), "−", _step.bind(card, false))
	minus.disabled = card.left.disabled
	var plus: Button = FoundrySurface.button(panel, Rect2(338, 571, 406, 62), card.right.text, _step.bind(card, true), true)
	plus.disabled = card.right.disabled
	FoundrySurface.cycle([back, minus, plus])
	if step > 0 and not plus.disabled:
		plus.grab_focus()
	elif step < 0 and not minus.disabled:
		minus.grab_focus()
	else:
		back.grab_focus()

func _step(card: FoundryCard, add: bool) -> void:
	var action: Button = card.right if add else card.left
	if not action.disabled:
		action.pressed.emit()
		_inspect(card, 1 if add else -1)

func _review_pending(page: int = 0) -> void:
	var changed: Array[Dictionary] = []
	for row: Dictionary in _rows:
		var card: FoundryCard = row.card
		if card.owned != card.pending:
			changed.append(row)
	if changed.is_empty():
		_surface.dismiss()
		_focus_available_action()
		return
	var pages: int = ceili(float(changed.size()) / PAGE_SIZE)
	page = clampi(page, 0, pages - 1)
	var bottom: int = 104 + 94 * mini(changed.size(), PAGE_SIZE)
	var panel: Panel = _surface.popup("Pending upgrades", Vector2(1120, bottom + 174))
	var edge: float = panel.size.x - 36
	var controls: Array[Button] = []
	if pages > 1:
		var prev: Button = FoundrySurface.button(panel, Rect2(edge - 202, 23, 52, 52), "‹", _review_pending.bind(page - 1))
		prev.disabled = page == 0
		FoundrySurface.label(panel, Rect2(edge - 145, 23, 88, 52), "%d / %d" % [page + 1, pages], 21, VectorCanvas.SOFT, VectorCanvas.Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER)
		var next: Button = FoundrySurface.button(panel, Rect2(edge - 52, 23, 52, 52), "›", _review_pending.bind(page + 1))
		next.disabled = page + 1 >= pages
		controls.append_array([prev, next])
	for i: int in range(page * PAGE_SIZE, mini((page + 1) * PAGE_SIZE, changed.size())):
		var row: Dictionary = changed[i]
		var card: FoundryCard = row.card
		var y: int = 98 + (i % PAGE_SIZE) * 94
		var summary: String = "%s   /   %s %d → %d" % [FoundrySurface.TABS[row.category].to_upper(), card.unit, card.owned, card.pending]
		var rule: ColorRect = ColorRect.new()
		panel.add_child(rule)
		rule.color = FoundrySurface.EDGE
		FoundrySurface.position_control(rule, Rect2(36, y + 81, edge - 36, 1))
		FoundrySurface.label(panel, Rect2(36, y, 472, 33), summary, 19, card.accent, VectorCanvas.Face.SPACED)
		FoundrySurface.label(panel, Rect2(36, y + 29, 472, 46), card.title.text, 24, VectorCanvas.WHITE, VectorCanvas.Face.BOLD)
		card.add_review_bonus(panel, Rect2(524, y, 260, 74))
		var refund: bool = row.amount < 0
		var price: String = VectorCanvas.digits(absi(row.amount)) + " FA"
		FoundrySurface.label(panel, Rect2(808, y, 186, 33), "Refund" if refund else "Cost", 21, VectorCanvas.SOFT, VectorCanvas.Face.BODY, HORIZONTAL_ALIGNMENT_RIGHT)
		FoundrySurface.label(panel, Rect2(808, y + 29, 186, 46), price, 24, FoundrySurface.OK if refund else VectorCanvas.WHITE, VectorCanvas.Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		var remove: Button = FoundrySurface.button(panel, Rect2(edge - 58, y + 6, 58, 58), "×", _remove_change.bind(row, page))
		remove.tooltip_text = "Remove pending changes to " + card.title.text
		controls.append(remove)
	FoundrySurface.label(panel, Rect2(36, bottom, edge - 36, 48), _after.text, 24)
	var back: Button = FoundrySurface.button(panel, Rect2(36, bottom + 74, 440, 64), "Back", _surface.dismiss)
	var apply: Button = FoundrySurface.button(panel, Rect2(496, bottom + 74, edge - 496, 64), "Apply  ·  " + _pending_cost_label.text, _on_apply_pressed, true)
	apply.disabled = _apply_btn.disabled
	controls.append_array([back, apply])
	FoundrySurface.cycle(controls)
	back.grab_focus()

func _remove_change(row: Dictionary, page: int) -> void:
	var levels: Dictionary = _pending_levels if row.has("upgrade") else _pending_logistics_levels
	var current: Dictionary = GameFlow.get_current_meta_upgrade_levels() if row.has("upgrade") else GameFlow.get_current_logistics_levels()
	levels[row.id] = int(current.get(row.id, 0))
	_refresh_display()
	_review_pending(page)

func _request_close() -> void:
	if not _reset_btn.disabled:
		_surface.confirm("Discard pending tiers?", "Your installed tiers and Flux Anchor balance will stay unchanged.", "Discard", _on_close_pressed)
	else:
		_on_close_pressed()

func _input(event: InputEvent) -> void:
	if not visible or not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		return
	get_viewport().set_input_as_handled()
	if _surface.dialog != null:
		_surface.dismiss()
	else:
		_request_close()

func _focus_available_action() -> void:
	if not visible or _surface.dialog != null:
		return
	for row: Dictionary in _rows:
		var card: FoundryCard = row.card
		if card.visible:
			if not card.right.disabled:
				card.right.grab_focus()
			else:
				card.inspect.grab_focus()
			return
	btn_close.grab_focus()

func _calculate_pending_cost(current: Dictionary, logistics: Dictionary) -> int:
	var total: int = 0
	for row: Dictionary in _rows:
		var id: String = row.id
		if row.has("upgrade"):
			var upgrade: MetaUpgradeDef = row.upgrade
			row["amount"] = upgrade.get_total_cost_for_levels(int(current.get(id, 0)), int(_pending_levels.get(id, 0)))
		else:
			var definition: LogisticsDef = row.logistics
			row["amount"] = definition.get_total_cost_for_levels(int(logistics.get(id, 0)), int(_pending_logistics_levels.get(id, 0)))
		total += row.amount
	return total

func _on_plus_pressed(upgrade_id: String) -> void:
	var upgrade: MetaUpgradeDef = _find_upgrade_by_id(upgrade_id)
	if upgrade == null:
		return
	var current_pending: int = int(_pending_levels.get(upgrade_id, 0))
	if current_pending < upgrade.max_tiers:
		_pending_levels[upgrade_id] = current_pending + 1
		_refresh_display()


func _on_minus_pressed(upgrade_id: String) -> void:
	var current_pending: int = int(_pending_levels.get(upgrade_id, 0))
	if current_pending > 0:
		_pending_levels[upgrade_id] = current_pending - 1
		_refresh_display()


func _on_apply_pressed() -> void:
	if GameFlow.apply_meta_purchases(_pending_levels, _pending_logistics_levels):
		_surface.dismiss()
		_load_pending_levels()
		_refresh_display()


func _on_reset_pressed() -> void:
	_load_pending_levels()
	_refresh_display()

func _on_logistics_plus_pressed(logistics_id: String) -> void:
	for definition: LogisticsDef in GameFlow.get_all_logistics():
		if definition.id != logistics_id:
			continue
		var pending: int = int(_pending_logistics_levels.get(logistics_id, 0))
		if pending < definition.max_tiers:
			_pending_logistics_levels[logistics_id] = pending + 1
			_refresh_display()
		return

func _on_logistics_minus_pressed(logistics_id: String) -> void:
	var pending: int = int(_pending_logistics_levels.get(logistics_id, 0))
	if pending > 0:
		_pending_logistics_levels[logistics_id] = pending - 1
		_refresh_display()

func _on_close_pressed() -> void:
	_on_reset_pressed()
	visible = false
	closed.emit()


func _find_upgrade_by_id(upgrade_id: String) -> MetaUpgradeDef:
	for upgrade in _get_meta_upgrades():
		if upgrade != null and upgrade.id == upgrade_id:
			return upgrade
	return null


func _get_meta_upgrades() -> Array[MetaUpgradeDef]:
	if meta_upgrade_catalog != null:
		var catalog_upgrades: Array[MetaUpgradeDef] = meta_upgrade_catalog.get_upgrades()
		if not catalog_upgrades.is_empty():
			return catalog_upgrades
	return meta_upgrades
