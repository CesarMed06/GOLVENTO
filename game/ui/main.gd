extends Control

var state: GameState
var current_slot: int = 0
var current_view: Control

func _ready() -> void:
	RenderingServer.set_default_clear_color(UiKit.BG)
	GameSettings.ensure_loaded()
	if GameSettings.fullscreen:
		get_window().mode = Window.MODE_FULLSCREEN
	SaveManager.migrate_legacy_save()
	_show_menu("")

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F11:
		_toggle_fullscreen()
	elif key.keycode == KEY_ESCAPE and _is_fullscreen():
		_toggle_fullscreen()

func _is_fullscreen() -> bool:
	var mode := get_window().mode
	return mode == Window.MODE_FULLSCREEN or mode == Window.MODE_EXCLUSIVE_FULLSCREEN

func _toggle_fullscreen() -> void:
	var window := get_window()
	var was_fullscreen := _is_fullscreen()
	if was_fullscreen:
		window.mode = Window.MODE_WINDOWED
	else:
		window.mode = Window.MODE_FULLSCREEN
	GameSettings.fullscreen = not was_fullscreen
	GameSettings.save_settings()

func _show_menu(message: String = "") -> void:
	var menu := MenuView.new(message)
	menu.career_selected.connect(_on_career_selected)
	menu.quit_requested.connect(_on_quit_requested)
	_swap_view(menu)
	state = null

func _show_home(message: String) -> void:
	var home := HomeView.new(state, message, SaveManager.slot_path(current_slot))
	home.play_match_requested.connect(_on_play_match_requested)
	home.state_reloaded.connect(_on_state_reloaded)
	home.fullscreen_requested.connect(_toggle_fullscreen)
	home.menu_requested.connect(_on_menu_requested)
	_swap_view(home)

func _on_career_selected(slot: int, new_state: GameState) -> void:
	current_slot = slot
	state = new_state
	_show_home("")

func _on_state_reloaded(new_state: GameState) -> void:
	state = new_state

func _on_play_match_requested() -> void:
	var match_setup := state.prepare_player_match()
	if match_setup.is_empty():
		_show_home("No hay partido disponible.")
		return
	var view := MatchView.new(match_setup)
	view.match_finished.connect(_on_match_finished)
	view.continue_requested.connect(_on_match_continue)
	_swap_view(view)

func _on_match_finished(result: MatchResult) -> void:
	state.complete_player_match(result)
	SaveManager.save_state(state, SaveManager.slot_path(current_slot))

func _on_match_continue() -> void:
	var league := state.get_player_league()
	var message := "Jornada %d disputada." % league.matchday
	if state.is_season_finished():
		message = "Temporada terminada. Revisa la clasificación."
	_show_home(message)

func _on_menu_requested() -> void:
	_show_menu("")

func _on_quit_requested() -> void:
	get_tree().quit()

func _swap_view(view: Control) -> void:
	if current_view != null:
		remove_child(current_view)
		current_view.queue_free()
	current_view = view
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(view)
