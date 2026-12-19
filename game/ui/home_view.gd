class_name HomeView
extends Control

signal play_match_requested
signal state_reloaded(new_state: GameState)
signal fullscreen_requested

const SAVE_PATH := "user://golvento_save.json"
const TAB_NAMES := ["CLASIFICACION", "PLANTILLA", "RESULTADOS"]
const POSITION_ORDER := {"GK": 0, "DF": 1, "MF": 2, "FW": 3}
const POSITION_COLORS := {"GK": Color("e8c547"), "DF": Color("7fb5e6"), "MF": Color("7fc98f"), "FW": Color("e58a7a")}

var state: GameState
var active_tab := 0
var status_message := ""

var club_crest: TextureRect
var club_name_label: Label
var club_meta_label: Label
var club_rating_label: Label
var next_card_box: VBoxContainer
var content_box: VBoxContainer
var tab_buttons: Array[Button] = []
var status_label: Label

func _init(initial_state: GameState, message: String = "") -> void:
	state = initial_state
	status_message = message

func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh()

func _build() -> void:
	var background := ColorRect.new()
	background.color = UiKit.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var row := HBoxContainer.new()
	margin.add_child(row)
	row.add_child(UiKit.spacer(true, false))
	var page := VBoxContainer.new()
	page.custom_minimum_size = Vector2(684.0, 0.0)
	page.add_theme_constant_override("separation", 8)
	row.add_child(page)
	row.add_child(UiKit.spacer(true, false))
	page.add_child(_build_header())
	page.add_child(_build_club_card())

	var next_panel := PanelContainer.new()
	next_panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 14, 10))
	next_card_box = VBoxContainer.new()
	next_card_box.add_theme_constant_override("separation", 8)
	next_panel.add_child(next_card_box)
	page.add_child(next_panel)

	page.add_child(_build_tabs())

	var content_panel := PanelContainer.new()
	content_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_panel.add_theme_stylebox_override("panel", UiKit.panel_box(true, 14, 10))
	content_box = VBoxContainer.new()
	content_box.add_theme_constant_override("separation", 4)
	content_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_panel.add_child(content_box)
	page.add_child(content_panel)

	page.add_child(_build_footer())
	status_label = UiKit.label("", 15, UiKit.MUTED)
	page.add_child(status_label)

func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(UiKit.emblem_rect(48))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titles.add_child(UiKit.label("GOLVENTO", 34, UiKit.GOLD, true))
	titles.add_child(UiKit.label("Football without limits", 15, UiKit.MUTED))
	header.add_child(titles)
	header.add_child(UiKit.spacer(true, false))
	var screen_button := UiKit.make_button("PANTALLA", "green", 9)
	screen_button.custom_minimum_size = Vector2(104.0, 34.0)
	screen_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	screen_button.pressed.connect(_on_fullscreen_pressed)
	header.add_child(screen_button)
	return header

func _build_club_card() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 14, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	club_crest = UiKit.crest(1, 44)
	row.add_child(club_crest)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	club_name_label = UiKit.label("", 26, UiKit.TEXT)
	info.add_child(club_name_label)
	club_meta_label = UiKit.label("", 15, UiKit.MUTED)
	info.add_child(club_meta_label)
	row.add_child(info)
	var rating_box := VBoxContainer.new()
	rating_box.add_theme_constant_override("separation", 0)
	rating_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rating_caption := UiKit.label("MEDIA", 10, UiKit.MUTED, true)
	rating_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rating_box.add_child(rating_caption)
	club_rating_label = UiKit.label("", 26, UiKit.GOLD, true)
	club_rating_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rating_box.add_child(club_rating_label)
	row.add_child(rating_box)
	return panel

func _build_tabs() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for index in range(TAB_NAMES.size()):
		var button := UiKit.make_button(str(TAB_NAMES[index]), "green", 11)
		button.custom_minimum_size = Vector2(0, 38)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_tab_pressed.bind(index))
		row.add_child(button)
		tab_buttons.append(button)
	return row

func _build_footer() -> Control:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	var save_button := UiKit.make_button("GUARDAR", "green", 11)
	save_button.custom_minimum_size = Vector2(0, 36)
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(_on_save_pressed)
	footer.add_child(save_button)
	var load_button := UiKit.make_button("CARGAR", "green", 11)
	load_button.custom_minimum_size = Vector2(0, 36)
	load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_button.pressed.connect(_on_load_pressed)
	footer.add_child(load_button)
	var career_button := UiKit.make_button("NUEVA CARRERA", "green", 11)
	career_button.custom_minimum_size = Vector2(0, 36)
	career_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	career_button.pressed.connect(_on_new_career_pressed)
	footer.add_child(career_button)
	return footer

func _refresh() -> void:
	if state == null:
		return
	var league := state.get_player_league()
	var club := state.get_player_club()
	if league == null or club == null:
		return
	club_crest.texture = UiKit.crest_texture(club.id)
	club_name_label.text = club.name
	var total_matchdays := league.calendar.size()
	var shown_matchday := mini(league.matchday + 1, total_matchdays)
	club_meta_label.text = "%s · Temporada %d · Jornada %d/%d" % [league.division_name(), state.season, shown_matchday, total_matchdays]
	club_rating_label.text = str(int(round(club.overall_rating())))
	_populate_next_card()
	_style_tabs()
	_populate_content()
	if status_label != null:
		status_label.text = status_message

func _populate_next_card() -> void:
	UiKit.clear_children(next_card_box)
	var league := state.get_player_league()
	if state.is_season_finished():
		_build_finished_card(league)
		return
	var fixture := state.get_next_player_fixture()
	if fixture.is_empty():
		next_card_box.add_child(UiKit.label("Sin partido programado", 20, UiKit.TEXT))
		return
	var home_club := league.get_club(int(fixture["home"]))
	var away_club := league.get_club(int(fixture["away"]))
	var at_home := int(fixture["home"]) == state.player_club_id

	var header := HBoxContainer.new()
	header.add_child(UiKit.label("PROXIMO PARTIDO", 12, UiKit.GOLD, true))
	header.add_child(UiKit.spacer(true, false))
	var place := "EN CASA" if at_home else "A DOMICILIO"
	header.add_child(UiKit.label("JORNADA %d · %s" % [league.matchday + 1, place], 10, UiKit.MUTED, true))
	next_card_box.add_child(header)

	var match_panel := PanelContainer.new()
	match_panel.add_theme_stylebox_override("panel", UiKit.panel_box(true, 10, 6))
	var match_row := HBoxContainer.new()
	match_row.add_theme_constant_override("separation", 8)
	match_panel.add_child(match_row)
	match_row.add_child(UiKit.crest(home_club.id, 32))
	var home_label := UiKit.label(home_club.name, 18, UiKit.TEXT)
	home_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	home_label.clip_text = true
	match_row.add_child(home_label)
	match_row.add_child(UiKit.label("VS", 22, UiKit.GOLD, true))
	var away_label := UiKit.label(away_club.name, 18, UiKit.TEXT)
	away_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	away_label.clip_text = true
	match_row.add_child(away_label)
	match_row.add_child(UiKit.crest(away_club.id, 32))
	next_card_box.add_child(match_panel)

	var play_button := UiKit.make_button("JUGAR PARTIDO", "gold", 18)
	play_button.custom_minimum_size = Vector2(0, 52)
	play_button.pressed.connect(_on_play_pressed)
	next_card_box.add_child(play_button)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	var sim_button := UiKit.make_button("SIMULAR JORNADA", "green", 11)
	sim_button.custom_minimum_size = Vector2(0, 38)
	sim_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sim_button.pressed.connect(_on_simulate_matchday_pressed)
	actions.add_child(sim_button)
	var season_button := UiKit.make_button("SIMULAR TEMPORADA", "green", 11)
	season_button.custom_minimum_size = Vector2(0, 38)
	season_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	season_button.pressed.connect(_on_simulate_season_pressed)
	actions.add_child(season_button)
	next_card_box.add_child(actions)

func _build_finished_card(league: League) -> void:
	next_card_box.add_child(UiKit.label("TEMPORADA TERMINADA", 12, UiKit.GOLD, true))
	next_card_box.add_child(UiKit.label("%s · Temporada %d" % [league.division_name(), state.season], 16, UiKit.MUTED))
	var champion := state.get_champion(league.division)
	var champion_name := "—"
	if champion != null:
		champion_name = champion.name
	next_card_box.add_child(UiKit.label("Campeón: " + champion_name, 24, UiKit.TEXT))
	var table := league.standings_table()
	var position := 1
	var points := 0
	var difference := 0
	for index in range(table.size()):
		var row: Dictionary = table[index]
		if int(row["club_id"]) == state.player_club_id:
			position = index + 1
			points = int(row["points"])
			difference = int(row["goal_difference"])
	var difference_text := ("+%d" % difference) if difference > 0 else str(difference)
	next_card_box.add_child(UiKit.label("Tu club acaba en el puesto %d con %d puntos (DG %s)." % [position, points, difference_text], 17, UiKit.MUTED))
	var new_button := UiKit.make_button("NUEVA TEMPORADA", "gold", 18)
	new_button.custom_minimum_size = Vector2(0, 52)
	new_button.pressed.connect(_on_new_season_pressed)
	next_card_box.add_child(new_button)

func _style_tabs() -> void:
	for index in range(tab_buttons.size()):
		var button := tab_buttons[index]
		UiKit.style_button(button, "gold" if index == active_tab else "green")

func _populate_content() -> void:
	UiKit.clear_children(content_box)
	match active_tab:
		0:
			_populate_standings()
		1:
			_populate_squad()
		2:
			_populate_results()

func _populate_standings() -> void:
	var league := state.get_player_league()
	var table := league.standings_table()
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(_cell("POS", 40.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	header.add_child(_cell("CLUB", 400.0, HORIZONTAL_ALIGNMENT_LEFT, 10, UiKit.MUTED, true))
	header.add_child(_cell("PJ", 48.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	header.add_child(_cell("DG", 64.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	header.add_child(_cell("PTS", 54.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	content_box.add_child(header)
	for index in range(table.size()):
		var row: Dictionary = table[index]
		var highlight := int(row["club_id"]) == state.player_club_id
		var row_color := UiKit.GOLD if highlight else UiKit.TEXT
		var number_color := UiKit.GOLD if highlight else UiKit.SOFT
		var position_color := UiKit.SOFT
		if highlight or index == 0:
			position_color = UiKit.GOLD
		elif index >= table.size() - 2:
			position_color = UiKit.DIM
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.add_child(_cell(str(index + 1), 40.0, HORIZONTAL_ALIGNMENT_CENTER, 14, position_color, true))
		line.add_child(_cell(str(row["club_name"]), 400.0, HORIZONTAL_ALIGNMENT_LEFT, 18, row_color))
		line.add_child(_cell(str(int(row["played"])), 48.0, HORIZONTAL_ALIGNMENT_CENTER, 15, number_color, true))
		var difference := int(row["goal_difference"])
		var difference_text := ("+%d" % difference) if difference > 0 else str(difference)
		line.add_child(_cell(difference_text, 64.0, HORIZONTAL_ALIGNMENT_CENTER, 15, number_color, true))
		line.add_child(_cell(str(int(row["points"])), 54.0, HORIZONTAL_ALIGNMENT_CENTER, 15, UiKit.GOLD if highlight else UiKit.TEXT, true))
		content_box.add_child(line)

func _populate_squad() -> void:
	var club := state.get_player_club()
	var squad: Array[PlayerData] = []
	for player in club.players:
		squad.append(player)
	squad.sort_custom(_compare_squad)
	var eleven_ids := {}
	for player in club.starting_eleven():
		eleven_ids[player.id] = true
	var total_age := 0
	for player in squad:
		total_age += player.age
	var average_age := float(total_age) / maxf(1.0, float(squad.size()))
	content_box.add_child(UiKit.label("%d jugadores · Media %d · Edad media %d años" % [squad.size(), int(round(club.overall_rating())), int(round(average_age))], 17, UiKit.TEXT))
	content_box.add_child(UiKit.label("Los once titulares se muestran en color claro.", 14, UiKit.MUTED))
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(_cell("POS", 46.0, HORIZONTAL_ALIGNMENT_LEFT, 10, UiKit.MUTED, true))
	header.add_child(_cell("JUGADOR", 300.0, HORIZONTAL_ALIGNMENT_LEFT, 10, UiKit.MUTED, true))
	header.add_child(_cell("EDAD", 56.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	header.add_child(_cell("MED", 56.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	header.add_child(_cell("ATA", 56.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	header.add_child(_cell("DEF", 56.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	content_box.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for player in squad:
		var starter := eleven_ids.has(player.id)
		var name_color := UiKit.TEXT if starter else UiKit.MUTED
		var number_color := UiKit.SOFT if starter else UiKit.DIM
		var pos_color: Color = POSITION_COLORS.get(player.position, UiKit.TEXT)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.add_child(_cell(player.position, 46.0, HORIZONTAL_ALIGNMENT_LEFT, 17, pos_color))
		line.add_child(_cell(player.name, 300.0, HORIZONTAL_ALIGNMENT_LEFT, 18, name_color))
		line.add_child(_cell(str(player.age), 56.0, HORIZONTAL_ALIGNMENT_CENTER, 14, number_color, true))
		line.add_child(_cell(str(player.overall), 56.0, HORIZONTAL_ALIGNMENT_CENTER, 15, name_color, true))
		line.add_child(_cell(str(player.attack), 56.0, HORIZONTAL_ALIGNMENT_CENTER, 14, number_color, true))
		line.add_child(_cell(str(player.defense), 56.0, HORIZONTAL_ALIGNMENT_CENTER, 14, number_color, true))
		list.add_child(line)

func _populate_results() -> void:
	if state.last_results.is_empty():
		var empty := UiKit.label("Aún no hay resultados. Pulsa JUGAR PARTIDO para disputar la primera jornada.", 18, UiKit.MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content_box.add_child(empty)
		return
	var league := state.get_player_league()
	var own_results: Array = []
	var other_results: Array = []
	for result in state.last_results:
		var entry: Dictionary = result
		if int(entry.get("division", 0)) == league.division:
			own_results.append(entry)
		else:
			other_results.append(entry)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(_cell("DIV", 40.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	header.add_child(_cell("LOCAL", 235.0, HORIZONTAL_ALIGNMENT_RIGHT, 10, UiKit.MUTED, true))
	header.add_child(_cell("RESULTADO", 110.0, HORIZONTAL_ALIGNMENT_CENTER, 10, UiKit.MUTED, true))
	header.add_child(_cell("VISITANTE", 235.0, HORIZONTAL_ALIGNMENT_LEFT, 10, UiKit.MUTED, true))
	content_box.add_child(header)
	var ordered: Array = []
	ordered.append_array(own_results)
	ordered.append_array(other_results)
	for result in ordered:
		var entry: Dictionary = result
		var highlight := int(entry["home_id"]) == state.player_club_id or int(entry["away_id"]) == state.player_club_id
		var team_color := UiKit.GOLD if highlight else UiKit.TEXT
		var division_tag := "D1" if int(entry["division"]) == 1 else "D2"
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.add_child(_cell(division_tag, 40.0, HORIZONTAL_ALIGNMENT_CENTER, 11, UiKit.GOLD if highlight else UiKit.DIM, true))
		line.add_child(_cell(str(entry["home"]), 235.0, HORIZONTAL_ALIGNMENT_RIGHT, 17, team_color))
		line.add_child(_cell("%d - %d" % [int(entry["home_goals"]), int(entry["away_goals"])], 110.0, HORIZONTAL_ALIGNMENT_CENTER, 16, UiKit.GOLD, true))
		line.add_child(_cell(str(entry["away"]), 235.0, HORIZONTAL_ALIGNMENT_LEFT, 17, team_color))
		content_box.add_child(line)

func _cell(text: String, width: float, alignment: int, size: int, color: Color, heading: bool = false) -> Label:
	var cell := UiKit.label(text, size, color, heading)
	cell.custom_minimum_size.x = width
	cell.horizontal_alignment = alignment
	return cell

func _compare_squad(a: PlayerData, b: PlayerData) -> bool:
	var order_a: int = int(POSITION_ORDER.get(a.position, 9))
	var order_b: int = int(POSITION_ORDER.get(b.position, 9))
	if order_a != order_b:
		return order_a < order_b
	if a.overall != b.overall:
		return a.overall > b.overall
	return a.name < b.name

func _on_tab_pressed(index: int) -> void:
	if index == active_tab:
		return
	active_tab = index
	_style_tabs()
	_populate_content()

func _on_fullscreen_pressed() -> void:
	fullscreen_requested.emit()

func _on_play_pressed() -> void:
	if state.is_season_finished():
		return
	play_match_requested.emit()

func _on_simulate_matchday_pressed() -> void:
	if state.is_season_finished():
		return
	state.play_next_matchday()
	SaveManager.save_state(state, SAVE_PATH)
	active_tab = 2
	status_message = "Jornada simulada."
	_refresh()

func _on_simulate_season_pressed() -> void:
	if state.is_season_finished():
		return
	state.simulate_rest_of_season()
	SaveManager.save_state(state, SAVE_PATH)
	status_message = "Temporada simulada."
	_refresh()

func _on_new_season_pressed() -> void:
	state.reset_season()
	SaveManager.save_state(state, SAVE_PATH)
	status_message = "Nueva temporada lista."
	_refresh()

func _on_save_pressed() -> void:
	status_message = "Partida guardada." if SaveManager.save_state(state, SAVE_PATH) else "No se pudo guardar."
	status_label.text = status_message

func _on_load_pressed() -> void:
	var loaded := SaveManager.load_state(SAVE_PATH)
	if loaded == null:
		status_message = "No hay partida guardada."
		status_label.text = status_message
		return
	state = loaded
	status_message = "Partida cargada."
	state_reloaded.emit(state)
	_refresh()

func _on_new_career_pressed() -> void:
	state = GameState.create_new(randi())
	SaveManager.save_state(state, SAVE_PATH)
	active_tab = 0
	status_message = "Nueva carrera creada."
	state_reloaded.emit(state)
	_refresh()
