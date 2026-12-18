extends Node3D

## Send physical input events through the project's InputMap and both flight
## controllers. Observe the live rigid body and the actual maneuvering jets.
const SHIP_SCENE: PackedScene = preload("res://scenes/ship/ship.tscn")
const FIGHTER: ShipDef = preload("res://content/data/ships/starter_fighter.tres")
const HULLS: Array[ShipDef] = [
	FIGHTER,
	preload("res://content/data/ships/heavy_bruiser.tres"),
	preload("res://content/data/ships/drone_carrier.tres"),
	preload("res://content/data/ships/shrike.tres"),
	preload("res://content/data/ships/meridian.tres"),
]

var _ship: Ship
var _checks: int = 0
var _failures: int = 0

func _ready() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Fluxbreak Strafe Validation":
		push_error("Strafe checks require an isolated Fluxbreak Strafe Validation project.")
		get_tree().quit(2)
		return
	get_tree().paused = false
	_ship = SHIP_SCENE.instantiate() as Ship
	_ship.ship_override = FIGHTER
	_ship.pilot_override = PilotDef.new()
	_ship.get_node(^"MouseFlightController").lock_mouse_on_start = false
	_ship.get_node(^"TurretController").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_ship)
	await _check_keyboard()
	await _check_stick()
	await _check_limits()
	await _check_combined_flight()
	await PauseManager.wait_for_audio_release(_ship.release_flight_audio())
	_ship.queue_free()
	await get_tree().process_frame
	print("STRAFE_CHECKS: %s (%d checks, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _check_keyboard() -> void:
	await _frames(120)
	_key(KEY_D, true)
	await _frames(48)
	_check(_ship.position.x > 0.0 and _ship.linear_velocity.x > 35.0, "D accelerates right from prolonged idle")
	_check(_ship.angular_velocity.is_zero_approx() and _ship.basis.is_equal_approx(Basis.IDENTITY), "Strafing alone does not steer or bank")
	_check(_ship.get_rcs_linear_effort().x > 0.99 and _lit(^"ForeSidePort/Plume"), "Right strafe fires port jets")
	_key(KEY_D, false)
	await _frames(9)
	_check(_ship.linear_velocity.x > 0.0 and _ship.get_rcs_linear_effort().x < 0.0, "Assist brakes before drift has stopped")
	_check(_lit(^"ForeSideStarboard/Plume") and not _lit(^"ForeSidePort/Plume"), "Braking switches jet banks")
	await _frames(24)
	_check(_ship.linear_velocity.is_zero_approx() and _ship.get_rcs_linear_effort().is_zero_approx(), "Assist settles without overshoot")
	_key(KEY_A, true)
	_key(KEY_D, true)
	await _frames(6)
	_check(_ship.linear_velocity.is_zero_approx(), "Opposing keys cancel")
	_key(KEY_D, false)
	await _frames(12)
	_check(_ship.linear_velocity.x < 0.0, "A strafes left")
	_key(KEY_A, false)

func _check_stick() -> void:
	_ship.reset_for_stage_transition()
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	_axis(JOY_AXIS_RIGHT_X, -0.15)
	await _frames(8)
	_check(_ship.linear_velocity.is_zero_approx() and _ship.angular_velocity.is_zero_approx(), "Stick noise and right Y do not move the ship")
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_axis(JOY_AXIS_RIGHT_X, 0.6)
	await _frames(24)
	_check(absf(_ship.get_rcs_linear_effort().x - 0.5) < 0.01, "Right stick preserves proportional thrust after deadzone")
	_check(_ship.linear_velocity.x > 10.0 and _ship.linear_velocity.x < 15.0, "Partial stick produces partial acceleration")
	_check(_ship.angular_velocity.is_zero_approx(), "Right stick does not steer")
	_axis(JOY_AXIS_RIGHT_X, -1.0)
	await _frames(5)
	_check(_ship.linear_velocity.x > 0.0 and _ship.get_rcs_linear_effort().x < -0.99, "Reversal changes thrust before momentum")
	await _frames(20)
	_check(_ship.linear_velocity.x < 0.0, "Full left stick crosses zero")
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _frames(24)
	_check(_ship.linear_velocity.is_zero_approx(), "Recentered stick restores assist")
	_ship.reset_for_stage_transition()
	_ship.rotation.z = PI / 2.0
	get_tree().paused = true
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(6)
	_check(_ship.linear_velocity.is_zero_approx(), "Controller input cannot move a paused ship")
	get_tree().paused = false
	await _frames(16)
	_check(_ship.linear_velocity.normalized().is_equal_approx(Vector3.UP), "Strafe follows a rolled ship's local right axis")
	_axis(JOY_AXIS_RIGHT_X, 0.0)

func _check_limits() -> void:
	_key(KEY_D, true)
	for hull: ShipDef in HULLS:
		_ship.reset_for_stage_transition()
		_ship.ship_override = hull
		_ship.reconfigure_from_selected_pilot()
		await _frames(16)
		var start_speed: float = _ship.linear_velocity.x
		await _frames(1)
		var acceleration: float = (_ship.linear_velocity.x - start_speed) * Engine.physics_ticks_per_second
		_check(absf(acceleration - hull.accel_lateral) < 2.0, "%s applies its own strafe acceleration" % hull.id)
		await _frames(145)
		_check(is_equal_approx(_ship.linear_velocity.x, hull.max_speed_lateral), "%s reaches its lateral speed limit" % hull.id)
		var effort: float = _ship.get_rcs_linear_effort().x
		_check(effort > 0.0 and effort < 1.0, "%s only replaces drag losses at the cap" % hull.id)
	_ship.ship_override = FIGHTER
	_ship.reconfigure_from_selected_pilot()
	_ship.reset_for_stage_transition()
	_ship.linear_velocity = Vector3.RIGHT * 150.0
	await _frames(5)
	_check(_ship.linear_velocity.x > FIGHTER.max_speed_lateral and is_zero_approx(_ship.get_rcs_linear_effort().x), "No snap or spurious jets on overspeed")
	_ship.reset_for_stage_transition()
	_check(_ship.try_apply_tether_slow(self, 0.65, 3.0, 600.0), "Tether attaches")
	await _frames(20)
	_check(_ship.linear_velocity.x > 11.0 and _ship.linear_velocity.x < 16.0, "Tether reduces strafe acceleration")
	await _frames(120)
	_check(is_equal_approx(_ship.linear_velocity.x, FIGHTER.max_speed_lateral * 0.65), "Tether scales the strafe cap")
	_key(KEY_D, false)

func _check_combined_flight() -> void:
	_ship.reset_for_stage_transition()
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(24)
	var normal: Vector3 = _ship.linear_velocity
	_check(normal.x > 20.0 and normal.z < -30.0 and is_zero_approx(normal.y), "Trigger and strafe work together")
	_ship.reset_for_stage_transition()
	_button(JOY_BUTTON_A, true)
	await _frames(24)
	_check(absf(_ship.linear_velocity.x - normal.x) < 2.0 and _ship.linear_velocity.z < normal.z * 1.2, "Boost only increases main thrust")
	_button(JOY_BUTTON_A, false)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_ship.reset_for_stage_transition()
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _frames(12)
	var local_velocity: Vector3 = _ship.basis.inverse() * _ship.linear_velocity
	_check(local_velocity.z > 0.0 and local_velocity.x > 0.0 and _ship.angular_velocity.z > 0.0, "Reverse trigger and shoulder roll work during strafe")
	_button(JOY_BUTTON_LEFT_SHOULDER, false)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_ship.reset_for_stage_transition()
	_axis(JOY_AXIS_LEFT_X, -1.0)
	await _frames(22)
	_check(_ship.angular_velocity.y > 0.0 and _ship.get_rcs_linear_effort().x > 0.99, "Left stick turns while right stick commands strafe")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_RIGHT_X, 0.0)

func _lit(path: NodePath) -> bool:
	return _ship._runtime_layout_root.get_node(^"RCS").get_node(path).visible

func _axis(axis: JoyAxis, value: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.device = 2
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _button(button: JoyButton, pressed: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.device = 2
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _key(code: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().physics_frame

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
