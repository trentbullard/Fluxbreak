extends Node3D

const JetStream = preload("res://scripts/vfx/jet_stream.gd")
const SHIP_SCENE: PackedScene = preload("res://scenes/ship/ship.tscn")
const SHIPS: Array[ShipDef] = [
	preload("res://content/data/ships/starter_fighter.tres"),
	preload("res://content/data/ships/heavy_bruiser.tres"),
	preload("res://content/data/ships/drone_carrier.tres"),
	preload("res://content/data/ships/shrike.tres"),
	preload("res://content/data/ships/meridian.tres"),
]

var _ship: Ship
var _failures: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_checks")

func _run_checks() -> void:
	var project_name: String = ProjectSettings.get_setting("application/config/name", "")
	if project_name not in ["Fluxbreak Bluewake Validation", "Fluxbreak Menu Validation"]:
		push_error("Bluewake checks require an isolated validation project.")
		get_tree().quit(2)
		return

	# Explicitly provide a legacy emitter even if all ships later opt into Bluewake.
	var definition: ShipDef = SHIPS[0].duplicate(false) as ShipDef
	var fallback: ShipVisualDef = definition.visuals.duplicate(false) as ShipVisualDef
	var legacy: ShipThrusterDef = fallback.thrusters[0].duplicate(false) as ShipThrusterDef
	legacy.particles_scene = preload("res://scenes/ship/thruster_particles.tscn")
	fallback.thrusters = [legacy]
	fallback.bluewake_profile = null
	definition.visuals = fallback
	_ship = SHIP_SCENE.instantiate() as Ship
	_ship.ship_override = definition
	_ship.pilot_override = PilotDef.new()
	_ship.freeze = true
	_ship.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_ship)
	_check_fallback()

	# Check the actual fleet first. Synthetic profiles below exercise optional settings.
	for hull: ShipDef in SHIPS:
		_ship._apply_ship_visuals(hull.visuals)
		await get_tree().process_frame
		_check_installed(hull)

	var counts: Array[int] = [3, 0, 1, 2, 5]
	var previous: JetStream
	for index: int in SHIPS.size():
		var visuals: ShipVisualDef = SHIPS[index].visuals.duplicate(false) as ShipVisualDef
		var profile: BluewakeProfile = BluewakeProfile.new()
		profile.expansion_count = counts[index]
		if index > 0:
			profile.expansion_arc_degrees = 360.0
		visuals.bluewake_profile = profile
		_ship._apply_ship_visuals(visuals)
		await get_tree().process_frame
		_check(not is_instance_valid(previous), "Old jets must be freed on ship changes")
		_check(_ship._runtime_thruster_particles.is_empty(), "Bluewake must replace legacy particles")
		_check(_ship._runtime_jets.size() == visuals.thrusters.size(), "One jet per socket: " + SHIPS[index].display_name)
		for jet: JetStream in _ship._runtime_jets:
			_check_jet(jet, counts[index])
			previous = jet
		if index == 0 and is_instance_valid(previous):
			_check_throttle(previous)

	_check_custom_nozzle(fallback)
	_ship._apply_ship_visuals(fallback)
	await get_tree().process_frame
	_check(not is_instance_valid(previous), "Returning to particles must free Bluewake")
	_check_fallback()
	_ship.queue_free()
	await get_tree().process_frame
	print("BLUEWAKE_CHECKS: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _check_installed(hull: ShipDef) -> void:
	var profile: BluewakeProfile = hull.visuals.bluewake_profile
	var label: String = hull.display_name + ": "
	_check(profile != null, label + "Bluewake is installed")
	if profile == null:
		return
	var root: Node3D = _ship._runtime_layout_root
	var sockets: Node3D = root.get_node(hull.visuals.thrusters_root_path) as Node3D
	_check(_ship._runtime_thruster_particles.is_empty(), label + "no duplicate legacy exhaust")
	_check(_ship._runtime_jets.size() == sockets.get_child_count(), label + "one jet per engine")
	var positions: Array[Vector3] = []
	for socket: Node3D in sockets.get_children():
		var jet: JetStream = socket.get_node_or_null(^"JetStream") as JetStream
		_check(jet != null, label + String(socket.name) + " has an attached jet")
		if jet == null:
			continue
		var pos: Vector3 = root.to_local(jet.global_position)
		_check(jet.position.is_zero_approx() and pos.z > 0.0 and not positions.has(pos), label + "distinct aft mount without a hidden offset")
		positions.append(pos)
		_check_jet(jet, profile.expansion_count)
	if not _ship._runtime_jets.is_empty():
		_check_throttle(_ship._runtime_jets[0])

func _check_custom_nozzle(fallback: ShipVisualDef) -> void:
	var visuals: ShipVisualDef = fallback.duplicate(false) as ShipVisualDef
	var marker: ShipThrusterDef = fallback.thrusters[0].duplicate(false) as ShipThrusterDef
	marker.use_marker_basis = true
	marker.scale_multiplier = 0.5
	visuals.thrusters = [marker]
	var profile: BluewakeProfile = BluewakeProfile.new()
	profile.size_scale = 1.5
	profile.nozzle_aspect = 2.0
	profile.flame_length = 6.0
	profile.expansion_count = 8
	profile.expansion_arc_degrees = 360.0
	profile.heat_distortion = 0.0
	profile.trail_length = 0.0
	visuals.bluewake_profile = profile
	_ship._apply_ship_visuals(visuals)
	if _ship._runtime_jets.is_empty():
		_check(false, "Custom nozzle must be mounted")
		return
	var jet: JetStream = _ship._runtime_jets[0]
	var gas: Node3D = jet.get_node("Bluewake/Gas") as Node3D
	var core: Node3D = gas.get_child(0) as Node3D
	_check(jet.basis.is_equal_approx(Basis.IDENTITY), "Optional marker basis must be respected")
	_check(gas.get_child_count() == 9, "Full ring has eight outlets plus a central cone")
	_check(is_equal_approx(core.basis.z.length(), 3.0), "Marker scale multiplies the configured length")
	_check(is_equal_approx(core.basis.y.length(), 1.28 * 0.75), "Marker scale and profile size set the cone height")
	_check(is_equal_approx(core.basis.x.length(), 2.0 * core.basis.y.length()), "A slot can widen the cone independently of height and length")
	_check(jet.material_override == jet._light, "Zero heat must skip refraction")
	_check(is_zero_approx(jet._light.get_shader_parameter(&"brightness")), "Zero length must suppress the wake")

func _check_jet(jet: JetStream, count: int) -> void:
	var aft: Vector3 = _ship._runtime_layout_root.global_basis.z.normalized()
	_check(jet.global_basis.z.normalized().is_equal_approx(aft), "Marker rotation must not redirect the default plume")
	var gas: Node3D = jet.get_node("Bluewake/Gas") as Node3D
	_check(gas.get_child_count() == count + 1, "One main cone plus %d gas outlets" % count)
	var axes: Array[Vector3] = []
	for part: Node3D in gas.get_children():
		var axis: Vector3 = part.basis.z.normalized()
		for other: Vector3 in axes:
			_check(not axis.is_equal_approx(other), "Each gas outlet must have a distinct direction")
		axes.append(axis)

func _check_throttle(jet: JetStream) -> void:
	Input.action_press(&"thrust")
	_step()
	var cruise: float = jet._power
	Input.action_press(&"boost")
	_step()
	_check(cruise > 0.0 and jet._power > cruise, "Boost should brighten the cruising plume")
	Input.action_release(&"boost")
	Input.action_press(&"reverse")
	_step()
	_check(jet._power < 0.01, "Opposing thrust inputs must cut the rear plume")
	Input.action_release(&"reverse")
	Input.action_release(&"thrust")

func _step() -> void:
	for frame: int in 24:
		_ship._physics_process(1.0 / 60.0)

func _check_fallback() -> void:
	_check(_ship._runtime_jets.is_empty(), "No profile must mean no Bluewake nodes")
	_check(_ship._runtime_thruster_particles.size() == 1, "Legacy particle emitter must remain usable")

func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		push_error(description)
