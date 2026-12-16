extends Node3D

const SHIP: PackedScene = preload("res://scenes/ship/ship.tscn")
const CARRIER: ShipDef = preload("res://content/data/ships/drone_carrier.tres")
const PULSE: WeaponDef = preload("res://content/data/weapons/pulse_mk1.tres")
const BEAM: BeamWeaponDef = preload("res://content/data/weapons/particle_beam_mk1.tres")
const Distribution = FireControlState.Distribution
const Priority = FireControlState.Priority

class Contact extends Node3D:
	signal about_to_die(target: Node3D)
	var hull: float
	var shield: float
	var hits: int = 0

	func apply_damage(amount: float, _context: CombatStatContext = null) -> void:
		hits += 1
		hull -= maxf(0.0, amount - shield)
		shield = maxf(0.0, shield - amount)

var _checks: int = 0
var _failures: int = 0
var _rules: FireControlState
var _manager: TurretHardpointManager
var _controller: TurretController
var _guns: Array[PlayerTurret] = []
var _contacts: Array[Contact] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run_checks.call_deferred()

func _run_checks() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Fluxbreak Fire Control Validation" or not OS.get_user_data_dir().replace("\\", "/").contains("/Fluxbreak Validation/"):
		push_error("Use run_fire_control_checks.ps1 with an isolated save.")
		get_tree().quit(2)
		return
	AudioServer.set_bus_mute(0, true)
	var ship: Ship = SHIP.instantiate() as Ship
	ship.freeze = true
	# Step the real controller and weapon runtimes explicitly, including between passes.
	ship.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(ship)
	_manager = ship.hardpoint_manager
	_controller = _manager.get_parent() as TurretController
	_rules = RunState.fire_control
	await _measure_dense_field(1)
	await _measure_dense_field(8)
	await _measure_dense_field(8, true)
	_check_distribution()
	_check_coverage()
	_check_priorities()
	_check_cross_group_damage()
	_check_projectiles()
	_check_beams()
	_check_bays()
	_check_sector_change()
	await _check_live_detector()
	_clear_contacts()
	ship.queue_free()
	for frame: int in range(4):
		await get_tree().process_frame
	print("FIRE_CONTROL_CHECKS combat %s (%d checks, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _equip(weapons: Array[WeaponDef], extra_groups: int = 0, link: bool = false) -> void:
	_clear_contacts()
	_rules.start_run(extra_groups, link)
	_manager.set_weapons(weapons)
	_guns.clear()
	for mount: TurretAssembly in _manager.get_turret_assemblies():
		var gun: PlayerTurret = mount.turret
		_guns.append(gun)
		gun.max_range_override = 0.0
		gun.range_bonus = 0.0
		gun.eff_range_bonus_add = 0.0
		gun.eff_base_accuracy = 1.0
		gun.eff_range_falloff = 0.0
		gun.eff_crit_chance = 0.0
		gun.eff_graze_on_hit = 0.0
		gun.eff_damage_min = 33.0
		gun.eff_damage_max = 33.0
		gun.get_runtime().set_cooldown(0.0)

func _add(distance: float, hull: float, shield: float = 0.0, kind: String = "enemy") -> Contact:
	var contact: Contact = Contact.new()
	contact.hull = hull
	contact.shield = shield
	contact.set_meta("kind", kind)
	contact.add_to_group("targets")
	add_child(contact)
	contact.global_position = _controller.global_position + Vector3.FORWARD * distance
	_contacts.append(contact)
	_controller._on_body_entered(contact)
	return contact

func _clear_contacts() -> void:
	for contact: Contact in _contacts:
		if is_instance_valid(contact):
			contact.free()
	_contacts.clear()

func _assigned(i: int) -> Node3D:
	return _controller.get_assigned_target(_guns[i], _guns[i].team_id)

func _expect_pass(expected: Array[Node3D], label: String) -> void:
	_controller._compute_assignments()
	var actual: Array[Node3D] = []
	for i: int in range(_guns.size()):
		actual.append(_assigned(i))
	_check(actual == expected, label)

func _check_distribution() -> void:
	_equip([PULSE, PULSE, PULSE, PULSE, PULSE], 1)
	var near: Contact = _add(35.0, 100.0)
	var far: Contact = _add(90.0, 100.0)
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.CLOSEST)
	_expect_pass([near, near, near, near, near], "Focus shares one reachable target")
	_rules.set_group_rules(1, Distribution.SPREAD, Priority.CLOSEST)
	_expect_pass([near, far, near, far, near], "Spread balances reuse after exhausting distinct choices")
	_manager.set_fire_group(0, 2)
	_manager.set_fire_group(0, 1)
	_expect_pass([near, far, near, far, near], "Rejoining a group preserves mount order, not registration order")
	_rules.set_group_rules(1, Distribution.SPREAD, Priority.FARTHEST)
	_expect_pass([far, near, far, near, far], "Farthest reverses first choice")
	_expect_pass([far, near, far, near, far], "No rotation on an unchanged field")
	_manager.set_fire_group(1, 2)
	_manager.set_fire_group(3, 2)
	_rules.set_group_rules(2, Distribution.FOCUS, Priority.CLOSEST)
	_expect_pass([far, near, near, near, far], "Focus and Spread are independent even on interleaved mounts")
	# Authored legacy inspector modes must not feed untyped arrays into the shared resolver.
	var mode: TurretController.AssignMode = _controller.assign_mode
	_controller.assign_mode = TurretController.AssignMode.FOCUS_ONE
	_expect_pass([near, near, near, near, near], "Legacy global Focus aggregates typed member arrays")
	_controller.assign_mode = TurretController.AssignMode.FOCUS_PER_TEAM
	_expect_pass([far, near, far, near, far], "Legacy team Focus uses per-team choices")
	_controller.assign_mode = TurretController.AssignMode.FOCUS_PER_TURRET
	_expect_pass([near, far, near, far, near], "Legacy per-turret mode spreads in global mount order")
	_controller.assign_mode = mode

func _check_coverage() -> void:
	_equip([PULSE, PULSE])
	var ordinary: Contact = _add(50.0, 100.0)
	var boss: Contact = _add(160.0, 400.0, 0.0, "boss")
	for gun: PlayerTurret in _guns:
		gun.eff_base_range = 100.0
	_guns[1].eff_range_bonus_add = 100.0
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.DEFAULT)
	_expect_pass([ordinary, ordinary], "Default Focus prefers base coverage")
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.BOSS_FIRST)
	_expect_pass([ordinary, boss], "Boss priority beats coverage, short mount gets its own fallback")
	_controller._on_body_exited(ordinary)
	_expect_pass([null, boss], "An unreachable shared choice cannot mask a null assignment")
	_guns[1].eff_range_bonus_add = 0.0
	_expect_pass([null, null], "A lost range bonus is applied on the next pass")
	_controller._on_body_entered(ordinary)
	_controller._on_body_entered(ordinary)
	_expect_pass([ordinary, ordinary], "Re-entry with only one reachable target")
	_check(_controller.get_live_targets().size() == 2, "Repeated enter does not duplicate a contact")
	# The nearer ship is outside this offset muzzle's base range.
	_guns[0].muzzle.global_position = _controller.global_position + Vector3.FORWARD * 170.0
	_guns[0].range_bonus = 60.0
	_rules.set_group_rules(1, Distribution.SPREAD, Priority.DEFAULT)
	_expect_pass([boss, ordinary], "Default Spread prefers base to extended among unused choices")
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.DEFAULT)
	_expect_pass([ordinary, ordinary], "Equal base coverage favors more total hits before distance")
	_guns[0].range_bonus = 0.0
	_expect_pass([boss, ordinary], "Disjoint reach uses a valid fallback in Default Focus")
	_guns[1].muzzle.global_position = _controller.global_position + Vector3.FORWARD * 130.0
	_expect_pass([boss, boss], "More base coverage beats a nearer ship")
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.CLOSEST)
	_expect_pass([boss, ordinary], "Explicit Closest uses ship distance, not coverage or muzzle distance")

func _check_priorities() -> void:
	_equip([PULSE])
	var ship: Contact = _add(40.0, 60.0)
	var boss: Contact = _add(80.0, 110.0, 15.0, "boss")
	var wreck: Contact = _add(130.0, 50.0, 100.0, "target")
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.STRONGEST)
	_expect_pass([wreck], "Strongest includes neutral shields")
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.BOSS_FIRST)
	_expect_pass([boss], "Boss First uses kind, not raw health")
	boss.hide()
	_expect_pass([ship], "Boss First falls back when no visible boss is eligible")
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.NEUTRAL_FIRST)
	_expect_pass([wreck], "Neutral First selects the wreck")
	wreck.position.z = -1000.0
	_expect_pass([ship], "Neutral First falls back to an ordinary reachable ship")
	wreck.position.z = -130.0
	wreck.shield = 0.0
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.WEAKEST)
	_expect_pass([wreck], "Weakest can choose a damaged neutral")
	wreck.shield = 10.0
	_expect_pass([ship], "Equal combined health prefers ship distance")
	ship.shield = -100.0
	wreck.shield = 5.0
	_expect_pass([wreck], "Negative shields cannot reduce remaining hull in the ranking")
	ship.shield = 0.0
	wreck.shield = 10.0
	wreck.position = ship.position
	_controller._on_body_exited(ship)
	_controller._on_body_entered(ship)
	var first: Contact = ship if ship.get_instance_id() < wreck.get_instance_id() else wreck
	_expect_pass([first], "Exact ties use a stable identity after detector re-entry")

func _check_cross_group_damage() -> void:
	for distribution: Distribution in [Distribution.FOCUS, Distribution.SPREAD]:
		for reversed: bool in [false, true]:
			_equip([PULSE, PULSE, PULSE], 1)
			_manager.set_fire_group(2, 2)
			if reversed:
				# Empty and recreate A so B is evaluated first.
				for i: int in [0, 1]:
					_manager.set_fire_group(i, 2)
				for i: int in [1, 0]:
					_manager.set_fire_group(i, 1)
			_rules.set_group_rules(1, distribution, Priority.WEAKEST)
			_rules.set_group_rules(2, Distribution.FOCUS, Priority.CLOSEST)
			var x: Contact = _add(100.0, 20.0)
			var y: Contact = _add(45.0, 35.0, 10.0)
			var focus: bool = distribution == Distribution.FOCUS
			_expect_pass([x, x if focus else y, y], "A ranks X first; B chooses Y")
			var shot: Projectile = _fire(2)
			if shot == null:
				continue
			shot._physics_process(0.001)
			shot.free()
			_check(y.hull == 12.0 and y.shield == 0.0 and _assigned(0) == x, "B hits through shields; A waits for the next snapshot")
			_controller._physics_process(0.11)
			_check(_assigned(0) == y and _assigned(1) == (y if focus else x) and _assigned(2) == y, "Weakest changes on the next pass, independent of group order")

func _fire(index: int) -> Projectile:
	var before: int = get_child_count()
	_guns[index].get_runtime().physics_process(0.001)
	var shot: Projectile = get_child(-1) as Projectile if get_child_count() > before else null
	_check(shot != null, "Ready projectile weapon fires")
	return shot

func _check_projectiles() -> void:
	_equip([PULSE])
	var near: Contact = _add(40.0, 50.0)
	var far: Contact = _add(85.0, 100.0)
	_controller._compute_assignments()
	var runtime: WeaponRuntime = _guns[0].get_runtime()
	near.hide()
	runtime.physics_process(0.01)
	_check(runtime.get_cooldown() <= 0.0, "Hiding between passes cannot consume a shot")
	near.show()
	_controller._compute_assignments()
	near.position.z = -1500.0
	runtime.physics_process(0.01)
	_check(runtime.get_cooldown() <= 0.0, "Leaving reach between passes cannot consume a shot")
	near.position.z = -40.0
	_controller._compute_assignments()
	var shot: Projectile = _fire(0)
	var cooldown: float = runtime.get_cooldown()
	get_tree().paused = true
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.FARTHEST)
	get_tree().paused = false
	_controller._physics_process(0.001)
	_check(_assigned(0) == far and runtime.get_cooldown() == cooldown, "First resume frame uses final edits without a cooldown refund")
	if shot != null:
		_check(shot._get_target() == near, "A shot already in flight is not redirected")
		shot.free()
	far.about_to_die.emit(far)
	_check(_assigned(0) == null, "Death clears the assignment before tree exit")
	_expect_pass([near], "Death removes the contact from future passes")
	near.queue_free()
	_check(_assigned(0) == null, "Queued destruction is invalid before tree exit")
	_expect_pass([null], "Zero live targets clears the group")

func _check_beams() -> void:
	_equip([BEAM, BEAM])
	var near: Contact = _add(45.0, 1000.0)
	var mid: Contact = _add(70.0, 1000.0)
	var far: Contact = _add(115.0, 1000.0)
	var first: BeamWeaponRuntime = _guns[0].get_runtime() as BeamWeaponRuntime
	var second: BeamWeaponRuntime = _guns[1].get_runtime() as BeamWeaponRuntime
	for step: int in range(16):
		_controller._compute_assignments()
		first.physics_process(0.10)
		second.physics_process(0.10)
	_check(near.hits > 0 and mid.hits > 0 and far.hits == 0 and first.get_ramp_stacks() > 0, "Two starting beams deliver damage on a static three-target field with only A")
	var stacks: int = first.get_ramp_stacks()
	get_tree().paused = true
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.FARTHEST)
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.CLOSEST)
	get_tree().paused = false
	# A mounted weapon can process before the controller in the scene tree.
	first.physics_process(0.01)
	second.physics_process(0.01)
	_check(first.get_locked_target() == near and first.get_ramp_stacks() == stacks, "Final same-target edit keeps existing stacks")
	_check(second.get_locked_target() == near and second.get_lock_state() == BeamWeaponRuntime.LockState.ACQUIRING and second.get_ramp_stacks() == 0, "Changing a ramped assignment interrupts the lock before the next tick")
	second.physics_process(0.2)
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.FARTHEST)
	_controller._compute_assignments()
	second.physics_process(0.01)
	_check(second.get_locked_target() == far and second.get_lock_progress() < 0.1, "Changing an acquiring beam starts acquisition over")
	var progress: float = second.get_lock_progress()
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.STRONGEST)
	_controller._compute_assignments()
	second.physics_process(0.01)
	_check(second.get_locked_target() == far and second.get_lock_progress() > progress, "Same assignment continues acquisition")
	second.physics_process(0.5)
	second.physics_process(0.5)
	_check(far.hits == 1 and second.get_ramp_stacks() > 0, "The new target takes damage after reacquisition")
	_controller._on_body_exited(far)
	second.physics_process(0.5)
	_check(far.hits == 1 and second.get_locked_target() == null and second.get_ramp_stacks() == 0, "Detector exit clears beam progress and prevents stale ticks")
	_equip([PULSE, BEAM], 1)
	near = _add(45.0, 50.0)
	far = _add(115.0, 100.0)
	_expect_pass([near, far], "A beam takes its normal Spread turn in a mixed group")
	_manager.set_fire_group(1, 2)
	_rules.set_group_rules(2, Distribution.FOCUS, Priority.WEAKEST)
	_expect_pass([near, near], "A single-member beam group shares eligible targets with other groups")
	far.hull = 10.0
	_expect_pass([near, far], "An isolated beam is still not sticky when health changes")

func _check_bays() -> void:
	var weapons: Array[WeaponDef] = []
	for mount: MountLoadoutDef in CARRIER.loadout.mounts:
		weapons.append(mount.weapon)
	weapons.append(PULSE)
	for linked: bool in [false, true]:
		_equip(weapons, 0, linked)
		var near: Contact = _add(35.0, 100.0)
		var mid: Contact = _add(70.0, 120.0)
		var wreck: Contact = _add(95.0, 10.0, 0.0, "target")
		if linked:
			_expect_pass([near, mid, wreck], "Each linked bay takes one Spread turn, not one per drone")
		else:
			_expect_pass([null, null, near], "Autonomous bays do not participate in group allocation")
		var bay: DroneBayWeaponRuntime = _guns[0].get_runtime() as DroneBayWeaponRuntime
		var other: DroneBayWeaponRuntime = _guns[1].get_runtime() as DroneBayWeaponRuntime
		for runtime: DroneBayWeaponRuntime in [bay, other]:
			runtime.physics_process(0.01)
			runtime.physics_process(0.01)
		_check(bay.get_active_targets() == [near if linked else wreck] and other.get_active_targets() == [mid if linked else wreck], "Roman's two bays follow group choices only with Command Link")
		if not linked:
			_controller._on_body_exited(wreck)
			bay.physics_process(0.01)
			_check(bay.get_active_targets() == [near], "Autonomous drones reacquire the weakest remaining target")
			continue
		_rules.set_group_rules(1, Distribution.FOCUS, Priority.NEUTRAL_FIRST)
		_controller._compute_assignments()
		bay.physics_process(1.0)
		bay.physics_process(0.01)
		_check(bay.get_active_targets() == [near, wreck], "A new launch follows the group without redirecting the engaged drone")
		_controller._on_body_exited(near)
		bay.physics_process(0.01)
		_check(bay.get_active_targets() == [wreck, wreck], "Lost contacts reacquire using the bay choice")
		wreck.position.z = -300.0
		bay.eff_minion_radio_range = 350.0
		_controller._compute_assignments()
		_check(_assigned(0) == wreck and _assigned(1) == mid, "Only the bay with extended radio can reach the neutral")
		var before: float = bay.get_slot_charge_values()[0]
		bay.physics_process(0.25)
		var cost: float = before - bay.get_slot_charge_values()[0]
		var definition: DroneBayWeaponDef = _guns[0].get_weapon() as DroneBayWeaponDef
		_check(is_equal_approx(cost, 0.25 * bay.eff_minion_discharge_rate * definition.extended_range_discharge_mult), "Extended radio preserves the discharge multiplier")
		bay.override_all_slot_max_charge(0.1)
		bay.physics_process(0.2)
		_check(bay.get_returning_drone_count() == 2, "Exhaustion sends engaged drones home")
		_controller._on_body_exited(wreck)
		_controller._on_body_exited(mid)
		_controller._compute_assignments()
		bay.physics_process(definition.drone_redock_time + 0.1)
		bay.physics_process(0.05)
		_check(bay.get_returning_drone_count() == 0 and bay.get_slot_charge_values()[0] < 0.1, "A spent slot redocks and must recharge")
		bay.physics_process(0.1)
		_check(is_equal_approx(bay.get_slot_charge_values()[0], 0.1) and bay.get_active_targets().is_empty(), "No target does not prevent recharge or cause discharge")
		_controller._on_body_entered(mid)
		_controller._compute_assignments()
		bay.physics_process(1.0)
		bay.physics_process(0.01)
		_check(bay.get_active_targets().has(mid), "A returning contact is acquired after recharge")
		_controller._on_body_exited(mid)
		bay.physics_process(0.01)
		_check(bay.get_active_targets().is_empty(), "A lost target with no replacement ends every attack")

	_equip([weapons[0]], 0, true)
	var idle: DroneBayWeaponRuntime = _guns[0].get_runtime() as DroneBayWeaponRuntime
	var full_charge: float = idle.get_slot_charge_values()[0]
	idle.physics_process(0.01)
	idle.physics_process(0.1)
	_check(idle.get_active_drone_count() == 1 and idle.get_active_targets().is_empty() and idle.get_slot_charge_values()[0] == full_charge, "Full drones launch without a target and idle without draining")
	var radio: Contact = _add(300.0, 100.0)
	idle.eff_minion_radio_range = 350.0
	_controller._compute_assignments()
	idle.physics_process(0.01)
	_check(idle.get_active_targets() == [radio], "An idle deployed drone can acquire a radio-only contact")
	idle.eff_minion_radio_range = 0.0
	idle.physics_process(0.01)
	_check(idle.get_active_targets().is_empty(), "A lost radio bonus invalidates an engagement before the next group pass")

	_equip([weapons[0]], 0, true)
	var active: DroneBayWeaponRuntime = _guns[0].get_runtime() as DroneBayWeaponRuntime
	var old: Contact = _add(40.0, 100.0)
	var backup: Contact = _add(80.0, 100.0)
	_controller._compute_assignments()
	for frame: int in range(3):
		active.physics_process(0.01)
	old.about_to_die.emit(old)
	for frame: int in range(8):
		_controller._physics_process(1.0 / 60.0)
		active.physics_process(1.0 / 60.0)
	_check(active.get_active_targets() == [backup] and active.get_returning_drone_count() == 0, "A partially discharged drone can reacquire after its bay's preferred contact dies between passes")
	backup.about_to_die.emit(backup)
	active.physics_process(0.01)
	active.physics_process(0.01)
	_check(active.get_returning_drone_count() == 1, "A partially discharged drone still returns when no eligible contact remains")

func _check_sector_change() -> void:
	_equip([PULSE])
	GameFlow.start_new_run(PracticeRunFactory.create_run(&"machines", false))
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.FARTHEST)
	var old: Contact = _add(80.0, 120.0)
	_expect_pass([old], "Old sector target acquired")
	var routes: Array[SectorRouteDef] = GameFlow.get_current_stage().get_gateway_routes()
	_check(GameFlow.advance_to_next_stage(routes[0].get_destination_id()), "Advance a real campaign route with an equipped ship")
	_expect_pass([null], "Sector transition drops old contacts before queued scene cleanup")
	var next: Contact = _add(50.0, 120.0)
	_add(25.0, 120.0)
	_expect_pass([next], "The new sector uses the retained group policy")
	next.free()
	_check(_assigned(0) == null, "Tree exit clears a selected reference")
	GameFlow.abandon_run()

func _check_live_detector() -> void:
	# Let Godot drive detection, assignment and both weapon runtimes, without
	# directly injecting contacts or calling any controller update methods.
	_equip([BEAM, BEAM], 1)
	_controller.process_mode = Node.PROCESS_MODE_PAUSABLE
	for gun: PlayerTurret in _guns:
		gun.process_mode = Node.PROCESS_MODE_PAUSABLE
	_manager.set_fire_group(1, 2)
	_rules.set_group_rules(1, Distribution.FOCUS, Priority.BOSS_FIRST)
	_rules.set_group_rules(2, Distribution.FOCUS, Priority.NEUTRAL_FIRST)
	var definition: EnemyDef = load("res://content/data/enemies/machine_boss_1_mk1.tres") as EnemyDef
	var boss: EnemyBoss = definition.actor_scene.instantiate() as EnemyBoss
	boss.freeze = true
	boss.configure_enemy(definition, EnemySpawnContext.from_enemy_def(definition))
	boss.position = Vector3(0.0, 0.0, -250.0)
	add_child(boss)
	var wreck: TargetObject = preload("res://scenes/targets/target_object.tscn").instantiate() as TargetObject
	wreck.freeze = true
	wreck.configure_target(load("res://content/data/targets/wreck_medium.tres") as TargetDef)
	wreck.position = Vector3(0.0, 0.0, -80.0)
	add_child(wreck)
	var first: BeamWeaponRuntime = _guns[0].get_runtime() as BeamWeaponRuntime
	var second: BeamWeaponRuntime = _guns[1].get_runtime() as BeamWeaponRuntime
	for frame: int in range(12):
		await get_tree().physics_frame
	_check(first.get_locked_target() == boss and second.get_locked_target() == wreck, "Live detector recognizes the actual Machine boss and wreck")
	get_tree().paused = true
	var before: float = first.get_lock_progress()
	_manager.set_fire_group(0, 2)
	await get_tree().physics_frame
	_check(first.get_locked_target() == boss and first.get_lock_progress() == before, "Paused membership edits cannot tick combat")
	get_tree().paused = false
	await get_tree().physics_frame
	_check(first.get_locked_target() == wreck and second.get_locked_target() == wreck, "Both live beams use the final group on the first resumed frame")
	wreck.queue_free()
	for frame: int in range(9):
		await get_tree().physics_frame
	_check(first.get_locked_target() == boss and second.get_locked_target() == boss, "Both beams reacquire after actual scene removal")
	boss.queue_free()

# 60 passes and 360 headless physics frames. No wall-clock thresholds in correctness tests.
func _measure_dense_field(group_count: int, mixed: bool = false) -> void:
	_equip([BEAM, BEAM, BEAM, BEAM, BEAM, BEAM, BEAM, BEAM], 9)
	for i: int in range(_guns.size()):
		_manager.set_fire_group(i, 1 + i % group_count)
		if mixed:
			var priority: Priority = Priority.values()[i % Priority.size()]
			_rules.set_group_rules(i + 1, Distribution.FOCUS if i % 2 else Distribution.SPREAD, priority)
	for i: int in range(200):
		var rank: int = (i * 73) % 200
		var kind: String = "boss" if rank == 100 else ("target" if rank % 5 == 0 else "enemy")
		# Keep Strongest stable even after a full six seconds of ramped damage.
		_add(40.0 + float(rank), 100000.0 + float(rank) * 10000.0, 200.0, kind)
	for warmup: int in range(5):
		_controller._compute_assignments()
	await get_tree().physics_frame
	var passes: Array[int] = []
	var frames: Array[int] = []
	var locked: int = 0
	for frame: int in range(360):
		var started: int = Time.get_ticks_usec()
		if frame % 6 == 0:
			_controller._compute_assignments()
			passes.append(Time.get_ticks_usec() - started)
		for gun: PlayerTurret in _guns:
			var beam: BeamWeaponRuntime = gun.get_runtime() as BeamWeaponRuntime
			beam.physics_process(1.0 / 60.0)
			if beam.get_lock_state() == BeamWeaponRuntime.LockState.LOCKED:
				locked += 1
		await get_tree().physics_frame
		frames.append(Time.get_ticks_usec() - started)
	passes.sort()
	frames.sort()
	var hits: int = 0
	for contact: Contact in _contacts:
		hits += contact.hits
	print("DENSE groups=%d mixed=%s pass_us(p50/p95)=%d/%d frame_us(p50/p95)=%d/%d locked=%d/2880 damage_ticks=%d" % [group_count, mixed, passes[30], passes[56], frames[180], frames[341], locked, hits])
	_check(locked >= 2640 and hits >= 80, "No stationary beam starvation across %d group(s)" % group_count)

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: ", message)
