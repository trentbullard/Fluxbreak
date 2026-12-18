# scripts/hud/pause_menu.gd (Godot 4.7.2)
extends CanvasLayer
class_name PauseMenu

@onready var root: BridgeSurface = $ScreenRoot
@onready var btn_resume: Button = $ScreenRoot/CenterContainer/VBox/Resume
@onready var btn_restart: Button = $ScreenRoot/CenterContainer/VBox/Restart
@onready var btn_menu: Button = $ScreenRoot/CenterContainer/VBox/MainMenu
@onready var btn_quit: Button = $ScreenRoot/CenterContainer/VBox/Quit
@onready var stat_panel: StatPanel = $ScreenRoot/StatPanel
@onready var run_modifiers_panel: RunModifiersPanel = $ScreenRoot/RunModifiersPanel
@onready var btn_camera: Button = $ScreenRoot/CenterContainer/VBox/CameraSettings
@onready var options: OptionsPanel = $ScreenRoot/OptionsPanel
@onready var camera_settings_panel: CameraSettingsPanel = $ScreenRoot/CameraSettingsPanel
@onready var btn_fire_control: Button = $ScreenRoot/FireControl
@onready var fire_control_panel: FireControlPanel = $ScreenRoot/FireControlPanel
@onready var run_help: Label = $ScreenRoot/RunHelp

var _actions: Array[Button] = []
var _held_axis: int = -1

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_actions = [btn_resume, btn_camera, btn_restart, btn_menu, btn_quit, btn_fire_control]
	stat_panel.setup(root)
	run_modifiers_panel.setup(root)
	btn_resume.pressed.connect(_on_resume_clicked)
	btn_camera.pressed.connect(open_options)
	options.camera_panel = camera_settings_panel
	options.camera_button.pressed.connect(open_camera_settings)
	options.closed.connect(_on_options_closed)
	camera_settings_panel.closed.connect(_on_camera_settings_closed)
	btn_fire_control.pressed.connect(open_fire_control)
	fire_control_panel.closed.connect(_on_fire_control_closed)
	RunState.fire_control.changed.connect(_refresh_fire_control)
	EventBus.weapons_changed.connect(_on_weapons_changed.unbind(1))
	btn_restart.pressed.connect(_confirm.bind("Restart this run?", "Restart", _on_restart_clicked))
	btn_menu.pressed.connect(_confirm.bind("Return to the main menu?", "Main menu", _on_menu_clicked))
	btn_quit.pressed.connect(_confirm.bind("Quit Fluxbreak?", "Quit game", _on_quit_clicked))
	PauseManager.paused_changed.connect(_on_paused_changed)

func _on_paused_changed(is_paused: bool) -> void:
	visible = is_paused
	_held_axis = -1
	if not is_paused:
		stat_panel.picker.get_popup().hide()
		stat_panel.close_overview(false)
		root.dismiss(false)
		options.hide()
		camera_settings_panel.close_panel()
		fire_control_panel.close_panel()
		return
	root.refresh(get_tree().get_first_node_in_group("player") as Ship)
	_refresh_fire_control()
	stat_panel.refresh()
	run_modifiers_panel.refresh()
	btn_resume.grab_focus()

func _on_weapons_changed() -> void:
	if visible:
		_refresh_fire_control()
		stat_panel.refresh()

func _confirm(title: String, action: String, callback: Callable) -> void:
	if _on_bridge():
		root.ask_to_leave(title, action, callback)

func _on_bridge() -> bool:
	return visible and PauseManager.is_paused and root.dialog == null and not root.expanded \
		and not (camera_settings_panel.visible or fire_control_panel.visible or options.visible)

func _input(event: InputEvent) -> void:
	if not visible or camera_settings_panel.visible or fire_control_panel.visible or options.visible:
		return
	if event is InputEventMouse or stat_panel.picker.get_popup().visible:
		return
	var keyboard: InputEventKey = event as InputEventKey
	var key: Key = KEY_NONE
	if keyboard != null:
		if not keyboard.pressed:
			return
		key = keyboard.physical_keycode if keyboard.physical_keycode != KEY_NONE else keyboard.keycode
	if key == KEY_ESCAPE or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if event.is_echo():
			return
		if root.dialog != null:
			root.dismiss()
		elif root.expanded:
			stat_panel.close_overview()
		else:
			_on_resume_clicked()
		return
	# A held stick should not traverse the entire focus ring in one flick.
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion != null:
		if motion.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		get_viewport().set_input_as_handled()
		if absf(motion.axis_value) <= 0.3 and motion.axis == _held_axis:
			_held_axis = -1
		if _held_axis != -1 or absf(motion.axis_value) < 0.55:
			return
		_held_axis = motion.axis
	var focus: Control = get_viewport().gui_get_focus_owner()
	var action: bool = key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or event.is_action_pressed("ui_accept")
	var dx: int = int(key == KEY_RIGHT or event.is_action_pressed("ui_right")) - int(key == KEY_LEFT or event.is_action_pressed("ui_left"))
	var dy: int = int(key == KEY_DOWN or event.is_action_pressed("ui_down")) - int(key == KEY_UP or event.is_action_pressed("ui_up"))
	if key != KEY_TAB and not action and dx == 0 and dy == 0:
		return
	get_viewport().set_input_as_handled()
	if root.dialog != null:
		_navigate_prompt(focus, action and not event.is_echo(), dx != 0 or dy != 0 or key == KEY_TAB)
	elif focus == null or not root.is_ancestor_of(focus):
		(stat_panel.back if root.expanded else btn_resume).grab_focus()
	elif key == KEY_TAB:
		_cycle(_tab_order(), focus, -1 if keyboard.shift_pressed else 1)
	elif action:
		if not event.is_echo():
			_activate(focus)
	elif root.expanded:
		_navigate_overview(focus, dx, dy)
	elif focus is Button and focus in _actions:
		if dx < 0:
			(btn_resume if focus == btn_fire_control else stat_panel).grab_focus()
		elif dx > 0:
			if focus != btn_fire_control:
				(btn_fire_control if focus in [btn_menu, btn_quit] and not btn_fire_control.disabled else run_modifiers_panel).grab_focus()
		else:
			_cycle(_actions, focus, dy)
	else:
		_navigate_side(focus, dx, dy)

func _navigate_prompt(focus: Control, activate: bool, move: bool) -> void:
	var buttons: Array[Button] = []
	for node: Node in root.dialog.get_children():
		if node is Button:
			buttons.append(node as Button)
	if not focus is Button or focus not in buttons:
		buttons[0].grab_focus()
	elif activate:
		_activate(focus)
	elif move:
		_cycle(buttons, focus, 1)

func _activate(focus: Control) -> void:
	if focus == stat_panel.picker:
		stat_panel.picker.show_popup()
	elif focus is Button and not (focus as Button).disabled:
		(focus as Button).pressed.emit()
	elif focus == stat_panel.overview_scroll:
		_selected(stat_panel.overview_tabs).grab_focus()
	elif focus == stat_panel or focus == run_modifiers_panel:
		_selected(stat_panel.tabs if focus == stat_panel else run_modifiers_panel.tabs).grab_focus()

func _tab_order() -> Array[Control]:
	var order: Array[Control] = []
	if root.expanded:
		order.append_array(stat_panel.overview_tabs)
		order.append(stat_panel.overview_scroll)
		order.append(stat_panel.back)
	else:
		order.append_array(_actions)
		order.append(stat_panel.all_stats)
		order.append_array(stat_panel.tabs)
		order.append(stat_panel.picker)
		order.append_array(stat_panel.beam_tabs)
		order.append(stat_panel)
		order.append_array(run_modifiers_panel.tabs)
		order.append(run_modifiers_panel)
	return order

func _cycle(controls: Array, focus: Control, step: int) -> void:
	var origin: int = controls.find(focus)
	for i: int in range(1, controls.size() + 1):
		var candidate: Control = controls[posmod(origin + i * step, controls.size())]
		if candidate.is_visible_in_tree() and not (candidate is Button and (candidate as Button).disabled):
			candidate.grab_focus()
			return

func _selected(tabs: Array[Button]) -> Button:
	for tab: Button in tabs:
		if tab.button_pressed:
			return tab
	return tabs[0]

func _navigate_side(focus: Control, dx: int, dy: int) -> void:
	var button: Button = focus as Button
	var right: bool = focus == run_modifiers_panel or button in run_modifiers_panel.tabs
	var panel: ScrollContainer = run_modifiers_panel if right else stat_panel
	var tabs: Array[Button] = run_modifiers_panel.tabs if right else stat_panel.tabs
	if dx != 0:
		if focus == stat_panel.picker:
			stat_panel.step(dx)
		elif button in tabs:
			_cycle(tabs, focus, dx)
		elif button in stat_panel.beam_tabs:
			_cycle(stat_panel.beam_tabs, focus, dx)
		else:
			btn_resume.grab_focus()
		return
	if focus == panel:
		var old: int = panel.scroll_vertical
		panel.scroll_vertical += dy * 72
		if old != panel.scroll_vertical:
			return
	# One vertical stop per row, with horizontal travel inside tabs.
	var rows: Array[Control] = []
	if not right:
		rows.append(stat_panel.all_stats)
	rows.append(focus if button in tabs else _selected(tabs))
	if not right:
		rows.append(stat_panel.picker)
		rows.append(focus if button in stat_panel.beam_tabs else _selected(stat_panel.beam_tabs))
	rows.append(panel)
	_cycle(rows, focus, dy)

func _navigate_overview(focus: Control, dx: int, dy: int) -> void:
	var tabs: Array[Button] = stat_panel.overview_tabs
	var scroll: ScrollContainer = stat_panel.overview_scroll
	if dx != 0:
		if focus == stat_panel.back:
			_selected(tabs).grab_focus()
		else:
			_cycle(tabs, _selected(tabs) if focus == scroll else focus, dx)
	elif focus == scroll:
		if dy < 0 and scroll.scroll_vertical == 0:
			_selected(tabs).grab_focus()
		else:
			scroll.scroll_vertical += dy * 100
	elif focus == stat_panel.back:
		_selected(tabs).grab_focus()
	elif dy < 0:
		stat_panel.back.grab_focus()
	else:
		scroll.grab_focus()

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
	btn_fire_control.text = "%d / %d   ›" % [occupied.size(), RunState.fire_control.get_group_count()]

func open_fire_control() -> void:
	if not _on_bridge():
		return
	var manager: TurretHardpointManager = _player_mounts()
	if manager != null:
		fire_control_panel.open_panel(manager)

func _on_fire_control_closed() -> void:
	if visible:
		stat_panel.refresh()
		btn_fire_control.grab_focus()

func open_options() -> void:
	if _on_bridge():
		options.open_panel()

func _on_options_closed() -> void:
	if visible:
		btn_camera.grab_focus()

func open_camera_settings() -> void:
	if not visible or not PauseManager.is_paused or fire_control_panel.visible or root.expanded or root.dialog != null:
		return
	camera_settings_panel.open_panel()

func _on_camera_settings_closed() -> void:
	if visible and options.visible:
		options.camera_button.grab_focus()
	elif visible:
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
