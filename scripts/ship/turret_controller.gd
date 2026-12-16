extends Node3D
class_name TurretController

const Stat = StatTypes.Stat
const Candidate = FireGroupAssignment.Candidate
const Distribution = FireControlState.Distribution
const Priority = FireControlState.Priority

# Keep numeric inspector values for existing scenes. The live ship uses FIRE_GROUPS.
enum AssignMode { FOCUS_ONE, FOCUS_PER_TEAM, FOCUS_PER_TURRET, FIRE_GROUPS }
enum TargetPriorityMode { CLOSEST, WEAKEST_TOTAL_HP }

## Area reporting bodies within scanner range.
@export var detector: Area3D
## Sphere used by the detector.
@export var detector_shape: CollisionShape3D
## Base scanner range before player and sector modifiers.
@export var detection_radius: float = 200.0
## A body must belong to at least one of these groups.
@export var target_groups: Array[String] = ["targets"]
## Use the current run's rules or a fixed distribution for legacy scenes.
@export var assign_mode: AssignMode = AssignMode.FIRE_GROUPS
## Seconds between targeting updates. Zero updates every physics frame.
@export var assign_interval: float = 0.10

var eff_detection_radius: float
var _stats: StatAggregator
var _targets: Dictionary[int, Candidate] = {}
var _by_team: Dictionary[int, Array] = {}
var _turret_to_target: Dictionary[PlayerTurret, WeakRef] = {}
var _elapsed: float = 0.0
var _dirty: bool = true

func _ready() -> void:
	_stats = get_stat_aggregator()
	_refresh_detection_radius()
	if _stats != null and not _stats.stats_changed.is_connected(_on_stats_changed):
		_stats.stats_changed.connect(_on_stats_changed)

	if not detector.body_entered.is_connected(_on_body_entered):
		detector.body_entered.connect(_on_body_entered)
	if not detector.body_exited.is_connected(_on_body_exited):
		detector.body_exited.connect(_on_body_exited)

	RunState.fire_control.changed.connect(_invalidate_assignments)
	EventBus.weapons_changed.connect(_invalidate_assignments.unbind(1))
	GameFlow.stage_changed.connect(_on_stage_changed)

func register_turret(turret: PlayerTurret, team_id: int) -> void:
	# Stowed turrets and autonomous bays still use the controller's detector.
	if team_id == FireControlState.NO_GROUP:
		return
	if not _by_team.has(team_id):
		var members: Array[PlayerTurret] = []
		_by_team[team_id] = members
	var group: Array[PlayerTurret] = _by_team[team_id]
	if not group.has(turret):
		group.append(turret)
		group.sort_custom(_mount_order)
		_dirty = true

func unregister_turret(turret: PlayerTurret, team_id: int) -> void:
	if _by_team.has(team_id):
		var group: Array[PlayerTurret] = _by_team[team_id]
		group.erase(turret)
		if group.is_empty():
			_by_team.erase(team_id)
		_dirty = true
	_turret_to_target.erase(turret)

func _mount_order(a: PlayerTurret, b: PlayerTurret) -> bool:
	var left: TurretAssembly = a.get_parent() as TurretAssembly
	var right: TurretAssembly = b.get_parent() as TurretAssembly
	if left != null and right != null and left.mount_index != right.mount_index:
		return left.mount_index < right.mount_index
	return a.get_instance_id() < b.get_instance_id()

func get_assigned_target(turret: PlayerTurret, team_id: int) -> Node3D:
	if team_id == FireControlState.NO_GROUP or turret.team_id != team_id:
		return null
	# A visual socket can precede the controller in physics order. Resolve only
	# the final paused configuration, before the first weapon uses it.
	if _dirty and not get_tree().paused:
		_compute_assignments()
	var reference: WeakRef = _turret_to_target.get(turret)
	if reference == null:
		return null
	var target: Node3D = reference.get_ref() as Node3D
	return target if is_target_in_reach(turret.get_runtime(), target) else null

## Check current detection and reach, not priority. A drone can keep a valid
## contact even after its bay's preferred target has changed.
func is_target_in_reach(runtime: WeaponRuntime, target: Node3D) -> bool:
	if runtime == null or not is_instance_valid(target) or not _targets.has(target.get_instance_id()):
		return false
	if target.is_queued_for_deletion() or not target.is_visible_in_tree():
		return false
	var limit: float = runtime.get_targeting_range()
	return limit > 0.0 and runtime.get_targeting_origin().distance_squared_to(target.global_position) <= limit * limit

## Check for alternatives without taking a second group turn or ranking targets.
func has_target_in_reach(runtime: WeaponRuntime) -> bool:
	var origin: Vector3 = runtime.get_targeting_origin()
	var limit: float = runtime.get_targeting_range()
	if limit <= 0.0:
		return false
	for candidate: Candidate in _targets.values():
		var target: Node3D = candidate.live_target()
		if target != null and origin.distance_squared_to(target.global_position) <= limit * limit:
			return true
	return false

func get_autonomous_target(runtime: WeaponRuntime, priority: Priority) -> Node3D:
	var limit: float = runtime.get_targeting_range()
	if limit <= 0.0:
		return null
	var snapshot: FireGroupAssignment = _snapshot(runtime.get_targeting_origin(), limit * limit)
	var preferred: Candidate = snapshot.first(priority)
	return preferred.live_target() if preferred != null else null

func get_live_targets(origin: Node3D = null, base_range: float = -1.0, range_bonus: float = 0.0, enemy_only: bool = false) -> Array[Node3D]:
	return get_prioritized_live_targets(origin, base_range, range_bonus, TargetPriorityMode.CLOSEST, enemy_only)

func get_prioritized_live_targets(origin: Node3D = null, base_range: float = -1.0, range_bonus: float = 0.0, priority_mode: int = TargetPriorityMode.CLOSEST, enemy_only: bool = false) -> Array[Node3D]:
	var center: Vector3 = origin.global_position if origin != null else global_position
	var limit: float = base_range + maxf(0.0, range_bonus) if base_range > 0.0 else INF
	var snapshot: FireGroupAssignment = _snapshot(center, limit * limit, enemy_only)
	var priority: Priority = Priority.WEAKEST if priority_mode == TargetPriorityMode.WEAKEST_TOTAL_HP else Priority.CLOSEST
	var live: Array[Node3D] = []
	for candidate: Candidate in snapshot.ranked(priority):
		live.append(candidate.ref.get_ref() as Node3D)
	return live

func _snapshot(origin: Vector3, limit_sq: float = INF, enemy_only: bool = false) -> FireGroupAssignment:
	var snapshot: FireGroupAssignment = FireGroupAssignment.new()
	for candidate: Candidate in _targets.values():
		var target: Node3D = candidate.live_target()
		if target == null:
			continue
		candidate.sample(target, origin)
		if candidate.distance_sq > limit_sq:
			continue
		if enemy_only and not _is_enemy_target(target):
			continue
		snapshot.candidates.append(candidate)
	return snapshot

func _is_enemy_target(target: Node3D) -> bool:
	return target.get_meta(&"kind", &"") in [&"enemy", &"boss"] or target.is_in_group("enemy") or (target.has_method("get_evasion") and target.has_method("apply_damage"))

func _on_body_entered(body: Node) -> void:
	var target: Node3D = body as Node3D
	if target == null or _targets.has(target.get_instance_id()):
		return
	for group: String in target_groups:
		if not target.is_in_group(group):
			continue
		var id: int = target.get_instance_id()
		_targets[id] = Candidate.new(target)
		# Re-entry must not stack callbacks. Bind only the ID, never the body.
		var on_exit: Callable = _forget_target.bind(id)
		if not target.tree_exiting.is_connected(on_exit):
			target.tree_exiting.connect(on_exit, CONNECT_ONE_SHOT)
		if target.has_signal(&"about_to_die") and not target.is_connected(&"about_to_die", _on_body_exited):
			target.connect(&"about_to_die", _on_body_exited, CONNECT_ONE_SHOT)
		break

func _on_body_exited(body: Node) -> void:
	_forget_target(body.get_instance_id())

func _forget_target(id: int) -> void:
	var candidate: Candidate = _targets.get(id)
	if candidate == null:
		return
	_targets.erase(id)
	for turret: PlayerTurret in _turret_to_target.keys():
		if _turret_to_target[turret] == candidate.ref:
			_turret_to_target.erase(turret)

func _on_stage_changed(_stage: StageDef, _index: int) -> void:
	_targets.clear()
	_turret_to_target.clear()
	_dirty = true

func _invalidate_assignments() -> void:
	_dirty = true

func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _dirty or assign_interval <= 0.0 or _elapsed >= assign_interval:
		_compute_assignments()

func _compute_assignments() -> void:
	_elapsed = 0.0
	_dirty = false
	if _by_team.is_empty() or _targets.is_empty():
		_turret_to_target.clear()
		return

	var snapshot: FireGroupAssignment = _snapshot(global_position)
	var rules: FireControlState = RunState.fire_control
	var all_turrets: Array[PlayerTurret] = []
	for team_id: int in _by_team:
		if not rules.is_group_unlocked(team_id):
			continue
		var members: Array[PlayerTurret] = _by_team[team_id]
		match assign_mode:
			AssignMode.FIRE_GROUPS:
				snapshot.assign(members, rules.get_distribution(team_id), rules.get_priority(team_id))
			AssignMode.FOCUS_PER_TEAM:
				snapshot.assign(members, Distribution.FOCUS, rules.get_priority(team_id))
			_:
				all_turrets.append_array(members)
	if not all_turrets.is_empty():
		all_turrets.sort_custom(_mount_order)
		var distribution: Distribution = Distribution.FOCUS if assign_mode == AssignMode.FOCUS_ONE else Distribution.SPREAD
		snapshot.assign(all_turrets, distribution, Priority.DEFAULT)
	_turret_to_target = snapshot.assignments

func get_stat_aggregator() -> StatAggregator:
	# Ship is expected to be parent.
	var ship: Node = get_parent()
	if ship != null and ship.has_node("StatAggregator"):
		return ship.get_node("StatAggregator") as StatAggregator
	return null

func _refresh_detection_radius() -> void:
	if _stats == null:
		eff_detection_radius = detection_radius
	else:
		eff_detection_radius = _stats.compute_for_context(Stat.SCANNER_RANGE, detection_radius, StatAggregator.Context.PLAYER)
	var sphere: SphereShape3D = detector_shape.shape as SphereShape3D
	if sphere != null:
		sphere.radius = eff_detection_radius

func _on_stats_changed(_affected: Array[Stat]) -> void:
	_refresh_detection_radius()
	_dirty = true
