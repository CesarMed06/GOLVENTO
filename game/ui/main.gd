extends Control

const SAVE_PATH := "user://golvento_save.json"
const BG_COLOR := Color("#0f1b13")
const MUTED_COLOR := Color("#9db39f")
const ACCENT_COLOR := Color("#e3c063")
const LIGHT_COLOR := Color("#f2f6f0")

var state: GameState
var status_label: Label
var club_label: Label
var division_label: Label
var next_match_label: Label
var standings_grid: GridContainer
var results_label: Label
var play_button: Button
var sim_button: Button
var new_season_button: Button

func _ready() -> void:
	_build_ui()
	if SaveManager.has_save(SAVE_PATH):
		state = SaveManager.load_state(SAVE_PATH)
	if state == null:
		_new_career()
	_refresh()

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = BG_COLOR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)

	column.add_child(_label("GOLVENTO", 46, ACCENT_COLOR))
	column.add_child(_label("Football without limits", 18, MUTED_COLOR))

	var club_block := VBoxContainer.new()
	club_block.add_theme_constant_override("separation", 4)
	column.add_child(club_block)
	club_label = _label("", 30, LIGHT_COLOR)
	club_block.add_child(club_label)
	division_label = _label("", 18, MUTED_COLOR)
	club_block.add_child(division_label)

	var next_panel := PanelContainer.new()
	column.add_child(next_panel)
	var next_box := VBoxContainer.new()
	next_box.add_theme_constant_override("separation", 10)
	next_panel.add_child(next_box)
	next_box.add_child(_label("Próximo partido", 16, MUTED_COLOR))
	next_match_label = _label("", 24, LIGHT_COLOR)
	next_match_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_box.add_child(next_match_label)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	next_box.add_child(actions)
	play_button = _button("Jugar partido")
	play_button.pressed.connect(_on_play_pressed)
	actions.add_child(play_button)
	sim_button = _button("Simular temporada")
	sim_button.pressed.connect(_on_simulate_season_pressed)
	actions.add_child(sim_button)
	new_season_button = _button("Nueva temporada")
	new_season_button.pressed.connect(_on_new_season_pressed)
	new_season_button.visible = false
	actions.add_child(new_season_button)

	column.add_child(_label("Clasificación", 22, LIGHT_COLOR))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 330)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	standings_grid = GridContainer.new()
	standings_grid.columns = 5
	standings_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	standings_grid.add_theme_constant_override("h_separation", 16)
	standings_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(standings_grid)

	column.add_child(_label("Últimos resultados", 18, MUTED_COLOR))
	results_label = _label("", 15, MUTED_COLOR)
	results_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(results_label)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	column.add_child(footer)
	var save_button := _button("Guardar")
	save_button.pressed.connect(_on_save_pressed)
	footer.add_child(save_button)
	var load_button := _button("Cargar")
	load_button.pressed.connect(_on_load_pressed)
	footer.add_child(load_button)
	var career_button := _button("Nueva carrera")
	career_button.pressed.connect(_on_new_career_pressed)
	footer.add_child(career_button)

	status_label = _label("", 15, MUTED_COLOR)
	column.add_child(status_label)

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 18)
	return button

func _refresh() -> void:
	if state == null:
		return
	var league := state.get_player_league()
	var club := state.get_player_club()
	if league == null or club == null:
		return
	club_label.text = club.name
	division_label.text = "%s · Temporada %d" % [league.division_name(), state.season]
	if state.is_season_finished():
		var champion := state.get_champion(league.division)
		var champion_name := "—"
		if champion != null:
			champion_name = champion.name
		next_match_label.text = "Temporada terminada. Campeón: " + champion_name
		play_button.disabled = true
		sim_button.disabled = true
		new_season_button.visible = true
	else:
		play_button.disabled = false
		sim_button.disabled = false
		new_season_button.visible = false
		var fixture := state.get_next_player_fixture()
		if fixture.is_empty():
			next_match_label.text = "Sin partido programado"
		else:
			var home := league.get_club(int(fixture["home"]))
			var away := league.get_club(int(fixture["away"]))
			var location := ""
			if int(fixture["home"]) != state.player_club_id:
				location = " (fuera)"
			next_match_label.text = "%s vs %s%s" % [home.name, away.name, location]
	_populate_standings(league)
	_populate_results()

func _populate_standings(league: League) -> void:
	_clear(standings_grid)
	for header in ["Pos", "Club", "PJ", "DG", "Pts"]:
		standings_grid.add_child(_label(str(header), 15, MUTED_COLOR))
	var table := league.standings_table()
	for index in range(table.size()):
		var row: Dictionary = table[index]
		var highlight := int(row["club_id"]) == state.player_club_id
		var color := ACCENT_COLOR if highlight else Color("#e6eee3")
		standings_grid.add_child(_label(str(index + 1), 16, color))
		standings_grid.add_child(_label(str(row["club_name"]), 16, color))
		standings_grid.add_child(_label(str(int(row["played"])), 16, color))
		var difference := int(row["goal_difference"])
		var difference_text := ("+%d" % difference) if difference > 0 else str(difference)
		standings_grid.add_child(_label(difference_text, 16, color))
		standings_grid.add_child(_label(str(int(row["points"])), 16, color))

func _populate_results() -> void:
	if state.last_results.is_empty():
		results_label.text = "Pulsa Jugar partido para disputar la primera jornada."
		return
	var lines := PackedStringArray()
	for result in state.last_results:
		lines.append("%s %d - %d %s" % [result["home"], int(result["home_goals"]), int(result["away_goals"]), result["away"]])
	results_label.text = "\n".join(lines)

func _clear(node: Node) -> void:
	for child in node.get_children():
		child.free()

func _on_play_pressed() -> void:
	state.play_next_matchday()
	SaveManager.save_state(state, SAVE_PATH)
	status_label.text = "Jornada disputada y partida guardada."
	_refresh()

func _on_simulate_season_pressed() -> void:
	state.simulate_rest_of_season()
	SaveManager.save_state(state, SAVE_PATH)
	status_label.text = "Temporada simulada."
	_refresh()

func _on_new_season_pressed() -> void:
	state.reset_season()
	SaveManager.save_state(state, SAVE_PATH)
	status_label.text = "Nueva temporada lista."
	_refresh()

func _on_save_pressed() -> void:
	if SaveManager.save_state(state, SAVE_PATH):
		status_label.text = "Partida guardada."
	else:
		status_label.text = "No se pudo guardar."

func _on_load_pressed() -> void:
	var loaded := SaveManager.load_state(SAVE_PATH)
	if loaded == null:
		status_label.text = "No hay partida guardada."
		return
	state = loaded
	status_label.text = "Partida cargada."
	_refresh()

func _on_new_career_pressed() -> void:
	_new_career()
	SaveManager.save_state(state, SAVE_PATH)
	status_label.text = "Nueva carrera creada."
	_refresh()

func _new_career() -> void:
	state = GameState.create_new(randi())
