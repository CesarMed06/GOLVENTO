class_name MenuView
extends Control

signal career_selected(slot: int, new_state: GameState)
signal quit_requested

var status_message := ""
var slots_box: VBoxContainer
var status_label: Label
var _overlay: Control
var _pending_slot: int = 0
var _preview_seed: int = 0
var _preview_state: GameState
var _confirm_delete_slot: int = -1
var _career_dir := SaveManager.CAREER_DIR

func _init(message: String = "", career_dir: String = SaveManager.CAREER_DIR) -> void:
	status_message = message
	_career_dir = career_dir

func _ready() -> void:
	GameSettings.ensure_loaded()
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh_slots()

func _build() -> void:
	var background := ColorRect.new()
	background.color = UiKit.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var row := HBoxContainer.new()
	margin.add_child(row)
	row.add_child(UiKit.spacer(true, false))
	var page := VBoxContainer.new()
	page.custom_minimum_size = Vector2(684.0, 0.0)
	page.add_theme_constant_override("separation", 10)
	row.add_child(page)
	row.add_child(UiKit.spacer(true, false))

	var brand := VBoxContainer.new()
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	brand.add_theme_constant_override("separation", 8)
	page.add_child(brand)
	var emblem := UiKit.emblem_rect(92)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	brand.add_child(emblem)
	var title := UiKit.label("GOLVENTO", 48, UiKit.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_child(title)

	page.add_child(_gap(18.0))
	page.add_child(UiKit.label("TUS CARRERAS", 12, UiKit.GOLD, true))
	slots_box = VBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 10)
	page.add_child(slots_box)
	page.add_child(UiKit.spacer(false, true))

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	var settings_button := UiKit.make_button("AJUSTES", "green", 12)
	settings_button.custom_minimum_size = Vector2(0.0, 46.0)
	settings_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_button.pressed.connect(_on_settings_pressed)
	footer.add_child(settings_button)
	var quit_button := UiKit.make_button("SALIR", "green", 12)
	quit_button.custom_minimum_size = Vector2(0.0, 46.0)
	quit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_button.pressed.connect(_on_quit_pressed)
	footer.add_child(quit_button)
	page.add_child(footer)
	status_label = UiKit.label("", 16, UiKit.MUTED)
	page.add_child(status_label)

	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.z_index = 20
	_overlay.visible = false
	add_child(_overlay)

func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap

func _refresh_slots() -> void:
	UiKit.clear_children(slots_box)
	for entry in SaveManager.career_slots(_career_dir):
		var slot_data: Dictionary = entry
		var slot := int(slot_data["slot"])
		var state := slot_data["state"] as GameState
		if state == null:
			slots_box.add_child(_empty_slot_card(slot, str(slot_data.get("error", ""))))
		else:
			slots_box.add_child(_career_slot_card(slot, state))
	status_label.text = status_message

func _empty_slot_card(slot: int, error: String = "") -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(true, 16, 12))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(UiKit.label("CARRERA %d" % slot, 10, UiKit.MUTED, true))
	var empty_text := "Sin partida guardada"
	if error != "" and error != "missing":
		empty_text = "Partida dañada: no se pudo leer"
	info.add_child(UiKit.label(empty_text, 21, UiKit.SOFT))
	row.add_child(info)
	var create_button := UiKit.make_button("CREAR CARRERA", "gold", 12)
	create_button.custom_minimum_size = Vector2(170.0, 46.0)
	create_button.pressed.connect(_on_create_slot_pressed.bind(slot))
	row.add_child(create_button)
	return panel

func _career_slot_card(slot: int, state: GameState) -> Control:
	var club := state.get_player_club()
	var league := state.get_player_league()
	if club == null or league == null:
		return _empty_slot_card(slot)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 16, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	row.add_child(UiKit.crest(club.id, 44))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(UiKit.label("CARRERA %d" % slot, 10, UiKit.MUTED, true))
	var name_label := UiKit.label(club.name, 23, UiKit.TEXT)
	name_label.clip_text = true
	info.add_child(name_label)
	var total_matchdays := league.calendar.size()
	var shown_matchday := mini(league.matchday + 1, total_matchdays)
	info.add_child(UiKit.label("%s · Temporada %d · Jornada %d/%d" % [league.division_name(), state.season, shown_matchday, total_matchdays], 15, UiKit.MUTED))
	row.add_child(info)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var play_button := UiKit.make_button("JUGAR", "gold", 12)
	play_button.custom_minimum_size = Vector2(170.0, 40.0)
	play_button.pressed.connect(_on_play_slot_pressed.bind(slot, state))
	buttons.add_child(play_button)
	var deleting := _confirm_delete_slot == slot
	var delete_button := UiKit.make_button("SEGURO?" if deleting else "BORRAR", "green", 10)
	delete_button.custom_minimum_size = Vector2(170.0, 32.0)
	delete_button.pressed.connect(_on_delete_slot_pressed.bind(slot))
	buttons.add_child(delete_button)
	row.add_child(buttons)
	return panel

func _on_play_slot_pressed(slot: int, state: GameState) -> void:
	_confirm_delete_slot = -1
	career_selected.emit(slot, state)

func _on_delete_slot_pressed(slot: int) -> void:
	if _confirm_delete_slot != slot:
		_confirm_delete_slot = slot
		status_message = "Pulsa SEGURO? para borrar la carrera %d." % slot
		_refresh_slots()
		return
	SaveManager.delete_career(slot, _career_dir)
	_confirm_delete_slot = -1
	status_message = "Carrera %d borrada." % slot
	_refresh_slots()

func _on_create_slot_pressed(slot: int) -> void:
	_confirm_delete_slot = -1
	_open_club_choice(slot)

func _open_club_choice(slot: int) -> void:
	_pending_slot = slot
	_preview_seed = randi()
	if _preview_seed == 0:
		_preview_seed = 1
	_preview_state = GameState.create_new(_preview_seed)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 20, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var heading := UiKit.label("NUEVA CARRERA · CARRERA %d" % slot, 11, UiKit.GOLD, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var title := UiKit.label("Elige tu club", 26, UiKit.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var hint := UiKit.label("La liga y los jugadores se generan de cero para esta carrera.", 15, UiKit.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, 760.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for division in [1, 2]:
		var league := _preview_state.get_league(int(division))
		if league == null:
			continue
		var section := UiKit.label("PRIMERA DIVISION" if int(division) == 1 else "SEGUNDA DIVISION", 12, UiKit.GOLD, true)
		list.add_child(section)
		var clubs: Array[ClubData] = []
		for club in league.clubs:
			clubs.append(club)
		clubs.sort_custom(_compare_clubs)
		for club in clubs:
			list.add_child(_club_pick_row(club))
	var back_button := UiKit.make_button("VOLVER", "green", 12)
	back_button.custom_minimum_size = Vector2(0.0, 44.0)
	back_button.pressed.connect(_on_back_pressed)
	box.add_child(back_button)
	_open_overlay(panel)

func _compare_clubs(a: ClubData, b: ClubData) -> bool:
	var rating_a := a.overall_rating()
	var rating_b := b.overall_rating()
	if rating_a != rating_b:
		return rating_a > rating_b
	return a.id < b.id

func _club_pick_row(club: ClubData) -> Control:
	var button := UiKit.make_row_button(42.0)
	button.pressed.connect(_on_club_chosen.bind(club.id))
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 6.0
	line.offset_right = -6.0
	line.add_theme_constant_override("separation", 10)
	button.add_child(line)
	line.add_child(UiKit.crest(club.id, 24))
	var name_label := UiKit.label(club.name, 19, UiKit.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	line.add_child(name_label)
	var caption := UiKit.label("MEDIA", 10, UiKit.MUTED, true)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(caption)
	var rating := UiKit.label(str(int(round(club.overall_rating()))), 16, UiKit.GOLD, true)
	rating.custom_minimum_size.x = 40.0
	rating.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rating.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(rating)
	UiKit.click_through(line)
	return button

func _on_club_chosen(club_id: int) -> void:
	var new_state := GameState.create_new(_preview_seed, club_id)
	var slot := _pending_slot
	if not SaveManager.save_career(new_state, slot, _career_dir):
		status_message = "No se pudo guardar la carrera."
		_close_overlay()
		_refresh_slots()
		return
	career_selected.emit(slot, new_state)

func _on_back_pressed() -> void:
	_close_overlay()

func _on_settings_pressed() -> void:
	_confirm_delete_slot = -1
	_refresh_slots()
	_open_settings()

func _open_settings() -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 20, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := UiKit.label("AJUSTES", 12, UiKit.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(_toggle_row("SONIDO", GameSettings.sound_enabled, _on_toggle_sound))
	box.add_child(_toggle_row("PANTALLA COMPLETA", GameSettings.fullscreen, _on_toggle_fullscreen))
	var note := UiKit.label("Los ajustes se guardan solos.", 15, UiKit.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	var close_button := UiKit.make_button("CERRAR", "gold", 14)
	close_button.custom_minimum_size = Vector2(0.0, 46.0)
	close_button.pressed.connect(_close_overlay)
	box.add_child(close_button)
	_open_overlay(panel)

func _toggle_row(caption: String, enabled: bool, callback: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := UiKit.label(caption, 21, UiKit.TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	var button := UiKit.make_button("SI" if enabled else "NO", "gold" if enabled else "green", 12)
	button.custom_minimum_size = Vector2(104.0, 42.0)
	button.pressed.connect(callback)
	row.add_child(button)
	return row

func _on_toggle_sound() -> void:
	GameSettings.sound_enabled = not GameSettings.sound_enabled
	GameSettings.save_settings()
	_open_settings()

func _on_toggle_fullscreen() -> void:
	var window := get_window()
	var is_fullscreen := window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	window.mode = Window.MODE_WINDOWED if is_fullscreen else Window.MODE_FULLSCREEN
	GameSettings.fullscreen = not is_fullscreen
	GameSettings.save_settings()
	_open_settings()

func _on_quit_pressed() -> void:
	quit_requested.emit()

func _open_overlay(panel: Control) -> void:
	UiKit.clear_children(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.07, 0.05, 0.9)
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
