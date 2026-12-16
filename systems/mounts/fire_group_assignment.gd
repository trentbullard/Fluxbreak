extends RefCounted
class_name FireGroupAssignment

## One synchronous pass. Groups share a snapshot and rankings, never usage counts.
const Distribution = FireControlState.Distribution
const Priority = FireControlState.Priority

class Candidate extends RefCounted:
	var ref: WeakRef
	var id: int
	var position: Vector3
	var distance_sq: float
	var health: float
	var kind: StringName

	func _init(target: Node3D) -> void:
		ref = weakref(target)
		id = target.get_instance_id()

	func live_target() -> Node3D:
		var target: Node3D = ref.get_ref() as Node3D
		if target == null or target.is_queued_for_deletion() or not target.is_visible_in_tree():
			return null
		return target

	func sample(target: Node3D, origin: Vector3) -> void:
		position = target.global_position
		distance_sq = origin.distance_squared_to(position)
		kind = StringName(target.get_meta(&"kind", &""))
		health = _remaining(target.get(&"hull")) + _remaining(target.get(&"shield"))

	func _remaining(value: Variant) -> float:
		return maxf(0.0, float(value)) if value is float or value is int else 0.0

class Reach extends RefCounted:
	var turret: PlayerTurret
	var origin: Vector3
	var base_sq: float
	var max_sq: float

	func _init(member: PlayerTurret) -> void:
		turret = member
		var runtime: WeaponRuntime = member.get_runtime()
		origin = runtime.get_targeting_origin()
		var base: float = maxf(0.0, member.get_base_range())
		var limit: float = maxf(0.0, runtime.get_targeting_range())
		base_sq = base * base
		max_sq = limit * limit

var candidates: Array[Candidate] = []
var assignments: Dictionary[PlayerTurret, WeakRef] = {}
var _leaders: Dictionary[Priority, Candidate] = {}
var _rankings: Dictionary[Priority, Array] = {}

func assign(members: Array[PlayerTurret], distribution: Distribution, priority: Priority) -> void:
	if candidates.is_empty():
		return
	var mounts: Array[Reach] = []
	for turret: PlayerTurret in members:
		if turret.get_runtime() != null and RunState.fire_control.can_assign(turret.get_weapon()):
			var reach: Reach = Reach.new(turret)
			if reach.max_sq > 0.0:
				mounts.append(reach)
	if mounts.is_empty():
		return

	var prefer_base: bool = priority == Priority.DEFAULT
	if prefer_base:
		priority = Priority.CLOSEST
	# Separate single-weapon groups often need only the head of each ranking.
	# Build the full order only when distributing or looking for a fallback.
	if mounts.size() == 1:
		var mount: Reach = mounts.front()
		var limit_sq: float = minf(mount.base_sq, mount.max_sq) if prefer_base else mount.max_sq
		var leader: Candidate = first(priority)
		if mount.origin.distance_squared_to(leader.position) <= limit_sq:
			assignments[mount.turret] = leader.ref
			return

	var ordered: Array[Candidate] = ranked(priority)
	var spread: bool = distribution == Distribution.SPREAD
	var shared: Candidate = null
	if not spread and prefer_base and mounts.size() > 1:
		shared = _best_coverage(mounts, ordered)

	# Explicit Focus needs no special shared lookup: the first reachable entry
	# in the same ranking is also each shorter mount's best possible fallback.
	var used: Dictionary[Candidate, int] = {}
	for mount: Reach in mounts:
		var choice: Candidate = shared
		if choice == null or mount.origin.distance_squared_to(choice.position) > mount.max_sq:
			choice = _first_reachable(mount, ordered, used, prefer_base)
		if choice != null:
			assignments[mount.turret] = choice.ref
			if spread:
				used[choice] = used.get(choice, 0) + 1

func _first_reachable(mount: Reach, ordered: Array[Candidate], used: Dictionary[Candidate, int], prefer_base: bool) -> Candidate:
	var best: Candidate = null
	var fewest: int = 0
	var best_in_base: bool = false
	for candidate: Candidate in ordered:
		var distance_sq: float = mount.origin.distance_squared_to(candidate.position)
		if distance_sq > mount.max_sq:
			continue
		var count: int = used.get(candidate, 0)
		var in_base: bool = not prefer_base or distance_sq <= mount.base_sq
		if count == 0 and in_base:
			return candidate
		if best == null or count < fewest or (count == fewest and in_base and not best_in_base):
			best = candidate
			fewest = count
			best_in_base = in_base
	return best

func _best_coverage(mounts: Array[Reach], ordered: Array[Candidate]) -> Candidate:
	var best: Candidate = null
	var best_base: int = 0
	var best_total: int = 0
	for candidate: Candidate in ordered:
		var base: int = 0
		var total: int = 0
		for mount: Reach in mounts:
			var distance_sq: float = mount.origin.distance_squared_to(candidate.position)
			if distance_sq <= mount.max_sq:
				total += 1
				if distance_sq <= mount.base_sq:
					base += 1
		if base == mounts.size():
			return candidate
		if base > best_base or (base == best_base and total > best_total):
			best = candidate
			best_base = base
			best_total = total
	return best

func first(priority: Priority) -> Candidate:
	if _leaders.has(priority):
		return _leaders[priority]
	var best: Candidate = null
	for candidate: Candidate in candidates:
		if best == null or _precedes(candidate, best, priority):
			best = candidate
	_leaders[priority] = best
	return best

func ranked(priority: Priority) -> Array[Candidate]:
	if _rankings.has(priority):
		return _rankings[priority]
	var ordered: Array[Candidate] = candidates.duplicate()
	if priority == Priority.CLOSEST:
		ordered.sort_custom(_nearer)
	else:
		ordered.sort_custom(_precedes.bind(priority))
	_rankings[priority] = ordered
	if not ordered.is_empty():
		_leaders[priority] = ordered.front()
	return ordered

func _nearer(a: Candidate, b: Candidate) -> bool:
	return a.distance_sq < b.distance_sq if a.distance_sq != b.distance_sq else a.id < b.id

func _precedes(a: Candidate, b: Candidate, priority: Priority) -> bool:
	match priority:
		Priority.FARTHEST:
			if a.distance_sq != b.distance_sq:
				return a.distance_sq > b.distance_sq
		Priority.WEAKEST:
			if a.health != b.health:
				return a.health < b.health
		Priority.STRONGEST:
			if a.health != b.health:
				return a.health > b.health
		Priority.BOSS_FIRST, Priority.NEUTRAL_FIRST:
			var kind: StringName = &"boss" if priority == Priority.BOSS_FIRST else &"target"
			if (a.kind == kind) != (b.kind == kind):
				return a.kind == kind
	return _nearer(a, b)
