extends VectorCanvas
class_name PoiListLayer

## Flight distance origin.
@export var ship_path: NodePath
## Active POI source.
@export var poi_spawner_path: NodePath
## Supplies per-run visit status.
@export var docking_manager_path: NodePath
## Optional station name style.
@export var label_settings: LabelSettings
## Seconds between distance updates.
@export var update_interval: float = 0.25  # How often to update distances (seconds)
## Number of nearest stations to list.
@export var max_display_count: int = 5     # Max POIs to show in list

const ROW_HEIGHT: float = 29.0

var _ship: Node3D
var _poi_spawner: PoiSpawner
var _docking_manager: DockingManager
var _poi_labels: Array[Label] = []
var _poi_types: Array[int] = []
var _poi_distances: Array[String] = []
var _visited: Array[bool] = []
var _update_timer: float = 0.0

const TYPE_COLORS: Dictionary = {
	PoiDef.PoiType.OFFENSE: AMBER,
	PoiDef.PoiType.DEFENSE: CYAN,
	PoiDef.PoiType.UTILITY: LIME,
}

const TYPE_NAMES: Dictionary = {
	PoiDef.PoiType.OFFENSE: "ATK",
	PoiDef.PoiType.DEFENSE: "DEF",
	PoiDef.PoiType.UTILITY: "UTL",
}


func _ready() -> void:
	# Get references
	if ship_path != NodePath(""):
		_ship = get_node_or_null(ship_path) as Node3D
	if poi_spawner_path != NodePath(""):
		_poi_spawner = get_node_or_null(poi_spawner_path) as PoiSpawner
	if docking_manager_path != NodePath(""):
		_docking_manager = get_node_or_null(docking_manager_path) as DockingManager

	# Build UI
	_build_ui()

	# Connect to POI spawner signals
	if _poi_spawner != null:
		_poi_spawner.poi_spawned.connect(_on_poi_spawned)
		_poi_spawner.poi_counts_changed.connect(_on_poi_counts_changed)
	if _docking_manager != null and not _docking_manager.docking_complete.is_connected(_on_docking_complete):
		_docking_manager.docking_complete.connect(_on_docking_complete)

	# Initial update
	_update_list()


func _exit_tree() -> void:
	if _poi_spawner != null and is_instance_valid(_poi_spawner):
		if _poi_spawner.poi_spawned.is_connected(_on_poi_spawned):
			_poi_spawner.poi_spawned.disconnect(_on_poi_spawned)
		if _poi_spawner.poi_counts_changed.is_connected(_on_poi_counts_changed):
			_poi_spawner.poi_counts_changed.disconnect(_on_poi_counts_changed)
	if _docking_manager != null and is_instance_valid(_docking_manager):
		if _docking_manager.docking_complete.is_connected(_on_docking_complete):
			_docking_manager.docking_complete.disconnect(_on_docking_complete)


func _build_ui() -> void:
	for i: int in range(max_display_count):
		var label: Label = Label.new()
		add_child(label)
		style_label(label, 19, WHITE)
		if label_settings != null:
			label.label_settings = label_settings
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		place(label, 31, i * ROW_HEIGHT + 14, 182, ROW_HEIGHT)
		label.hide()
		_poi_labels.append(label)

func _draw() -> void:
	for i: int in range(_poi_types.size()):
		var y: float = 14 + i * ROW_HEIGHT
		var tint: Color = TYPE_COLORS.get(_poi_types[i], SOFT)
		if _visited[i]:
			tint = SOFT
			draw_polyline(PackedVector2Array([Vector2(3,y), Vector2(9,y+6), Vector2(20,y-6)]), tint, 2.0, true)
		else:
			symbol(&"locator", 11, y, 21, tint)
		caption(TYPE_NAMES.get(_poi_types[i], "???"), 221, y + 1, 15, tint, Face.SPACED)
		caption(_poi_distances[i], 334, y + 1, 18, SOFT, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT, 69)

func _process(delta: float) -> void:
	_update_timer += delta
	if _update_timer >= update_interval:
		_update_timer = 0.0
		_update_list()


func _update_list() -> void:
	if _poi_spawner == null or not is_instance_valid(_poi_spawner):
		return

	var pois: Array[PoiInstance] = []
	for poi: PoiInstance in _poi_spawner.get_active_pois():
		if _can_use_poi(poi):
			pois.append(poi)

	# Sort by distance from player (closest first)
	var has_ship: bool = _can_use_node_3d(_ship)
	var ship_pos: Vector3 = Vector3.ZERO
	if has_ship:
		ship_pos = _ship.global_position
		pois.sort_custom(func(a: PoiInstance, b: PoiInstance) -> bool:
			if not _can_use_poi(a):
				return false
			if not _can_use_poi(b):
				return true
			return a.global_position.distance_squared_to(ship_pos) < b.global_position.distance_squared_to(ship_pos)
		)

	_poi_types.clear()
	_poi_distances.clear()
	_visited.clear()
	for i: int in range(_poi_labels.size()):
		var label: Label = _poi_labels[i]
		label.visible = i < pois.size()
		if not label.visible:
			continue
		var poi: PoiInstance = pois[i]
		var distance: float = sqrt(poi.global_position.distance_squared_to(ship_pos)) if has_ship else 0.0
		var visited: bool = _docking_manager != null and _docking_manager.is_poi_visited(poi)
		label.text = poi.get_display_name()
		label.modulate = SOFT if visited else WHITE
		_poi_types.append(poi.poi_type)
		_poi_distances.append(HudDistanceFormatter.format_distance(distance))
		_visited.append(visited)
	queue_redraw()


func _on_poi_spawned(_poi: PoiInstance) -> void:
	# Force immediate update when a new POI spawns
	_update_list()


func _on_poi_counts_changed(_offense: int, _defense: int, _utility: int, _total: int) -> void:
	# Force update on count change (handles removals too)
	_update_list()


func _on_docking_complete(_poi: PoiInstance) -> void:
	_update_list()


## Initialize with external references (called by HUD manager if needed)
func init(ship: Node3D, poi_spawner: PoiSpawner) -> void:
	_ship = ship
	_poi_spawner = poi_spawner

	if _poi_spawner != null:
		if not _poi_spawner.poi_spawned.is_connected(_on_poi_spawned):
			_poi_spawner.poi_spawned.connect(_on_poi_spawned)
		if not _poi_spawner.poi_counts_changed.is_connected(_on_poi_counts_changed):
			_poi_spawner.poi_counts_changed.connect(_on_poi_counts_changed)

	_update_list()


func _can_use_node_3d(node: Node3D) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	return node.is_inside_tree()


func _can_use_poi(poi: PoiInstance) -> bool:
	if poi == null or not is_instance_valid(poi):
		return false
	return poi.is_inside_tree()
