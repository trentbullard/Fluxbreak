extends ScrollContainer
class_name RunModifiersPanel

## Descriptions in the purchase history and the active sector's modifiers.
@export var menu_font: FontFile = preload("res://assets/fonts/Oxanium/Oxanium-Regular.ttf")
@onready var entries: VBoxContainer = $Entries

var tabs: Array[Button] = []
var _upgrades: Array[Dictionary] = []
var _tab: int = 0
var _generation: int = -1

func setup(surface: BridgeSurface) -> void:
	theme = Theme.new()
	theme.default_font = menu_font
	BridgeSurface.style_scroll(self)
	tabs = BridgeSurface.tabs(surface.content, Rect2(1058, 208, 476, 46), ["Upgrades", "Modifiers"], select_tab)

func refresh() -> void:
	if _generation != RunState.get_run_generation():
		_generation = RunState.get_run_generation()
		_tab = 0
	_upgrades = RunState.get_purchased_upgrade_entries()
	tabs[0].text = "Upgrades · %d" % _upgrades.size()
	select_tab(_tab)

func select_tab(index: int) -> void:
	_tab = index
	BridgeSurface.select_tab(tabs, index)
	BridgeSurface.clear_list(entries)
	scroll_vertical = 0
	if index == 0:
		_show_purchases()
	else:
		_show_modifiers()

func _show_purchases() -> void:
	if _upgrades.is_empty():
		_label(entries, "No upgrades chosen this run.")
		return
	FoundryParts.prepare(self)
	for upgrade: Dictionary in _upgrades:
		var part: String = FoundryCard.OFFER_PARTS.get(upgrade.get("family", ""), "core")
		_entry(upgrade.name, upgrade.description, part)

func _show_modifiers() -> void:
	_label(entries, "MAP MODIFIERS", VectorCanvas.CYAN, true)
	var has_map_modifier: bool = false
	for modifier: StageModifierDef in GameFlow.get_active_stage_modifiers():
		if modifier != null:
			has_map_modifier = true
			_entry(modifier.get_display_name_or_default(), modifier.description)
	if not has_map_modifier:
		_label(entries, "No active map modifiers.")
	_label(entries, "FACTION MODIFIERS", VectorCanvas.CYAN, true)
	var faction: FactionDef = GameFlow.get_run_faction()
	if faction != null:
		_label(entries, faction.get_display_name_or_default(), VectorCanvas.WHITE, true)
	# Faction lore is not an active gameplay modifier.
	_label(entries, "No active faction modifiers.")

func _entry(title: String, description: String, part: String = "") -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	entries.add_child(row)
	if not part.is_empty():
		var art: TextureRect = FoundrySurface.picture(row, Rect2(0, 0, 74, 78), part)
		art.custom_minimum_size = Vector2(74, 78)
		art.size_flags_vertical = SIZE_SHRINK_CENTER
	var details: VBoxContainer = VBoxContainer.new()
	details.name = "Details"
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.size_flags_vertical = SIZE_SHRINK_CENTER
	details.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(details)
	_label(details, title, VectorCanvas.WHITE, true)
	if not description.is_empty():
		_label(details, description)
	var rule: ColorRect = ColorRect.new()
	rule.color = BridgeSurface.DIVIDER
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	entries.add_child(rule)

func _label(parent: Control, value: String, tint: Color = VectorCanvas.SOFT, bold: bool = false) -> void:
	var label: Label = BridgeSurface.text_cell(parent, value, 22 if bold else 21, tint, bold)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
