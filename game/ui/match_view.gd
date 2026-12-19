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
const FORMATION: Array[Vector2] = [
	Vector2(0.50, 0.96),
	Vector2(0.16, 0.80),
	Vector2(0.38, 0.84),
	Vector2(0.62, 0.84),
	Vector2(0.84, 0.80),
	Vector2(0.16, 0.58),
	Vector2(0.38, 0.62),
	Vector2(0.62, 0.62),
	Vector2(0.84, 0.58),
	Vector2(0.36, 0.34),
	Vector2(0.64, 0.34),
]

var _setup: Dictionary
var _home_club: ClubData
var _away_club: ClubData
var _result: MatchResult
var _matchday: int = 0
var _division_tag: String = "PRIMERA DIVISION"

var _scene: Control
var _players: Array[Dictionary] = []
var _ball: Sprite2D
var _ball_busy: bool = false
var _carrier: Dictionary = {}
var _carrier_time: float = 0.0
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

var _minute: float = 0.0
var _speed_index: int = 1
var _paused: bool = false
var _finished: bool = false
var _halftime_done: bool = false
var _freeze_timer: float = 0.0
var _next_chance: int = 0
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
		"home": {"shots": 0, "on_target": 0, "goals": 0, "xg": 0.0},
		"away": {"shots": 0, "on_target": 0, "goals": 0, "xg": 0.0},
	}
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
	_process_chances()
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
	var start_carrier := 5 if _players.size() > 5 else 0
	_carrier = _players[start_carrier]
	_carrier_time = 1.2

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
	var eleven: Array[PlayerData] = club.starting_eleven()
	for index in range(mini(eleven.size(), FORMATION.size())):
		var point: Vector2 = FORMATION[index]
		var ny: float = point.y if side == "home" else 1.0 - point.y
		var weight := 0.0
		if index >= 1 and index <= 4:
			weight = 0.55
		elif index >= 5 and index <= 8:
			weight = 0.8
		elif index >= 9:
			weight = 0.85
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.hframes = 4
		sprite.vframes = 2
		sprite.frame_coords = Vector2i(0, 0)
		sprite.scale = Vector2(PITCH_SCALE, PITCH_SCALE)
		sprite.position = _field_point(point.x, ny)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_scene.add_child(sprite)
		_players.append({
			"sprite": sprite,
			"base": sprite.position,
			"phase": float(_players.size()) * 0.37,
			"side": side,
			"weight": weight,
			"keeper": index == 0,
			"busy": false,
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
	row.position = Vector2(12.0, 1014.0)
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
	panel.position = Vector2(8.0, 1046.0)
	panel.size = Vector2(704.0, 144.0)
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

func _update_players(delta: float) -> void:
	var flow := _ball.position - Vector2(360.0, PITCH_Y + 450.0)
	flow.x = clampf(flow.x, -150.0, 150.0)
	flow.y = clampf(flow.y, -190.0, 190.0)
	for entry in _players:
		var sprite: Sprite2D = entry["sprite"]
		var phase: float = float(entry["phase"])
		if bool(entry["busy"]):
			sprite.frame_coords = Vector2i(int(_anim_time * 9.0 + phase * 4.0) % 4, 0)
			continue
		sprite.frame_coords = Vector2i(int(_anim_time * 6.0 + phase * 4.0) % 4, 0)
		var base: Vector2 = entry["base"]
		var target := base
		if bool(entry["keeper"]):
			target = Vector2(clampf(base.x + flow.x * 0.22, 300.0, 420.0), base.y + flow.y * 0.03)
		else:
			var weight: float = float(entry["weight"])
			target = (base + Vector2(flow.x * weight * 0.9, flow.y * weight * 1.15)).clamp(Vector2(70.0, 196.0), Vector2(650.0, 938.0))
		var bob := Vector2(0.0, round(sin(_anim_time * 2.6 + phase * 6.0) * 1.5))
		sprite.position = sprite.position.lerp(target + bob, clampf(delta * 2.4, 0.0, 1.0)).round()

func _clear_busy_players() -> void:
	for entry in _players:
		entry["busy"] = false

func _nearest_player(from_index: int, to_index: int, point: Vector2) -> Dictionary:
	var low := clampi(from_index, 0, _players.size() - 1)
	var high := clampi(to_index, low, _players.size() - 1)
	var best: Dictionary = _players[low]
	var best_sprite: Sprite2D = best["sprite"]
	var best_distance := best_sprite.position.distance_to(point)
	for index in range(low + 1, high + 1):
		var entry: Dictionary = _players[index]
		var sprite: Sprite2D = entry["sprite"]
		var distance := sprite.position.distance_to(point)
		if distance < best_distance:
			best = entry
			best_distance = distance
	return best

func _update_ball(delta: float) -> void:
	if _ball_busy or _players.is_empty():
		return
	_carrier_time -= delta
	if _carrier_time <= 0.0:
		_carrier_time = _visual_rng.randf_range(0.7, 1.3)
		_carrier = _pick_carrier(_carrier)
	var carrier_sprite: Sprite2D = _carrier["sprite"]
	var target := carrier_sprite.position + Vector2(20.0, 26.0)
	_ball.position = _ball.position.lerp(target, clampf(delta * 7.5, 0.0, 1.0)).round()

func _pick_carrier(current: Dictionary) -> Dictionary:
	if _players.is_empty() or current.is_empty():
		return _players[0] if not _players.is_empty() else {}
	var current_sprite: Sprite2D = current["sprite"]
	var current_side := str(current.get("side", "home"))
	var side := current_side
	if _visual_rng.randf() < 0.28:
		side = "away" if current_side == "home" else "home"
	var offset := 0 if side == "home" else 11
	if offset >= _players.size():
		return _players[0]
	var upper := mini(offset + 10, _players.size() - 1)
	if upper <= offset:
		return _players[0]
	var candidates: Array[Dictionary] = []
	for index in range(offset + 1, upper + 1):
		var entry: Dictionary = _players[index]
		var sprite: Sprite2D = entry["sprite"]
		var distance := sprite.position.distance_to(current_sprite.position)
		if side == current_side and (distance < 70.0 or distance > 340.0):
			continue
		candidates.append(entry)
	if candidates.is_empty():
		var fallback_index := clampi(offset + _visual_rng.randi_range(1, 10), offset + 1, upper)
		var fallback_entry: Dictionary = _players[fallback_index]
		return fallback_entry
	return candidates[_visual_rng.randi_range(0, candidates.size() - 1)]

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
	_play_chance_animation(side, outcome)
	var scorer := player_name if player_name != "" else team.name
	var minute_text := "%d'" % minute
	match outcome:
		"goal":
			Sfx.play("goal")
			_set_ticker(minute_text, "GOL!  %s (%s)" % [scorer, team.name], UiKit.GOLD)
			_set_banner("GOL!", "%s  ·  %s" % [scorer, team.name], "%d - %d" % [_live_goals[0], _live_goals[1]])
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

func _play_chance_animation(side: String, outcome: String) -> void:
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	if _players.is_empty():
		return
	_clear_busy_players()
	var attacking_home := side == "home"
	var attack_offset := 0 if attacking_home else mini(11, _players.size() - 1)
	var defense_offset := mini(11, _players.size() - 1) if attacking_home else 0
	var shot_x := clampf(360.0 + float(_visual_rng.randi_range(-70, 70)), 180.0, 540.0)
	var shot_y := 250.0 if attacking_home else 878.0
	var goal_y := 144.0 if attacking_home else 984.0
	var shooter_entry := _nearest_player(attack_offset + 9, attack_offset + 10, Vector2(shot_x, shot_y))
	var support_entry := _nearest_player(attack_offset + 5, attack_offset + 8, Vector2(shot_x, shot_y))
	var chaser_entry := _nearest_player(defense_offset + 1, defense_offset + 4, Vector2(shot_x, shot_y))
	var keeper_entry := _nearest_player(defense_offset, defense_offset, Vector2(shot_x, goal_y))
	var shooter_sprite: Sprite2D = shooter_entry["sprite"]
	var support_sprite: Sprite2D = support_entry["sprite"]
	var chaser_sprite: Sprite2D = chaser_entry["sprite"]
	var keeper_sprite: Sprite2D = keeper_entry["sprite"]
	var support_side := -1.0 if shot_x > 360.0 else 1.0
	var support_target := Vector2(clampf(shot_x + support_side * 86.0, 120.0, 600.0), shot_y + (66.0 if attacking_home else -66.0))
	var chaser_target := Vector2(clampf(shot_x + float(_visual_rng.randi_range(-24, 24)), 120.0, 600.0), shot_y + (-52.0 if attacking_home else 52.0))
	shooter_entry["busy"] = true
	support_entry["busy"] = true
	chaser_entry["busy"] = true
	_ball_busy = true
	_action_tween = create_tween()
	_action_tween.tween_property(shooter_sprite, "position", Vector2(shot_x, shot_y + 30.0), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.parallel().tween_property(_ball, "position", Vector2(shot_x, shot_y), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.parallel().tween_property(support_sprite, "position", support_target, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.parallel().tween_property(chaser_sprite, "position", chaser_target, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	match outcome:
		"goal":
			var net_x := clampf(360.0 + float(_visual_rng.randi_range(-26, 26)), 300.0, 420.0)
			_action_tween.tween_property(_ball, "position", Vector2(net_x, goal_y), 0.14)
			_action_tween.tween_property(shooter_sprite, "position:y", shot_y + 10.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(shooter_sprite, "position:y", shot_y + 30.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_action_tween.tween_property(shooter_sprite, "position:y", shot_y + 10.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(shooter_sprite, "position:y", shot_y + 30.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		"save":
			keeper_entry["busy"] = true
			var dive_x := clampf(shot_x, 305.0, 415.0)
			var keeper_y := keeper_sprite.position.y
			var ball_y := keeper_y + (12.0 if attacking_home else -12.0)
			_action_tween.tween_property(keeper_sprite, "position", Vector2(dive_x, keeper_y), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.parallel().tween_property(_ball, "position", Vector2(dive_x, ball_y), 0.12)
		"block":
			var block_ball := chaser_target + Vector2(0.0, 8.0 if attacking_home else -8.0)
			_action_tween.tween_property(_ball, "position", block_ball, 0.12)
		_:
			var wide_x := clampf(shot_x + float(_visual_rng.randi_range(-120, 120)), 90.0, 630.0)
			var wide_y := 122.0 if attacking_home else 1004.0
			_action_tween.tween_property(_ball, "position", Vector2(wide_x, wide_y), 0.12)

func _on_freeze_end() -> void:
	_freeze_timer = 0.0
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	_clear_busy_players()
	_ball_busy = false
	_banner.visible = false
	if _paused:
		_set_banner("PAUSA", "Partido detenido")

func _on_pause_pressed() -> void:
	if _finished:
		return
	_paused = not _paused
	_pause_button.text = "SEGUIR" if _paused else "PAUSA"
	UiKit.style_button(_pause_button, "gold" if _paused else "green")
	if _freeze_timer <= 0.0:
		if _paused:
			_set_banner("PAUSA", "Partido detenido")
		else:
			_banner.visible = false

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

func _refresh_live_stats() -> void:
	var home_live: Dictionary = _live_stats["home"]
	var away_live: Dictionary = _live_stats["away"]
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

func _finish() -> void:
	if _finished:
		return
	_finished = true
	_paused = false
	_freeze_timer = 0.0
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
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
			var scorer_label := UiKit.label("%s  ·  %s" % [str(entry["player"]), _club_name(int(entry["club_id"]))], 17, UiKit.TEXT)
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
