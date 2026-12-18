# scripts/hud/upgrade_menu.gd (Godot 4.7.2)
# Shared POI purchase UI; offer generation and exclusions live in UpgradeOfferService.
extends CanvasLayer
class_name UpgradeMenu

signal upgrade_selected(upgrade: Upgrade)
signal weapon_selected(weapon: WeaponDef)
signal menu_closed

@export_group("Upgrade Pool")
## Upgrade catalog supplied to the shared offer service.
@export var available_upgrades: Array[Upgrade] = []
## Separate weapon offers, unaffected by upgrade Logistics actions.
@export var available_weapons: Array[WeaponDef] = []
## Existing purchase-memory weighting configuration.
@export var offer_memory_def: UpgradeOfferMemoryDef

@export_group("Display")
## Fallback number of choices when a POI does not specify its own.
@export var num_upgrade_choices: int = 3
## Shared modal font.
@export var menu_font: FontFile = preload("res://assets/fonts/Oxanium/Oxanium-Regular.ttf")

@onready var btn_close: Button = $Close
const FULL_WEAPON_MOUNTS_TEXT: String = "All weapon mounts occupied"

var _surface: FoundrySurface
var _buttons: Array[Button] = []
var _upgrade_buttons: Array[Button] = []
var _blacklist_buttons: Array[Button] = []
var _cards: Array[FoundryCard] = []
var _refresh_stock_button: Button
var _weapon_button: Button
var _weapon_separator: HSeparator
var _weapon_section: Panel
var _weapon_title: Label
var _weapon_art: TextureRect
var _shortfall: Label
var _rail: VectorCanvas
var _mount_label: Label
var _free_label: Label
var _ban_label: Label
var _leave: Button
var _empty_upgrades_label: Label
var _page: int = 0
var _previous: Button
var _next: Button
var _current_poi: PoiInstance = null
var _offer_service: UpgradeOfferService = UpgradeOfferService.new()

# Presentation snapshots; each POI owns its cached offers and base prices.
var _upgrade_choices: Array[Upgrade] = []
var _upgrade_offer_costs: Array[int] = []
var _weapon_choice: WeaponDef = null
var _last_offer_debug: Dictionary = {}
var _current_nanobots: int = 0
var _was_mouse_mode: int = Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	RunState.nanobots_updated.connect(_on_nanobots_updated)
	RunState.logistics_changed.connect(_on_logistics_changed)
	layer = 3
	visible = false
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_build_ui()

func _build_ui() -> void:
	_surface = FoundrySurface.build(self, btn_close, menu_font, true)
	_surface.needs_focus.connect(_focus_default_control)
	btn_close.pressed.connect(_close_without_purchase)
	var body: Control = _surface.content
	_free_label = FoundrySurface.label(body, Rect2(830, 146, 714, 44), "", 20, VectorCanvas.SOFT, VectorCanvas.Face.SPACED, HORIZONTAL_ALIGNMENT_RIGHT)
	_empty_upgrades_label = FoundrySurface.label(body, Rect2(150, 357, 1300, 88), "No eligible upgrades remaining.", 32, VectorCanvas.SOFT, VectorCanvas.Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_previous = FoundrySurface.button(body, Rect2(3, 401, 47, 77), "‹", _change_page.bind(-1))
	_next = FoundrySurface.button(body, Rect2(1550, 401, 47, 77), "›", _change_page.bind(1))
	_refresh_stock_button = FoundrySurface.button(body, Rect2(56, 816, 287, 64), "", _request_refresh)
	_refresh_stock_button.name = "RefreshStock"
	_ban_label = FoundrySurface.label(body, Rect2(380, 817, 615, 62), "", 23, VectorCanvas.SOFT)
	_leave = FoundrySurface.button(body, Rect2(1280, 816, 264, 64), "Leave station", _close_without_purchase)
	_weapon_section = Panel.new()
	body.add_child(_weapon_section)
	FoundrySurface.position_control(_weapon_section, Rect2(56, 661, 1488, 108))
	var background: StyleBoxFlat = FoundrySurface.box(Color("#102132ef"), VectorCanvas.AMBER, 0)
	background.border_width_left = 5
	_weapon_section.add_theme_stylebox_override("panel", background)
	_weapon_separator = HSeparator.new()
	_weapon_section.add_child(_weapon_separator)
	FoundrySurface.position_control(_weapon_separator, Rect2(6, 0, 1482, 2))
	_weapon_art = FoundrySurface.picture(_weapon_section, Rect2(32, 12, 152, 84), "gun")
	FoundrySurface.label(_weapon_section, Rect2(210, 16, 350, 34), "WEAPON", 19, VectorCanvas.AMBER, VectorCanvas.Face.SPACED)
	_weapon_title = FoundrySurface.label(_weapon_section, Rect2(210, 46, 420, 48), "", 28, VectorCanvas.WHITE, VectorCanvas.Face.BOLD)
	_mount_label = FoundrySurface.label(_weapon_section, Rect2(808, 22, 105, 64), "", 21, VectorCanvas.SOFT, VectorCanvas.Face.BOLD)
	_shortfall = FoundrySurface.label(_weapon_section, Rect2(894, 21, 300, 66), "", 20, Color("#ffaba1"), VectorCanvas.Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_weapon_button = FoundrySurface.button(_weapon_section, Rect2(1220, 23, 239, 62), "", _request_weapon)
	_weapon_button.name = "WeaponOffer"
	_rail = VectorCanvas.new()
	_weapon_section.add_child(_rail)
	_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail.draw.connect(_draw_mounts)
	_buttons.append(_weapon_button)

func _draw_mounts() -> void:
	if not _weapon_section.visible:
		return
	var player: Ship = _get_player_ship()
	if player != null and player.hardpoint_manager != null:
		var manager: TurretHardpointManager = player.hardpoint_manager
		var occupied: int = manager.get_weapon_count()
		FoundryCard.draw_meter(_rail, Rect2(623, 47, 163, 14), VectorCanvas.AMBER, occupied, occupied, manager.max_assemblies)

func _ensure_upgrade_rows(count: int) -> void:
	while _cards.size() > count:
		var removed: FoundryCard = _cards.pop_back()
		removed.hide()
		removed.queue_free()
		_upgrade_buttons.pop_back()
		_blacklist_buttons.pop_back()
	while _cards.size() < count:
		var index: int = _cards.size()
		var card: FoundryCard = FoundryCard.new()
		_surface.content.add_child(card)
		card.setup(true, Rect2(0, 0, 482, 420), _inspect.bind(index), _request_upgrade.bind(index), _request_blacklist.bind(index))
		card.left.name = "Upgrade%d" % index
		card.right.name = "Blacklist%d" % index
		_cards.append(card)
		_upgrade_buttons.append(card.left)
		_blacklist_buttons.append(card.right)
	_buttons = _upgrade_buttons.duplicate()
	_buttons.append(_weapon_button)

func _change_page(delta: int) -> void:
	_page += delta
	_update_buttons()
	_focus_default_control()

func _layout_cards() -> void:
	var page_size: int = FoundrySurface.PAGE_SIZE
	_page = clampi(_page, 0, maxi(0, ceili(float(_cards.size()) / page_size) - 1))
	_previous.visible = _page > 0
	_next.visible = (_page + 1) * page_size < _cards.size()
	FoundrySurface.layout_cards(_cards, _page, 219, 418 if _weapon_choice != null else 542, 540)

func _configure_offer_service() -> void:
	_offer_service.configure(available_upgrades, available_weapons, offer_memory_def, num_upgrade_choices)

func show_for_poi(poi: PoiInstance) -> void:
	_surface.dismiss(false)
	_page = 0
	FoundryParts.prepare(self)
	_current_poi = poi
	_randomize_choices(poi)
	visible = true
	get_tree().paused = true
	_was_mouse_mode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_update_buttons()
	_focus_default_control()

## Legacy entry point now reads the stable POI offer, rather than rerolling on entry.
func _randomize_choices(poi: PoiInstance) -> void:
	_configure_offer_service()
	_read_offer(_offer_service.get_or_create_offer(poi))

func _read_offer(offer: Dictionary) -> void:
	_upgrade_choices.assign(offer.get("upgrades", []))
	_upgrade_offer_costs.assign(offer.get("costs", []))
	_weapon_choice = offer.get("weapon") as WeaponDef
	_last_offer_debug = (offer.get("debug", {}) as Dictionary).duplicate(true)

func _on_refresh_stock_pressed() -> void:
	if not visible or not is_instance_valid(_current_poi):
		return
	if _offer_service.refresh_stock(_current_poi):
		_read_offer(_offer_service.get_or_create_offer(_current_poi))
	_update_buttons()

func _on_blacklist_pressed(index: int) -> void:
	if not visible or not is_instance_valid(_current_poi) or index < 0 or index >= _upgrade_choices.size():
		return
	var upgrade: Upgrade = _upgrade_choices[index]
	if _offer_service.blacklist_upgrade(_current_poi, upgrade):
		_read_offer(_offer_service.get_or_create_offer(_current_poi))
	_update_buttons()

func _on_logistics_changed() -> void:
	if visible:
		_surface.dismiss()
		_read_offer(_offer_service.get_or_create_offer(_current_poi))
		_update_buttons()

func _get_offer_cost(index: int, upgrade: Upgrade) -> int:
	if index >= 0 and index < _upgrade_offer_costs.size():
		return _apply_poi_cost_multiplier(_upgrade_offer_costs[index])
	return _apply_poi_cost_multiplier(maxi(upgrade.cost, 1) if upgrade != null else 1)

func _get_weapon_offer_cost(weapon: WeaponDef) -> int:
	if weapon == null:
		return 1
	return _apply_poi_cost_multiplier(RunState.get_weapon_cost(weapon.cost))

func _apply_poi_cost_multiplier(base_cost: int) -> int:
	var player_ship: Ship = _get_player_ship()
	var multiplier: float = maxf(player_ship.get_effective_poi_cost_mult(), 0.0) if player_ship != null else 1.0
	return maxi(int(round(float(maxi(base_cost, 1)) * multiplier)), 1)

func _update_buttons() -> void:
	if _refresh_stock_button == null:
		return
	var refresh_remaining: int = RunState.get_refresh_stock_remaining()
	var blacklist_remaining: int = RunState.get_blacklist_remaining()
	var real_station: bool = is_instance_valid(_current_poi)
	var context: String = "UPGRADE STATION"
	if real_station:
		context = String(PoiDef.PoiType.keys()[_current_poi.poi_type]) + " STATION"
	_surface.header(context, _current_poi.get_display_name() if real_station else "Station upgrades", _current_nanobots)
	_refresh_stock_button.text = "Refresh Stock (%d)" % refresh_remaining
	_refresh_stock_button.disabled = refresh_remaining <= 0 or not real_station or not _offer_service.can_refresh_stock(_current_poi)
	_refresh_stock_button.tooltip_text = "Replace upgrades only. Shared across stations this run."
	if refresh_remaining == 0:
		_refresh_stock_button.tooltip_text = "No refreshes left. Buy per-run allowances in Logistics."
	elif _refresh_stock_button.disabled:
		_refresh_stock_button.tooltip_text = "No different eligible upgrades are available. No use will be spent."
	_ban_label.text = "Blacklist (%d)" % blacklist_remaining
	_ensure_upgrade_rows(_upgrade_choices.size())
	_layout_cards()
	for index: int in range(_cards.size()):
		var upgrade: Upgrade = _upgrade_choices[index]
		_cards[index].set_offer(upgrade, _get_offer_cost(index, upgrade), _current_nanobots, blacklist_remaining, _offer_service.get_upgrade_family(upgrade))
		_blacklist_buttons[index].disabled = not real_station or blacklist_remaining == 0
	_empty_upgrades_label.visible = _cards.is_empty()
	_weapon_section.visible = _weapon_choice != null
	_weapon_button.visible = _weapon_section.visible
	_free_label.text = ""
	_mount_label.text = ""
	_rail.queue_redraw()
	var player: Ship = _get_player_ship()
	if player != null and player.hardpoint_manager != null:
		var manager: TurretHardpointManager = player.hardpoint_manager
		var occupied: int = manager.get_weapon_count()
		var free_slots: int = manager.max_assemblies - occupied
		_mount_label.text = "%d/%d" % [occupied, manager.max_assemblies]
		var ship: ShipDef = player.ship_override if player.ship_override != null else GameFlow.get_selected_ship()
		var prefix: String = ship.get_display_name_or_default().to_upper() + "  ·  " if ship != null else ""
		_free_label.text = prefix + "%d MOUNT%s FREE" % [free_slots, "" if free_slots == 1 else "S"]
	if _weapon_choice != null:
		var price: int = _get_weapon_offer_cost(_weapon_choice)
		var free_mount: bool = _has_open_weapon_mount()
		_weapon_title.text = _weapon_choice.display_name
		_weapon_art.texture = FoundryParts.icon("drone" if _weapon_choice.weapon_id.contains("drone") else "gun")
		_weapon_button.text = ("Buy   " if price <= _current_nanobots and free_mount else "") + VectorCanvas.digits(price) + " NB"
		_weapon_button.disabled = not free_mount or price > _current_nanobots
		_shortfall.text = ""
		if not free_mount:
			_shortfall.text = FULL_WEAPON_MOUNTS_TEXT
		elif price > _current_nanobots:
			_shortfall.text = "%s NB short" % VectorCanvas.digits(price - _current_nanobots)
	_update_focus_navigation()
	if visible and _surface.dialog == null:
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused == null or not focused.is_visible_in_tree() or (focused is BaseButton and (focused as BaseButton).disabled):
			_focus_default_control()

func _update_focus_navigation() -> void:
	var controls: Array[Button] = [_previous]
	for card: FoundryCard in _cards:
		if not card.visible:
			continue
		controls.append_array([card.inspect, card.left, card.right])
		card.left.focus_neighbor_right = NodePath("") if card.right.disabled else card.left.get_path_to(card.right)
		card.right.focus_neighbor_left = card.right.get_path_to(card.inspect if card.left.disabled else card.left)
	controls.append_array([_next, _weapon_button, _refresh_stock_button, _leave, btn_close])
	FoundrySurface.cycle(controls)

func _inspect(index: int) -> void:
	var card: FoundryCard = _cards[index]
	var panel: Panel = _surface.popup(card.title.text, Vector2(778, 604), card.accent)
	card.add_details(panel)
	var delta: int = _current_nanobots - card.cost
	FoundrySurface.label(panel, Rect2(36, 424, 705, 52), ("After purchase: " if delta >= 0 else "Short by: ") + VectorCanvas.digits(absi(delta)) + " NB", 24, VectorCanvas.LIME if delta >= 0 else VectorCanvas.HOT)
	var back: Button = FoundrySurface.button(panel, Rect2(36, 507, 174, 61), "Back", _surface.dismiss)
	var ban: Button = FoundrySurface.button(panel, Rect2(230, 507, 196, 61), "Blacklist", _request_blacklist.bind(index))
	ban.disabled = card.right.disabled
	var buy: Button = FoundrySurface.button(panel, Rect2(446, 507, 296, 61), card.left.text, _request_upgrade.bind(index), true)
	buy.disabled = card.left.disabled
	FoundrySurface.cycle([back, ban, buy])
	back.grab_focus()

func _request_upgrade(index: int) -> void:
	if index >= _upgrade_choices.size() or _upgrade_buttons[index].disabled:
		return
	var upgrade: Upgrade = _upgrade_choices[index]
	_confirm_purchase(upgrade.display_name, _get_offer_cost(index, upgrade), _on_button_pressed.bind(index))

func _request_weapon() -> void:
	if _weapon_choice != null and not _weapon_button.disabled:
		_confirm_purchase(_weapon_choice.display_name, _get_weapon_offer_cost(_weapon_choice), _on_weapon_pressed)

func _confirm_purchase(title: String, price: int, action: Callable) -> void:
	_surface.confirm("Install %s?" % title, "Spend %s NB and leave this station with %s NB." % [
		VectorCanvas.digits(price), VectorCanvas.digits(_current_nanobots - price)], "Install", action)

func _request_refresh() -> void:
	if not _refresh_stock_button.disabled:
		_surface.confirm("Refresh stock?", "Replace all upgrade offers. The weapon stays the same. This spends one refresh for this run.", "Refresh stock", _on_refresh_stock_pressed)

func _request_blacklist(index: int) -> void:
	if index >= _upgrade_choices.size() or _blacklist_buttons[index].disabled:
		return
	var family: String = _offer_service.get_upgrade_family(_upgrade_choices[index])
	_surface.confirm("Blacklist %s?" % family.capitalize(), "Exclude every tier from all stations for the rest of this run. Installed upgrades stay active.", "Blacklist family", _on_blacklist_pressed.bind(index))

func _on_button_pressed(index: int) -> void:
	if index >= 0 and index < _upgrade_choices.size():
		var upgrade: Upgrade = _upgrade_choices[index]
		if RunState.is_upgrade_family_blacklisted(_offer_service.get_upgrade_family(upgrade)):
			return
		var offer_cost: int = _get_offer_cost(index, upgrade)
		if offer_cost > _current_nanobots:
			return
		_spend_nanobots(offer_cost)
		RunState.record_upgrade_purchase(upgrade.id, upgrade)
		if _current_poi != null and _current_poi.poi_def != null:
			RunState.record_upgrade_purchase_for_poi(upgrade.id, _offer_service.get_upgrade_family(upgrade), int(_current_poi.poi_def.poi_type))
		_apply_upgrade(upgrade)
		upgrade_selected.emit(upgrade)
	elif index == _buttons.size() - 1:
		_on_weapon_pressed()
		return
	else:
		return
	_close_menu()

func _on_weapon_pressed() -> void:
	if _weapon_choice == null or not _has_open_weapon_mount():
		return
	var weapon_cost: int = _get_weapon_offer_cost(_weapon_choice)
	if weapon_cost > _current_nanobots:
		return
	_spend_nanobots(weapon_cost)
	_apply_weapon(_weapon_choice)
	weapon_selected.emit(_weapon_choice)
	_close_menu()

func _apply_upgrade(upgrade: Upgrade) -> void:
	var id: String = upgrade.id.to_lower()
	if "bulkhead" in id or "reinforced" in id:
		EventBus.add_bulkhead_requested.emit(upgrade)
	elif "shield" in id or "adaptive" in id:
		EventBus.add_shield_requested.emit(upgrade)
	elif "targeting" in id or "precision" in id or "capacitor" in id or "overcharged" in id:
		EventBus.add_targeting_requested.emit(upgrade)
	elif "systems" in id or "optimization" in id:
		EventBus.add_systems_requested.emit(upgrade)
	elif "salvage" in id or "magnet" in id:
		EventBus.add_salvage_requested.emit(upgrade)
	elif "thruster" in id or "vectoring" in id:
		EventBus.add_thrusters_requested.emit(upgrade)
	else:
		EventBus.add_bulkhead_requested.emit(upgrade)

func _apply_weapon(weapon: WeaponDef) -> void:
	RunState.record_weapon_purchase()
	EventBus.add_gun_requested.emit(weapon)

func _has_open_weapon_mount() -> bool:
	var player_ship: Ship = _get_player_ship()
	if player_ship == null or player_ship.hardpoint_manager == null:
		return true
	var manager: TurretHardpointManager = player_ship.hardpoint_manager
	return manager.get_weapon_count() < manager.max_assemblies

func _get_player_ship() -> Ship:
	return get_tree().get_first_node_in_group("player") as Ship

func _close_menu() -> void:
	_surface.dismiss(false)
	visible = false
	get_tree().paused = false
	Input.set_mouse_mode(_was_mouse_mode)
	if is_instance_valid(_current_poi):
		_current_poi.queue_free()
	_current_poi = null
	menu_closed.emit()

func _close_without_purchase() -> void:
	_surface.dismiss(false)
	visible = false
	get_tree().paused = false
	Input.set_mouse_mode(_was_mouse_mode)
	_current_poi = null
	menu_closed.emit()

func _spend_nanobots(amount: int) -> void:
	if amount > 0:
		_current_nanobots -= amount
		RunState.nanobots_spent.emit(amount)

func _on_nanobots_updated(amount: int) -> void:
	_current_nanobots = amount
	if visible:
		_update_buttons()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _is_controller_event(event) and get_viewport().gui_get_focus_owner() == null:
		call_deferred("_focus_default_control")
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _surface.dialog != null:
			_surface.dismiss()
		else:
			_close_without_purchase()

func _focus_default_control() -> void:
	if not visible or _surface.dialog != null:
		return
	for button: Button in _buttons:
		if button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()
			return
	if not _refresh_stock_button.disabled:
		_refresh_stock_button.grab_focus()
		return
	for button: Button in _blacklist_buttons:
		if button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()
			return
	if btn_close != null and btn_close.is_visible_in_tree():
		btn_close.grab_focus()

func _is_controller_event(event: InputEvent) -> bool:
	var joy_button: InputEventJoypadButton = event as InputEventJoypadButton
	if joy_button != null:
		return joy_button.pressed
	var joy_motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	return joy_motion != null and absf(joy_motion.axis_value) >= 0.5

func get_last_offer_debug() -> Dictionary:
	return _last_offer_debug.duplicate(true)
