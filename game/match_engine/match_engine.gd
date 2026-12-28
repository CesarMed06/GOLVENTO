class_name MatchEngine
extends RefCounted

const SIDE_NAMES := ["home", "away"]
const HOME_BONUS := 2.2
const MAX_CHANCE_XG := 0.85
const FATIGUE_PER_MINUTE := 0.0024
const BLOCK_CHANCE := 0.20
const INTERCEPTION_SHARE := 0.11

const PASS_BASE := 0.88
const PASS_ZONE_PRESSURE := [0.020, 0.040, 0.070]
const PASS_ADVANCE := [0.10, 0.10]
const KEY_PASS_SHARE := 0.035
const KEY_PASS_BASE := 0.56
const THROUGH_BASE := 0.55
const LONG_BALL_BASE := 0.48
const DRIBBLE_IN_BOX_SHOT := 0.045
const SHOT_BASE := 0.017
const CROSS_SHARE := 0.05
const CROSS_CHANCE := 0.20
const CROSS_CORNER := 0.30
const CORNER_HEADER := 0.28
const SAVE_CORNER := 0.30
const BLOCK_CORNER := 0.36
const OFF_SIDE_THROUGH := 0.30
const OFF_SIDE_LONG := 0.20
const FOUL_ON_PASS := 0.024
const FOUL_ZONE := [0.45, 1.0, 1.35]
const YELLOW_CHANCE := 0.17
const RED_CHANCE := 0.004

const W_FIN := 0
const W_PAS := 1
const W_DRI := 2
const W_TAC := 3
const W_MAR := 4
const W_PAC := 5
const W_GK := 6
const W_STA := 7

const SCENARIO_XG := {
	"open": 0.135,
	"header": 0.100,
	"cross_header": 0.095,
	"corner_header": 0.090,
	"long": 0.036,
	"free_kick": 0.052,
}

var _clubs: Array = []
var _lineups: Array = []
var _pick_weights: Array = []
var _profiles: Array = []
var _stats: Array = []
var _events: Array = []
var _chances: Array = []
var _timeline: Array = []
var _booked: Dictionary = {}
var _possession: Array = [0.0, 0.0]
var _minute: float = 0.0
var _limit: float = 45.0
var _rng: RandomNumberGenerator

var _side: int = 0
var _opp: int = 1
var _zone: int = 1
var _carrier: PlayerData
var _last_passer: PlayerData
var _next_side: int = 0
var _next_zone: int = 1

func _init(home: ClubData, away: ClubData, rng: RandomNumberGenerator) -> void:
	_clubs = [home, away]
	_lineups = [home.starting_eleven(), away.starting_eleven()]
	_rng = rng
	_stats = [_empty_stats(home.id), _empty_stats(away.id)]
	_pick_weights = [_build_weights(_lineups[0]), _build_weights(_lineups[1])]
	_profiles = [_team_profile(_lineups[0]), _team_profile(_lineups[1])]

func play() -> MatchResult:
	_minute = 0.0
	_limit = 45.0
	_emit("kickoff", -1, null, 0)
	var side := 0 if _rng.randf() < 0.52 else 1
	var zone := 1
	var halftime := false
	while _minute < 90.0:
		if not halftime and _minute >= 45.0:
			halftime = true
			_limit = 90.0
			_emit("halftime", -1, null, 45)
		var next := _play_possession(side, zone)
		side = next.x
		zone = next.y
	if not halftime:
		_emit("halftime", -1, null, 45)
	_emit("fulltime", -1, null, 90)
	return _build_result()

func _play_possession(start_side: int, start_zone: int) -> Vector2i:
	_side = start_side
	_opp = 1 - start_side
	_zone = start_zone
	_last_passer = null
	_carrier = _pick_carrier()
	_next_side = _opp
	_next_zone = 1
	var steps := 0
	while _minute < _limit and steps < 24:
		steps += 1
		var ended := false
		if _carrier.position == "GK":
			ended = _action_pass(0.0)
		else:
			var roll := _rng.randf()
			if _zone == 0:
				if roll < 0.93:
					ended = _action_pass(0.0)
				elif roll < 0.97:
					ended = _action_long_ball()
				else:
					ended = _action_dribble()
			elif _zone == 1:
				if roll < 0.76:
					ended = _action_pass(0.4)
				elif roll < 0.81:
					ended = _action_dribble()
				elif roll < 0.85:
					ended = _action_through_ball()
				elif roll < 0.992:
					ended = _action_pass(0.0)
				else:
					ended = _action_long_shot()
			else:
				var shot_line := clampf(SHOT_BASE + (_team_eff(_side, "finish") - 62.0) * 0.0012, 0.018, 0.07)
				if roll < shot_line:
					ended = _action_shot()
				elif roll < shot_line + 0.54:
					ended = _action_pass(0.6)
				elif roll < shot_line + 0.59:
					ended = _action_dribble()
				elif roll < shot_line + 0.59 + CROSS_SHARE:
					ended = _action_cross()
				else:
					ended = _action_pass(0.6)
		if ended:
			return Vector2i(_next_side, _next_zone)
	_next_side = _opp
	_next_zone = 2 - _zone
	return Vector2i(_next_side, _next_zone)

func _action_pass(progress: float) -> bool:
	var lineup: Array = _lineups[_side]
	if _zone == 2 and _carrier.position != "GK" and _rng.randf() < KEY_PASS_SHARE:
		return _action_key_pass()
	var passer := _carrier
	if _rng.randf() < float(FOUL_ZONE[_zone]) * FOUL_ON_PASS:
		return _pass_foul(passer)
	var receiver := _pick_receiver()
	var tries := 0
	while receiver == passer and tries < 4:
		receiver = _pick_receiver()
		tries += 1
	if receiver == passer:
		receiver = lineup[9] if passer != lineup[9] else lineup[10]
	_advance(0.065, 0.11)
	var passing := _eff_player(passer, W_PAS, _side)
	var p := PASS_BASE + (passing - 63.0) * 0.0022 - float(PASS_ZONE_PRESSURE[_zone]) - (_team_eff(_opp, "press") - 63.0) * 0.0014
	p = clampf(p, 0.50, 0.96)
	_stats[_side]["passes"] += 1
	if _rng.randf() < p:
		_stats[_side]["passes_completed"] += 1
		_last_passer = passer
		_carrier = receiver
		if _zone < 2:
			var advance_chance := float(PASS_ADVANCE[_zone]) + progress * 0.10 + (passing - 63.0) * 0.004
			if _rng.randf() < advance_chance:
				_zone += 1
		return false
	if _rng.randf() < INTERCEPTION_SHARE:
		_stats[_opp]["interceptions"] += 1
	_turnover_after_loss()
	return true

func _pass_foul(passer: PlayerData) -> bool:
	_stats[_side]["passes"] += 1
	_stats[_opp]["fouls"] += 1
	var offender := _pick_defender_for_zone(_opp)
	_emit("foul", _opp, offender, _stamp())
	_advance(0.065, 0.10)
	_handle_card(_opp, offender)
	_carrier = passer
	return false

func _action_key_pass() -> bool:
	var passer := _carrier
	var receiver := _pick_range(_side, 9, 10, W_FIN)
	_advance(0.065, 0.10)
	var passing := _eff_player(passer, W_PAS, _side)
	var p := KEY_PASS_BASE + (passing - 63.0) * 0.0030 - (_team_eff(_opp, "defend") - 63.0) * 0.0040 - (_team_eff(_opp, "mark") - 63.0) * 0.0025
	p = clampf(p, 0.28, 0.82)
	_stats[_side]["passes"] += 1
	if _rng.randf() < p:
		_stats[_side]["passes_completed"] += 1
		_last_passer = passer
		_carrier = receiver
		_take_shot(receiver, passer, "open", 0.02)
		return true
	if _rng.randf() < INTERCEPTION_SHARE * 2.0:
		_stats[_opp]["interceptions"] += 1
	_turnover_after_loss()
	return true

func _action_through_ball() -> bool:
	var passer := _carrier
	var receiver := _pick_range(_side, 9, 10, W_PAC)
	_advance(0.065, 0.10)
	var passing := _eff_player(passer, W_PAS, _side)
	var p := THROUGH_BASE + (passing - 63.0) * 0.0030 - (_team_eff(_opp, "defend") - 63.0) * 0.0035
	p = clampf(p, 0.25, 0.80)
	_stats[_side]["passes"] += 1
	if _rng.randf() < p:
		if _rng.randf() < OFF_SIDE_THROUGH:
			_offside(receiver)
			return true
		_stats[_side]["passes_completed"] += 1
		_last_passer = passer
		_carrier = receiver
		_zone = 2
		return false
	if _rng.randf() < INTERCEPTION_SHARE * 2.0:
		_stats[_opp]["interceptions"] += 1
	_next_side = _opp
	_next_zone = 1
	return true

func _action_long_ball() -> bool:
	var passer := _carrier
	var receiver := _pick_range(_side, 9, 10, W_FIN)
	_advance(0.08, 0.12)
	var passing := _eff_player(passer, W_PAS, _side)
	var p := LONG_BALL_BASE + (passing - 63.0) * 0.0020 - (_team_eff(_opp, "defend") - 63.0) * 0.0035
	p = clampf(p, 0.24, 0.75)
	_stats[_side]["passes"] += 1
	if _rng.randf() < p:
		if _rng.randf() < OFF_SIDE_LONG:
			_offside(receiver)
			return true
		_stats[_side]["passes_completed"] += 1
		_last_passer = passer
		_carrier = receiver
		_zone = 2
		return false
	if _rng.randf() < INTERCEPTION_SHARE * 2.0:
		_stats[_opp]["interceptions"] += 1
	_next_side = _opp
	_next_zone = 0
	return true

func _action_dribble() -> bool:
	var lineup: Array = _lineups[_side]
	var dribbler := _carrier
	var start := 1
	var end := 4
	if _zone == 0:
		start = 9
		end = 10
	elif _zone == 1:
		start = 5
		end = 8
	var defender := _pick_range(_opp, start, end, W_TAC)
	_advance(0.09, 0.14)
	var attack_duel := _eff_player(dribbler, W_DRI, _side) * 0.62 + _eff_player(dribbler, W_PAC, _side) * 0.38
	var defend_eff := _eff_player(defender, W_TAC, _opp)
	var defend_duel := defend_eff * 0.55 + _eff_player(defender, W_MAR, _opp) * 0.45
	var win_p := clampf(0.46 + (attack_duel - defend_duel) * 0.0080, 0.12, 0.86)
	var foul_p := clampf(0.10 + (63.0 - defend_eff) * 0.0018, 0.04, 0.20)
	if _zone == 2:
		foul_p += 0.025
	if _booked.has(defender.id):
		foul_p *= 0.35
	_stats[_side]["dribbles"] += 1
	_stats[_side]["duels"] += 1
	_stats[_opp]["tackles"] += 1
	_stats[_opp]["duels"] += 1
	var roll := _rng.randf()
	if roll < win_p:
		_stats[_side]["dribbles_won"] += 1
		_stats[_side]["duels_won"] += 1
		_carrier = dribbler
		if _zone == 2:
			if _rng.randf() < DRIBBLE_IN_BOX_SHOT:
				_take_shot(dribbler, _last_passer, "open", 0.075)
				return true
			return false
		_zone += 1
		return false
	if roll < win_p + foul_p:
		_stats[_opp]["fouls"] += 1
		_emit("foul", _opp, defender, _stamp())
		_handle_card(_opp, defender)
		if _zone == 2:
			if _rng.randf() < 0.30:
				var taker := _best_kicker(lineup)
				_take_shot(taker, null, "free_kick", 0.0)
				return true
			_carrier = _pick_range(_side, 5, 8, W_PAS)
			_last_passer = null
			return false
		_carrier = _pick_range(_side, 5, 8, W_PAS)
		_last_passer = null
		_zone = mini(_zone + 1, 2)
		return false
	_stats[_opp]["tackles_won"] += 1
	_stats[_opp]["duels_won"] += 1
	_turnover_after_loss()
	return true

func _action_long_shot() -> bool:
	var shooter := _pick_range(_side, 5, 10, W_FIN)
	_take_shot(shooter, _last_passer, "long", 0.0)
	return true

func _action_shot() -> bool:
	var shooter := _pick_shooter()
	_take_shot(shooter, _last_passer, "open", 0.0)
	return true

func _action_cross() -> bool:
	var crosser := _carrier
	var receiver := _pick_range(_side, 9, 10, W_FIN)
	_advance(0.075, 0.115)
	var quality := _eff_player(crosser, W_PAS, _side)
	var aerial := (_team_eff(_side, "finish") - _team_eff(_opp, "defend")) * 0.004
	var p_chance := clampf(CROSS_CHANCE + (quality - 63.0) * 0.003 + aerial, 0.22, 0.60)
	_stats[_side]["passes"] += 1
	var roll := _rng.randf()
	if roll < p_chance:
		_stats[_side]["passes_completed"] += 1
		_last_passer = crosser
		_carrier = receiver
		_take_shot(receiver, crosser, "cross_header", 0.0)
		return true
	if roll < p_chance + CROSS_CORNER:
		_resolve_corner(_side)
		return true
	_stats[_opp]["clearances"] += 1
	var clearer := _pick_range(_opp, 1, 4, W_MAR)
	_emit("clearance", _opp, clearer, _stamp())
	_next_side = _opp
	_next_zone = 1
	return true

func _resolve_corner(side: int) -> void:
	_stats[side]["corners"] += 1
	var taker := _pick_range(side, 5, 8, W_PAS)
	_emit("corner", side, taker, _stamp())
	_advance(0.18, 0.24)
	_side = side
	_opp = 1 - side
	_zone = 2
	var p_header := clampf(CORNER_HEADER + (_team_eff(side, "finish") - _team_eff(_opp, "defend")) * 0.004, 0.20, 0.48)
	if _rng.randf() < p_header:
		var header := _pick_range(side, 1, 10, W_FIN)
		_last_passer = taker
		_carrier = header
		_take_shot(header, taker, "corner_header", 0.0)
		return
	_stats[_opp]["clearances"] += 1
	var clearer := _pick_range(_opp, 1, 4, W_MAR)
	_emit("clearance", _opp, clearer, _stamp())
	_next_side = _opp
	_next_zone = 1

func _take_shot(shooter: PlayerData, assister: PlayerData, scenario: String, bonus: float) -> void:
	var side := _side
	var opp := _opp
	var keeper: PlayerData = _lineups[opp][0]
	var defender := _pick_range(opp, 1, 4, W_MAR)
	_advance(0.10, 0.15)
	if assister == shooter:
		assister = null
	var fin := _eff_player(shooter, W_FIN, side)
	var pass_delta := 0.0
	if assister != null:
		pass_delta = _eff_player(assister, W_PAS, side) - 63.0
	var mark_delta := _eff_player(defender, W_MAR, opp) - 63.0
	var gk_delta := _eff_player(keeper, W_GK, opp) - 63.0
	var base_xg := float(SCENARIO_XG.get(scenario, 0.08)) + bonus
	var raw_xg := base_xg + (fin - 63.0) * 0.0024 + pass_delta * 0.0012 - mark_delta * 0.0011 - gk_delta * 0.0018
	var xg := snappedf(clampf(raw_xg, 0.01, MAX_CHANCE_XG), 0.01)
	var on_target := clampf(maxf(xg + 0.06, 0.28 + 0.40 * xg) + (fin - 63.0) * 0.0022, 0.14, 0.93)
	var roll := _rng.randf()
	var outcome := "miss"
	if roll < xg:
		outcome = "goal"
	elif roll < on_target:
		outcome = "save"
	elif roll < on_target + BLOCK_CHANCE:
		outcome = "block"
	var minute := _stamp()
	var shooter_stats: Dictionary = _stats[side]
	shooter_stats["shots"] += 1
	shooter_stats["xg"] = float(shooter_stats["xg"]) + xg
	if outcome == "goal" or outcome == "save":
		shooter_stats["on_target"] += 1
	var extra := {"outcome": outcome, "xg": xg}
	if assister != null:
		extra["assist"] = assister.name
		extra["assist_id"] = assister.id
	_emit("shot", side, shooter, minute, extra)
	_chances.append({
		"minute": minute,
		"side": SIDE_NAMES[side],
		"club_id": int(_clubs[side].id),
		"player": shooter.name,
		"player_id": shooter.id,
		"assister": assister.name if assister != null else "",
		"assister_id": assister.id if assister != null else -1,
		"defender": defender.name,
		"defender_id": defender.id,
		"keeper": keeper.name,
		"keeper_id": keeper.id,
		"xg": xg,
		"outcome": outcome,
		"scenario": scenario,
	})
	if outcome == "goal":
		shooter_stats["goals"] += 1
		_events.append({
			"minute": minute,
			"type": "goal",
			"club_id": int(_clubs[side].id),
			"player": shooter.name,
			"player_id": shooter.id,
			"assist": assister.name if assister != null else "",
			"assist_id": assister.id if assister != null else -1,
		})
		_next_side = opp
		_next_zone = 1
		return
	if outcome == "save":
		_stats[opp]["saves"] += 1
		if _rng.randf() < SAVE_CORNER:
			_resolve_corner(side)
		else:
			_next_side = opp
			_next_zone = 0
		return
	if outcome == "block":
		_stats[opp]["blocks"] += 1
		if _rng.randf() < BLOCK_CORNER:
			_resolve_corner(side)
		else:
			_next_side = opp
			_next_zone = 1
		return
	shooter_stats["off_target"] += 1
	_next_side = opp
	_next_zone = 0

func _handle_card(off_side: int, offender: PlayerData) -> void:
	var roll := _rng.randf()
	var st: Dictionary = _stats[off_side]
	if roll < RED_CHANCE:
		st["red"] += 1
		_emit("red", off_side, offender, _stamp())
		return
	if roll < RED_CHANCE + YELLOW_CHANCE:
		if _booked.has(offender.id):
			_booked.erase(offender.id)
			st["red"] += 1
			_emit("red", off_side, offender, _stamp())
		else:
			_booked[offender.id] = true
			st["yellow"] += 1
			_emit("yellow", off_side, offender, _stamp())

func _turnover_after_loss() -> void:
	_next_side = _opp
	if _zone == 0:
		_next_zone = 2 if _rng.randf() < 0.12 else 1
	elif _zone == 1:
		_next_zone = 1 if _rng.randf() < 0.60 else 0
	else:
		_next_zone = 0 if _rng.randf() < 0.88 else 1

func _offside(receiver: PlayerData) -> void:
	_stats[_side]["offsides"] += 1
	_emit("offside", _side, receiver, _stamp())
	_advance(0.05, 0.08)
	_next_side = _opp
	_next_zone = 0

func _advance(min_time: float, max_time: float) -> void:
	var step := _rng.randf_range(min_time, max_time)
	var remaining := maxf(_limit - _minute, 0.0)
	var used := minf(step, remaining)
	_minute += used
	_possession[_side] += used

func _stamp() -> int:
	return clampi(int(ceil(_minute)), 1, 90)

func _emit(type: String, side: int, player: PlayerData, minute: int, extra: Dictionary = {}) -> void:
	var entry := {"minute": minute, "type": type}
	if side >= 0:
		entry["side"] = SIDE_NAMES[side]
		entry["club_id"] = int(_clubs[side].id)
	if player != null:
		entry["player"] = player.name
		entry["player_id"] = player.id
	if not extra.is_empty():
		for key in extra:
			entry[key] = extra[key]
	_timeline.append(entry)

func _build_weights(lineup: Array) -> Array:
	var tables: Array = []
	for kind in range(8):
		var cumulative := PackedFloat32Array()
		cumulative.resize(12)
		cumulative[0] = 0.0
		for index in range(11):
			cumulative[index + 1] = cumulative[index] + _weight(lineup[index], kind)
		tables.append(cumulative)
	return tables

func _team_profile(lineup: Array) -> Dictionary:
	var profile := {}
	var finish := 0.0
	var pass_sum := 0.0
	var press := 0.0
	var defend := 0.0
	var tackle := 0.0
	var mark := 0.0
	var stamina := 0.0
	for index in range(1, 5):
		var player: PlayerData = lineup[index]
		pass_sum += player.passing
		defend += player.defensive_value()
		tackle += player.tackling
		mark += player.marking
		press += (player.marking + player.tackling) * 0.5
	for index in range(5, 9):
		var player: PlayerData = lineup[index]
		pass_sum += player.passing
		press += (player.marking + player.tackling) * 0.5
		tackle += player.tackling
		mark += player.marking
	for index in range(9, 11):
		var player: PlayerData = lineup[index]
		finish += player.finishing
		press += (player.marking + player.tackling) * 0.5
	for player in lineup:
		var entry: PlayerData = player
		stamina += entry.stamina
	profile["finish"] = finish / 2.0
	profile["pass"] = pass_sum / 8.0
	profile["press"] = press / 10.0
	profile["defend"] = defend / 4.0
	profile["tackle"] = tackle / 8.0
	profile["mark"] = mark / 8.0
	profile["gk"] = lineup[0].goalkeeping
	profile["stamina"] = stamina / 11.0
	return profile

func _team_eff(side: int, key: String) -> float:
	var profile: Dictionary = _profiles[side]
	var stamina_avg := float(profile["stamina"])
	var decay := 1.0 - _minute * (1.0 - stamina_avg / 100.0) * FATIGUE_PER_MINUTE
	var bonus := HOME_BONUS if side == 0 else 0.0
	return float(profile[key]) * decay + bonus

func _weight(player: PlayerData, kind: int) -> float:
	match kind:
		W_FIN:
			return float(player.finishing)
		W_PAS:
			return float(player.passing)
		W_DRI:
			return float(player.dribbling)
		W_TAC:
			return float(player.tackling)
		W_MAR:
			return float(player.marking)
		W_PAC:
			return float(player.pace)
		W_GK:
			return float(player.goalkeeping)
		W_STA:
			return float(player.stamina)
	return 50.0

func _eff_player(player: PlayerData, kind: int, side: int) -> float:
	var decay := 1.0 - _minute * (1.0 - float(player.stamina) / 100.0) * FATIGUE_PER_MINUTE
	var bonus := HOME_BONUS if side == 0 else 0.0
	return _weight(player, kind) * decay + bonus

func _pick_range(side: int, start: int, end: int, kind: int) -> PlayerData:
	var cumulative: PackedFloat32Array = _pick_weights[side][kind]
	var low := cumulative[start]
	var roll := low + _rng.randf() * (cumulative[end + 1] - low)
	for index in range(start + 1, end + 2):
		if roll <= cumulative[index]:
			return _lineups[side][index - 1]
	return _lineups[side][end]

func _pick_carrier() -> PlayerData:
	var roll := _rng.randf()
	if _zone == 0:
		if roll < 0.10:
			return _lineups[_side][0]
		if roll < 0.50:
			return _pick_range(_side, 1, 4, W_PAS)
		if roll < 0.93:
			return _pick_range(_side, 5, 8, W_PAS)
		return _pick_range(_side, 9, 10, W_FIN)
	if _zone == 1:
		if roll < 0.15:
			return _pick_range(_side, 1, 4, W_PAS)
		if roll < 0.74:
			return _pick_range(_side, 5, 8, W_PAS)
		return _pick_range(_side, 9, 10, W_FIN)
	if roll < 0.08:
		return _pick_range(_side, 1, 4, W_PAS)
	if roll < 0.52:
		return _pick_range(_side, 5, 8, W_PAS)
	return _pick_range(_side, 9, 10, W_FIN)

func _pick_receiver() -> PlayerData:
	var roll := _rng.randf()
	if _zone == 0:
		if roll < 0.50:
			return _pick_range(_side, 1, 4, W_PAS)
		if roll < 0.92:
			return _pick_range(_side, 5, 8, W_PAS)
		return _pick_range(_side, 9, 10, W_FIN)
	if _zone == 1:
		if roll < 0.15:
			return _pick_range(_side, 1, 4, W_PAS)
		if roll < 0.65:
			return _pick_range(_side, 5, 8, W_PAS)
		return _pick_range(_side, 9, 10, W_FIN)
	if roll < 0.08:
		return _pick_range(_side, 1, 4, W_PAS)
	if roll < 0.42:
		return _pick_range(_side, 5, 8, W_PAS)
	return _pick_range(_side, 9, 10, W_FIN)

func _pick_shooter() -> PlayerData:
	var cumulative: PackedFloat32Array = _pick_weights[_side][W_FIN]
	var total := 0.0
	for index in range(5, 11):
		total += (cumulative[index + 1] - cumulative[index]) * (1.4 if index >= 9 else 1.0)
	var roll := _rng.randf() * total
	var running := 0.0
	for index in range(5, 11):
		running += (cumulative[index + 1] - cumulative[index]) * (1.4 if index >= 9 else 1.0)
		if roll <= running:
			return _lineups[_side][index]
	return _lineups[_side][10]

func _best_kicker(lineup: Array) -> PlayerData:
	var best: PlayerData = lineup[5]
	var best_score := -1.0
	for index in range(5, 11):
		var player: PlayerData = lineup[index]
		var score := player.finishing * 0.55 + player.passing * 0.45
		if score > best_score:
			best_score = score
			best = player
	return best

func _pick_defender_for_zone(side: int) -> PlayerData:
	var start := 1
	var end := 4
	if _zone == 0:
		start = 9
		end = 10
	elif _zone == 1:
		start = 5
		end = 8
	var candidates: Array = []
	for index in range(start, end + 1):
		var player: PlayerData = _lineups[side][index]
		if not _booked.has(player.id):
			candidates.append(player)
	if candidates.is_empty():
		return _lineups[side][_rng.randi_range(start, end)]
	return candidates[_rng.randi_range(0, candidates.size() - 1)]

func _empty_stats(club_id: int) -> Dictionary:
	return {
		"club_id": club_id,
		"possession": 50,
		"shots": 0,
		"on_target": 0,
		"goals": 0,
		"xg": 0.0,
		"off_target": 0,
		"passes": 0,
		"passes_completed": 0,
		"dribbles": 0,
		"dribbles_won": 0,
		"tackles": 0,
		"tackles_won": 0,
		"interceptions": 0,
		"clearances": 0,
		"blocks": 0,
		"saves": 0,
		"duels": 0,
		"duels_won": 0,
		"fouls": 0,
		"yellow": 0,
		"red": 0,
		"corners": 0,
		"offsides": 0,
	}

func _build_result() -> MatchResult:
	var result := MatchResult.new()
	var home_stats: Dictionary = _stats[0]
	var away_stats: Dictionary = _stats[1]
	result.home_goals = int(home_stats["goals"])
	result.away_goals = int(away_stats["goals"])
	result.events = _events
	result.chances = _chances
	result.timeline = _timeline
	var total_time := float(_possession[0]) + float(_possession[1])
	var home_share := 0.5
	if total_time > 0.0:
		home_share = float(_possession[0]) / total_time
	var home_possession := clampi(int(round(home_share * 100.0)), 32, 68)
	home_stats["possession"] = home_possession
	away_stats["possession"] = 100 - home_possession
	home_stats["xg"] = snappedf(float(home_stats["xg"]), 0.01)
	away_stats["xg"] = snappedf(float(away_stats["xg"]), 0.01)
	result.stats = {"home": home_stats, "away": away_stats}
	return result
