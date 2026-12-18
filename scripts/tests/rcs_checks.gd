extends Node3D

## Exercise the real rigid-body callback, not a simulated sequence of raw inputs.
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
	call_deferred("_run_checks")

func _run_checks() -> void:
	var project_name: String = ProjectSettings.get_setting("application/config/name", "")
	if project_name not in ["Fluxbreak RCS Validation", "Fluxbreak Menu Validation"]:
		push_error("RCS checks require an isolated validation project.")
		get_tree().quit(2)
		return

	get_tree().paused = false
	_ship = SHIP_SCENE.instantiate() as Ship
	_ship.ship_override = SHIPS[0]
	_ship.pilot_override = PilotDef.new()
	_ship.freeze = true
	add_child(_ship)
	for child: String in ["MouseFlightController", "ControllerFlightController", "TurretController"]:
		_ship.get_node(child).process_mode = Node.PROCESS_MODE_DISABLED

	await _start()
	_check(_ship.get_rcs_linear_effort().is_zero_approx(), "Idle translation")
	_check(_ship.get_rcs_angular_effort().is_zero_approx(), "Idle rotation")
	_check_plumes(Vector3.ZERO)
	await _check_translation()
	await _check_rotation()
	# Fixed-FPS checks can finish before the next real mixer callback.
	await PauseManager.wait_for_audio_release(_ship.release_flight_audio())
	_reset()
	_check(_ship.get_rcs_linear_effort().is_zero_approx(), "Reset clears linear commands")
	_check(_ship.get_rcs_angular_effort().is_zero_approx(), "Reset clears angular commands")
	_check_plumes(Vector3.ZERO)
	for definition: ShipDef in SHIPS:
		_ship._apply_ship_visuals(definition.visuals)
		await _start(Vector3.RIGHT * 80.0)
		_check_plumes(Vector3.RIGHT)
		_reset()

	_ship.queue_free()
	await get_tree().process_frame
	print("RCS_CHECKS: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _check_translation() -> void:
	for direction: float in [-1.0, 1.0]:
		await _start(Vector3(80.0, -70.0, -45.0) * direction)
		var effort: Vector3 = _ship.get_rcs_linear_effort()
		_check(effort.sign() == Vector3(-1.0, 1.0, 1.0) * direction, "Assist opposes drift on all axes")
		_check(effort.clamp(-Vector3.ONE, Vector3.ONE) == effort, "Linear effort is normalized")

	Input.action_press(&"thrust")
	await _start()
	_check(_ship.linear_velocity.z < 0.0 and _ship.get_rcs_linear_effort().is_zero_approx(), "Main propulsion is not RCS")
	await _start(Vector3.FORWARD * (_ship.eff_max_speed_forward * 1.5))
	_check(_ship.get_rcs_linear_effort().is_zero_approx(), "Forced forward cap reduction is not reverse thrust")
	Input.action_release(&"thrust")
	Input.action_press(&"reverse")
	await _start()
	_check(_ship.get_rcs_linear_effort().z > 0.0, "Reverse commands +Z")
	_check_plumes(Vector3.FORWARD)
	await _start(Vector3.BACK * (_ship.eff_max_speed_reverse * 1.5))
	_check(_ship.get_rcs_linear_effort().z >= 0.0, "Reverse overspeed cannot request forward jets")
	Input.action_release(&"reverse")

	# Suppress active X braking only. Passive drag still changes world velocity.
	var lateral: float = _ship.lateral_brake_accel
	var bonus: float = _ship.no_throttle_turn_assist_bonus
	_ship.lateral_brake_accel = 0.0
	_ship.no_throttle_turn_assist_bonus = 0.0
	await _start(Vector3.RIGHT * 80.0)
	_check(_ship.linear_velocity.x > 0.0 and _ship.linear_velocity.x < 80.0, "Passive drag reduces drift")
	_check(_ship.get_rcs_linear_effort().is_zero_approx(), "Drag alone is not propulsion")
	_ship.lateral_brake_accel = lateral
	_ship.no_throttle_turn_assist_bonus = bonus

func _check_rotation() -> void:
	_reset()
	_ship.set_target_angular_rates(Vector3.UP * 1.5)
	_ship.freeze = false
	await _frames(4)
	_check(_ship.get_rcs_angular_effort().y > 0.0, "Yaw accelerates in the requested direction")
	_check_yaw(1.0)
	await _frames(22)
	_check(_ship.angular_velocity.y > 1.0 and _ship.get_rcs_angular_effort().length_squared() < 0.000001, "Steady rotation is not propulsion")
	_check_plumes(Vector3.ZERO)
	_ship.set_target_angular_rates(Vector3.ZERO)
	await _frames(4)
	_check(_ship.get_rcs_angular_effort().y < 0.0, "Yaw arrest fires the opposite group")
	_check_yaw(-1.0)

func _check_yaw(direction: float) -> void:
	var lit: int = 0
	for node: Node in _ship._runtime_layout_root.get_node(^"RCS").get_children():
		var port: Marker3D = node as Marker3D
		if port != null and port.get_node(^"Plume").visible:
			lit += 1
			var moment: Vector3 = port.position.cross(-port.basis.z)
			_check(direction * moment.y > 0.0, "Active ports agree with yaw direction")
	_check(lit >= 2, "Rotation lights opposing outlets")

func _check_plumes(exhaust: Vector3) -> void:
	var root: Node3D = _ship._runtime_layout_root.get_node_or_null(^"RCS") as Node3D
	_check(root != null, "Hull has RCS markers")
	if root == null:
		return
	var lit: bool = false
	for marker: Node in root.get_children():
		if marker is Marker3D:
			var plume: MeshInstance3D = marker.get_node_or_null(^"Plume") as MeshInstance3D
			_check(plume != null, "Plume mounted on " + String(marker.name))
			if plume != null and plume.visible:
				lit = true
				_check(marker.basis.z.normalized().dot(exhaust) > 0.0, "Exhaust faces opposite the reaction")
	_check(lit == (exhaust != Vector3.ZERO), "Plume activity matches effort")

func _reset() -> void:
	_ship.freeze = true
	_ship.reset_for_stage_transition()
	_ship.set_target_angular_rates(Vector3.ZERO)

func _start(velocity: Vector3 = Vector3.ZERO) -> void:
	_reset()
	_ship.linear_velocity = velocity
	_ship.freeze = false
	await _frames(6)

func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().physics_frame

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
