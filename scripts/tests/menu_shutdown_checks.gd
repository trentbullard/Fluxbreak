extends Node

## Run each real quit path in its own process. Unlike the fast menu checks,
## leave the MP3 playing and allow the audio thread to run in real time.
const WORLD: PackedScene = preload("res://scenes/world/world.tscn")

var _mode: String
var _playback: WeakRef
var _held_playback: AudioStreamPlayback
var _requested_at: int = -1
var _stopped: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")

func _run() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Fluxbreak Menu Validation":
		push_error("Menu shutdown checks require the isolated menu validation project.")
		get_tree().quit(2)
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_mode = args[0] if not args.is_empty() else "exit"
	var world: Node = WORLD.instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	var menu: Control = world.get_node(^"MainMenuOverlay") as Control
	var player: AudioStreamPlayer = menu.get_node(^"MenuMusic") as AudioStreamPlayer
	await get_tree().create_timer(0.2).timeout
	if not get_tree().paused or not player.has_stream_playback():
		push_error("Expected an active menu voice while the game is paused.")
		get_tree().quit(1)
		return
	_playback = weakref(player.get_stream_playback())
	if _mode == "timeout":
		# A separate owner shouldn't be able to prevent shutdown indefinitely.
		_held_playback = player.get_stream_playback()
	_requested_at = Time.get_ticks_msec()
	match _mode:
		"window":
			if get_tree().auto_accept_quit:
				push_error("Window close would bypass the graceful quit handler.")
			get_tree().root.close_requested.emit()
			get_tree().root.close_requested.emit()
		"pause":
			menu.hide()
			PauseManager.pause_requested.emit()
			var pause: PauseMenu = world.get_node(^"PauseMenu") as PauseMenu
			pause.btn_quit.pressed.emit()
			for node: Node in pause.root.dialog.get_children():
				if node is Button and (node as Button).text == "Quit game":
					(node as Button).pressed.emit()
					break
		"exit", "timeout":
			(menu.get("btn_exit") as Button).pressed.emit()
	_stopped = not player.playing and menu.get("_music_tween") == null

func _exit_tree() -> void:
	if _requested_at < 0:
		return
	var elapsed: int = Time.get_ticks_msec() - _requested_at
	var released: bool = _playback.get_ref() == null
	_held_playback = null
	var drained: bool = elapsed >= 200 if _mode == "timeout" else released
	if not _stopped or not drained or elapsed >= 2000:
		push_error("Shutdown %s: stopped=%s released=%s elapsed=%d ms" % [_mode, _stopped, released, elapsed])
		return
	print("MENU_SHUTDOWN: PASS (%s, %d ms)" % [_mode, elapsed])
