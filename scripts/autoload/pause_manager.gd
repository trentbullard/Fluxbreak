extends Node

signal pause_requested
signal resume_requested
signal paused_changed(is_paused: bool)
signal paused
signal resumed
signal restart_requested
signal menu_requested
signal quit_requested

const AUDIO_RELEASE_TIMEOUT_MS: int = 350

var _quitting: bool = false
var _was_mouse_mode: int = Input.MOUSE_MODE_VISIBLE
var is_paused: bool = false
var default_weapon: WeaponDef
## One-shot launch intent, never a copy of a run mutated by route choices.
var restart_mode: int = -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	pause_requested.connect(_on_pause_request)
	resume_requested.connect(_on_resume_requested)
	restart_requested.connect(_on_restart)
	menu_requested.connect(_on_menu)
	quit_requested.connect(_on_quit)
	# Window close must use the same cleanup as the two Quit buttons.
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(_on_quit)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo():
		if _is_main_menu_active() or _has_visible_modal(&"sector_briefing_modal") or _has_visible_modal(&"camera_settings_modal") or _has_visible_modal(&"fire_control_modal"):
			return
		get_viewport().set_input_as_handled()
		toggle_pause()

func _is_main_menu_active() -> bool:
	var menu: CanvasItem = _get_main_menu()
	return menu != null and menu.visible

func _get_main_menu() -> CanvasItem:
	var cs: Node = get_tree().current_scene
	if cs == null:
		return null
	if cs.name == "MainMenu":
		return cs as CanvasItem
	return cs.get_node_or_null(^"MainMenuOverlay") as CanvasItem

func _has_visible_modal(group: StringName) -> bool:
	for node: Node in get_tree().get_nodes_in_group(group):
		var modal: CanvasItem = node as CanvasItem
		if modal != null and modal.is_visible_in_tree():
			return true
	return false

func toggle_pause() -> void:
	if is_paused:
		_on_resume_requested()
	else:
		_on_pause_request()

func _on_pause_request() -> void:
	if is_paused: return
	is_paused = true
	paused_changed.emit(true)
	paused.emit()
	get_tree().paused = true
	_was_mouse_mode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _on_resume_requested() -> void:
	if not is_paused: return
	# Controller cancel and hull repair both use B. Consuming the UI event
	# does not clear a held action from the ship's physics input polling.
	if Input.is_action_pressed("hull_repair") or Input.is_action_just_pressed("hull_repair"):
		var ship: Ship = get_tree().get_first_node_in_group("player") as Ship
		if ship != null:
			ship.suppress_hull_repair_until_release()
	get_tree().paused = false
	is_paused = false
	paused_changed.emit(false)
	resumed.emit()
	Input.set_mouse_mode(_was_mouse_mode)

func _on_restart() -> void:
	var current: RunDefinition = GameFlow.get_active_run_definition()
	restart_mode = current.run_mode if current != null else -1
	GameFlow.abandon_run()
	get_tree().paused = false
	is_paused = false
	if get_tree().reload_current_scene() != OK:
		restart_mode = -1
		_on_menu()

func _on_menu() -> void:
	GameFlow.abandon_run()
	get_tree().paused = false
	is_paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file("res://scenes/world/world.tscn")

func _on_quit() -> void:
	if _quitting:
		return
	_quitting = true
	var tree: SceneTree = get_tree()
	tree.root.gui_disable_input = true
	var releasing: Array[WeakRef] = []
	var ship: Ship = tree.get_first_node_in_group("player") as Ship
	if ship != null:
		releasing = ship.release_flight_audio()
	if tree.current_scene != null:
		var music: RunMusicDirector = tree.current_scene.get_node_or_null(^"RunMusicDirector") as RunMusicDirector
		if music != null:
			var run_voice: WeakRef = music.stop_music()
			if run_voice != null:
				releasing.append(run_voice)
	var menu: CanvasItem = _get_main_menu()
	if menu != null and menu.has_method(&"stop_menu_music"):
		var playback: WeakRef = menu.call(&"stop_menu_music") as WeakRef
		if playback != null:
			releasing.append(playback)
	await wait_for_audio_release(releasing)
	tree.quit()

## stop() returns before the mixer drops its references. All voices share
## one deadline, even when quitting from pause with several jets active.
func wait_for_audio_release(releasing: Array[WeakRef]) -> void:
	var deadline: int = Time.get_ticks_msec() + AUDIO_RELEASE_TIMEOUT_MS
	while releasing.any(func(voice: WeakRef) -> bool: return voice.get_ref() != null) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
