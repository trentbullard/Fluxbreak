extends Node
## Real-time mixer; run with run_music_checks.ps1, not --fixed-fps.

const WORLD: PackedScene = preload("res://scenes/world/world.tscn")
const SCORE: RunMusicScore = preload("res://content/data/audio/under_load.tres")

var _checks: int = 0
var _failures: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")

func _run() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Fluxbreak Music Validation":
		push_error("Isolated music validation project required.")
		get_tree().quit(2)
		return
	_check_envelopes()
	var world: Node = WORLD.instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().process_frame
	var music: RunMusicDirector = world.get_node(^"RunMusicDirector")
	_check(not music.playing and music.stream == null, "No run bank loaded in the hangar")
	world.call("_start_run", PracticeRunFactory.create_run(&"bugs", false))
	_check(music.mix == null and not music.playing, "Campaign is unchanged")
	PauseManager.menu_requested.emit()
	await get_tree().scene_changed

	world = get_tree().current_scene
	var menu: Control = world.get_node(^"MainMenuOverlay")
	menu.call("set_practice_faction_id", &"bugs")
	menu.call("show_page", &"play")
	menu.call("_on_merc_practice_pressed")
	music = world.get_node(^"RunMusicDirector")
	_check(music.mix != null and music.playing, "Practice starts the bank")
	if music.mix == null:
		get_tree().quit(1)
		return
	_check(not (menu.get_node(^"MenuMusic") as AudioStreamPlayer).playing, "Hangar stopped")
	await _check_audio(world, music)

	var prior: WeakRef = weakref(music.get_stream_playback())
	PauseManager.restart_requested.emit()
	await get_tree().scene_changed
	await get_tree().create_timer(0.55).timeout
	music = get_tree().current_scene.get_node(^"RunMusicDirector")
	_check(prior.get_ref() == null and music.playing and music.mix.seconds < 1.0, "Restart replaces the performance")
	prior = weakref(music.get_stream_playback())
	GameFlow.player_died()
	await get_tree().scene_changed
	await get_tree().create_timer(0.35).timeout
	world = get_tree().current_scene
	music = world.get_node(^"RunMusicDirector")
	_check(prior.get_ref() == null and music.mix == null and get_tree().paused, "Death releases the score before another run")
	world.call("_start_run", PracticeRunFactory.create_run(&"bugs", true))
	await get_tree().create_timer(0.3).timeout
	GameFlow.player_won()
	_check(not music.has_stream_playback() and music.mix == null, "Victory stops before the paused end screen")
	await get_tree().scene_changed
	get_tree().current_scene.call("_start_run", PracticeRunFactory.create_run(&"bugs", true))
	await get_tree().create_timer(0.4).timeout
	PauseManager.pause_requested.emit()
	print("RUN_MUSIC_CHECKS: %s (%d checks, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	PauseManager.quit_requested.emit()

func _check_envelopes() -> void:
	_check(SCORE.is_valid(), "Valid fader definitions")
	var mix: RunMusicMix = RunMusicMix.new(SCORE)
	var first_peak: float = -1.0
	var soft: bool = true
	var steps: bool = true
	var pullbacks: int = 0
	for tick: int in 18000:
		var before: int = mix.level
		var t: float = tick * 0.1
		mix.advance(t, 1.0)
		soft = soft and (t >= 67.2 or mix.level <= 1)
		steps = steps and mix.level <= before + 1
		if mix.level == 5 and first_peak < 0.0:
			first_peak = t
		if before >= 4 and mix.level < 4:
			pullbacks += 1
	_check(soft and first_peak >= 134.4 and first_peak < 145.0, "Restrained opening and earned peak")
	_check(steps and pullbacks > 10, "Thirty minutes at 100% still breathe, never jump up")
	print("Pinned pressure: first peak %.1fs, %d pullbacks" % [first_peak, pullbacks])
	var sustained: RunMusicScore = SCORE.duplicate() as RunMusicScore
	sustained.opening = PackedStringArray()
	sustained.cycle = PackedStringArray(["S0", "S1"])
	mix = RunMusicMix.new(sustained)
	for tick: int in 289:
		mix.advance(tick * 0.1, 1.0)
	_check(mix.level == 2 and mix.pressure == 1.0, "Fatigue forces a break even with no written release")
	for tick: int in range(289, 384):
		mix.advance(tick * 0.1, 1.0)
	_check(mix.level == 2, "Recovery lasts the full four bars")
	mix.advance(38.41, 1.0)
	_check(mix.level == 3, "Recovery leads back through Drive, not straight to Peak")
	mix = RunMusicMix.new(SCORE)
	for tick: int in 215:
		mix.advance(tick * 0.1, 1.0)
	_check(mix.level == 0 and mix.gains[1] > SCORE.mixes["I1"][1], "Authored opening descent keeps ringing under fire")
	mix.advance(21.4, 0.0)
	mix.advance(22.61, 0.0)
	_check(mix.gains == SCORE.mixes["I1"], "A clearance accelerates the remaining slow ride")

	var requests: Array[float] = [0.0, 0.07, 0.21, 0.43, 0.60]
	for band: int in requests.size():
		mix = RunMusicMix.new(SCORE)
		for tick: int in 1401:
			mix.advance(tick * 0.1, 1.0)
		var peak: PackedFloat32Array = mix.gains.duplicate()
		_check(mix.level == 5, "Reached Peak")
		mix.advance(140.05, requests[band])
		_check(mix.level == band and mix.gains == peak, "Direct mid-bar target, no gain discontinuity")
		mix.advance(140.35, requests[band])
		_check(mix.gains != peak, "Drop underway before the bar")
		mix.advance(141.26, requests[band])
		_check(mix.gains == SCORE.voicing(mix.phrase, band), "All seven faders settled in 1.2 seconds")
		mix.advance(141.3, 1.0)
		_check(mix.level == band, "No snap back on rebound")
		mix.advance(141.7, 1.0)
		_check(mix.level == band + 1, "Next bar adds only one tier")
		var before_drop: PackedFloat32Array = mix.gains.duplicate()
		mix.advance(141.7, 0.0)
		_check(mix.level == 0 and mix.gains == before_drop, "In-flight build can reverse without a jump")

func _check_audio(world: Node, music: RunMusicDirector) -> void:
	var voice: AudioStreamPlayback = music.get_stream_playback()
	var bank: AudioStreamSynchronized = music.stream as AudioStreamSynchronized
	_check(bank.stream_count == 7 and music.bus == &"Music", "Seven layers on Music")
	for i: int in bank.stream_count:
		var wav: AudioStreamWAV = bank.get_sync_stream(i) as AudioStreamWAV
		_check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_begin == 0 and wav.loop_end == 921600, "Aligned eight-bar loop")
	var bus: int = AudioServer.get_bus_index(&"Music")
	var slot: int = AudioServer.get_bus_effect_count(bus)
	var capture: AudioEffectCapture = AudioEffectCapture.new()
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(bus, capture)
	await get_tree().create_timer(0.45).timeout
	capture.clear_buffer()
	await get_tree().create_timer(0.7).timeout
	var frames: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
	var peak: float = 0.0
	for frame: Vector2 in frames:
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	AudioServer.remove_bus_effect(bus, slot)
	_check(peak > 0.01 and peak < 1.0, "Audible clean opening on the actual Music bus")
	GamePreferences.shared().change(&"music", 0.4, false)
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(bus), 0.4), "Existing music slider")
	GamePreferences.shared().change(&"music", 1.0, false)

	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_F3
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().create_timer(0.1).timeout
	_check((world.get_node(^"HUD/MusicMonitor") as Control).is_visible_in_tree(), "F3 opens the live monitor")
	PauseManager.pause_requested.emit()
	await get_tree().create_timer(0.15).timeout
	var held: float = music.mix.seconds
	await get_tree().create_timer(0.35).timeout
	_check(music.stream_paused and music.mix.seconds == held, "Pausing freezes clock and playback")
	PauseManager.resume_requested.emit()
	await get_tree().create_timer(0.4).timeout
	_check(music.get_stream_playback() == voice and music.mix.seconds > held, "Resume continues the same voice")
	await get_tree().create_timer(4.5).timeout
	_check(music.mix.pressure > 0.0, "First Practice enemies register without simulated pressure")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var frame: Image = get_viewport().get_texture().get_image()
		_check(frame.save_png("res://practice-monitor.png") == OK, "Save the live F3 monitor in the test sandbox")

	# Hold a real synchronized voice while injecting a known contact pattern. Use
	# a private score copy to reach the loudest section without waiting two minutes.
	# Spawned actors are siblings of StageRoot. Freeze them too so actual hits
	# cannot contaminate synthetic contacts or kill the player during this part.
	music.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.process_mode = Node.PROCESS_MODE_DISABLED
	var spawner: Spawner = world.get_node(^"StageRoot/Spawner")
	spawner.alive_counts_changed.emit(2, 8, 10)
	await get_tree().create_timer(1.6).timeout
	var steady: float = music.mix.pressure
	CombatStats.report_damage_taken(9.0)
	CombatStats.report_enemy_kill(2)
	await get_tree().create_timer(0.2).timeout
	_check(music.mix.pressure > steady + 0.18, "Hits and kills contribute beyond the live count")
	await get_tree().create_timer(1.4).timeout
	_check(is_equal_approx(music.mix.pressure, steady), "Old hits and kills expire without waiting for the wave averages")
	var test_score: RunMusicScore = SCORE.duplicate() as RunMusicScore
	test_score.opening = PackedStringArray(["S0", "S1", "S2"])
	music.mix.score = test_score
	spawner.alive_counts_changed.emit(10, 0, 10)
	GameFlow.begin_boss_encounter(GameFlow.get_current_stage().boss_pool[0], 6)
	var previous: int = music.mix.level
	var ordered: bool = true
	while music.mix.seconds < 25.0:
		await get_tree().process_frame
		ordered = ordered and music.mix.level <= previous + 1
		previous = music.mix.level
	_check(ordered and music.mix.level == 5 and music.get_stream_playback() == voice, "Bar-by-bar build across a loop without retrigger")
	_check(absf(music.get_playback_position() - 5.8) < 0.25 and music.mix.bar == 10, "Loop wraps while score advances")
	var at_drop: float = music.mix.seconds
	GameFlow.complete_boss_encounter(true, false)
	spawner.alive_counts_changed.emit(0, 20, 20)
	CombatStats.report_enemy_kill(8)
	await get_tree().create_timer(0.20).timeout
	_check(music.mix.level == 0 and music.mix.pressure == 0.0, "Clear overrides stale combat activity and ignores salvage")
	while music.mix.seconds < at_drop + 1.45:
		await get_tree().process_frame
	for i: int in bank.stream_count:
		var expected: float = test_score.voicing(music.mix.phrase, 0)[i]
		_check(absf(db_to_linear(bank.get_sync_stream_volume(i)) - expected) < 0.0001, "Actual layer %d follows the direct release" % i)
	_check(music.get_stream_playback() == voice, "No new playback on a full release")

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
