extends Control

const SAVE_PATH := "user://golvento_save.json"

var state: GameState
var current_view: Control

func _ready() -> void:
	RenderingServer.set_default_clear_color(UiKit.BG)
	if SaveManager.has_save(SAVE_PATH):
		state = SaveManager.load_state(SAVE_PATH)
	if state == null:
		state = GameState.create_new(randi())
	_show_home("")

func _show_home(message: String) -> void:
	var home := HomeView.new(state, message)
	home.play_match_requested.connect(_on_play_match_requested)
	home.state_reloaded.connect(_on_state_reloaded)
	_swap_view(home)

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
	SaveManager.save_state(state, SAVE_PATH)

func _on_match_continue() -> void:
	var league := state.get_player_league()
	var message := "Jornada %d disputada." % league.matchday
	if state.is_season_finished():
		message = "Temporada terminada. Revisa la clasificación."
	_show_home(message)

func _swap_view(view: Control) -> void:
	if current_view != null:
		remove_child(current_view)
		current_view.queue_free()
	current_view = view
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(view)
