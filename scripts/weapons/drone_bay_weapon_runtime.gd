# scripts/weapons/drone_bay_weapon_runtime.gd (godot 4.6.3)
extends WeaponRuntime
class_name DroneBayWeaponRuntime

const Stat = StatTypes.Stat

const DRONE_STATE_DOCKED: int = 0
const DRONE_STATE_ACTIVE: int = 1
const DRONE_STATE_ATTACKING: int = 2
const DRONE_STATE_RETURNING: int = 3
const DRONE_STATE_CHARGING: int = 4

class DroneSlot extends RefCounted:
	var slot_index: int = -1
	var state: int = 0
	var charge_remaining: float = 0.0
	var max_charge: float = 0.0
	var must_recharge_full: bool = false
	var return_remaining: float = 0.0
	var target_ref: WeakRef = null
	var drone: DroneController = null

	func _init() -> void:
		target_ref = weakref(null)

	func set_target(target: Node3D) -> void:
		target_ref = weakref(target) if target != null else weakref(null)

	func get_target() -> Node3D:
		return target_ref.get_ref() as Node3D if target_ref != null else null

var _drone_bay_weapon: DroneBayWeaponDef = null
var _drone_slots: Array[DroneSlot] = []
var _stats: StatAggregator = null
var _minion_stats: StatAggregator = null
var _effective_drone_weapon: WeaponDef = null

var eff_minion_count: float = 0.0
var eff_minion_charge_capacity: float = 0.01
var eff_minion_recharge_rate: float = 1.0
var eff_minion_discharge_rate: float = 1.0
var eff_minion_radio_range: float = 0.0

func _init(turret_owner: PlayerTurret = null, weapon_def: WeaponDef = null) -> void:
	super._init(turret_owner, weapon_def)
	_drone_bay_weapon = weapon_def as DroneBayWeaponDef

func on_equip() -> void:
	_ensure_minion_stats()
	_bind_stats()
	_sync_slot_count()
	_prime_slots_full_charge()
	if turret != null and turret.visual_controller != null:
		turret.visual_controller.set_charge(0.0)

func on_unequip() -> void:
	_disconnect_stats()
	_despawn_all_drones()
	_drone_slots.clear()
	_free_minion_stats()

func physics_process(delta: float) -> void:
	if turret == null or _drone_bay_weapon == null:
		return

	var controller: TurretController = turret.get_controller()
	if controller == null:
		return
	if _stats == null or _minion_stats == null:
		_bind_stats()

	_sync_slot_count()
	_cooldown = max(0.0, _cooldown - delta)

	_tick_slots(delta, controller)
	_update_visual_charge(delta)

func get_targeting_origin() -> Vector3:
	return turret.global_position

func get_targeting_range() -> float:
	return maxf(_get_player_effective_range(), eff_minion_radio_range)

func _get_acquisition_target(controller: TurretController) -> Node3D:
	if turret.team_id != FireControlState.NO_GROUP:
		return controller.get_assigned_target(turret, turret.team_id)
	# Autonomous bays keep their authored preference, including neutrals.
	var priority: FireControlState.Priority = FireControlState.Priority.CLOSEST
	if _drone_bay_weapon.target_priority == DroneBayWeaponDef.TargetPriority.WEAKEST_TOTAL_HP:
		priority = FireControlState.Priority.WEAKEST
	return controller.get_autonomous_target(self, priority)

func get_docked_drone_count() -> int:
	var count: int = 0
	for slot in _drone_slots:
		if _is_slot_fully_docked(slot):
			count += 1
	return count

func get_active_drone_count() -> int:
	var count: int = 0
	for slot in _drone_slots:
		if slot.state == DRONE_STATE_ACTIVE or slot.state == DRONE_STATE_ATTACKING:
			count += 1
	return count

func get_returning_drone_count() -> int:
	var count: int = 0
	for slot in _drone_slots:
		if slot.state == DRONE_STATE_RETURNING:
			count += 1
	return count

func get_active_targets() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for slot in _drone_slots:
		if slot.state != DRONE_STATE_ATTACKING:
			continue
		var target: Node3D = slot.get_target()
		if target != null:
			out.append(target)
	return out

func get_slot_charge_values() -> Array[float]:
	var out: Array[float] = []
	for slot in _drone_slots:
		if slot == null:
			continue
		out.append(max(0.0, slot.charge_remaining))
	return out

## Read-only telemetry in stable bay order. Each slot owns its upgraded capacity.
func get_slot_count() -> int:
	return _drone_slots.size()

func get_slot_charge_fraction(index: int) -> float:
	var slot: DroneSlot = _drone_slots[index]
	return clampf(slot.charge_remaining / maxf(0.01, slot.max_charge), 0.0, 1.0)

func get_slot_state(index: int) -> int:
	var slot: DroneSlot = _drone_slots[index]
	# Recovery happens while docked; a returning drone is not charging yet.
	if _is_slot_charging(slot):
		return DRONE_STATE_CHARGING
	return slot.state

func _sync_slot_count() -> void:
	var desired: int = _get_desired_drone_count()
	while _drone_slots.size() < desired:
		var slot_new: DroneSlot = _make_slot(_drone_slots.size())
		_drone_slots.append(slot_new)
	while _drone_slots.size() > desired:
		var slot_old: DroneSlot = _drone_slots[_drone_slots.size() - 1]
		_despawn_slot_drone(slot_old)
		_drone_slots.remove_at(_drone_slots.size() - 1)
	_reindex_slots()

func _make_slot(slot_index: int) -> DroneSlot:
	var slot: DroneSlot = DroneSlot.new()
	slot.slot_index = slot_index
	slot.max_charge = _get_charge_time()
	slot.charge_remaining = slot.max_charge
	slot.must_recharge_full = false
	slot.return_remaining = 0.0
	slot.state = DRONE_STATE_DOCKED
	slot.set_target(null)
	return slot

func _reindex_slots() -> void:
	for i in range(_drone_slots.size()):
		var slot: DroneSlot = _drone_slots[i]
		if slot == null:
			continue
		slot.slot_index = i
		slot.max_charge = max(0.01, slot.max_charge)
		slot.charge_remaining = clamp(slot.charge_remaining, 0.0, slot.max_charge)
		if slot.charge_remaining >= slot.max_charge:
			slot.must_recharge_full = false

func _tick_slots(delta: float, controller: TurretController) -> void:
	# Ask once, and only when a drone needs a new target. In particular, an
	# autonomous bay with a fully engaged swarm need not scan the whole field.
	var queried: bool = false
	var preferred: Node3D = null
	for slot: DroneSlot in _drone_slots:
		match slot.state:
			DRONE_STATE_ACTIVE, DRONE_STATE_ATTACKING:
				_ensure_slot_drone(slot)
				var previous: Node3D = slot.get_target()
				if not controller.is_target_in_reach(self, previous):
					if not queried:
						preferred = _get_acquisition_target(controller)
						queried = true
					slot.set_target(preferred)
				_tick_deployed_slot(slot, delta, previous)
			DRONE_STATE_RETURNING:
				_tick_returning_slot(slot, delta)
			_:
				_tick_grounded_slot(slot, delta)

	if _cooldown > 0.0:
		return
	var ready: DroneSlot = _first_launchable_slot()
	if ready != null:
		_try_launch(ready, preferred if queried else _get_acquisition_target(controller))

func _tick_deployed_slot(slot: DroneSlot, delta: float, previous: Node3D) -> void:
	var current_target: Node3D = slot.get_target()
	if slot.state == DRONE_STATE_ACTIVE:
		if current_target != null:
			_command_drone_attack(slot, current_target)
		else:
			if previous != null:
				_command_drone_idle(slot)
			if _should_redock_active_slot(slot):
				_begin_return(slot)
		return

	if current_target == null:
		_command_drone_idle(slot)
		return
	if current_target != previous:
		_command_drone_attack(slot, current_target)

	var discharge_rate: float = _get_discharge_rate_for_target(current_target)
	slot.charge_remaining = max(0.0, slot.charge_remaining - delta * discharge_rate)
	if slot.charge_remaining <= 0.0:
		slot.charge_remaining = 0.0
		slot.must_recharge_full = true
		_begin_return(slot)

func _tick_returning_slot(slot: DroneSlot, delta: float) -> void:
	_ensure_slot_drone(slot)
	slot.return_remaining = max(0.0, slot.return_remaining - delta)
	if slot.return_remaining > 0.0:
		return
	slot.return_remaining = 0.0
	slot.set_target(null)
	_command_drone_dock(slot)

func _tick_grounded_slot(slot: DroneSlot, delta: float) -> void:
	if slot == null:
		return
	slot.return_remaining = 0.0
	slot.set_target(null)
	if is_instance_valid(slot.drone):
		_command_drone_dock(slot)

	if slot.charge_remaining < slot.max_charge:
		slot.charge_remaining = min(slot.max_charge, slot.charge_remaining + delta * _get_charge_recovery_rate())
	if slot.charge_remaining >= slot.max_charge:
		slot.charge_remaining = slot.max_charge
		slot.must_recharge_full = false

func _bind_stats() -> void:
	_ensure_minion_stats()
	var next_stats: StatAggregator = null
	if turret != null:
		var controller: TurretController = turret.get_controller()
		if controller != null:
			next_stats = controller.get_stat_aggregator()

	if _stats != null and _stats != next_stats and _stats.stats_changed.is_connected(_on_stats_changed):
		_stats.stats_changed.disconnect(_on_stats_changed)

	_stats = next_stats
	if _stats != null and not _stats.stats_changed.is_connected(_on_stats_changed):
		_stats.stats_changed.connect(_on_stats_changed)

	_rebuild_minion_stat_aggregator()
	_refresh_effective_minion_stats()

func _disconnect_stats() -> void:
	if _stats != null and _stats.stats_changed.is_connected(_on_stats_changed):
		_stats.stats_changed.disconnect(_on_stats_changed)
	_stats = null
	_rebuild_minion_stat_aggregator()
	_refresh_effective_minion_stats()

func _on_stats_changed(_affected: Array[Stat]) -> void:
	_rebuild_minion_stat_aggregator()
	_refresh_effective_minion_stats()

func _refresh_effective_minion_stats() -> void:
	_sync_minion_base_values()
	eff_minion_count = max(0.0, _compute_minion_stat(Stat.MINION_COUNT, _get_base_drone_count()))
	eff_minion_charge_capacity = max(0.01, _compute_minion_stat(Stat.MINION_CHARGE_CAPACITY, _get_base_charge_capacity()))
	eff_minion_recharge_rate = max(0.0, _compute_minion_stat(Stat.MINION_RECHARGE_RATE, 1.0))
	eff_minion_discharge_rate = max(0.0, _compute_minion_stat(Stat.MINION_DISCHARGE_RATE, 1.0))
	eff_minion_radio_range = max(0.0, _compute_minion_stat(Stat.MINION_RADIO_RANGE, _get_base_radio_range()))
	_sync_slot_count()
	override_all_slot_max_charge(eff_minion_charge_capacity, true)
	_effective_drone_weapon = _build_effective_drone_weapon_profile()
	_sync_active_drone_weapon_profiles()

func _compute_minion_stat(stat_id: int, base_value: float) -> float:
	if _minion_stats == null:
		return base_value
	return _minion_stats.compute(stat_id, base_value)

func _ensure_minion_stats() -> void:
	if _minion_stats != null:
		return
	_minion_stats = StatAggregator.new()

func _free_minion_stats() -> void:
	if _minion_stats == null:
		return
	_minion_stats.free()
	_minion_stats = null

func _rebuild_minion_stat_aggregator() -> void:
	_ensure_minion_stats()
	_sync_minion_base_values()
	if _stats == null:
		_minion_stats.clear()
		return
	_stats.copy_modifiers_to(_minion_stats, StatAggregator.Context.MINION)

func _sync_minion_base_values() -> void:
	if _minion_stats == null:
		return
	_minion_stats.set_base_value(Stat.MINION_COUNT, _get_base_drone_count())
	_minion_stats.set_base_value(Stat.MINION_CHARGE_CAPACITY, _get_base_charge_capacity())
	_minion_stats.set_base_value(Stat.MINION_RECHARGE_RATE, 1.0)
	_minion_stats.set_base_value(Stat.MINION_DISCHARGE_RATE, 1.0)
	_minion_stats.set_base_value(Stat.MINION_RADIO_RANGE, _get_base_radio_range())

func _get_base_drone_count() -> float:
	if _drone_bay_weapon == null:
		return 0.0
	return float(max(0, _drone_bay_weapon.base_drone_count))

func _get_base_charge_capacity() -> float:
	if _drone_bay_weapon == null:
		return 0.01
	return max(0.01, _drone_bay_weapon.drone_charge_time)

func _get_base_radio_range() -> float:
	return _get_player_effective_range()

func _build_effective_drone_weapon_profile() -> WeaponDef:
	if _drone_bay_weapon == null or _drone_bay_weapon.drone_weapon == null:
		return null

	var raw_weapon: WeaponDef = _drone_bay_weapon.drone_weapon
	var profile: WeaponDef = raw_weapon.duplicate(true) as WeaponDef
	if profile == null:
		return raw_weapon

	profile.fire_rate = max(0.01, _compute_minion_stat(Stat.WEAPON_FIRE_RATE, raw_weapon.fire_rate))
	profile.base_accuracy = clamp(_compute_minion_stat(Stat.WEAPON_BASE_ACCURACY, raw_weapon.base_accuracy), 0.0, 1.0)
	profile.base_range = max(0.0, raw_weapon.base_range)
	profile.accuracy_range_falloff = clamp(_compute_minion_stat(Stat.WEAPON_RANGE_FALLOFF, raw_weapon.accuracy_range_falloff), 0.0, 1.0)
	profile.crit_chance = clamp(_compute_minion_stat(Stat.WEAPON_CRIT_CHANCE, raw_weapon.crit_chance), 0.0, 1.0)
	profile.graze_on_hit = clamp(_compute_minion_stat(Stat.WEAPON_GRAZE_ON_HIT, raw_weapon.graze_on_hit), 0.0, 1.0)
	profile.graze_on_miss = clamp(_compute_minion_stat(Stat.WEAPON_GRAZE_ON_MISS, raw_weapon.graze_on_miss), 0.0, 1.0)
	profile.graze_mult = max(0.0, _compute_minion_stat(Stat.WEAPON_GRAZE_MULT, raw_weapon.graze_mult))
	profile.crit_mult = max(0.0, _compute_minion_stat(Stat.WEAPON_CRIT_MULT, raw_weapon.crit_mult))
	profile.damage_min = _compute_minion_stat(Stat.WEAPON_DAMAGE_MIN, raw_weapon.damage_min)
	profile.damage_max = _compute_minion_stat(Stat.WEAPON_DAMAGE_MAX, raw_weapon.damage_max)
	return profile

func _sync_active_drone_weapon_profiles() -> void:
	var profile: WeaponDef = _get_bound_drone_weapon_profile()
	for slot in _drone_slots:
		if slot == null or not is_instance_valid(slot.drone):
			continue
		slot.drone.set_weapon_profile(profile)

func _get_bound_drone_weapon_profile() -> WeaponDef:
	if _effective_drone_weapon != null:
		return _effective_drone_weapon
	if _drone_bay_weapon != null:
		return _drone_bay_weapon.drone_weapon
	return null

func get_drone_bay_base_stats() -> Dictionary:
	var extended_discharge: float = 1.0
	var charge_capacity: float = _get_base_charge_capacity()
	if _drone_bay_weapon != null:
		extended_discharge = max(1.0, _drone_bay_weapon.extended_range_discharge_mult)
	return {
		"count": _get_base_drone_count(),
		"charge_capacity": charge_capacity,
		"recharge_rate": 1.0,
		"discharge_rate": 1.0,
		"extended_discharge_rate": extended_discharge,
		"radio_range": _get_unmodified_player_assign_range(),
	}

func get_drone_bay_effective_stats() -> Dictionary:
	var base_stats: Dictionary = get_drone_bay_base_stats()
	var effective_extended_discharge: float = eff_minion_discharge_rate * float(base_stats.get("extended_discharge_rate", 1.0))
	return {
		"count": float(_get_desired_drone_count()),
		"charge_capacity": eff_minion_charge_capacity,
		"recharge_rate": eff_minion_recharge_rate,
		"discharge_rate": eff_minion_discharge_rate,
		"extended_discharge_rate": effective_extended_discharge,
		"radio_range": get_targeting_range(),
	}

func get_drone_weapon_base_stats() -> Dictionary:
	if _drone_bay_weapon == null:
		return _extract_weapon_stats(null)
	return _extract_weapon_stats(_drone_bay_weapon.drone_weapon)

func get_drone_weapon_effective_stats() -> Dictionary:
	return _extract_weapon_stats(_get_bound_drone_weapon_profile())

func _extract_weapon_stats(weapon_def: WeaponDef) -> Dictionary:
	if weapon_def == null:
		return {
			"damage_min": 0.0,
			"damage_max": 0.0,
			"fire_rate": 0.0,
			"accuracy": 0.0,
			"range": 0.0,
			"falloff": 0.0,
			"crit_chance": 0.0,
			"crit_mult": 1.0,
			"graze_mult": 0.0,
		}
	return {
		"damage_min": weapon_def.damage_min,
		"damage_max": weapon_def.damage_max,
		"fire_rate": weapon_def.fire_rate,
		"accuracy": weapon_def.base_accuracy,
		"range": weapon_def.base_range,
		"falloff": weapon_def.accuracy_range_falloff,
		"crit_chance": weapon_def.crit_chance,
		"crit_mult": weapon_def.crit_mult,
		"graze_mult": weapon_def.graze_mult,
	}

func _ensure_slot_drone(slot: DroneSlot, replay_state: bool = true) -> void:
	if slot == null:
		return
	if is_instance_valid(slot.drone):
		if slot.drone.origin_bay_id != get_instance_id() or slot.drone.slot_index != slot.slot_index:
			_bind_drone_to_slot(slot.drone, slot.slot_index)
		return
	slot.drone = _spawn_drone(slot.slot_index)
	if slot.drone != null:
		_bind_drone_to_slot(slot.drone, slot.slot_index)
		if replay_state:
			_sync_slot_to_drone(slot)

func _spawn_drone(slot_index: int) -> DroneController:
	if turret == null or _drone_bay_weapon == null:
		return null
	if _drone_bay_weapon.drone_scene == null:
		return null

	var inst: Node = _drone_bay_weapon.drone_scene.instantiate()
	var drone_controller: DroneController = inst as DroneController
	if drone_controller == null:
		if inst != null:
			inst.queue_free()
		return null

	drone_controller.name = "Drone_%d" % slot_index
	var parent_node: Node = _resolve_drone_parent()
	if parent_node == null:
		drone_controller.queue_free()
		return null
	# Trail takes its first world-space sample in _ready(), before add_child returns.
	var spawn: Transform3D = _get_drone_spawn_transform()
	var parent_3d: Node3D = parent_node as Node3D
	drone_controller.transform = parent_3d.global_transform.affine_inverse() * spawn if parent_3d != null else spawn
	parent_node.add_child(drone_controller)
	return drone_controller

func _resolve_drone_parent() -> Node:
	if turret == null:
		return null
	var scene_root: Node = turret.get_tree().current_scene
	if scene_root != null:
		return scene_root
	return turret

func _get_drone_spawn_transform() -> Transform3D:
	if turret == null:
		return Transform3D.IDENTITY
	var m: Marker3D = turret.muzzle
	if m != null:
		return m.global_transform
	return turret.global_transform

func _bind_drone_to_slot(drone_controller: DroneController, slot_index: int) -> void:
	if drone_controller == null:
		return
	drone_controller.configure_drone(
		get_instance_id(),
		slot_index,
		_resolve_swarm_anchor(),
		_get_bound_drone_weapon_profile()
	)
	if not drone_controller.state_reported.is_connected(_on_drone_state_reported):
		drone_controller.state_reported.connect(_on_drone_state_reported)

func _resolve_swarm_anchor() -> Node3D:
	if turret == null:
		return null
	var turret_controller: TurretController = turret.get_controller()
	if turret_controller != null and turret_controller.get_parent() is Node3D:
		return turret_controller.get_parent() as Node3D
	if turret.get_parent() is Node3D:
		return turret.get_parent() as Node3D
	return turret

func _on_drone_state_reported(origin_bay_id: int, slot_index: int, next_state: int) -> void:
	if origin_bay_id != get_instance_id():
		return
	if slot_index < 0 or slot_index >= _drone_slots.size():
		return
	var slot: DroneSlot = _drone_slots[slot_index]
	if slot == null:
		return

	match next_state:
		DRONE_STATE_ACTIVE:
			slot.state = DRONE_STATE_ACTIVE
		DRONE_STATE_ATTACKING:
			slot.state = DRONE_STATE_ATTACKING
		DRONE_STATE_RETURNING:
			slot.state = DRONE_STATE_RETURNING
			slot.return_remaining = max(slot.return_remaining, _get_redock_time())
			slot.set_target(null)
		DRONE_STATE_DOCKED:
			slot.return_remaining = 0.0
			slot.set_target(null)
			slot.state = DRONE_STATE_DOCKED
			if slot.charge_remaining >= slot.max_charge:
				slot.must_recharge_full = false
			slot.drone = null

func _despawn_slot_drone(slot: DroneSlot) -> void:
	if slot == null:
		return
	if is_instance_valid(slot.drone):
		slot.drone.queue_free()
	slot.drone = null

func _despawn_all_drones() -> void:
	for slot in _drone_slots:
		_despawn_slot_drone(slot)

func _try_launch(slot: DroneSlot, target: Node3D) -> void:
	# Full drones can launch into an idle swarm. Partial charges need a target.
	if target == null and _is_slot_charging(slot):
		return

	_ensure_slot_drone(slot, false)
	if not is_instance_valid(slot.drone):
		return
	slot.max_charge = max(0.01, slot.max_charge)
	slot.charge_remaining = clamp(slot.charge_remaining, 0.0, slot.max_charge)
	if slot.charge_remaining <= 0.0:
		return
	slot.return_remaining = 0.0
	slot.set_target(target)
	_command_drone_launch(slot, target)
	_cooldown = _get_launch_interval()
	var sling: DroneBayVisualController = turret.visual_controller as DroneBayVisualController
	if sling != null:
		sling.launch()
		slot.drone.show_rail_exit(turret.muzzle)

func _begin_return(slot: DroneSlot) -> void:
	if slot == null:
		return
	_ensure_slot_drone(slot)
	if not is_instance_valid(slot.drone):
		return
	slot.return_remaining = _get_redock_time()
	slot.set_target(null)
	_command_drone_begin_return(slot)

func _update_visual_charge(delta: float) -> void:
	if turret == null or turret.visual_controller == null:
		return
	var sling: DroneBayVisualController = turret.visual_controller as DroneBayVisualController
	if sling != null:
		_advance_sling(sling, delta)
		return
	var interval: float = _get_launch_interval()
	if interval <= 0.0:
		turret.visual_controller.set_charge(1.0)
		return
	var charge_t: float = 1.0 - clamp(_cooldown / interval, 0.0, 1.0)
	turret.visual_controller.set_charge(charge_t)

# Forecast only full launches. A partial slot can still launch immediately on target acquisition.
func _advance_sling(sling: DroneBayVisualController, delta: float) -> void:
	var recovery: float = _get_charge_recovery_rate()
	var remaining: float = INF
	var next_index: int = -1
	for slot: DroneSlot in _drone_slots:
		if not _is_slot_grounded(slot):
			continue
		var wait_time: float = _cooldown
		if slot.charge_remaining < slot.max_charge:
			if recovery <= 0.0:
				continue
			wait_time = maxf(_cooldown, (slot.max_charge - slot.charge_remaining) / recovery)
		# When several slots will be full at cooldown, launch order breaks the tie.
		if wait_time < remaining:
			remaining = wait_time
			next_index = slot.slot_index
			if remaining == _cooldown:
				break
	sling.advance(delta, self, remaining, next_index)

func _first_launchable_slot() -> DroneSlot:
	var partial: DroneSlot = null
	for slot: DroneSlot in _drone_slots:
		if not _is_slot_grounded(slot) or slot.charge_remaining <= 0.0:
			continue
		if not _is_slot_charging(slot):
			return slot
		if partial == null and not slot.must_recharge_full:
			partial = slot
	return partial

func _is_slot_grounded(slot: DroneSlot) -> bool:
	if slot == null:
		return false
	return slot.state == DRONE_STATE_DOCKED or slot.state == DRONE_STATE_CHARGING

func _is_slot_charging(slot: DroneSlot) -> bool:
	if slot == null:
		return false
	return _is_slot_grounded(slot) and slot.charge_remaining < slot.max_charge

func _is_slot_fully_docked(slot: DroneSlot) -> bool:
	if slot == null:
		return false
	return _is_slot_grounded(slot) and slot.charge_remaining >= slot.max_charge

func _should_redock_active_slot(slot: DroneSlot) -> bool:
	if slot == null:
		return false
	if slot.charge_remaining <= 0.0:
		return true
	if slot.charge_remaining >= slot.max_charge:
		return false
	# A lost group choice is not an empty battlefield. Stay idle until the
	# next assignment pass if another contact is still within radio reach.
	return turret.team_id == FireControlState.NO_GROUP or not turret.get_controller().has_target_in_reach(self)

func _get_desired_drone_count() -> int:
	if _drone_bay_weapon == null:
		return 0
	# Drone count is discrete. Floor keeps fractional future modifiers from granting an extra drone early.
	return max(0, int(floor(eff_minion_count)))

func _get_charge_time() -> float:
	return eff_minion_charge_capacity

func _get_charge_recovery_rate() -> float:
	# charge_remaining is measured in "active seconds", so +1.0 per real second is a straightforward baseline.
	return eff_minion_recharge_rate

func _get_redock_time() -> float:
	return max(0.0, _drone_bay_weapon.drone_redock_time) if _drone_bay_weapon != null else 0.0

func _get_launch_interval() -> float:
	if _drone_bay_weapon == null:
		return 0.25
	return max(0.01, _drone_bay_weapon.launch_interval)

func _get_discharge_rate_for_target(target: Node3D) -> float:
	var discharge_rate: float = eff_minion_discharge_rate
	if turret == null or target == null or _drone_bay_weapon == null:
		return max(0.0, discharge_rate)

	var player_effective_range: float = max(1.0, _get_player_effective_range())
	var effective_drone_range: float = max(player_effective_range, get_targeting_range())
	var base_sq: float = player_effective_range * player_effective_range
	var max_sq: float = effective_drone_range * effective_drone_range
	var dist_sq: float = turret.global_position.distance_squared_to(target.global_position)
	if dist_sq <= base_sq:
		return max(0.0, discharge_rate)
	if effective_drone_range <= player_effective_range:
		return max(0.0, discharge_rate)
	if dist_sq <= max_sq:
		discharge_rate *= max(1.0, _drone_bay_weapon.extended_range_discharge_mult)
	return max(0.0, discharge_rate)

func _get_player_effective_range() -> float:
	if turret == null:
		return 0.0
	return max(0.0, turret.get_max_assign_range())

func _get_unmodified_player_assign_range() -> float:
	if turret == null or _drone_bay_weapon == null:
		return 0.0
	if turret.max_range_override > 0.0:
		return turret.max_range_override
	return max(0.0, _drone_bay_weapon.base_range + turret.range_bonus)

func _sync_slot_to_drone(slot: DroneSlot) -> void:
	if slot == null or not is_instance_valid(slot.drone):
		return
	match slot.state:
		DRONE_STATE_ACTIVE:
			slot.drone.command_launch(slot.get_target())
		DRONE_STATE_ATTACKING:
			slot.drone.command_attack(slot.get_target())
		DRONE_STATE_RETURNING:
			slot.drone.command_begin_return()

func _command_drone_launch(slot: DroneSlot, target: Node3D) -> void:
	if slot == null or not is_instance_valid(slot.drone):
		return
	slot.drone.command_launch(target)

func _command_drone_attack(slot: DroneSlot, target: Node3D) -> void:
	if slot == null or not is_instance_valid(slot.drone):
		return
	slot.drone.command_attack(target)

func _command_drone_idle(slot: DroneSlot) -> void:
	if slot == null or not is_instance_valid(slot.drone):
		return
	slot.drone.command_idle()

func _command_drone_begin_return(slot: DroneSlot) -> void:
	if slot == null or not is_instance_valid(slot.drone):
		return
	slot.drone.command_begin_return()

func _command_drone_dock(slot: DroneSlot) -> void:
	if slot == null or not is_instance_valid(slot.drone):
		return
	slot.drone.command_dock()
	slot.drone = null

func override_all_slot_max_charge(next_max_charge: float, preserve_fill_ratio: bool = true) -> void:
	for slot in _drone_slots:
		_apply_slot_max_charge_override(slot, next_max_charge, preserve_fill_ratio)

func override_slot_max_charge(slot_index: int, next_max_charge: float, preserve_fill_ratio: bool = true) -> void:
	if slot_index < 0 or slot_index >= _drone_slots.size():
		return
	var slot: DroneSlot = _drone_slots[slot_index]
	_apply_slot_max_charge_override(slot, next_max_charge, preserve_fill_ratio)

func _apply_slot_max_charge_override(slot: DroneSlot, next_max_charge: float, preserve_fill_ratio: bool) -> void:
	if slot == null:
		return
	var next_max: float = max(0.0, next_max_charge)
	if slot.max_charge <= 0.0:
		slot.max_charge = next_max
		slot.charge_remaining = clamp(slot.charge_remaining, 0.0, slot.max_charge)
		if slot.charge_remaining >= slot.max_charge:
			slot.must_recharge_full = false
		return

	if preserve_fill_ratio:
		var fill_ratio: float = clamp(slot.charge_remaining / max(0.01, slot.max_charge), 0.0, 1.0)
		slot.max_charge = next_max
		slot.charge_remaining = clamp(slot.max_charge * fill_ratio, 0.0, slot.max_charge)
	else:
		slot.max_charge = next_max
		slot.charge_remaining = clamp(slot.charge_remaining, 0.0, slot.max_charge)
	if slot.charge_remaining >= slot.max_charge:
		slot.must_recharge_full = false

func _prime_slots_full_charge() -> void:
	var full_charge: float = _get_charge_time()
	for slot in _drone_slots:
		if slot == null:
			continue
		slot.max_charge = full_charge
		slot.charge_remaining = full_charge
		slot.must_recharge_full = false
		slot.return_remaining = 0.0
		slot.state = DRONE_STATE_DOCKED
		slot.set_target(null)
		if is_instance_valid(slot.drone):
			_command_drone_dock(slot)
