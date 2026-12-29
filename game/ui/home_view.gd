class_name HomeView
extends Control

signal play_match_requested
signal state_reloaded(new_state: GameState)
signal fullscreen_requested
signal menu_requested

const TAB_NAMES := ["CLASIFICACION", "PLANTILLA", "TACTICAS", "RESULTADOS"]
const SORT_OPTIONS := [["overall", "MEDIA"], ["position", "POS"], ["age", "EDAD"], ["attack", "ATA"], ["defense", "DEF"], ["name", "NOMBRE"]]
const DESCENDING_SORTS := ["overall", "attack", "defense"]
const POSITION_COLORS := {"GK": Color("e8c547"), "DF": Color("7fb5e6"), "MF": Color("7fc98f"), "FW": Color("e58a7a")}
const ROLE_ORDER := {"POR": 0, "LD": 1, "DFC": 2, "LI": 3, "MCD": 4, "MC": 5, "MCO": 6, "MD": 7, "MI": 8, "DC": 9, "ED": 10, "EI": 11}
const STANDING_COLUMNS := [["PTS", 38.0], ["PJ", 30.0], ["PG", 30.0], ["PE", 30.0], ["PP", 30.0], ["GF", 30.0], ["GC", 30.0], ["DG", 44.0]]
const ZONE_STYLE := {
	"champion": ["CAMPEON", Color("f0cd6a")],
	"promotion": ["ASCENSO DIRECTO", Color("86d98c")],
	"playoff": ["PLAYOFFS", Color("7fb6ef")],
	"europa": ["EUROPA", Color("7fb6ef")],
	"relegation": ["DESCENSO", Color("f29a90")],
}
const FORM_COLORS := {"V": Color("86d98c"), "E": Color("e9c276"), "D": Color("f29a90")}
const AWAY_BAR_COLOR := Color("6f9fd1")

var state: GameState
var active_tab := 0
var status_message := ""
var squad_sort_key := "overall"
var squad_sort_ascending := false
var _save_path := ""
var _lineup_selected_slot := -1
var _tactics_scroll: ScrollContainer
var _tactics_scroll_pos := 0

var club_crest: TextureRect
var club_name_label: Label
var club_meta_label: Label
var club_rating_label: Label
var next_card_box: VBoxContainer
var content_box: VBoxContainer
var tab_buttons: Array[Button] = []
var status_label: Label
var _overlay: Control

func _init(initial_state: GameState, message: String = "", save_path: String = "") -> void:
	state = initial_state
	status_message = message
	_save_path = save_path

func _ready() -> void:
	if _save_path == "":
		_save_path = SaveManager.DEFAULT_PATH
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

	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.z_index = 20
	_overlay.visible = false
	add_child(_overlay)

func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(UiKit.emblem_rect(48))
	var title := UiKit.label("GOLVENTO", 36, UiKit.GOLD, true)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	header.add_child(UiKit.spacer(true, false))
	var screen_button := UiKit.make_button("PANTALLA", "green", 10)
	screen_button.custom_minimum_size = Vector2(112.0, 36.0)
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
	club_meta_label = UiKit.label("", 16, UiKit.MUTED)
	info.add_child(club_meta_label)
	row.add_child(info)
	var rating_box := VBoxContainer.new()
	rating_box.add_theme_constant_override("separation", 0)
	rating_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rating_caption := UiKit.label("MEDIA", 11, UiKit.MUTED, true)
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
		var button := UiKit.make_button(str(TAB_NAMES[index]), "green", 12)
		button.custom_minimum_size = Vector2(0, 40)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_tab_pressed.bind(index))
		row.add_child(button)
		tab_buttons.append(button)
	return row

func _build_footer() -> Control:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	var save_button := UiKit.make_button("GUARDAR", "green", 12)
	save_button.custom_minimum_size = Vector2(0, 38)
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(_on_save_pressed)
	footer.add_child(save_button)
	var load_button := UiKit.make_button("CARGAR", "green", 12)
	load_button.custom_minimum_size = Vector2(0, 38)
	load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_button.pressed.connect(_on_load_pressed)
	footer.add_child(load_button)
	var menu_button := UiKit.make_button("MENU", "green", 12)
	menu_button.custom_minimum_size = Vector2(0, 38)
	menu_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_button.pressed.connect(_on_menu_pressed)
	footer.add_child(menu_button)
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
	var sim_button := UiKit.make_button("SIMULAR JORNADA", "green", 12)
	sim_button.custom_minimum_size = Vector2(0, 40)
	sim_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sim_button.pressed.connect(_on_simulate_matchday_pressed)
	actions.add_child(sim_button)
	var season_button := UiKit.make_button("SIMULAR TEMPORADA", "green", 12)
	season_button.custom_minimum_size = Vector2(0, 40)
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
	_tactics_scroll = null
	match active_tab:
		0:
			_populate_standings()
		1:
			_populate_squad()
		2:
			_populate_tactics()
		3:
			_populate_results()

func _populate_standings() -> void:
	var league := state.get_player_league()
	var table := league.standings_table()
	content_box.add_child(_standings_header())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for index in range(table.size()):
		var row: Dictionary = table[index]
		list.add_child(_standings_row(index + 1, row, league.zone_for_rank(index + 1)))
	content_box.add_child(_build_legend(league))

func _standings_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	header.add_child(_cell("POS", 32.0, HORIZONTAL_ALIGNMENT_CENTER, 11, UiKit.MUTED, true))
	header.add_child(_cell("", 24.0, HORIZONTAL_ALIGNMENT_CENTER, 11, UiKit.MUTED, true))
	var team_cell := _cell("EQUIPO", 0.0, HORIZONTAL_ALIGNMENT_LEFT, 11, UiKit.MUTED, true)
	team_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(team_cell)
	for column in STANDING_COLUMNS:
		var column_data: Array = column
		header.add_child(_cell(str(column_data[0]), float(column_data[1]), HORIZONTAL_ALIGNMENT_CENTER, 11, UiKit.MUTED, true))
	return header

func _standings_row(rank: int, row: Dictionary, zone: String) -> Control:
	var highlight := int(row["club_id"]) == state.player_club_id
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.89, 0.75, 0.39, 0.09) if highlight else Color(0.0, 0.0, 0.0, 0.0)
	style.content_margin_left = 2.0
	style.content_margin_right = 2.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	panel.add_theme_stylebox_override("panel", style)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	panel.add_child(line)
	line.add_child(_position_badge(rank, zone, highlight))
	line.add_child(UiKit.crest(int(row["club_id"]), 24))
	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", 1)
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var club_label := UiKit.label(str(row["club_name"]), 18, UiKit.GOLD if highlight else UiKit.TEXT)
	club_label.clip_text = true
	name_box.add_child(club_label)
	var form: Array = row.get("form", [])
	name_box.add_child(_form_row(form))
	line.add_child(name_box)
	var number_color := UiKit.GOLD if highlight else UiKit.SOFT
	var points_color := UiKit.GOLD if highlight else UiKit.TEXT
	var difference := int(row["goal_difference"])
	var values: Array = [
		[str(int(row["points"])), points_color, 15],
		[str(int(row["played"])), number_color, 14],
		[str(int(row["won"])), number_color, 14],
		[str(int(row["drawn"])), number_color, 14],
		[str(int(row["lost"])), number_color, 14],
		[str(int(row["gf"])), number_color, 14],
		[str(int(row["ga"])), number_color, 14],
		[("+%d" % difference) if difference > 0 else str(difference), number_color, 14],
	]
	for index in range(STANDING_COLUMNS.size()):
		var column: Array = STANDING_COLUMNS[index]
		var value: Array = values[index]
		line.add_child(_cell(str(value[0]), float(column[1]), HORIZONTAL_ALIGNMENT_CENTER, int(value[2]), value[1] as Color, true))
	return panel

func _position_badge(rank: int, zone: String, highlight: bool) -> Control:
	var badge := PanelContainer.new()
	var style := StyleBoxFlat.new()
	var zoned := ZONE_STYLE.has(zone)
	if zoned:
		var zone_info: Array = ZONE_STYLE[zone]
		style.bg_color = zone_info[1] as Color
	else:
		style.bg_color = Color(1.0, 1.0, 1.0, 0.06)
	style.content_margin_left = 2.0
	style.content_margin_right = 2.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	badge.add_theme_stylebox_override("panel", style)
	badge.custom_minimum_size = Vector2(34.0, 30.0)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var color := Color("07110b") if zoned else (UiKit.GOLD if highlight else UiKit.SOFT)
	var label := UiKit.label(str(rank), 15, color, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(label)
	return badge

func _form_row(form: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.custom_minimum_size = Vector2(0.0, 15.0)
	if form.is_empty():
		row.add_child(UiKit.label("—", 14, UiKit.DIM))
		return row
	for entry in form:
		row.add_child(_form_badge(str(entry)))
	return row

func _form_badge(letter: String) -> Control:
	var color: Color = FORM_COLORS.get(letter, UiKit.DIM)
	var badge := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.content_margin_left = 1.0
	style.content_margin_right = 1.0
	badge.add_theme_stylebox_override("panel", style)
	badge.custom_minimum_size = Vector2(16.0, 15.0)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := UiKit.label(letter, 10, UiKit.BG_DEEP, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(label)
	return badge

func _build_legend(league: League) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UiKit.label("LEYENDA", 11, UiKit.MUTED, true))
	var zones: Array[String] = league.legend_zones()
	for key in zones:
		if not ZONE_STYLE.has(str(key)):
			continue
		var zone_info: Array = ZONE_STYLE[str(key)]
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 6)
		var dot := PanelContainer.new()
		var dot_style := StyleBoxFlat.new()
		dot_style.bg_color = zone_info[1] as Color
		dot.add_theme_stylebox_override("panel", dot_style)
		dot.custom_minimum_size = Vector2(11.0, 11.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(dot)
		var text := UiKit.label(str(zone_info[0]), 11, UiKit.SOFT, true)
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(text)
		row.add_child(item)
	return row

func _populate_squad() -> void:
	var club := state.get_player_club()
	var squad: Array[PlayerData] = []
	for player in club.players:
		squad.append(player)
	squad.sort_custom(_compare_players)
	var eleven_ids := {}
	for player in club.starting_eleven():
		eleven_ids[player.id] = true
	var total_age := 0
	for player in squad:
		total_age += player.age
	var average_age := float(total_age) / maxf(1.0, float(squad.size()))
	content_box.add_child(UiKit.label("%d jugadores · Media %d · Edad media %d años" % [squad.size(), int(round(club.overall_rating())), int(round(average_age))], 18, UiKit.TEXT))
	content_box.add_child(UiKit.label("Toca un jugador para ver su ficha. El once inicial se ve en color claro.", 15, UiKit.MUTED))
	content_box.add_child(_build_sort_bar())
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(_cell("POS", 52.0, HORIZONTAL_ALIGNMENT_LEFT, 11, UiKit.MUTED, true))
	var name_heading := _cell("JUGADOR", 0.0, HORIZONTAL_ALIGNMENT_LEFT, 11, UiKit.MUTED, true)
	name_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_heading)
	header.add_child(_cell("MED", 58.0, HORIZONTAL_ALIGNMENT_CENTER, 11, UiKit.MUTED, true))
	header.add_child(_cell("EDAD", 58.0, HORIZONTAL_ALIGNMENT_CENTER, 11, UiKit.MUTED, true))
	header.add_child(_cell("ATA", 58.0, HORIZONTAL_ALIGNMENT_CENTER, 11, UiKit.MUTED, true))
	header.add_child(_cell("DEF", 58.0, HORIZONTAL_ALIGNMENT_CENTER, 11, UiKit.MUTED, true))
	content_box.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for player in squad:
		list.add_child(_squad_row(player, eleven_ids.has(player.id)))

func _build_sort_bar() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for option in SORT_OPTIONS:
		var option_data: Array = option
		row.add_child(_sort_chip(str(option_data[0]), str(option_data[1])))
	return row

func _sort_chip(key: String, caption: String) -> Button:
	var active := key == squad_sort_key
	var button := UiKit.make_button("", "gold" if active else "green", 10)
	button.custom_minimum_size = Vector2(0.0, 38.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(_on_sort_pressed.bind(key))
	var content := HBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 5)
	button.add_child(content)
	var text_color := UiKit.DARK_TEXT if active else UiKit.TEXT
	var text := UiKit.label(caption, 10, text_color, true)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(text)
	var arrow := TextureRect.new()
	arrow.texture = UiKit.arrow_texture(squad_sort_ascending)
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow.custom_minimum_size = Vector2(10.0, 10.0)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.modulate = Color(text_color.r, text_color.g, text_color.b, 1.0 if active else 0.0)
	content.add_child(arrow)
	UiKit.click_through(content)
	return button

func _squad_row(player: PlayerData, starter: bool) -> Control:
	var button := UiKit.make_row_button(40.0)
	button.pressed.connect(_on_player_pressed.bind(player))
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 4.0
	line.offset_right = -4.0
	line.add_theme_constant_override("separation", 10)
	button.add_child(line)
	var name_color := UiKit.TEXT if starter else UiKit.MUTED
	var number_color := UiKit.SOFT if starter else UiKit.DIM
	var position_color: Color = POSITION_COLORS.get(player.position, UiKit.TEXT)
	var role_cell := _cell(player.role_code(), 52.0, HORIZONTAL_ALIGNMENT_LEFT, 17, position_color)
	role_cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(role_cell)
	var name_cell := _cell(player.name, 0.0, HORIZONTAL_ALIGNMENT_LEFT, 19, name_color)
	name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_cell.clip_text = true
	line.add_child(name_cell)
	line.add_child(_stat_cell(str(player.overall), 16, UiKit.GOLD if starter else name_color))
	line.add_child(_stat_cell(str(player.age), 15, number_color))
	line.add_child(_stat_cell(str(player.attack), 15, number_color))
	line.add_child(_stat_cell(str(player.defense), 15, number_color))
	UiKit.click_through(line)
	return button

func _stat_cell(text: String, size: int, color: Color) -> Label:
	var cell := _cell(text, 58.0, HORIZONTAL_ALIGNMENT_CENTER, size, color, true)
	cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return cell

func _populate_tactics() -> void:
	var club := state.get_player_club()
	var tactics := state.player_tactics
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_box.add_child(scroll)
	_tactics_scroll = scroll
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	list.add_child(UiKit.label("FORMACION", 11, UiKit.MUTED, true))
	var formation_row := HBoxContainer.new()
	formation_row.add_theme_constant_override("separation", 4)
	list.add_child(formation_row)
	for formation in TeamTactics.FORMATION_ORDER:
		var formation_button := UiKit.make_button(str(formation), "gold" if str(formation) == tactics.formation else "green", 9)
		formation_button.custom_minimum_size = Vector2(0.0, 34.0)
		formation_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		formation_button.pressed.connect(_on_formation_pressed.bind(str(formation)))
		formation_row.add_child(formation_button)

	for row_info in TeamTactics.OPTION_ROWS:
		var info: Dictionary = row_info
		var key := str(info["key"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var caption := UiKit.label(str(info["label"]), 10, UiKit.MUTED, true)
		caption.custom_minimum_size.x = 106.0
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(caption)
		var options: Array = info["options"]
		var current := tactics.get_option(key)
		for index in range(options.size()):
			var option_button := UiKit.make_button(str(options[index]), "gold" if index == current else "green", 8)
			option_button.custom_minimum_size = Vector2(0.0, 30.0)
			option_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			option_button.pressed.connect(_on_option_pressed.bind(key, index))
			row.add_child(option_button)
		list.add_child(row)

	var selection := TeamLineup.select(club, tactics)
	var xi: Array = selection["lineup"]
	var fits: Array = selection["fits"]
	var warnings: Array = selection["warnings"]
	var bench_players: Array = selection["bench"]
	var rating := int(selection["rating"])
	var summary_row := HBoxContainer.new()
	summary_row.add_theme_constant_override("separation", 8)
	list.add_child(summary_row)
	var summary_label := UiKit.label("ONCE %d · %d BAJAS · %d FUERA DE POSICION" % [rating, club.bans.size() + club.injuries.size(), warnings.size()], 13, UiKit.TEXT)
	summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	summary_row.add_child(summary_label)
	var auto_button := UiKit.make_button("ONCE AUTO", "green", 9)
	auto_button.custom_minimum_size = Vector2(116.0, 32.0)
	auto_button.pressed.connect(_on_auto_lineup_pressed)
	summary_row.add_child(auto_button)

	list.add_child(UiKit.label("TITULARES · toca uno y luego otro para cambiar posiciones", 11, UiKit.MUTED, true))
	var labels: Array = tactics.formation_data()["labels"]
	for slot in range(mini(11, xi.size())):
		var starter: PlayerData = xi[slot]
		list.add_child(_lineup_row(starter, str(labels[slot]), slot, float(fits[slot]) < 1.0, true))
	if not warnings.is_empty():
		var warning_label := UiKit.label("Jugadores fuera de su posicion rinden menos.", 14, Color("f0b35e"))
		list.add_child(warning_label)

	list.add_child(UiKit.label("SUPLENTES · toca un titular y luego un suplente para cambiarlo", 11, UiKit.MUTED, true))
	for bench_player in bench_players:
		var substitute: PlayerData = bench_player
		list.add_child(_lineup_row(substitute, substitute.role_code(), -1, false, false))

	if not club.bans.is_empty() or not club.injuries.is_empty():
		list.add_child(UiKit.label("BAJAS", 11, UiKit.MUTED, true))
		for player_id in club.bans:
			var banned := _find_squad_player(int(player_id))
			if banned != null:
				list.add_child(_unavailable_row(banned, "SANCIONADO", int(club.bans[player_id]), Color("f29a90")))
		for player_id in club.injuries:
			var injured := _find_squad_player(int(player_id))
			if injured != null:
				list.add_child(_unavailable_row(injured, "LESIONADO", int(club.injuries[player_id]), Color("f0b35e")))
	scroll.set_deferred("scroll_vertical", _tactics_scroll_pos)

func _find_squad_player(player_id: int) -> PlayerData:
	var club := state.get_player_club()
	if club == null:
		return null
	for player in club.players:
		if player.id == player_id:
			return player
	return null

func _unavailable_row(player: PlayerData, status: String, matches: int, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var role_cell := _cell(player.role_code(), 52.0, HORIZONTAL_ALIGNMENT_LEFT, 15, POSITION_COLORS.get(player.position, UiKit.TEXT))
	row.add_child(role_cell)
	var name_cell := _cell(player.name, 0.0, HORIZONTAL_ALIGNMENT_LEFT, 16, UiKit.MUTED)
	name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_cell.clip_text = true
	row.add_child(name_cell)
	var status_text := "%s %d" % [status, maxi(matches, 1)]
	row.add_child(_cell(status_text, 150.0, HORIZONTAL_ALIGNMENT_RIGHT, 11, color, true))
	return row

func _lineup_row(player: PlayerData, slot_label: String, slot: int, out_of_pos: bool, starter: bool) -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	var selected := starter and slot == _lineup_selected_slot
	style.bg_color = Color(0.89, 0.75, 0.39, 0.24) if selected else Color(0.0, 0.0, 0.0, 0.0)
	style.content_margin_left = 2.0
	style.content_margin_right = 2.0
	style.content_margin_top = 1.0
	style.content_margin_bottom = 1.0
	panel.add_theme_stylebox_override("panel", style)
	var button := UiKit.make_row_button(32.0)
	button.pressed.connect(_on_lineup_row_pressed.bind(slot, player.id, starter))
	panel.add_child(button)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 6.0
	line.offset_right = -6.0
	line.add_theme_constant_override("separation", 10)
	button.add_child(line)
	var slot_color: Color = POSITION_COLORS.get(player.position, UiKit.TEXT)
	var slot_cell := _cell(slot_label, 52.0, HORIZONTAL_ALIGNMENT_LEFT, 15, slot_color)
	slot_cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(slot_cell)
	var name_color := UiKit.TEXT if starter else UiKit.MUTED
	var name_cell := _cell(player.name, 0.0, HORIZONTAL_ALIGNMENT_LEFT, 17, name_color)
	name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_cell.clip_text = true
	line.add_child(name_cell)
	if out_of_pos:
		line.add_child(_chip("FUERA", Color("f0b35e"), Color("07110b"), 9))
	var rating_cell := _cell(str(player.overall), 48.0, HORIZONTAL_ALIGNMENT_CENTER, 14, UiKit.GOLD if starter else UiKit.SOFT, true)
	rating_cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(rating_cell)
	var age_cell := _cell(str(player.age), 44.0, HORIZONTAL_ALIGNMENT_CENTER, 13, UiKit.MUTED, true)
	age_cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(age_cell)
	UiKit.click_through(line)
	return panel

func _on_formation_pressed(formation: String) -> void:
	var tactics := state.player_tactics
	if tactics.formation == formation:
		return
	tactics.formation = formation
	tactics.starters.clear()
	tactics.bench.clear()
	_lineup_selected_slot = -1
	_tactics_scroll_pos = 0
	_save_tactics("Formacion cambiada a %s." % formation)

func _on_option_pressed(key: String, value: int) -> void:
	var tactics := state.player_tactics
	if tactics.get_option(key) == value:
		return
	if _tactics_scroll != null:
		_tactics_scroll_pos = _tactics_scroll.scroll_vertical
	tactics.set_option(key, value)
	_save_tactics("Tactica actualizada.")

func _on_auto_lineup_pressed() -> void:
	var tactics := state.player_tactics
	tactics.starters.clear()
	tactics.bench.clear()
	_lineup_selected_slot = -1
	_save_tactics("Once automatico aplicado.")

func _on_lineup_row_pressed(slot: int, player_id: int, starter: bool) -> void:
	var club := state.get_player_club()
	var tactics := state.player_tactics
	if _tactics_scroll != null:
		_tactics_scroll_pos = _tactics_scroll.scroll_vertical
	if not starter:
		if _lineup_selected_slot < 0:
			status_message = "Primero toca un titular y luego este suplente."
			status_label.text = status_message
			return
		var selection := TeamLineup.select(club, tactics)
		var xi: Array = selection["lineup"]
		var bench_players: Array = selection["bench"]
		var starter_slot := _lineup_selected_slot
		if starter_slot < 0 or starter_slot >= xi.size():
			return
		var starter_id := int((xi[starter_slot] as PlayerData).id)
		var starter_ids: Array[int] = []
		for index in range(xi.size()):
			var player_in_slot: PlayerData = xi[index]
			if index == starter_slot:
				starter_ids.append(player_id)
			else:
				starter_ids.append(int(player_in_slot.id))
		var bench_ids: Array[int] = []
		for index in range(mini(bench_players.size(), TeamLineup.BENCH_SIZE)):
			var bench_player: PlayerData = bench_players[index]
			if bench_player.id == player_id:
				bench_ids.append(starter_id)
			else:
				bench_ids.append(int(bench_player.id))
		tactics.starters = starter_ids
		tactics.bench = bench_ids
		_lineup_selected_slot = -1
		_save_tactics("Cambio aplicado.")
		return
	if _lineup_selected_slot < 0:
		_lineup_selected_slot = slot
		_populate_content()
		status_message = "Titular seleccionado. Toca otro titular para intercambiarlos o un suplente para cambiarlo."
		status_label.text = status_message
		return
	if _lineup_selected_slot == slot:
		_lineup_selected_slot = -1
		_populate_content()
		return
	var other_selection := TeamLineup.select(club, tactics)
	var current_xi: Array = other_selection["lineup"]
	var swapped_ids: Array[int] = []
	for index in range(current_xi.size()):
		var player_in_slot: PlayerData = current_xi[index]
		if index == _lineup_selected_slot:
			swapped_ids.append(int((current_xi[slot] as PlayerData).id))
		elif index == slot:
			swapped_ids.append(int((current_xi[_lineup_selected_slot] as PlayerData).id))
		else:
			swapped_ids.append(int(player_in_slot.id))
	tactics.starters = swapped_ids
	tactics.bench.clear()
	_lineup_selected_slot = -1
	_save_tactics("Posiciones intercambiadas.")

func _save_tactics(message: String) -> void:
	SaveManager.save_state(state, _save_path)
	status_message = message
	_refresh()

func _populate_results() -> void:
	if state.last_results.is_empty():
		var empty := UiKit.label("Aún no hay resultados. Pulsa JUGAR PARTIDO para disputar la primera jornada.", 18, UiKit.MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content_box.add_child(empty)
		return
	var player_league := state.get_player_league()
	var other_division := 1 if player_league.division == 2 else 2
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var shown_any := false
	for division in [player_league.division, other_division]:
		var entries: Array = []
		for result in state.last_results:
			var entry: Dictionary = result
			if int(entry.get("division", 0)) == division:
				entries.append(entry)
		if entries.is_empty():
			continue
		shown_any = true
		var league := state.get_league(int(division))
		var played_matchday := 1
		if league != null:
			played_matchday = maxi(league.matchday, 1)
		list.add_child(UiKit.label("%s · JORNADA %d" % [_division_tag(int(division)), played_matchday], 12, UiKit.GOLD, true))
		for entry in entries:
			var result_entry: Dictionary = entry
			list.add_child(_result_row(result_entry))
		list.add_child(UiKit.spacer(false, false))
	if not shown_any:
		content_box.add_child(UiKit.label("Sin resultados en esta jornada.", 18, UiKit.MUTED))

func _result_row(entry: Dictionary) -> Control:
	var button := UiKit.make_row_button(42.0)
	button.pressed.connect(_on_result_pressed.bind(entry))
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 6.0
	line.offset_right = -6.0
	line.add_theme_constant_override("separation", 10)
	button.add_child(line)
	var home_id := int(entry["home_id"])
	var away_id := int(entry["away_id"])
	var home_color := UiKit.GOLD if home_id == state.player_club_id else UiKit.TEXT
	var away_color := UiKit.GOLD if away_id == state.player_club_id else UiKit.TEXT
	var home_label := UiKit.label(str(entry["home"]), 18, home_color)
	home_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	home_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	home_label.clip_text = true
	line.add_child(home_label)
	line.add_child(UiKit.crest(home_id, 24))
	var score := UiKit.label("%d - %d" % [int(entry["home_goals"]), int(entry["away_goals"])], 17, UiKit.GOLD, true)
	score.custom_minimum_size.x = 82.0
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(score)
	line.add_child(UiKit.crest(away_id, 24))
	var away_label := UiKit.label(str(entry["away"]), 18, away_color)
	away_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	away_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	away_label.clip_text = true
	line.add_child(away_label)
	UiKit.click_through(line)
	return button

func _cell(text: String, width: float, alignment: int, size: int, color: Color, heading: bool = false) -> Label:
	var cell := UiKit.label(text, size, color, heading)
	cell.custom_minimum_size.x = width
	cell.horizontal_alignment = alignment
	return cell

func _compare_players(a: PlayerData, b: PlayerData) -> bool:
	var less := false
	var equal := false
	match squad_sort_key:
		"age":
			less = a.age < b.age
			equal = a.age == b.age
		"overall":
			less = a.overall < b.overall
			equal = a.overall == b.overall
		"attack":
			less = a.attack < b.attack
			equal = a.attack == b.attack
		"defense":
			less = a.defense < b.defense
			equal = a.defense == b.defense
		"name":
			var order := a.name.naturalnocasecmp_to(b.name)
			less = order < 0
			equal = order == 0
		_:
			var role_a: int = int(ROLE_ORDER.get(a.role_code(), 99))
			var role_b: int = int(ROLE_ORDER.get(b.role_code(), 99))
			less = role_a < role_b
			equal = role_a == role_b
	if equal:
		if a.overall != b.overall:
			return a.overall > b.overall
		if a.name != b.name:
			return a.name.naturalnocasecmp_to(b.name) < 0
		return a.id < b.id
	return less if squad_sort_ascending else not less

func _division_tag(division: int) -> String:
	return "PRIMERA DIVISION" if division == 1 else "SEGUNDA DIVISION"

func _open_overlay(panel: Control) -> void:
	UiKit.clear_children(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.07, 0.05, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	center.add_child(panel)
	_overlay.visible = true

func _close_overlay() -> void:
	if _overlay == null:
		return
	_overlay.visible = false
	UiKit.clear_children(_overlay)

func _open_player_sheet(player: PlayerData) -> void:
	var starter := false
	var club := state.get_player_club()
	if club != null:
		for eleven_player in club.starting_eleven():
			if eleven_player.id == player.id:
				starter = true
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 20, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	box.add_child(top)
	var role_color: Color = POSITION_COLORS.get(player.position, UiKit.TEXT)
	top.add_child(_chip(player.role_code(), role_color, Color("07110b"), 15))
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UiKit.label(player.name, 28, UiKit.TEXT)
	name_label.clip_text = true
	title_box.add_child(name_label)
	title_box.add_child(UiKit.label("%s · %d años" % [player.role_name(), player.age], 17, UiKit.MUTED))
	top.add_child(title_box)
	var status_text := "TITULAR" if starter else "SUPLENTE"
	var status_bg := Color("86d98c") if starter else Color("3f5446")
	var status_fg := Color("07110b") if starter else UiKit.SOFT
	if club != null:
		if int(club.bans.get(player.id, 0)) > 0:
			status_text = "SANCIONADO %d" % int(club.bans[player.id])
			status_bg = Color("f29a90")
			status_fg = Color("07110b")
		elif int(club.injuries.get(player.id, 0)) > 0:
			status_text = "LESIONADO %d" % int(club.injuries[player.id])
			status_bg = Color("f0b35e")
			status_fg = Color("07110b")
	top.add_child(_chip(status_text, status_bg, status_fg, 11))

	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 10)
	box.add_child(summary)
	summary.add_child(_rating_block("MEDIA", str(player.overall), UiKit.GOLD))
	summary.add_child(_rating_block("POTENCIAL", str(player.potential), UiKit.SOFT))

	box.add_child(UiKit.label("ATRIBUTOS", 11, UiKit.MUTED, true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	grid.add_child(_attribute_cell("REMATE", player.finishing, Color("e58a7a")))
	grid.add_child(_attribute_cell("PASE", player.passing, Color("7fc98f")))
	grid.add_child(_attribute_cell("REGATE", player.dribbling, UiKit.GOLD))
	grid.add_child(_attribute_cell("ENTRADA", player.tackling, Color("7fb5e6")))
	grid.add_child(_attribute_cell("MARCAJE", player.marking, Color("6f9fd1")))
	grid.add_child(_attribute_cell("VELOCIDAD", player.pace, Color("f0a35e")))
	grid.add_child(_attribute_cell("RESISTENCIA", player.stamina, Color("9bd17f")))
	grid.add_child(_attribute_cell("PARADAS", player.goalkeeping, Color("c79be6")))

	box.add_child(UiKit.label("RESUMEN", 11, UiKit.MUTED, true))
	box.add_child(_attribute_bar("ATAQUE", player.attack, Color("e58a7a")))
	box.add_child(_attribute_bar("DEFENSA", player.defense, Color("7fb5e6")))
	box.add_child(_attribute_bar("MEDIA", player.overall, UiKit.GOLD))
	box.add_child(_attribute_bar("POTENCIAL", player.potential, Color("7fc98f")))

	var close_button := UiKit.make_button("CERRAR", "gold", 16)
	close_button.custom_minimum_size = Vector2(0.0, 46.0)
	close_button.pressed.connect(_close_overlay)
	box.add_child(close_button)
	_open_overlay(panel)

func _chip(text: String, background: Color, text_color: Color, font_size: int) -> Control:
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	chip.add_theme_stylebox_override("panel", style)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(UiKit.label(text, font_size, text_color, true))
	return chip

func _rating_block(caption: String, value: String, color: Color) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 0.05)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", style)
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 0)
	panel.add_child(block)
	var caption_label := UiKit.label(caption, 11, UiKit.MUTED, true)
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	block.add_child(caption_label)
	var value_label := UiKit.label(value, 32, color, true)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	block.add_child(value_label)
	return panel

func _attribute_cell(title: String, value: int, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	var title_label := UiKit.label(title, 10, UiKit.MUTED, true)
	title_label.custom_minimum_size.x = 104.0
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_label.clip_text = true
	row.add_child(title_label)
	var value_label := UiKit.label(str(value), 14, UiKit.TEXT, true)
	value_label.custom_minimum_size.x = 28.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value_label)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := ColorRect.new()
	fill.color = color
	fill.custom_minimum_size = Vector2(0.0, 8.0)
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill.size_flags_stretch_ratio = float(maxi(value, 1))
	bar.add_child(fill)
	var rest := ColorRect.new()
	rest.color = Color(1.0, 1.0, 1.0, 0.10)
	rest.custom_minimum_size = Vector2(0.0, 8.0)
	rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rest.size_flags_stretch_ratio = float(maxi(100 - value, 1))
	bar.add_child(rest)
	row.add_child(bar)
	return row

func _attribute_bar(title: String, value: int, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var title_label := UiKit.label(title, 11, UiKit.MUTED, true)
	title_label.custom_minimum_size.x = 124.0
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title_label)
	var value_label := UiKit.label(str(value), 15, UiKit.TEXT, true)
	value_label.custom_minimum_size.x = 38.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value_label)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := ColorRect.new()
	fill.color = color
	fill.custom_minimum_size = Vector2(0.0, 10.0)
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill.size_flags_stretch_ratio = float(maxi(value, 1))
	bar.add_child(fill)
	var rest := ColorRect.new()
	rest.color = Color(1.0, 1.0, 1.0, 0.10)
	rest.custom_minimum_size = Vector2(0.0, 10.0)
	rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rest.size_flags_stretch_ratio = float(maxi(100 - value, 1))
	bar.add_child(rest)
	row.add_child(bar)
	return row

func _open_match_detail(entry: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(590.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 20, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var division := int(entry.get("division", 2))
	var matchday := int(entry.get("matchday", -1))
	var heading := _division_tag(division)
	if matchday >= 0:
		heading += " · JORNADA %d" % (matchday + 1)
	var title := UiKit.label(heading, 12, UiKit.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var score_row := HBoxContainer.new()
	score_row.add_theme_constant_override("separation", 12)
	box.add_child(score_row)
	score_row.add_child(_detail_team_column(int(entry["home_id"]), str(entry["home"])))
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	middle.add_theme_constant_override("separation", 0)
	score_row.add_child(middle)
	var score := UiKit.label("%d - %d" % [int(entry["home_goals"]), int(entry["away_goals"])], 38, UiKit.GOLD, true)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(score)
	var final_label := UiKit.label("FINAL", 10, UiKit.MUTED, true)
	final_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(final_label)
	score_row.add_child(_detail_team_column(int(entry["away_id"]), str(entry["away"])))

	box.add_child(UiKit.label("GOLES", 11, UiKit.MUTED, true))
	var events: Array = entry.get("events", [])
	if events.is_empty():
		box.add_child(UiKit.label("Sin goles.", 17, UiKit.MUTED))
	else:
		for event in events:
			var item: Dictionary = event
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			var minute_label := UiKit.label("%d'" % int(item["minute"]), 15, UiKit.GOLD, true)
			minute_label.custom_minimum_size.x = 44.0
			minute_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			line.add_child(minute_label)
			var scorer_name := str(item["player"])
			var assist_name := str(item.get("assist", ""))
			if assist_name != "":
				scorer_name += " (As. %s)" % assist_name
			var scorer_label := UiKit.label("%s  ·  %s" % [scorer_name, _entry_club_name(entry, int(item["club_id"]))], 18, UiKit.TEXT)
			scorer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scorer_label.clip_text = true
			line.add_child(scorer_label)
			box.add_child(line)

	var stats_value = entry.get("stats", {})
	if typeof(stats_value) == TYPE_DICTIONARY and stats_value.has("home") and stats_value.has("away"):
		var home_stats: Dictionary = stats_value["home"]
		var away_stats: Dictionary = stats_value["away"]
		box.add_child(UiKit.label("ESTADISTICAS", 11, UiKit.MUTED, true))
		box.add_child(_value_row("POSESION", "%d%%" % int(home_stats["possession"]), "%d%%" % int(away_stats["possession"])))
		box.add_child(_split_bar(int(home_stats["possession"]), int(away_stats["possession"])))
		box.add_child(_value_row("TIROS", str(int(home_stats["shots"])), str(int(away_stats["shots"]))))
		box.add_child(_value_row("A PUERTA", str(int(home_stats["on_target"])), str(int(away_stats["on_target"]))))
		box.add_child(_value_row("xG", "%.2f" % float(home_stats["xg"]), "%.2f" % float(away_stats["xg"])))
		if home_stats.has("passes"):
			box.add_child(_value_row("PASES", str(int(home_stats["passes"])), str(int(away_stats["passes"]))))
			box.add_child(_value_row("PRECISION", _pass_accuracy(home_stats), _pass_accuracy(away_stats)))
			box.add_child(_value_row("REGATES", _ratio_text(home_stats, "dribbles_won", "dribbles"), _ratio_text(away_stats, "dribbles_won", "dribbles")))
			box.add_child(_value_row("ENTRADAS", _ratio_text(home_stats, "tackles_won", "tackles"), _ratio_text(away_stats, "tackles_won", "tackles")))
			box.add_child(_value_row("FALTAS", str(int(home_stats["fouls"])), str(int(away_stats["fouls"]))))
			box.add_child(_value_row("CORNERS", str(int(home_stats["corners"])), str(int(away_stats["corners"]))))
			box.add_child(_value_row("PARADAS", str(int(home_stats["saves"])), str(int(away_stats["saves"]))))
			box.add_child(_value_row("TARJETAS", _ratio_text(home_stats, "yellow", "red"), _ratio_text(away_stats, "yellow", "red")))
	else:
		box.add_child(UiKit.label("Sin estadisticas de este partido.", 16, UiKit.MUTED))

	var close_button := UiKit.make_button("CERRAR", "gold", 16)
	close_button.custom_minimum_size = Vector2(0.0, 46.0)
	close_button.pressed.connect(_close_overlay)
	box.add_child(close_button)
	_open_overlay(panel)

func _detail_team_column(club_id: int, club_name: String) -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var crest := UiKit.crest(club_id, 54)
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(crest)
	var name_label := UiKit.label(club_name, 19, UiKit.TEXT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	column.add_child(name_label)
	return column

func _value_row(title: String, home_text: String, away_text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var home_value := UiKit.label(home_text, 16, UiKit.TEXT, true)
	home_value.custom_minimum_size.x = 100.0
	home_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(home_value)
	var title_label := UiKit.label(title, 11, UiKit.MUTED, true)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title_label)
	var away_value := UiKit.label(away_text, 16, UiKit.TEXT, true)
	away_value.custom_minimum_size.x = 100.0
	away_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(away_value)
	return row

func _split_bar(home_value: int, away_value: int) -> Control:
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 2)
	var home_bar := ColorRect.new()
	home_bar.color = UiKit.GOLD
	home_bar.custom_minimum_size = Vector2(0.0, 10.0)
	home_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_bar.size_flags_stretch_ratio = float(maxi(home_value, 1))
	bars.add_child(home_bar)
	var away_bar := ColorRect.new()
	away_bar.color = AWAY_BAR_COLOR
	away_bar.custom_minimum_size = Vector2(0.0, 10.0)
	away_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_bar.size_flags_stretch_ratio = float(maxi(away_value, 1))
	bars.add_child(away_bar)
	return bars

func _pass_accuracy(stats: Dictionary) -> String:
	var passes := int(stats.get("passes", 0))
	if passes <= 0:
		return "0%"
	return "%d%%" % int(round(100.0 * float(int(stats.get("passes_completed", 0))) / float(passes)))

func _ratio_text(stats: Dictionary, first_key: String, second_key: String) -> String:
	return "%d/%d" % [int(stats.get(first_key, 0)), int(stats.get(second_key, 0))]

func _entry_club_name(entry: Dictionary, club_id: int) -> String:
	if club_id == int(entry["home_id"]):
		return str(entry["home"])
	if club_id == int(entry["away_id"]):
		return str(entry["away"])
	return ""

func _on_tab_pressed(index: int) -> void:
	if index == active_tab:
		return
	active_tab = index
	_style_tabs()
	_populate_content()

func _on_sort_pressed(key: String) -> void:
	if key == squad_sort_key:
		squad_sort_ascending = not squad_sort_ascending
	else:
		squad_sort_key = key
		squad_sort_ascending = not (key in DESCENDING_SORTS)
	_populate_content()

func _on_player_pressed(player: PlayerData) -> void:
	_open_player_sheet(player)

func _on_result_pressed(entry: Dictionary) -> void:
	_open_match_detail(entry)

func _on_fullscreen_pressed() -> void:
	fullscreen_requested.emit()

func _on_menu_pressed() -> void:
	menu_requested.emit()

func _on_play_pressed() -> void:
	if state.is_season_finished():
		return
	play_match_requested.emit()

func _on_simulate_matchday_pressed() -> void:
	if state.is_season_finished():
		return
	state.play_next_matchday()
	SaveManager.save_state(state, _save_path)
	active_tab = 2
	status_message = "Jornada simulada."
	_refresh()

func _on_simulate_season_pressed() -> void:
	if state.is_season_finished():
		return
	state.simulate_rest_of_season()
	SaveManager.save_state(state, _save_path)
	status_message = "Temporada simulada."
	_refresh()

func _on_new_season_pressed() -> void:
	state.reset_season()
	SaveManager.save_state(state, _save_path)
	status_message = "Nueva temporada lista."
	_refresh()

func _on_save_pressed() -> void:
	status_message = "Partida guardada." if SaveManager.save_state(state, _save_path) else "No se pudo guardar."
	status_label.text = status_message

func _on_load_pressed() -> void:
	var loaded := SaveManager.load_state(_save_path)
	if loaded == null:
		status_message = "No hay partida guardada."
		status_label.text = status_message
		return
	state = loaded
	status_message = "Partida cargada."
	state_reloaded.emit(state)
	_refresh()
