class_name MatchView
extends Control

signal match_finished(result: MatchResult)
signal continue_requested

const SCENE_SIZE := Vector2(720.0, 1280.0)
const PITCH_Y := 114.0
const PITCH_SCALE := 3.0
const FIELD_RECT := Rect2(14.0, 20.0, 212.0, 260.0)
const BASE_MINUTES_PER_SECOND := 1.15
const SPEEDS := [1.0, 2.0, 4.0]
const GOAL_FREEZE := 1.9
const CHANCE_FREEZE := 0.72
const HALFTIME_FREEZE := 1.5
const PITCH_TEXTURE := preload("res://assets/ui/pitch.png")
const BALL_TEXTURE := preload("res://assets/sprites/ball.png")
const KIT_PATTERN := "res://assets/sprites/kit_%d.png"
const HOME_TINT := Color("e3c063")
const AWAY_TINT := Color("6f9fd1")
const LINE_DEPTH_RANGE := [[0.03, 0.11], [0.16, 0.28], [0.25, 0.64], [0.34, 0.66]]
const LINE_SHIFT := [0.20, 0.36, 0.40, 0.24]
const LINE_WIDTH := [0.30, 0.50, 0.45, 0.32]
const MIN_PLAYER_GAP := 50.0
const TICKER_HOLD := 0.85
const CARD_TICKER_HOLD := 1.15
const RED_CARD_COLOR := Color("ff7a6b")

var _setup: Dictionary
var _home_club: ClubData
var _away_club: ClubData
var _result: MatchResult
var _engine: MatchEngine
var _managed_side: int = 0
var _matchday: int = 0
var _division_tag: String = "PRIMERA DIVISION"

var _scene: Control
var _players: Array[Dictionary] = []
var _ball: Sprite2D
var _ball_busy: bool = false
var _carrier_index: int = -1
var _pending_pass_index: int = -1
var _action_timer: float = 0.0
var _restart_side: String = "home"
var _visual_rng := RandomNumberGenerator.new()
var _action_tween: Tween

var _score_label: Label
var _clock_label: Label
var _ticker_label: Label
var _banner: PanelContainer
var _banner_title: Label
var _banner_score: Label
var _banner_sub: Label
var _ticker_minute: Label
var _home_poss_label: Label
var _away_poss_label: Label
var _home_bar: ColorRect
var _away_bar: ColorRect
var _value_labels: Dictionary = {}
var _pause_button: Button
var _speed_buttons: Array[Button] = []
var _final_overlay: Control
var _final_box: VBoxContainer
var _subs_overlay: Control
var _subs_list: VBoxContainer
var _subs_hint: Label
var _subs_button: Button
var _subs_step: String = "out"
var _sub_pick_out: PlayerData

var _minute: float = 0.0
var _speed_index: int = 1
var _paused: bool = false
var _finished: bool = false
var _halftime_done: bool = false
var _freeze_timer: float = 0.0
var _next_chance: int = 0
var _next_timeline: int = 0
var _ticker_hold: float = 0.0
var _live_goals: Array[int] = [0, 0]
var _live_stats: Dictionary = {}
var _anim_time: float = 0.0
var _shown_minute: int = -1
var _stats_timer: float = 0.0

func _init(setup: Dictionary) -> void:
	_setup = setup

func _ready() -> void:
	theme = UiKit.make_theme()
	_home_club = _setup.get("home") as ClubData
	_away_club = _setup.get("away") as ClubData
	_result = _setup.get("result") as MatchResult
	if _result == null:
		_result = MatchResult.new()
	_matchday = int(_setup.get("matchday", 0))
	_division_tag = "PRIMERA DIVISION" if int(_setup.get("division", 1)) == 1 else "SEGUNDA DIVISION"
	_live_stats = {
		"home": {"shots": 0, "on_target": 0, "goals": 0, "xg": 0.0, "corners": 0, "saves": 0},
		"away": {"shots": 0, "on_target": 0, "goals": 0, "xg": 0.0, "corners": 0, "saves": 0},
	}
	if _setup.has("match_seed"):
		var match_rng := RandomNumberGenerator.new()
		match_rng.seed = int(_setup["match_seed"])
		_managed_side = int(_setup.get("managed_side", 0))
		_engine = MatchSimulator.create_engine(_home_club, _away_club, match_rng, _setup.get("home_tactics") as TeamTactics, _setup.get("away_tactics") as TeamTactics, _managed_side)
		_result = _engine.get_result()
		_engine.begin()
	_next_timeline = 0
	_visual_rng.seed = 7919 + _matchday * 31 + _home_club.id * 7 + _away_club.id
	_build()
	_update_scoreboard()
	_refresh_live_stats()
	Sfx.play("whistle")

func _process(delta: float) -> void:
	_anim_time += delta
	_update_players(delta)
	if _finished:
		return
	if _freeze_timer > 0.0 and not _paused:
		_freeze_timer -= delta
		if _freeze_timer <= 0.0:
			_on_freeze_end()
	if _paused:
		return
	if _ticker_hold > 0.0:
		_ticker_hold -= delta
	if _freeze_timer > 0.0:
		return
	_update_ball(delta)
	var step := delta * float(SPEEDS[_speed_index]) * BASE_MINUTES_PER_SECOND
	var target := minf(_minute + step, 90.0)
	if not _halftime_done and target > 45.0:
		target = 45.0
	_minute = target
	var minute_now := _clock_minute()
	if minute_now != _shown_minute:
		_shown_minute = minute_now
		_clock_label.text = "%d'" % minute_now
		if _engine != null:
			_engine.run_to(float(minute_now))
	_process_chances()
	_process_timeline()
	if _freeze_timer > 0.0:
		return
	if not _halftime_done and _minute >= 45.0:
		_halftime_done = true
		var score_line := "%d - %d" % [_live_goals[0], _live_goals[1]]
		_set_banner("DESCANSO", "%s  ·  %s" % [_home_club.name, _away_club.name], score_line)
		_set_ticker("45'", "Descanso", UiKit.SOFT)
		Sfx.play("whistle")
		_freeze_timer = HALFTIME_FREEZE
		return
	if _minute >= 90.0:
		_finish()
		return
	_stats_timer -= delta
	if _stats_timer <= 0.0:
		_stats_timer = 0.2
		_refresh_live_stats()

func _clock_minute() -> int:
	if _finished or _minute >= 90.0:
		return 90
	return clampi(int(ceil(_minute)), 1, 90)

func _build() -> void:
	var background := ColorRect.new()
	background.color = UiKit.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_scene = Control.new()
	_scene.custom_minimum_size = SCENE_SIZE
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_scene)
	_build_pitch()
	_build_players()
	_build_ball()
	_build_banner()
	_build_top_panel()
	_build_ticker()
	_build_stats_panel()
	_build_controls()
	_build_final_overlay()
	_build_subs_overlay()
	_carrier_index = 6 if _players.size() > 6 else 0
	if not _players.is_empty():
		var carrier_sprite: Sprite2D = _players[_carrier_index]["sprite"]
		_ball.position = carrier_sprite.position + Vector2(18.0, 24.0)
	_action_timer = 1.1

func _build_pitch() -> void:
	var pitch := TextureRect.new()
	pitch.texture = PITCH_TEXTURE
	pitch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pitch.stretch_mode = TextureRect.STRETCH_SCALE
	pitch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pitch.position = Vector2(0.0, PITCH_Y)
	pitch.size = Vector2(720.0, 900.0)
	pitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(pitch)

func _build_players() -> void:
	var home_kit := (_home_club.id - 1) % 8
	var away_kit := (_away_club.id - 1) % 8
	if away_kit == home_kit:
		away_kit = (home_kit + 3) % 8
	_add_team(_home_club, home_kit, "home")
	_add_team(_away_club, away_kit, "away")

func _add_team(club: ClubData, kit: int, side: String) -> void:
	var texture := load(KIT_PATTERN % kit) as Texture2D
	var side_index := 0 if side == "home" else 1
	var eleven: Array = []
	var data: Dictionary = TeamTactics.FORMATIONS["4-4-2"]
	if _engine != null:
		eleven = _engine.lineup(side_index)
		data = TeamTactics.FORMATIONS[_engine.formation(side_index)]
	else:
		eleven = club.starting_eleven()
	var lanes: Array = data["lanes"]
	var depths: Array = data["depths"]
	var lines: Array = data["lines"]
	for index in range(mini(eleven.size(), lanes.size())):
		var player: PlayerData = eleven[index]
		var lane := float(lanes[index])
		var depth := float(depths[index])
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.hframes = 4
		sprite.vframes = 2
		sprite.frame_coords = Vector2i(0, 0)
		sprite.scale = Vector2(PITCH_SCALE, PITCH_SCALE)
		sprite.position = _team_point(lane, depth, side)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_scene.add_child(sprite)
		_players.append({
			"sprite": sprite,
			"phase": float(_players.size()) * 0.37,
			"side": side,
			"line": TeamLineup.line_number(str(lines[index])),
			"lane": lane,
			"depth": depth,
			"busy": false,
			"player_id": player.id,
			"player": player,
		})

func _build_ball() -> void:
	_ball = Sprite2D.new()
	_ball.texture = BALL_TEXTURE
	_ball.scale = Vector2(PITCH_SCALE, PITCH_SCALE)
	_ball.position = Vector2(360.0, PITCH_Y + 450.0)
	_ball.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_scene.add_child(_ball)

func _build_banner() -> void:
	_banner = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a140e")
	style.border_color = UiKit.GOLD
	style.set_border_width_all(3)
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 10.0
	_banner.add_theme_stylebox_override("panel", style)
	_banner.position = Vector2(60.0, 502.0)
	_banner.size = Vector2(600.0, 124.0)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	_scene.add_child(_banner)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_child(column)
	_banner_title = UiKit.label("GOL!", 38, UiKit.GOLD, true)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_banner_title)
	_banner_score = UiKit.label("", 24, UiKit.TEXT, true)
	_banner_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_score.visible = false
	column.add_child(_banner_score)
	_banner_sub = UiKit.label("", 18, UiKit.TEXT)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.clip_text = true
	column.add_child(_banner_sub)

func _build_top_panel() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 12, 6))
	panel.position = Vector2(8.0, 8.0)
	panel.size = Vector2(704.0, 98.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	var league_label := UiKit.label("%s  ·  JORNADA %d" % [_division_tag, _matchday + 1], 10, UiKit.MUTED, true)
	league_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(league_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	row.add_child(UiKit.crest(_home_club.id, 36))
	var home_name := UiKit.label(_home_club.name, 20, UiKit.TEXT)
	home_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	home_name.clip_text = true
	row.add_child(home_name)
	var score_box := VBoxContainer.new()
	score_box.add_theme_constant_override("separation", 0)
	score_box.custom_minimum_size = Vector2(96.0, 0.0)
	score_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(score_box)
	_score_label = UiKit.label("0 - 0", 26, UiKit.GOLD, true)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(_score_label)
	_clock_label = UiKit.label("1'", 15, UiKit.SOFT, true)
	_clock_label.add_theme_font_override("font", UiKit.HEADING_PLAIN_FONT)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(_clock_label)
	var away_name := UiKit.label(_away_club.name, 20, UiKit.TEXT)
	away_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	away_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	away_name.clip_text = true
	row.add_child(away_name)
	row.add_child(UiKit.crest(_away_club.id, 36))

func _build_ticker() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(12.0, 1004.0)
	row.size = Vector2(696.0, 28.0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(row)
	_ticker_minute = UiKit.label("", 15, UiKit.GOLD, true)
	_ticker_minute.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ticker_minute.visible = false
	row.add_child(_ticker_minute)
	_ticker_label = UiKit.label("¡Comienza el partido!", 18, UiKit.SOFT)
	_ticker_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_ticker_label)

func _build_stats_panel() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(true, 14, 6))
	panel.position = Vector2(8.0, 1030.0)
	panel.size = Vector2(704.0, 168.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(column)
	var possession_row := _add_value_row(column, "POSESION")
	_home_poss_label = possession_row[0] as Label
	_away_poss_label = possession_row[1] as Label
	var bars := _add_possession_bars(column, 50.0, 50.0)
	_home_bar = bars[0] as ColorRect
	_away_bar = bars[1] as ColorRect
	_store_value_row("shots", _add_value_row(column, "TIROS"))
	_store_value_row("on_target", _add_value_row(column, "A PUERTA"))
	_store_value_row("xg", _add_value_row(column, "xG"))
	_store_value_row("corners", _add_value_row(column, "CORNERS"))

func _build_controls() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(8.0, 1200.0)
	row.size = Vector2(704.0, 48.0)
	row.add_theme_constant_override("separation", 8)
	_scene.add_child(row)
	_pause_button = UiKit.make_button("PAUSA", "green", 12)
	_pause_button.custom_minimum_size = Vector2(0.0, 46.0)
	_pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_button.pressed.connect(_on_pause_pressed)
	row.add_child(_pause_button)
	for index in range(SPEEDS.size()):
		var speed_button := UiKit.make_button("X%d" % int(SPEEDS[index]), "green", 12)
		speed_button.custom_minimum_size = Vector2(66.0, 46.0)
		speed_button.pressed.connect(_on_speed_pressed.bind(index))
		row.add_child(speed_button)
		_speed_buttons.append(speed_button)
	_subs_button = UiKit.make_button("CAMBIOS", "green", 12)
	_subs_button.custom_minimum_size = Vector2(96.0, 46.0)
	_subs_button.pressed.connect(_on_subs_pressed)
	row.add_child(_subs_button)
	var skip_button := UiKit.make_button("SALTAR", "gold", 12)
	skip_button.custom_minimum_size = Vector2(0.0, 46.0)
	skip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip_button.pressed.connect(_on_skip_pressed)
	row.add_child(skip_button)
	_style_speed_buttons()

func _build_final_overlay() -> void:
	_final_overlay = Control.new()
	_final_overlay.position = Vector2.ZERO
	_final_overlay.size = SCENE_SIZE
	_final_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_final_overlay.visible = false
	_scene.add_child(_final_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.07, 0.05, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_final_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 22, 16))
	center.add_child(panel)
	_final_box = VBoxContainer.new()
	_final_box.add_theme_constant_override("separation", 6)
	panel.add_child(_final_box)

func _add_value_row(parent: VBoxContainer, title: String) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var home_value := _value_label(HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(home_value)
	var title_label := UiKit.label(title, 10, UiKit.MUTED, true)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_label)
	var away_value := _value_label(HORIZONTAL_ALIGNMENT_LEFT)
	row.add_child(away_value)
	return [home_value, away_value]

func _value_label(alignment: int) -> Label:
	var value := UiKit.label("0", 16, UiKit.TEXT, true)
	value.custom_minimum_size = Vector2(78.0, 0.0)
	value.horizontal_alignment = alignment
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return value

func _add_possession_bars(parent: VBoxContainer, home_ratio: float, away_ratio: float) -> Array:
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 2)
	parent.add_child(bars)
	var home_bar := ColorRect.new()
	home_bar.color = HOME_TINT
	home_bar.custom_minimum_size = Vector2(0.0, 10.0)
	home_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home_bar.size_flags_stretch_ratio = maxf(home_ratio, 1.0)
	bars.add_child(home_bar)
	var away_bar := ColorRect.new()
	away_bar.color = AWAY_TINT
	away_bar.custom_minimum_size = Vector2(0.0, 10.0)
	away_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	away_bar.size_flags_stretch_ratio = maxf(away_ratio, 1.0)
	bars.add_child(away_bar)
	return [home_bar, away_bar]

func _store_value_row(key: String, row: Array) -> void:
	_value_labels[key + "_home"] = row[0]
	_value_labels[key + "_away"] = row[1]

func _set_value_row(key: String, home_text: String, away_text: String) -> void:
	var home_label: Label = _value_labels[key + "_home"]
	var away_label: Label = _value_labels[key + "_away"]
	home_label.text = home_text
	away_label.text = away_text

func _field_point(nx: float, ny: float) -> Vector2:
	var x := (FIELD_RECT.position.x + nx * FIELD_RECT.size.x) * PITCH_SCALE
	var y := PITCH_Y + (FIELD_RECT.position.y + ny * FIELD_RECT.size.y) * PITCH_SCALE
	return Vector2(x, y)

func _team_point(lane: float, depth: float, side: String) -> Vector2:
	var ny := (1.0 - depth) if side == "home" else depth
	return _field_point(lane, ny)

func _carrier_side() -> String:
	if _carrier_index < 0 or _carrier_index >= _players.size():
		return ""
	return str(_players[_carrier_index]["side"])

func _update_players(delta: float) -> void:
	if _players.is_empty():
		return
	var ball_nx := clampf((_ball.position.x / PITCH_SCALE - FIELD_RECT.position.x) / FIELD_RECT.size.x, 0.0, 1.0)
	var presser := {"home": -1, "away": -1}
	if not _ball_busy and _pending_pass_index < 0 and _carrier_index >= 0:
		var defending_side := "away" if _carrier_side() == "home" else "home"
		presser[defending_side] = _nearest_line_index(defending_side, 1, 3, _ball.position)
	var targets: Array[Vector2] = []
	targets.resize(_players.size())
	for index in range(_players.size()):
		var entry: Dictionary = _players[index]
		var sprite: Sprite2D = entry["sprite"]
		if bool(entry["busy"]):
			targets[index] = sprite.position
		else:
			targets[index] = _desired_position(index, ball_nx, presser)
	targets = _separate_targets(targets)
	for first in range(_players.size()):
		var first_entry: Dictionary = _players[first]
		if bool(first_entry["busy"]):
			continue
		var first_sprite: Sprite2D = first_entry["sprite"]
		for second in range(first + 1, _players.size()):
			var second_entry: Dictionary = _players[second]
			if bool(second_entry["busy"]):
				continue
			var second_sprite: Sprite2D = second_entry["sprite"]
			var offset := first_sprite.position - second_sprite.position
			var distance := offset.length()
			if distance >= 44.0 or distance < 0.05:
				continue
			var push := offset / distance * (44.0 - distance) * 0.6
			targets[first] += push
			targets[second] -= push
	for index in range(_players.size()):
		var entry: Dictionary = _players[index]
		targets[index] = targets[index].clamp(Vector2(54.0, 194.0), Vector2(666.0, 934.0))
		if bool(entry["busy"]) or int(entry["line"]) == 0:
			continue
		if str(entry["side"]) == "home":
			targets[index].y = minf(targets[index].y, 852.0)
		else:
			targets[index].y = maxf(targets[index].y, 276.0)
	for index in range(_players.size()):
		var entry: Dictionary = _players[index]
		var sprite: Sprite2D = entry["sprite"]
		var phase: float = float(entry["phase"])
		if bool(entry["busy"]):
			sprite.frame_coords = Vector2i(int(_anim_time * 9.0 + phase * 4.0) % 4, 0)
			continue
		sprite.frame_coords = Vector2i(int(_anim_time * 7.0 + phase * 4.0) % 4, 0)
		if _paused:
			continue
		var bob := Vector2(0.0, round(sin(_anim_time * 2.6 + phase * 6.0) * 1.5))
		var distance := sprite.position.distance_to(targets[index])
		var speed := 2.6 if distance < 90.0 else 3.8
		sprite.position = sprite.position.lerp(targets[index] + bob, clampf(delta * speed, 0.0, 1.0)).round()

func _desired_position(index: int, ball_nx: float, presser: Dictionary) -> Vector2:
	var entry: Dictionary = _players[index]
	var side := str(entry["side"])
	var line := int(entry["line"])
	var lane := float(entry["lane"])
	var depth := float(entry["depth"])
	var phase: float = float(entry["phase"])
	var ball_ny := clampf(((_ball.position.y - PITCH_Y) / PITCH_SCALE - FIELD_RECT.position.y) / FIELD_RECT.size.y, 0.0, 1.0)
	var ball_depth := (1.0 - ball_ny) if side == "home" else ball_ny
	var carrier_side := _carrier_side()
	var attack := 0.0
	if carrier_side == side:
		attack = 1.0
	elif carrier_side != "":
		attack = -1.0
	var depth_range: Array = LINE_DEPTH_RANGE[line]
	var range_min := float(depth_range[0])
	var range_max := float(depth_range[1])
	var desired_depth := depth + (ball_depth - 0.42) * float(LINE_SHIFT[line]) + attack * 0.045
	if index == _carrier_index and attack > 0.0:
		desired_depth += 0.03
	var target_x := clampf(lane + (ball_nx - 0.5) * float(LINE_WIDTH[line]), 0.07, 0.93)
	if line == 0:
		target_x = clampf(0.5 + (ball_nx - 0.5) * 0.35, 0.40, 0.60)
		desired_depth += (ball_depth - 0.25) * (0.06 if attack > 0.0 else 0.14)
	else:
		target_x += sin(_anim_time * 0.55 + phase * 5.1) * 0.016
		desired_depth += cos(_anim_time * 0.47 + phase * 3.7) * 0.010
	var target := _team_point(clampf(target_x, 0.07, 0.93), clampf(desired_depth, range_min, range_max), side)
	if int(presser.get(side, -1)) == index:
		var goal_side_offset := 46.0 if side == "home" else -46.0
		target = (_ball.position + Vector2(-18.0, goal_side_offset)).clamp(Vector2(62.0, 196.0), Vector2(658.0, 932.0))
	if index == _pending_pass_index:
		target = target.lerp(_ball.position, 0.4)
	return target

func _separate_targets(targets: Array[Vector2]) -> Array[Vector2]:
	var adjusted: Array[Vector2] = []
	for target in targets:
		adjusted.append(target)
	for _iteration in range(3):
		for first in range(adjusted.size()):
			for second in range(first + 1, adjusted.size()):
				var offset := adjusted[first] - adjusted[second]
				var distance := offset.length()
				if distance >= MIN_PLAYER_GAP:
					continue
				if distance < 0.05:
					offset = Vector2(1.0, 0.0) if (first + second) % 2 == 0 else Vector2(0.0, 1.0)
					distance = 1.0
				var push := offset / distance * (MIN_PLAYER_GAP - distance) * 0.5
				adjusted[first] += push
				adjusted[second] -= push
	for index in range(adjusted.size()):
		adjusted[index] = adjusted[index].clamp(Vector2(54.0, 194.0), Vector2(666.0, 934.0))
	return adjusted

func _clear_busy_players() -> void:
	for entry in _players:
		entry["busy"] = false

func _nearest_line_index(side: String, min_line: int, max_line: int, point: Vector2, exclude: int = -1) -> int:
	var best := -1
	var best_distance := INF
	for index in range(_players.size()):
		if index == exclude:
			continue
		var entry: Dictionary = _players[index]
		if str(entry["side"]) != side:
			continue
		var line := int(entry["line"])
		if line < min_line or line > max_line:
			continue
		var sprite: Sprite2D = entry["sprite"]
		var distance := sprite.position.distance_to(point)
		if distance < best_distance:
			best = index
			best_distance = distance
	return best

func _line_first_index(side: String, line: int) -> int:
	for index in range(_players.size()):
		var entry: Dictionary = _players[index]
		if str(entry["side"]) == side and int(entry["line"]) == line:
			return index
	return -1

func _update_ball(delta: float) -> void:
	if _ball_busy or _players.is_empty() or _carrier_index < 0:
		return
	if _pending_pass_index >= 0:
		return
	_action_timer -= delta
	if _action_timer <= 0.0:
		_pass_ball()
		return
	var carrier_sprite: Sprite2D = _players[_carrier_index]["sprite"]
	var target := carrier_sprite.position + Vector2(18.0, 24.0)
	_ball.position = _ball.position.lerp(target, clampf(delta * 9.0, 0.0, 1.0)).round()

func _pass_ball() -> void:
	if _players.is_empty() or _carrier_index < 0:
		return
	var side := _carrier_side()
	var from_sprite: Sprite2D = _players[_carrier_index]["sprite"]
	var from_point := from_sprite.position
	var target_index := -1
	if _visual_rng.randf() < 0.2:
		var opponent := "away" if side == "home" else "home"
		var opponent_index := _nearest_line_index(opponent, 1, 3, from_point)
		if opponent_index >= 0:
			var opponent_sprite: Sprite2D = _players[opponent_index]["sprite"]
			if opponent_sprite.position.distance_to(from_point) <= 300.0:
				target_index = opponent_index
	if target_index < 0:
		target_index = _choose_pass_target(side)
	if target_index < 0:
		_action_timer = 0.45
		return
	var target_sprite: Sprite2D = _players[target_index]["sprite"]
	var target_point: Vector2 = target_sprite.position + Vector2(18.0, 24.0)
	var duration := clampf(from_point.distance_to(target_point) / 900.0, 0.16, 0.34)
	_pending_pass_index = target_index
	_ball_busy = true
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	_action_tween = create_tween()
	_action_tween.tween_property(_ball, "position", target_point, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.tween_callback(_complete_pass)

func _complete_pass() -> void:
	if _pending_pass_index < 0 or _pending_pass_index >= _players.size():
		_pending_pass_index = -1
		_ball_busy = false
		return
	_carrier_index = _pending_pass_index
	_pending_pass_index = -1
	_ball_busy = false
	_action_timer = _visual_rng.randf_range(0.35, 0.85)

func _choose_pass_target(side: String) -> int:
	if _carrier_index < 0 or _carrier_index >= _players.size():
		return -1
	var from_sprite: Sprite2D = _players[_carrier_index]["sprite"]
	var from_point := from_sprite.position
	var forward := -1.0 if side == "home" else 1.0
	var candidates: Array = []
	for index in range(_players.size()):
		if index == _carrier_index:
			continue
		var entry: Dictionary = _players[index]
		if str(entry["side"]) != side or bool(entry["busy"]):
			continue
		var sprite: Sprite2D = entry["sprite"]
		var offset := sprite.position - from_point
		var distance := offset.length()
		var minimum := 85.0 if int(entry["line"]) > 0 else 150.0
		if distance < minimum or distance > 360.0:
			continue
		var score := offset.y * forward * 1.3 - absf(distance - 190.0) * 0.55 + float(_visual_rng.randi_range(-40, 40))
		if int(entry["line"]) == 0:
			score -= 180.0
		candidates.append({"index": index, "score": score})
	if candidates.is_empty():
		return -1
	candidates.sort_custom(_higher_score)
	return int((candidates[0] as Dictionary)["index"])

func _higher_score(a: Dictionary, b: Dictionary) -> bool:
	return float(a["score"]) > float(b["score"])

func _process_chances() -> void:
	var chances: Array = _result.chances
	while _next_chance < chances.size():
		var chance: Dictionary = chances[_next_chance]
		if int(chance["minute"]) > _clock_minute():
			break
		_next_chance += 1
		_trigger_chance(chance)
		if _freeze_timer > 0.0:
			break

func _process_timeline() -> void:
	var timeline: Array = _result.timeline
	while _next_timeline < timeline.size():
		var event: Dictionary = timeline[_next_timeline]
		if int(event["minute"]) > _clock_minute():
			break
		_next_timeline += 1
		_show_timeline_event(event)

func _show_timeline_event(event: Dictionary) -> void:
	var type := str(event["type"])
	if type == "corner":
		var corner_side := str(event.get("side", ""))
		if _live_stats.has(corner_side):
			var side_stats: Dictionary = _live_stats[corner_side]
			side_stats["corners"] = int(side_stats["corners"]) + 1
			_refresh_live_stats()
	var urgent := type == "red"
	if _freeze_timer > 0.0 or (_ticker_hold > 0.0 and not urgent):
		return
	var team_name := _club_name(int(event.get("club_id", -1)))
	var player_name := str(event.get("player", ""))
	var minute_text := "%d'" % int(event["minute"])
	match type:
		"foul":
			_set_ticker(minute_text, "Falta  ·  %s (%s)" % [player_name, team_name], UiKit.SOFT)
			_ticker_hold = TICKER_HOLD
		"yellow":
			Sfx.play("kick")
			_set_ticker(minute_text, "Amarilla  ·  %s (%s)" % [player_name, team_name], UiKit.GOLD)
			_ticker_hold = CARD_TICKER_HOLD
		"red":
			Sfx.play("kick")
			_set_ticker(minute_text, "ROJA  ·  %s (%s)" % [player_name, team_name], RED_CARD_COLOR)
			_ticker_hold = GOAL_FREEZE
		"corner":
			_set_ticker(minute_text, "Córner  ·  %s" % team_name, UiKit.SOFT)
			_ticker_hold = TICKER_HOLD
		"offside":
			_set_ticker(minute_text, "Fuera de juego  ·  %s (%s)" % [player_name, team_name], UiKit.SOFT)
			_ticker_hold = TICKER_HOLD
		"injury":
			_set_ticker(minute_text, "Lesion  ·  %s (%s)" % [player_name, team_name], Color("f0a35e"))
			_ticker_hold = CARD_TICKER_HOLD
		"sub":
			_apply_visual_sub(str(event.get("side", "")), int(event.get("out_id", -1)), int(event.get("player_id", -1)))
			_set_ticker(minute_text, "Cambio  ·  %s por %s (%s)" % [str(event.get("out", "")), player_name, team_name], UiKit.SOFT)
			_ticker_hold = CARD_TICKER_HOLD

func _trigger_chance(chance: Dictionary) -> void:
	var side := str(chance["side"])
	var outcome := str(chance["outcome"])
	var minute := int(chance["minute"])
	var player_name := str(chance.get("player", ""))
	var team: ClubData = _home_club if side == "home" else _away_club
	var stats: Dictionary = _live_stats[side]
	stats["shots"] = int(stats["shots"]) + 1
	stats["xg"] = float(stats["xg"]) + float(chance["xg"])
	if outcome == "goal" or outcome == "save":
		stats["on_target"] = int(stats["on_target"]) + 1
	if outcome == "goal":
		stats["goals"] = int(stats["goals"]) + 1
		if side == "home":
			_live_goals[0] += 1
		else:
			_live_goals[1] += 1
	_update_scoreboard()
	_refresh_live_stats()
	_ticker_hold = GOAL_FREEZE if outcome == "goal" else CHANCE_FREEZE + 0.4
	_restart_side = "away" if side == "home" else "home"
	_play_chance_animation(side, outcome, chance)
	var scorer := player_name if player_name != "" else team.name
	var assist_name := str(chance.get("assister", ""))
	var minute_text := "%d'" % minute
	match outcome:
		"goal":
			Sfx.play("goal")
			_set_ticker(minute_text, "GOL!  %s · %s" % [scorer, team.name], UiKit.GOLD)
			var banner_sub := "%s  ·  %s" % [scorer, team.name]
			if assist_name != "":
				banner_sub = "%s  ·  As. %s" % [scorer, assist_name]
			_set_banner("GOL!", banner_sub, "%d - %d" % [_live_goals[0], _live_goals[1]])
			_freeze_timer = GOAL_FREEZE
		"save":
			Sfx.play("save")
			_set_ticker(minute_text, "Parada  ·  %s (%s)" % [scorer, team.name], UiKit.SOFT)
			_freeze_timer = CHANCE_FREEZE
		"block":
			Sfx.play("kick")
			_set_ticker(minute_text, "Bloqueo  ·  %s (%s)" % [scorer, team.name], UiKit.SOFT)
			_freeze_timer = CHANCE_FREEZE
		_:
			Sfx.play("miss")
			_set_ticker(minute_text, "Fuera  ·  %s (%s)" % [scorer, team.name], UiKit.SOFT)
			_freeze_timer = CHANCE_FREEZE

func _find_player_index(side: String, player_id: int) -> int:
	if player_id < 0:
		return -1
	for index in range(_players.size()):
		var entry: Dictionary = _players[index]
		if str(entry["side"]) == side and int(entry["player_id"]) == player_id:
			return index
	return -1

func _play_chance_animation(side: String, outcome: String, chance: Dictionary) -> void:
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	_pending_pass_index = -1
	if _players.is_empty():
		return
	_clear_busy_players()
	var attacking_home := side == "home"
	var defense_side := "away" if attacking_home else "home"
	var goal_y := 152.0 if attacking_home else 976.0
	var shot_x := clampf(360.0 + float(_visual_rng.randi_range(-105, 105)), 215.0, 505.0)
	var shot_distance := float(_visual_rng.randi_range(330, 400))
	var shot_y := shot_distance if attacking_home else 1128.0 - shot_distance
	var shot_spot := Vector2(shot_x, shot_y + 30.0)
	var shooter_index := _find_player_index(side, int(chance.get("player_id", -1)))
	if shooter_index < 0:
		shooter_index = _nearest_line_index(side, 2, 3, shot_spot)
	var assister_index := _find_player_index(side, int(chance.get("assister_id", -1)))
	if assister_index < 0 or assister_index == shooter_index:
		assister_index = _nearest_line_index(side, 2, 3, shot_spot, shooter_index)
	var keeper_index := _find_player_index(defense_side, int(chance.get("keeper_id", -1)))
	if keeper_index < 0:
		keeper_index = _line_first_index(defense_side, 0)
	var chaser_index := _find_player_index(defense_side, int(chance.get("defender_id", -1)))
	if chaser_index < 0 or chaser_index == keeper_index:
		chaser_index = _nearest_line_index(defense_side, 1, 1, shot_spot, keeper_index)
	if chaser_index < 0 or chaser_index == keeper_index:
		chaser_index = _nearest_line_index(defense_side, 1, 3, shot_spot, keeper_index)
	if shooter_index < 0 or assister_index < 0 or chaser_index < 0 or keeper_index < 0:
		return
	_ball_busy = true
	var shooter_entry: Dictionary = _players[shooter_index]
	var assister_entry: Dictionary = _players[assister_index]
	var chaser_entry: Dictionary = _players[chaser_index]
	var keeper_entry: Dictionary = _players[keeper_index]
	var shooter_sprite: Sprite2D = shooter_entry["sprite"]
	var assister_sprite: Sprite2D = assister_entry["sprite"]
	var chaser_sprite: Sprite2D = chaser_entry["sprite"]
	var keeper_sprite: Sprite2D = keeper_entry["sprite"]
	var assist_side := -1.0 if shot_x > 360.0 else 1.0
	var assist_spot := Vector2(clampf(shot_x + assist_side * 92.0, 120.0, 600.0), shot_y + (86.0 if attacking_home else -86.0))
	var chaser_side := 1.0 if shot_x > 360.0 else -1.0
	var chaser_y := shot_spot.y + (-50.0 if attacking_home else 50.0)
	if attacking_home:
		chaser_y = maxf(chaser_y, 288.0)
	else:
		chaser_y = minf(chaser_y, 840.0)
	var chaser_spot := Vector2(clampf(shot_x + chaser_side * 34.0, 90.0, 630.0), chaser_y)
	shooter_entry["busy"] = true
	assister_entry["busy"] = true
	chaser_entry["busy"] = true
	_action_tween = create_tween()
	_action_tween.tween_property(assister_sprite, "position", assist_spot, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.parallel().tween_property(shooter_sprite, "position", shot_spot, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.parallel().tween_property(chaser_sprite, "position", chaser_spot, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.parallel().tween_property(_ball, "position", Vector2(shot_x, shot_y), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	match outcome:
		"goal":
			var net_x := clampf(360.0 + float(_visual_rng.randi_range(-26, 26)), 310.0, 410.0)
			_action_tween.tween_property(_ball, "position", Vector2(net_x, goal_y), 0.14).set_trans(Tween.TRANS_LINEAR)
			_action_tween.tween_property(shooter_sprite, "position:y", shot_spot.y - 18.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(shooter_sprite, "position:y", shot_spot.y, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_action_tween.tween_property(shooter_sprite, "position:y", shot_spot.y - 18.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(shooter_sprite, "position:y", shot_spot.y, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		"save":
			keeper_entry["busy"] = true
			var dive_x := clampf(shot_x, 304.0, 416.0)
			var keeper_y := keeper_sprite.position.y
			var ball_y := keeper_y + (14.0 if attacking_home else -14.0)
			_action_tween.tween_property(keeper_sprite, "position", Vector2(dive_x, keeper_y), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.parallel().tween_property(_ball, "position", Vector2(dive_x, ball_y), 0.12)
		"block":
			var block_ball := chaser_spot + Vector2(0.0, 8.0 if attacking_home else -8.0)
			_action_tween.tween_property(_ball, "position", block_ball, 0.10)
		_:
			var wide_x := clampf(shot_x + float(_visual_rng.randi_range(-90, 90)), 80.0, 640.0)
			var wide_y := 126.0 if attacking_home else 1002.0
			_action_tween.tween_property(_ball, "position", Vector2(wide_x, wide_y), 0.12)

func _on_freeze_end() -> void:
	_freeze_timer = 0.0
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	_pending_pass_index = -1
	_clear_busy_players()
	_ball_busy = false
	_banner.visible = false
	var restart_index := _line_first_index(_restart_side, 2)
	if restart_index < 0:
		restart_index = _line_first_index(_restart_side, 3)
	if restart_index >= 0:
		_carrier_index = restart_index
		var carrier_sprite: Sprite2D = _players[_carrier_index]["sprite"]
		_ball.position = carrier_sprite.position + Vector2(18.0, 24.0)
		_action_timer = 0.9
	if _paused:
		_set_banner("PAUSA", "Partido detenido")

func _on_pause_pressed() -> void:
	if _finished:
		return
	_paused = not _paused
	_sync_tween_pause()
	_pause_button.text = "SEGUIR" if _paused else "PAUSA"
	UiKit.style_button(_pause_button, "gold" if _paused else "green")
	if _freeze_timer <= 0.0:
		if _paused:
			_set_banner("PAUSA", "Partido detenido")
		else:
			_banner.visible = false

func _sync_tween_pause() -> void:
	if _action_tween == null or not _action_tween.is_valid():
		return
	if _paused:
		_action_tween.pause()
	else:
		_action_tween.play()

func _on_speed_pressed(index: int) -> void:
	_speed_index = clampi(index, 0, SPEEDS.size() - 1)
	_style_speed_buttons()

func _on_skip_pressed() -> void:
	_finish()

func _on_continue_pressed() -> void:
	continue_requested.emit()

func _style_speed_buttons() -> void:
	for index in range(_speed_buttons.size()):
		UiKit.style_button(_speed_buttons[index], "gold" if index == _speed_index else "green")

func _build_subs_overlay() -> void:
	_subs_overlay = Control.new()
	_subs_overlay.position = Vector2.ZERO
	_subs_overlay.size = SCENE_SIZE
	_subs_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_subs_overlay.visible = false
	_scene.add_child(_subs_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.07, 0.05, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subs_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_subs_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(false, 20, 14))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var title := UiKit.label("CAMBIOS", 12, UiKit.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_subs_hint = UiKit.label("", 16, UiKit.MUTED)
	_subs_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subs_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subs_hint)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, 540.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_subs_list = VBoxContainer.new()
	_subs_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subs_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_subs_list)
	var close_button := UiKit.make_button("CERRAR", "gold", 14)
	close_button.custom_minimum_size = Vector2(0.0, 42.0)
	close_button.pressed.connect(_close_subs_panel)
	box.add_child(close_button)

func _on_subs_pressed() -> void:
	if _engine == null or _finished:
		return
	if not _paused:
		_on_pause_pressed()
	_subs_step = "out"
	_sub_pick_out = null
	_subs_overlay.visible = true
	_refresh_subs_panel()

func _close_subs_panel() -> void:
	if _subs_overlay != null:
		_subs_overlay.visible = false

func _refresh_subs_panel() -> void:
	if _engine == null or _subs_list == null:
		return
	UiKit.clear_children(_subs_list)
	var left := _engine.subs_left(_managed_side)
	if left <= 0:
		_subs_hint.text = "No quedan cambios disponibles."
		return
	if _subs_step == "out":
		_subs_hint.text = "Cambios disponibles: %d. Elige quien sale." % left
		var on_field: Array = _engine.lineup(_managed_side)
		var labels: Array = _engine_formation_labels()
		for slot in range(on_field.size()):
			var player: PlayerData = on_field[slot]
			var slot_label := str(labels[slot]) if slot < labels.size() else player.role_code()
			_subs_list.add_child(_subs_player_row(player, slot_label, _on_sub_out_pressed.bind(player)))
	else:
		var outgoing_name := _sub_pick_out.name if _sub_pick_out != null else ""
		_subs_hint.text = "Sale %s. Elige quien entra (quedan %d cambios)." % [outgoing_name, left]
		var bench_players: Array = _engine.bench(_managed_side)
		for bench_player in bench_players:
			var player: PlayerData = bench_player
			_subs_list.add_child(_subs_player_row(player, player.role_code(), _on_sub_in_pressed.bind(player)))
		var back_button := UiKit.make_button("VOLVER", "green", 10)
		back_button.custom_minimum_size = Vector2(0.0, 34.0)
		back_button.pressed.connect(_on_sub_back_pressed)
		_subs_list.add_child(back_button)

func _engine_formation_labels() -> Array:
	if _engine == null:
		return []
	return TeamTactics.FORMATIONS[_engine.formation(_managed_side)]["labels"]

func _subs_player_row(player: PlayerData, slot_label: String, handler: Callable) -> Control:
	var button := UiKit.make_row_button(34.0)
	button.pressed.connect(handler)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 6.0
	line.offset_right = -6.0
	line.add_theme_constant_override("separation", 10)
	button.add_child(line)
	var role_label := UiKit.label(slot_label, 12, UiKit.SOFT, true)
	role_label.custom_minimum_size.x = 56.0
	role_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(role_label)
	var name_label := UiKit.label(player.name, 17, UiKit.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.clip_text = true
	line.add_child(name_label)
	var rating_label := UiKit.label(str(player.overall), 14, UiKit.GOLD, true)
	rating_label.custom_minimum_size.x = 40.0
	rating_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rating_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(rating_label)
	UiKit.click_through(line)
	return button

func _on_sub_out_pressed(player: PlayerData) -> void:
	_sub_pick_out = player
	_subs_step = "in"
	_refresh_subs_panel()

func _on_sub_back_pressed() -> void:
	_sub_pick_out = null
	_subs_step = "out"
	_refresh_subs_panel()

func _on_sub_in_pressed(player: PlayerData) -> void:
	if _sub_pick_out == null or _engine == null:
		return
	if _engine.substitute(_managed_side, _sub_pick_out.id, player.id):
		var minute_text := "%d'" % maxi(1, int(ceil(_minute)))
		_set_ticker(minute_text, "Cambio  ·  %s por %s" % [_sub_pick_out.name, player.name], UiKit.SOFT)
		_ticker_hold = CARD_TICKER_HOLD
		_sub_pick_out = null
		_subs_step = "out"
		_subs_overlay.visible = false
	else:
		_subs_hint.text = "No se pudo hacer el cambio."

func _apply_visual_sub(side: String, out_id: int, in_id: int) -> void:
	var index := _find_player_index(side, out_id)
	if index < 0:
		return
	var entry: Dictionary = _players[index]
	var replacement: PlayerData = null
	var club: ClubData = _home_club if side == "home" else _away_club
	for club_player in club.players:
		if club_player.id == in_id:
			replacement = club_player
			break
	entry["player_id"] = in_id
	if replacement != null:
		entry["player"] = replacement
	if _carrier_index == index:
		var next_carrier := _line_first_index(side, 2)
		if next_carrier < 0:
			next_carrier = _line_first_index(side, 1)
		_carrier_index = next_carrier
		if _carrier_index >= 0:
			var carrier_sprite: Sprite2D = _players[_carrier_index]["sprite"]
			_ball.position = carrier_sprite.position + Vector2(18.0, 24.0)

func _set_ticker(minute_text: String, text: String, color: Color) -> void:
	_ticker_minute.text = minute_text
	_ticker_minute.visible = minute_text != ""
	_ticker_minute.add_theme_color_override("font_color", color)
	_ticker_label.text = text
	_ticker_label.add_theme_color_override("font_color", color)

func _set_banner(title: String, subtitle: String, score_text: String = "") -> void:
	_banner_title.text = title
	_banner_score.text = score_text
	_banner_score.visible = score_text != ""
	_banner_sub.text = subtitle
	_banner_sub.visible = subtitle != ""
	_banner.visible = true

func _update_scoreboard() -> void:
	_score_label.text = "%d - %d" % [_live_goals[0], _live_goals[1]]

func _stats_snapshot(side: String) -> Dictionary:
	if not _result.stats.is_empty() and _result.stats.has(side):
		var stats: Dictionary = _result.stats[side]
		return stats
	var club: ClubData = _home_club if side == "home" else _away_club
	return {"club_id": club.id, "shots": 0, "on_target": 0, "goals": 0, "xg": 0.0, "possession": 50}

func _pass_accuracy(stats: Dictionary) -> String:
	var passes := int(stats.get("passes", 0))
	if passes <= 0:
		return "0%"
	return "%d%%" % int(round(100.0 * float(int(stats.get("passes_completed", 0))) / float(passes)))

func _duel_text(stats: Dictionary, won_key: String, total_key: String) -> String:
	return "%d/%d" % [int(stats.get(won_key, 0)), int(stats.get(total_key, 0))]

func _cards_text(stats: Dictionary) -> String:
	return "%d/%d" % [int(stats.get("yellow", 0)), int(stats.get("red", 0))]

func _refresh_live_stats() -> void:
	var home_live: Dictionary = _live_stats["home"]
	var away_live: Dictionary = _live_stats["away"]
	home_live["saves"] = maxi(0, int(away_live["on_target"]) - int(away_live["goals"]))
	away_live["saves"] = maxi(0, int(home_live["on_target"]) - int(home_live["goals"]))
	var home_shots := int(home_live["shots"])
	var away_shots := int(away_live["shots"])
	var final_possession := int(_stats_snapshot("home")["possession"])
	var progress := clampf(_minute / 90.0, 0.0, 1.0)
	var early := clampi(int(round(50.0 + float(home_shots - away_shots) * 1.5)), 28, 72)
	var home_possession := int(round(lerpf(float(early), float(final_possession), progress)))
	var away_possession := 100 - home_possession
	_home_poss_label.text = "%d%%" % home_possession
	_away_poss_label.text = "%d%%" % away_possession
	_home_bar.size_flags_stretch_ratio = float(maxi(home_possession, 1))
	_away_bar.size_flags_stretch_ratio = float(maxi(away_possession, 1))
	_set_value_row("shots", str(home_shots), str(away_shots))
	_set_value_row("on_target", str(int(home_live["on_target"])), str(int(away_live["on_target"])))
	_set_value_row("xg", "%.2f" % float(home_live["xg"]), "%.2f" % float(away_live["xg"]))
	_set_value_row("corners", str(int(home_live["corners"])), str(int(away_live["corners"])))

func _finish() -> void:
	if _finished:
		return
	if _engine != null:
		_engine.run_to(90.0)
		_result = _engine.get_result()
	_finished = true
	if _subs_overlay != null:
		_subs_overlay.visible = false
	_paused = false
	_pause_button.text = "PAUSA"
	UiKit.style_button(_pause_button, "green")
	_freeze_timer = 0.0
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	_pending_pass_index = -1
	_clear_busy_players()
	_ball_busy = false
	_banner.visible = false
	Sfx.play("whistle")
	_live_goals[0] = _result.home_goals
	_live_goals[1] = _result.away_goals
	_update_scoreboard()
	_shown_minute = 90
	_clock_label.text = "90'"
	_refresh_live_stats()
	_populate_final()
	_final_overlay.visible = true
	match_finished.emit(_result)

func _populate_final() -> void:
	UiKit.clear_children(_final_box)
	var title := UiKit.label("FINAL", 12, UiKit.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_final_box.add_child(title)
	var score_row := HBoxContainer.new()
	score_row.add_theme_constant_override("separation", 12)
	_final_box.add_child(score_row)
	score_row.add_child(_final_team_column(_home_club))
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	middle.add_theme_constant_override("separation", 0)
	score_row.add_child(middle)
	var score := UiKit.label("%d - %d" % [_result.home_goals, _result.away_goals], 36, UiKit.GOLD, true)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(score)
	var stage := UiKit.label("JORNADA %d" % [_matchday + 1], 10, UiKit.MUTED, true)
	stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(stage)
	score_row.add_child(_final_team_column(_away_club))
	var goals_title := UiKit.label("GOLES", 10, UiKit.MUTED, true)
	_final_box.add_child(goals_title)
	if _result.events.is_empty():
		_final_box.add_child(UiKit.label("Sin goles.", 17, UiKit.MUTED))
	else:
		for event in _result.events:
			var entry: Dictionary = event
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			_final_box.add_child(line)
			var minute_label := UiKit.label("%d'" % int(entry["minute"]), 14, UiKit.GOLD, true)
			minute_label.custom_minimum_size.x = 44.0
			minute_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			line.add_child(minute_label)
			var scorer_text := str(entry["player"])
			var assist_text := str(entry.get("assist", ""))
			if assist_text != "":
				scorer_text += " (As. %s)" % assist_text
			var scorer_label := UiKit.label("%s  ·  %s" % [scorer_text, _club_name(int(entry["club_id"]))], 17, UiKit.TEXT)
			scorer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scorer_label.clip_text = true
			line.add_child(scorer_label)
	var home_stats := _stats_snapshot("home")
	var away_stats := _stats_snapshot("away")
	var stats_title := UiKit.label("ESTADISTICAS", 10, UiKit.MUTED, true)
	_final_box.add_child(stats_title)
	var possession_row := _add_value_row(_final_box, "POSESION")
	_set_row_text(possession_row, "%d%%" % int(home_stats["possession"]), "%d%%" % int(away_stats["possession"]))
	_add_possession_bars(_final_box, float(int(home_stats["possession"])), float(int(away_stats["possession"])))
	_set_row_text(_add_value_row(_final_box, "TIROS"), str(int(home_stats["shots"])), str(int(away_stats["shots"])))
	_set_row_text(_add_value_row(_final_box, "A PUERTA"), str(int(home_stats["on_target"])), str(int(away_stats["on_target"])))
	_set_row_text(_add_value_row(_final_box, "xG"), "%.2f" % float(home_stats["xg"]), "%.2f" % float(away_stats["xg"]))
	_set_row_text(_add_value_row(_final_box, "PASES"), str(int(home_stats.get("passes", 0))), str(int(away_stats.get("passes", 0))))
	_set_row_text(_add_value_row(_final_box, "PRECISION"), _pass_accuracy(home_stats), _pass_accuracy(away_stats))
	_set_row_text(_add_value_row(_final_box, "REGATES"), _duel_text(home_stats, "dribbles_won", "dribbles"), _duel_text(away_stats, "dribbles_won", "dribbles"))
	_set_row_text(_add_value_row(_final_box, "ENTRADAS"), _duel_text(home_stats, "tackles_won", "tackles"), _duel_text(away_stats, "tackles_won", "tackles"))
	_set_row_text(_add_value_row(_final_box, "FALTAS"), str(int(home_stats.get("fouls", 0))), str(int(away_stats.get("fouls", 0))))
	_set_row_text(_add_value_row(_final_box, "CORNERS"), str(int(home_stats.get("corners", 0))), str(int(away_stats.get("corners", 0))))
	_set_row_text(_add_value_row(_final_box, "PARADAS"), str(int(home_stats.get("saves", 0))), str(int(away_stats.get("saves", 0))))
	_set_row_text(_add_value_row(_final_box, "TARJETAS"), _cards_text(home_stats), _cards_text(away_stats))
	var continue_button := UiKit.make_button("CONTINUAR", "gold", 18)
	continue_button.custom_minimum_size = Vector2(0.0, 52.0)
	continue_button.pressed.connect(_on_continue_pressed)
	_final_box.add_child(continue_button)

func _final_team_column(club: ClubData) -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var crest := UiKit.crest(club.id, 52)
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(crest)
	var name_label := UiKit.label(club.name, 18, UiKit.TEXT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	column.add_child(name_label)
	return column

func _set_row_text(row: Array, home_text: String, away_text: String) -> void:
	var home_label: Label = row[0]
	var away_label: Label = row[1]
	home_label.text = home_text
	away_label.text = away_text

func _club_name(club_id: int) -> String:
	if club_id == _home_club.id:
		return _home_club.name
	if club_id == _away_club.id:
		return _away_club.name
	return ""
