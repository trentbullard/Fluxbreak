extends Node3D
## Run with a real-time mixer (--max-fps 60, not --fixed-fps) and isolated saves.

const SHIP: PackedScene = preload("res://scenes/ship/ship.tscn")
const FIGHTER: ShipDef = preload("res://content/data/ships/starter_fighter.tres")
const BRUISER: ShipDef = preload("res://content/data/ships/heavy_bruiser.tres")
const CARRIER: ShipDef = preload("res://content/data/ships/drone_carrier.tres")
const SHRIKE: ShipDef = preload("res://content/data/ships/shrike.tres")
const MERIDIAN: ShipDef = preload("res://content/data/ships/meridian.tres")

var _ship: Ship
var _idle: AudioStreamPlayer3D
var _thrust: AudioStreamPlayer3D
var _checks: int = 0
var _failures: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")

func _run() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Fluxbreak Menu Validation":
		push_error("Ship audio checks require the isolated menu validation project.")
		get_tree().quit(2)
		return

	_ship = SHIP.instantiate() as Ship
	_ship.ship_override = FIGHTER
	_ship.pilot_override = PilotDef.new()
	_ship.process_mode = Node.PROCESS_MODE_PAUSABLE
	_ship.get_node(^"MouseFlightController").lock_mouse_on_start = false
	for child: String in ["MouseFlightController", "ControllerFlightController", "TurretController"]:
		_ship.get_node(child).process_mode = Node.PROCESS_MODE_DISABLED
	_ship.hide()
	add_child(_ship)
	_idle = _ship.get_node(^"Audio/Idle") as AudioStreamPlayer3D
	_thrust = _ship._runtime_layout_root.get_node(^"ForwardThrust") as AudioStreamPlayer3D
	await _frames(4)
	_check(not _idle.playing and not _thrust.playing, "Hidden menu ship is silent")
	_check_weapon_mix()
	_check_rcs_bank()
	_ship.show()
	var loops: Array[AudioStream] = []
	for hull: ShipDef in [FIGHTER, BRUISER, CARRIER, SHRIKE, MERIDIAN]:
		var profile: ShipAudioDef = hull.flight_audio
		_check(profile.idle_loop != null and profile.idle_loop not in loops, hull.display_name + " has its own idle")
		loops.append(profile.idle_loop)
		_check(profile.thrust_loop != null and profile.thrust_loop not in loops, hull.display_name + " has its own burn")
		loops.append(profile.thrust_loop)
		if profile.thrust_loop == null or profile.idle_loop == null:
			continue
		if hull != _ship.ship_override:
			_ship.reset_for_stage_transition()
			_ship.ship_override = hull
			_ship.reconfigure_from_selected_pilot()
		await _frames(4)
		await _check_engines(hull)
		await _check_ports()
	await _check_lifecycle()
	print("SHIP_AUDIO_CHECKS: %s (%d checks, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	if _failures > 0:
		get_tree().quit(1)
	else:
		# Exercise the real pause-quit path with both loops and jets still live.
		PauseManager.pause_requested.emit()
		PauseManager.quit_requested.emit()

func _check_weapon_mix() -> void:
	var pulse: WeaponDef = preload("res://content/data/weapons/pulse_mk1.tres")
	var laser: WeaponDef = preload("res://content/data/weapons/laser_bolt_mk1.tres")
	# The menu checks may have left a different starter selected in this save.
	_ship.hardpoint_manager.apply_loadout(FIGHTER.loadout)
	var player: AudioStreamPlayer3D = _ship.hardpoint_manager.get_turret_assemblies()[0].turret.shot_sound
	_check(player.volume_db < 0.0 and is_equal_approx(player.volume_db, pulse.shot_volume_db), "Starter Pulse has headroom")
	_ship.swap_weapon_at(0, laser)
	_check(player.stream == laser.shot_sound and is_equal_approx(player.volume_db, laser.shot_volume_db), "Laser does not inherit Pulse attenuation")
	_ship.swap_weapon_at(0, pulse)
	_check(player.stream == pulse.shot_sound and is_equal_approx(player.volume_db, pulse.shot_volume_db), "Re-equipping Pulse restores its trim")

func _check_engines(hull: ShipDef) -> void:
	var profile: ShipAudioDef = hull.flight_audio
	_idle = _ship.get_node(^"Audio/Idle") as AudioStreamPlayer3D
	_thrust = _ship._runtime_layout_root.get_node(^"ForwardThrust") as AudioStreamPlayer3D
	_check(_idle.stream == profile.idle_loop and _thrust.stream == profile.thrust_loop, "Hull selects both loops")
	var loop_seconds: int = 12 if hull == CARRIER else 6
	for player: AudioStreamPlayer3D in [_idle, _thrust]:
		var wav: AudioStreamWAV = player.stream as AudioStreamWAV
		_check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_end - wav.loop_begin == wav.mix_rate * loop_seconds, hull.display_name + " loop points")
	_check(_idle.global_position.is_equal_approx(_ship.global_position), "Idle belongs to the physical center")
	_check(_idle.playing and not _thrust.playing, "Idle only at rest")
	_check(is_equal_approx(_idle.volume_db, profile.idle_volume_db) and _idle.unit_size == profile.idle_unit_size, "Idle mix")

	var capture: AudioEffectCapture = AudioEffectCapture.new()
	capture.buffer_length = 1.0
	var slot: int = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, capture)
	var rig: Node3D = _ship.camera_rig
	rig.set_physics_process(false)
	var chase: Vector3 = Vector3(0.0, hull.visuals.camera_height, hull.visuals.camera_distance)
	rig.position = chase
	var near_db: float = await _level_db(capture)
	rig.position = chase * 2.0
	var far_db: float = await _level_db(capture)
	rig.position = chase
	rig.set_physics_process(true)
	AudioServer.remove_bus_effect(0, slot)
	print("%s idle at chase / twice chase distance: %.1f / %.1f dBFS" % [hull.display_name, near_db, far_db])
	_check(near_db > -40.0 and far_db < near_db - 3.0 and far_db > near_db - 9.0, "Audible idle with inverse distance falloff")
	if hull == SHRIKE:
		_check(near_db < -32.0, "Shrike purr stays quiet at chase distance")

	Input.action_press(&"thrust")
	await _frames(6)
	_check(_idle.playing and _thrust.playing, "Engines crossfade on ignition")
	await _frames(15)
	_check(not _idle.playing and _thrust.playing, "Forward loop takes over")
	_check(is_equal_approx(_thrust.volume_db, profile.thrust_volume_db) and _thrust.unit_size == profile.thrust_unit_size, "Burn mix")
	var center: Vector3 = Vector3.ZERO
	for outlet: ShipThrusterDef in hull.visuals.thrusters:
		var marker: Marker3D = _ship._runtime_layout_root.get_node_or_null(outlet.marker_path) as Marker3D
		if marker == null:
			marker = _ship._runtime_layout_root.get_node(hull.visuals.thrusters_root_path).get_node(outlet.marker_path) as Marker3D
		center += marker.global_position
	_check(_thrust.global_position.is_equal_approx(center / float(hull.visuals.thrusters.size())), "Centered between all main outlets")
	_check(_ship.find_children("*", "AudioStreamPlayer3D", true, false).filter(
		func(node: Node) -> bool: return (node as AudioStreamPlayer3D).stream == profile.thrust_loop).size() == 1, "Only one burn source")
	await _check_top_speed(hull)
	Input.action_release(&"thrust")
	await _frames(30)
	_check(_idle.playing and not _thrust.playing, "Cutting power returns to idle")

func _check_top_speed(hull: ShipDef) -> void:
	var base_db: float = hull.flight_audio.thrust_volume_db
	var voice: AudioStreamPlayback = _thrust.get_stream_playback()
	_ship.linear_velocity = -_ship.global_basis.z * _ship.eff_max_speed_forward
	var low: float = base_db
	var high: float = base_db
	for frame: int in 16:
		await get_tree().physics_frame
		low = minf(low, _thrust.volume_db)
		high = maxf(high, _thrust.volume_db)
	if hull == CARRIER:
		_check(low < base_db - 0.3 and high > base_db + 0.3 and high - low < 3.0, "Light vibration near carrier top speed")
	else:
		_check(is_equal_approx(low, high), hull.display_name + " stays steady at speed")
	if hull == SHRIKE or hull == MERIDIAN:
		var semitones: float = hull.flight_audio.thrust_pitch_rise_semitones
		_check(semitones > 0.0 and is_equal_approx(_thrust.pitch_scale, pow(2.0, semitones / 12.0)), hull.display_name + " reaches full pitch at speed")
		if hull == MERIDIAN:
			_check(semitones < SHRIKE.flight_audio.thrust_pitch_rise_semitones, "Meridian has a gentler pitch rise than Shrike")
	else:
		_check(is_equal_approx(_thrust.pitch_scale, 1.0), hull.display_name + " retains original pitch")
	_ship.linear_velocity = Vector3.ZERO
	await _frames(5)
	_check(absf(_thrust.pitch_scale - 1.0) < 0.001, "Low speed restores thrust pitch with throttle held")
	_check(is_equal_approx(_thrust.volume_db, base_db), "Low speed removes vibration with throttle held")
	_check(_thrust.get_stream_playback() == voice, "Changing speed does not restart the burn")

func _check_rcs_bank() -> void:
	var bank: RcsSoundBank = FIGHTER.flight_audio.rcs_bank
	_check(bank.hold_loops.size() == 3 and bank.releases.size() == 3, "Three gas loops and three releases")
	for stream: AudioStream in bank.hold_loops:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		_check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_begin == 7938
			and wav.loop_end - wav.loop_begin >= 2 * wav.mix_rate, "Gas loops past the initial 180 ms valve opening")
	for stream: AudioStream in bank.releases:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		_check(wav.loop_mode == AudioStreamWAV.LOOP_DISABLED and wav.get_length() < 0.2, "Short non-looping release")

func _check_ports() -> void:
	var rack: Node = _ship._runtime_layout_root.get_node(^"RCS")
	var port: Marker3D = rack.get_node(^"ForeSidePort") as Marker3D
	var plume: Node3D = port.get_node(^"Plume") as Node3D
	var long_hold: bool = _ship.ship_override == FIGHTER
	# Partial stick keeps accelerating past the longest loop without hitting the speed cap.
	Input.action_press(&"strafe_right", 0.24 if long_hold else 1.0)
	await _frames(4)
	var jet: AudioStreamPlayer3D = port.get_node(^"RcsBurst") as AudioStreamPlayer3D
	var tail: AudioStreamPlayer3D = port.get_node(^"RcsRelease") as AudioStreamPlayer3D
	var voice: AudioStreamPlayback = jet.get_stream_playback()
	var first_hold: AudioStream = jet.stream
	var profile: ShipAudioDef = _ship.ship_override.flight_audio
	_check(profile.rcs_bank == FIGHTER.flight_audio.rcs_bank, "Same gas recordings across hulls")
	_check(first_hold in profile.rcs_bank.hold_loops and not tail.playing, "Ignition selects a hold, not a release")
	_check(absf(jet.pitch_scale - 1.0) <= profile.rcs_bank.pitch_variation + 0.00001, "Per-port pitch range")
	_check(jet.unit_size == profile.rcs_unit_size and is_equal_approx(jet.volume_db, profile.rcs_volume_db), "Independent port mix")
	var lit: int = 0
	for child: Node in rack.get_children():
		if not child is Marker3D:
			continue
		var sound: AudioStreamPlayer3D = child.get_node_or_null(^"RcsBurst") as AudioStreamPlayer3D
		var visible_jet: bool = (child.get_node(^"Plume") as Node3D).visible
		_check(visible_jet == (sound != null and sound.playing), "Sound follows visual at " + child.name)
		if visible_jet:
			lit += 1
			_check(sound.global_position.is_equal_approx((child as Marker3D).global_position), "Jet at the actual port")
	_check(lit == 2, "Both right-strafe outlets fired separately")
	await _frames(216 if long_hold else 30)
	_check(plume.visible and jet.playing and jet.get_stream_playback() == voice, "Held jet keeps the same voice")
	if long_hold:
		_check(jet.get_playback_position() < 1.8, "Long strafe wrapped into the sustained gas")
		get_tree().paused = true
		await _frames(3)
		_check(jet.stream_paused, "Pause suspends the held port")
		get_tree().paused = false
		await _frames(3)
		_check(jet.get_stream_playback() == voice, "Resume does not repeat the valve")
	Input.action_release(&"strafe_right")
	for frame: int in 14:
		await _frames(1)
		if not plume.visible:
			break
	await _frames(3)
	_check(not jet.playing and tail.playing and tail.stream in profile.rcs_bank.releases, "Plume fade hands gas off to one release")
	_check(tail.pitch_scale == jet.pitch_scale and tail.unit_size == jet.unit_size and tail.global_position.is_equal_approx(port.global_position), "Release keeps the port's pitch, falloff and origin")
	var first_release: AudioStream = tail.stream
	_check((rack.get_node(^"ForeSideStarboard/RcsBurst") as AudioStreamPlayer3D).playing, "Automatic braking fires opposite ports")
	Input.action_press(&"strafe_right")
	await _frames(4)
	_check(jet.playing and not tail.playing and jet.get_stream_playback() != voice and jet.stream != first_hold, "Re-fire interrupts the tail and changes the hold")
	Input.action_release(&"strafe_right")
	await _frames(11)
	_check(tail.playing and tail.stream != first_release, "No repeated release at the same port")
	if long_hold:
		await _frames(16)
		_check(not jet.playing and not tail.playing, "Release ends on its own")
		_check_rapid_reversal(rack)

func _check_rapid_reversal(rack: Node) -> void:
	# Both port-side jets shut off. Yaw re-lights only the forward one
	# before the old gas-to-release handoff has finished.
	_ship._rcs.advance(0.2, Vector3.RIGHT, Vector3.ZERO)
	_ship._rcs.advance(0.2, Vector3.ZERO, Vector3.ZERO)
	var fore: AudioStreamPlayer3D = rack.get_node(^"ForeSidePort/RcsRelease") as AudioStreamPlayer3D
	var aft: AudioStreamPlayer3D = rack.get_node(^"AftSidePort/RcsRelease") as AudioStreamPlayer3D
	_check(fore.playing and aft.playing, "Two outlets start independent tails")
	_ship._rcs.advance(0.2, Vector3.ZERO, Vector3.DOWN)
	_check(not fore.playing and aft.playing, "Yaw interrupts only the re-ignited port")
	for tick: int in 3:
		_ship._flight_audio.advance(1.0 / 60.0, 0.0, 0.0)
	var hold: AudioStreamPlayer3D = rack.get_node(^"ForeSidePort/RcsBurst") as AudioStreamPlayer3D
	_check(hold.playing, "Retired handoff cannot stop a new ignition")

func _check_lifecycle() -> void:
	_ship.reset_for_stage_transition()
	_check(not _idle.playing and not _thrust.playing, "Stage transition stops engine voices")
	for jet: Node in _ship.find_children("Rcs*", "AudioStreamPlayer3D", true, false):
		_check(not (jet as AudioStreamPlayer3D).playing, "No gas tail across stage transfer")
	_ship.ship_override = BRUISER.duplicate(false) as ShipDef
	_ship.ship_override.flight_audio = null
	_ship.reconfigure_from_selected_pilot()
	await _frames(3)
	_check(not is_instance_valid(_idle) and not is_instance_valid(_thrust) and _ship._flight_audio == null, "No sound leaks to an unconfigured hull")
	_ship.ship_override = FIGHTER
	_ship.reconfigure_from_selected_pilot()
	await _frames(4)
	_idle = _ship.get_node(^"Audio/Idle") as AudioStreamPlayer3D
	_check(_idle.playing, "Returning to the fighter restores the center loop")
	var voice: AudioStreamPlayback = _idle.get_stream_playback()
	get_tree().paused = true
	await _frames(4)
	_check(_idle.stream_paused, "Pause suspends the loop")
	get_tree().paused = false
	await _frames(4)
	_check(_idle.playing and _idle.get_stream_playback() == voice, "Resume keeps the same voice")
	Input.action_press(&"strafe_left")
	Input.action_press(&"thrust")
	await _frames(6)
	Input.action_release(&"strafe_left")
	Input.action_release(&"thrust")

func _level_db(capture: AudioEffectCapture) -> float:
	await get_tree().create_timer(0.18).timeout
	capture.clear_buffer()
	await get_tree().create_timer(0.5).timeout
	var frames: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
	var power: float = 0.0
	for frame: Vector2 in frames:
		power += frame.length_squared()
	return linear_to_db(sqrt(power / maxf(2.0 * frames.size(), 1.0)))

func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().physics_frame

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(label)
