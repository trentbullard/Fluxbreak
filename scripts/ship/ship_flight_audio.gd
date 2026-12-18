extends RefCounted
## One mix per active hull. Flight sounds use the normal 3D listener;
## no camera transform or artificial distance gain is needed.

const BURN_IN_SEC: float = 0.23
const BURN_OUT_SEC: float = 0.37
const RCS_HANDOFF_DB: float = -5.5

class RcsPort:
	var hold: AudioStreamPlayer3D
	var tail: AudioStreamPlayer3D

var _profile: ShipAudioDef
var _idle: AudioStreamPlayer3D
var _thrust: AudioStreamPlayer3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _holds: Array[AudioStream] = []
var _releases: Array[AudioStream] = []
var _ports: Dictionary[Marker3D, RcsPort] = {}
var _handoffs: Dictionary[AudioStreamPlayer3D, bool] = {}
var _burn: float = 0.0
var _vibration_phase: float = 0.0
var _running: bool = false

func _init(profile: ShipAudioDef, center: Node3D) -> void:
	_profile = profile
	if profile.idle_loop != null:
		_idle = _mount(center, &"Idle", profile.idle_loop,
			profile.idle_attenuation, profile.idle_unit_size, profile.idle_max_distance)
	if profile.rcs_bank == null:
		return
	_holds = profile.rcs_bank.hold_loops.filter(func(clip: AudioStream) -> bool: return clip != null)
	_releases = profile.rcs_bank.releases.filter(func(clip: AudioStream) -> bool: return clip != null)

func mount_thrust(layout: Node3D, position: Vector3) -> void:
	if _profile.thrust_loop == null:
		return
	_thrust = _mount(layout, &"ForwardThrust", _profile.thrust_loop,
		_profile.thrust_attenuation, _profile.thrust_unit_size, _profile.thrust_max_distance)
	_thrust.position = position

func fire_rcs(port: Marker3D) -> void:
	if _holds.is_empty():
		return
	if not _ports.has(port):
		var pair: RcsPort = RcsPort.new()
		pair.hold = _mount(port, &"RcsBurst", null,
			_profile.rcs_attenuation, _profile.rcs_unit_size, _profile.rcs_max_distance)
		pair.tail = _mount(port, &"RcsRelease", null,
			_profile.rcs_attenuation, _profile.rcs_unit_size, _profile.rcs_max_distance)
		_ports[port] = pair
	var jet: RcsPort = _ports[port]
	# Re-ignition cancels only this port's tail and any pending hold stop.
	_handoffs.erase(jet.hold)
	jet.tail.stop()
	jet.hold.stop()
	var spread: float = _profile.rcs_bank.pitch_variation
	jet.hold.pitch_scale = _rng.randf_range(1.0 - spread, 1.0 + spread)
	jet.hold.volume_db = _profile.rcs_volume_db
	jet.hold.stream = _pick(_holds, jet.hold.stream)
	jet.hold.play()

func release_rcs(port: Marker3D) -> void:
	if not _ports.has(port):
		return
	var jet: RcsPort = _ports[port]
	if _releases.is_empty():
		jet.hold.stop()
		return
	jet.tail.stream = _pick(_releases, jet.tail.stream)
	jet.tail.volume_db = _profile.rcs_volume_db
	jet.tail.pitch_scale = jet.hold.pitch_scale
	jet.tail.play()
	_handoffs[jet.hold] = false

func _pick(clips: Array[AudioStream], previous: AudioStream) -> AudioStream:
	# Each player's stream remembers that port's last draw, not another jet's.
	var last: int = clips.find(previous)
	if last < 0 or clips.size() == 1:
		return clips[_rng.randi_range(0, clips.size() - 1)]
	return clips[(last + _rng.randi_range(1, clips.size() - 1)) % clips.size()]

func _advance_handoffs() -> void:
	# 3D play starts on a physics tick. Bridge that tick with gas, then
	# duck it for one tick under the release so there is no silent gap.
	for hold: AudioStreamPlayer3D in _handoffs.keys():
		if _handoffs[hold]:
			hold.stop()
			_handoffs.erase(hold)
		else:
			hold.volume_db = _profile.rcs_volume_db + RCS_HANDOFF_DB
			_handoffs[hold] = true

func stop_rcs() -> void:
	_handoffs.clear()
	for jet: RcsPort in _ports.values():
		jet.hold.stop()
		jet.tail.stop()

func advance(delta: float, throttle: float, forward_speed_ratio: float) -> void:
	if not _handoffs.is_empty():
		_advance_handoffs()
	var target: float = maxf(throttle, 0.0) if _thrust != null else 0.0
	var vibration: bool = target > 0.0 and _profile.thrust_vibration_db > 0.0
	# The ship can still be accelerating after the throttle crossfade ends.
	if target > 0.0 and _profile.thrust_pitch_rise_semitones > 0.0:
		var rise: float = _profile.thrust_pitch_rise_semitones * smoothstep(0.0, 1.0, forward_speed_ratio)
		_thrust.pitch_scale = pow(2.0, rise / 12.0)
	# Leave steady emitters alone, including any live Remote Inspector edits.
	if _running and target == _burn and not vibration:
		var current: AudioStreamPlayer3D = _thrust if target > 0.0 else _idle
		if current == null or current.playing:
			return
	_running = true
	var duration: float = BURN_IN_SEC if target > _burn else BURN_OUT_SEC
	_burn = move_toward(_burn, target, delta / duration)
	var phase: float = smoothstep(0.0, 1.0, _burn) * PI * 0.5
	var thrust_db: float = _profile.thrust_volume_db
	if vibration:
		# Modulate the existing rear voice, never the pitch or the camera.
		var strength: float = smoothstep(0.72, 1.0, forward_speed_ratio)
		var hz: float = lerpf(10.0, 13.0, strength)
		_vibration_phase = fmod(_vibration_phase + TAU * hz * delta, TAU)
		thrust_db += _profile.thrust_vibration_db * strength * sin(_vibration_phase)
	_mix_loop(_idle, _profile.idle_volume_db, cos(phase))
	_mix_loop(_thrust, thrust_db, sin(phase))

func stop() -> void:
	if not _running:
		return
	_running = false
	_burn = 0.0
	_vibration_phase = 0.0
	if _idle != null:
		_idle.stop()
	if _thrust != null:
		_thrust.stop()
	stop_rcs()

## Return weak handles so quitting can wait for the audio thread without
## keeping any voice alive. Layout swaps can simply discard them.
func clear() -> Array[WeakRef]:
	var releasing: Array[WeakRef] = []
	var emitters: Array[AudioStreamPlayer3D] = [_idle, _thrust]
	for jet: RcsPort in _ports.values():
		emitters.append(jet.hold)
		emitters.append(jet.tail)
	for player: AudioStreamPlayer3D in emitters:
		if player != null and player.has_stream_playback():
			releasing.append(weakref(player.get_stream_playback()))
	stop()
	# The rear and RCS sources belong to the retiring layout. Only the
	# center player lives on the permanent ship audio root.
	if _idle != null:
		_idle.get_parent().remove_child(_idle)
		_idle.queue_free()
	return releasing

static func _mix_loop(player: AudioStreamPlayer3D, db: float, gain: float) -> void:
	if player == null:
		return
	if gain <= 0.0001:
		if player.playing:
			player.stop()
		return
	player.volume_linear = db_to_linear(db) * gain
	if not player.playing:
		player.play()

static func _mount(parent: Node3D, label: StringName, stream: AudioStream,
		attenuation: AudioStreamPlayer3D.AttenuationModel, unit_size: float, max_distance: float) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	player.bus = &"Engines"
	player.name = label
	player.stream = stream
	player.attenuation_model = attenuation
	player.unit_size = unit_size
	player.max_distance = max_distance
	parent.add_child(player)
	return player
