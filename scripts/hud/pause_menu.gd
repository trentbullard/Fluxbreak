# scripts/hud/pause_menu.gd (Godot 4.7.2)
extends CanvasLayer
class_name PauseMenu

@onready var root: Control = $ScreenRoot
@onready var btn_resume: Button = $ScreenRoot/CenterContainer/VBox/Resume
@onready var btn_restart: Button = $ScreenRoot/CenterContainer/VBox/Restart
@onready var btn_menu: Button = $ScreenRoot/CenterContainer/VBox/MainMenu
@onready var btn_quit: Button = $ScreenRoot/CenterContainer/VBox/Quit
@onready var stat_panel: StatPanel = $ScreenRoot/StatPanel
@onready var run_modifiers_panel: RunModifiersPanel = $ScreenRoot/RunModifiersPanel
@onready var btn_camera: Button = $ScreenRoot/CenterContainer/VBox/CameraSettings
@onready var camera_settings_panel: CameraSettingsPanel = $ScreenRoot/CameraSettingsPanel
@onready var btn_fire_control: Button = $ScreenRoot/FireControl
@onready var fire_control_panel: FireControlPanel = $ScreenRoot/FireControlPanel
@onready var run_help: Label = $ScreenRoot/RunHelp

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED

	_set_focus_modes()
	btn_resume.pressed.connect(_on_resume_clicked)
	btn_camera.pressed.connect(open_camera_settings)
	camera_settings_panel.closed.connect(_on_camera_settings_closed)
	btn_fire_control.pressed.connect(open_fire_control)
	fire_control_panel.closed.connect(_on_fire_control_closed)
	RunState.fire_control.changed.connect(_refresh_fire_control)
	EventBus.weapons_changed.connect(_refresh_fire_control.unbind(1))
	btn_restart.pressed.connect(_on_restart_clicked)
	btn_menu.pressed.connect(_on_menu_clicked)
	btn_quit.pressed.connect(_on_quit_clicked)
	
	PauseManager.paused_changed.connect(_on_paused_changed)
	get_viewport().size_changed.connect(_queue_run_help_layout)
	stat_panel.resized.connect(_queue_run_help_layout)
	run_modifiers_panel.resized.connect(_queue_run_help_layout)

func _on_paused_changed(is_paused: bool) -> void:
	visible = is_paused
	if not is_paused:
		camera_settings_panel.close_panel()
		fire_control_panel.close_panel()
	if is_paused:
		_refresh_fire_control()
		_refresh_run_help()
		btn_resume.grab_focus()
		if stat_panel != null:
			stat_panel.refresh()
		if run_modifiers_panel != null:
			run_modifiers_panel.refresh()

func _refresh_run_help() -> void:
	var stage: StageDef = GameFlow.get_current_stage()
	run_help.text = stage.combat_hint if stage != null else ""
	run_help.visible = not run_help.text.strip_edges().is_empty()
	_queue_run_help_layout()

func _queue_run_help_layout() -> void:
	_layout_run_help.call_deferred()

func _layout_run_help() -> void:
	btn_fire_control.offset_left = run_modifiers_panel.offset_left
	var title: Label = btn_fire_control.get_node("Title") as Label
	title.add_theme_font_size_override("font_size", 15 if btn_fire_control.size.x < 300.0 else 19)
	# Keep the stage hint centered, with room for both scrollable side panels.
	var center_x: float = root.get_global_rect().get_center().x
	var left_edge: float = stat_panel.get_global_rect().end.x + 16.0
	var right_edge: float = run_modifiers_panel.get_global_rect().position.x - 16.0
	var half_width: float = clampf(minf(center_x - left_edge, right_edge - center_x), 16.0, 380.0)
	run_help.offset_left = -half_width
	run_help.offset_right = half_width
	# Taller wrapped hints move upward in shorter windows, clear of Resume.
	var available_bottom: float = btn_resume.get_global_rect().position.y - root.global_position.y - 16.0
	run_help.offset_top = clampf(available_bottom - run_help.get_minimum_size().y, 20.0, 86.0)

func _unhandled_input(event: InputEvent) -> void:
	if not visible or camera_settings_panel.visible or fire_control_panel.visible:
		return
	if _is_controller_event(event) and get_viewport().gui_get_focus_owner() == null:
		_set_focus_modes()
		btn_resume.grab_focus()
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		PauseManager.resume_requested.emit()

func _input(event: InputEvent) -> void:
	if not visible or camera_settings_panel.visible or fire_control_panel.visible:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var controls: Array[Control] = [btn_resume, btn_camera, btn_restart, btn_menu, btn_quit, btn_fire_control]
	var focused_panel: ScrollContainer = _get_focused_panel(focused)
	if focused_panel != null:
		if _navigation_pressed(event, KEY_UP, "ui_up") or _navigation_pressed(event, KEY_DOWN, "ui_down"):
			var direction: int = -1 if _navigation_pressed(event, KEY_UP, "ui_up") else 1
			focused_panel.scroll_vertical += direction * 48
			get_viewport().set_input_as_handled()
			return
		var return_to_buttons: bool = (
			(focused_panel == stat_panel and _navigation_pressed(event, KEY_RIGHT, "ui_right"))
			or (focused_panel == run_modifiers_panel and _navigation_pressed(event, KEY_LEFT, "ui_left"))
		)
		if return_to_buttons:
			btn_resume.grab_focus()
			get_viewport().set_input_as_handled()
			return
	elif focused in controls:
		if _navigation_pressed(event, KEY_LEFT, "ui_left"):
			if focused == btn_fire_control:
				btn_resume.grab_focus()
			else:
				stat_panel.grab_focus()
			get_viewport().set_input_as_handled()
			return
		if _navigation_pressed(event, KEY_RIGHT, "ui_right"):
			if focused in [btn_menu, btn_quit]:
				btn_fire_control.grab_focus()
			elif focused != btn_fire_control:
				run_modifiers_panel.grab_focus()
			get_viewport().set_input_as_handled()
			return
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed:
		var key: Key = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
		if key == KEY_TAB or ((key == KEY_UP or key == KEY_DOWN) and focused_panel == null):
			var index: int = controls.find(get_viewport().gui_get_focus_owner())
			var backwards: bool = key == KEY_UP or (key == KEY_TAB and key_event.shift_pressed)
			index = posmod(index + (-1 if backwards else 1), controls.size())
			controls[index].grab_focus()
			get_viewport().set_input_as_handled()
			return
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
			var button: Button = get_viewport().gui_get_focus_owner() as Button
			if button in controls and not key_event.echo:
				button.pressed.emit()
				get_viewport().set_input_as_handled()
			return
	if not _is_controller_event(event):
		return
	if get_viewport().gui_get_focus_owner() != null:
		return
	btn_resume.grab_focus()

func _get_focused_panel(focused: Control) -> ScrollContainer:
	if focused == null:
		return null
	for panel: ScrollContainer in [stat_panel, run_modifiers_panel]:
		if focused == panel or panel.is_ancestor_of(focused):
			return panel
	return null

func _navigation_pressed(event: InputEvent, key: Key, action: StringName) -> bool:
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null:
		var pressed_key: Key = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
		return key_event.pressed and pressed_key == key
	return event.is_action_pressed(action, true)

func _player_mounts() -> TurretHardpointManager:
	var ship: Ship = get_tree().get_first_node_in_group("player") as Ship
	return ship.hardpoint_manager if ship != null else null

func _refresh_fire_control() -> void:
	if not visible:
		return
	var manager: TurretHardpointManager = _player_mounts()
	btn_fire_control.disabled = manager == null
	var occupied: Dictionary[int, bool] = {}
	if manager != null:
		for index: int in range(manager.get_weapon_count()):
			var id: int = manager.get_fire_group(index)
			if id != FireControlState.NO_GROUP:
				occupied[id] = true
	btn_fire_control.text = "%d / %d ACTIVE" % [occupied.size(), RunState.fire_control.get_group_count()]

func open_fire_control() -> void:
	if not visible or not PauseManager.is_paused or camera_settings_panel.visible:
		return
	var manager: TurretHardpointManager = _player_mounts()
	if manager != null:
		fire_control_panel.open_panel(manager)

func _on_fire_control_closed() -> void:
	if visible:
		btn_fire_control.grab_focus()

func open_camera_settings() -> void:
	if not visible or not PauseManager.is_paused or fire_control_panel.visible:
		return
	camera_settings_panel.open_panel()

func _on_camera_settings_closed() -> void:
	if visible:
		btn_camera.grab_focus()

func _on_resume_clicked() -> void:
	PauseManager.resume_requested.emit()

func _on_restart_clicked() -> void:
	visible = false
	PauseManager.restart_requested.emit()

func _on_menu_clicked() -> void:
	visible = false
	PauseManager.menu_requested.emit()

func _on_quit_clicked() -> void:
	PauseManager.quit_requested.emit()

func _set_focus_modes() -> void:
	btn_resume.focus_mode = Control.FOCUS_ALL
	btn_camera.focus_mode = Control.FOCUS_ALL
	btn_restart.focus_mode = Control.FOCUS_ALL
	btn_menu.focus_mode = Control.FOCUS_ALL
	btn_quit.focus_mode = Control.FOCUS_ALL
	btn_fire_control.focus_mode = Control.FOCUS_ALL

func _is_controller_event(event: InputEvent) -> bool:
	var joy_button: InputEventJoypadButton = event as InputEventJoypadButton
	if joy_button != null:
		return joy_button.pressed
	var joy_motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	return joy_motion != null and absf(joy_motion.axis_value) >= 0.5
