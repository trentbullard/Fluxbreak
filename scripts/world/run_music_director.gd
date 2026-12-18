extends AudioStreamPlayer
class_name RunMusicDirector
## One synchronized performance. Nothing is started or sought on a pressure change.

## Local Practice score. Audio is kept alongside the music project, not in the build.
@export var score: RunMusicScore

@onready var _spawner: Spawner = $"../StageRoot/Spawner"

var mix: RunMusicMix
var _enemies: int = 0
var _activity: float = 0.0
var _phase: float = 0.0
var _loops: int = 0
var _last_gains: PackedFloat32Array

func _ready() -> void:
	set_process(false)
	GameFlow.run_completed.connect(stop_music)

func start_run(run: RunDefinition) -> void:
	if mix != null:
		stop_music()
	if run.run_mode != RunDefinition.RunMode.PRACTICE or score == null:
		return
	if not score.is_valid():
		push_error("Invalid Practice music score: " + score.resource_path)
		return
	var bank: AudioStreamSynchronized = _load_bank()
	if bank == null:
		return
	stream = bank
	mix = RunMusicMix.new(score)
	_enemies = int(_spawner.get_alive_counts().get("enemies", 0))
	_spawner.alive_counts_changed.connect(_on_counts_changed)
	CombatStats.combat_activity.connect(_on_combat_activity)
	_activity = 0.0
	_phase = 0.0
	_loops = 0
	_apply_gains()
	play()
	set_process(true)

func _load_bank() -> AudioStreamSynchronized:
	var folder: String = OS.get_environment("FLUXBREAK_MUSIC_ROOT")
	if folder.is_empty():
		if not OS.has_feature("editor"):
			return null
		var workspace: String = ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
		folder = workspace.path_join("music/projects/fluxbreak/Run_Music/Godot_Practice")
	folder = folder.path_join(score.bank)
	if not DirAccess.dir_exists_absolute(folder):
		print("Practice music unavailable: ", folder)
		return null

	var bank: AudioStreamSynchronized = AudioStreamSynchronized.new()
	bank.stream_count = score.layers.size()
	for i: int in score.layers.size():
		var path: String = folder.path_join(score.layers[i] + ".wav")
		if not FileAccess.file_exists(path):
			push_warning("Incomplete Practice music bank: " + path)
			return null
		var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		var frames: int = roundi(48000.0 * score.loop_bars * 240.0 / score.bpm)
		if wav == null or not wav.stereo or wav.mix_rate != 48000 or roundi(wav.get_length() * 48000.0) != frames:
			push_warning("Expected an aligned 48 kHz stereo Practice loop: " + path)
			return null
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = frames
		bank.set_sync_stream(i, wav)
	return bank

func _on_counts_changed(enemies: int, _targets: int, _total: int) -> void:
	_enemies = enemies
	if enemies == 0:
		_activity = 0.0

func _on_combat_activity(damage_taken: float, kills: int) -> void:
	if _enemies > 0:
		_activity = minf(1.0, _activity + damage_taken / 18.0 + kills * 0.5)

func _pressure() -> float:
	# A forced wave timeout can leave real enemies on the field. A clear cannot.
	if _enemies == 0 or RunState.run_state == RunState.State.GATEWAY_HOLD:
		return 0.0
	var value: float = 0.04 + 0.075 * mini(_enemies, 9) + 0.28 * _activity
	if GameFlow.is_boss_encounter_active():
		value += 0.50
	if RunState.run_state == RunState.State.DOWNTIME:
		value *= 0.65
	return minf(value, 1.0)

func _process(delta: float) -> void:
	_activity = maxf(0.0, _activity - delta / 1.4)
	# The synchronized stream reports a wrapped position, not a running loop count.
	var length: float = mix.bar_sec * score.loop_bars
	var phase: float = get_playback_position()
	if phase < _phase - length * 0.5:
		_loops += 1
	_phase = phase
	var clock: float = _loops * length + phase + minf(AudioServer.get_time_since_last_mix(), 0.05)
	mix.advance(clock, _pressure())
	_apply_gains()

func _apply_gains() -> void:
	if _last_gains == mix.gains:
		return
	var bank: AudioStreamSynchronized = stream as AudioStreamSynchronized
	for i: int in mix.gains.size():
		bank.set_sync_stream_volume(i, linear_to_db(maxf(mix.gains[i], 0.00001)))
	_last_gains = mix.gains.duplicate()

func stop_music() -> WeakRef:
	if mix == null:
		return null
	set_process(false)
	CombatStats.combat_activity.disconnect(_on_combat_activity)
	_spawner.alive_counts_changed.disconnect(_on_counts_changed)
	var voice: WeakRef = weakref(get_stream_playback()) if has_stream_playback() else null
	stop()
	stream = null
	mix = null
	_last_gains.clear()
	return voice

func _exit_tree() -> void:
	stop_music()
