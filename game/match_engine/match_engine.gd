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
const INJURY_PER_MINUTE := 0.0034
const AUTO_SUB_MINUTES := [62.0, 73.0]
const MAX_SUBS := 5
const MAX_POSSESSION_STEPS := 24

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
var _tactics: Array = []
var _lineups: Array = []
var _benches: Array = []
var _fits: Array = []
var _fit_by_id: Array = []
var _slot_lines: Array = []
var _counts: Array = []
var _mods: Array = []
var _profiles: Array = []
var _pick_weights: Array = []
var _stats: Array = []
var _events: Array = []
var _chances: Array = []
var _timeline: Array = []
var _booked: Dictionary = {}
var _possession: Array = [0.0, 0.0]
var _minute: float = 0.0
var _limit: float = 45.0
var _rng: RandomNumberGenerator
var _managed_side := -1
var _result: MatchResult

var _started := false
var _halftime_done := false
var _fulltime_done := false
var _in_possession := false
var _steps := 0
var _poss_side := 0
var _poss_zone := 1
var _pending_injury_time := 0.0
var _subs_used := [0, 0]
var _auto_sub_windows: Array = [[false, false], [false, false]]

var _side: int = 0
var _opp: int = 1
var _zone: int = 1
var _carrier: PlayerData
var _last_passer: PlayerData
var _next_side: int = 0
var _next_zone: int = 1

func _init(home: ClubData, away: ClubData, rng: RandomNumberGenerator, home_tactics: TeamTactics = null, away_tactics: TeamTactics = null, managed_side: int = -1) -> void:
	_clubs = [home, away]
	_rng = rng
	_managed_side = managed_side
	_stats = [_empty_stats(home.id), _empty_stats(away.id)]
	_result = MatchResult.new()
	for side in range(2):
		var tactics := TeamTactics.new()
		if side == 0 and home_tactics != null:
			tactics = home_tactics
		elif side == 1 and away_tactics != null:
			tactics = away_tactics
		_tactics.append(tactics)
		var selection := TeamLineup.select(_clubs[side], tactics)
		_lineups.append(selection["lineup"])
		_benches.append((selection["bench"] as Array).duplicate())
		_fits.append(selection["fits"])
		_slot_lines.append((tactics.formation_data()["lines"] as Array).duplicate())
		_counts.append(tactics.counts())
		_pick_weights.append([])
		_profiles.append({})
		_mods.append({})
		_fit_by_id.append({})
		_rebuild_side(side)
	_result.events = _events
	_result.chances = _chances
	_result.timeline = _timeline
	_result.stats = {"home": _stats[0], "away": _stats[1]}

func get_result() -> MatchResult:
	return _result

func lineup(side: int) -> Array:
	return _lineups[side]

func bench(side: int) -> Array:
	return _benches[side]

func formation(side: int) -> String:
	return _tactics[side].formation

func subs_used(side: int) -> int:
	return int(_subs_used[side])

func subs_left(side: int) -> int:
	return maxi(0, MAX_SUBS - int(_subs_used[side]))

func begin() -> void:
	if _started:
		return
	_started = true
	_minute = 0.0
	_limit = 45.0
	_possession = [0.0, 0.0]
	_emit("kickoff", -1, null, 0)
	_poss_side = 0 if _rng.randf() < 0.52 else 1
	_poss_zone = 1
	_sync_result()

func play() -> MatchResult:
	begin()
	return run_to(90.0)

func run_to(stop_minute: float = 90.0) -> MatchResult:
	begin()
	var target := clampf(stop_minute, 0.0, 90.0)
	while _minute < target and _minute < 90.0:
		if not _halftime_done and _minute >= 45.0:
			_halftime_done = true
			_limit = 90.0
			_emit("halftime", -1, null, 45)
		_auto_subs()
		if not _in_possession:
			_side = _poss_side
			_opp = 1 - _side
			_zone = _poss_zone
			_last_passer = null
			_carrier = _pick_carrier()
			_next_side = _opp
			_next_zone = 1
			_steps = 0
			_in_possession = true
		var ended := false
		while _minute < _limit and _minute < target and _steps < MAX_POSSESSION_STEPS:
			_steps += 1
			ended = _take_action()
			if ended:
				break
		if ended:
			_in_possession = false
			_poss_side = _next_side
			_poss_zone = _next_zone
		elif _minute >= _limit or _steps >= MAX_POSSESSION_STEPS:
			_in_possession = false
			_poss_side = _opp
			_poss_zone = 2 - _zone
	_sync_result()
	if target >= 90.0 and _minute >= 90.0 and not _fulltime_done:
		if not _halftime_done:
			_halftime_done = true
			_emit("halftime", -1, null, 45)
		_fulltime_done = true
		_emit("fulltime", -1, null, 90)
		_finalize_result()
	return _result

func substitute(side: int, out_id: int, in_id: int) -> bool:
	if not _started or _fulltime_done or side < 0 or side > 1:
		return false
	if int(_subs_used[side]) >= MAX_SUBS:
		return false
	var index := -1
	for slot in range(11):
		var player: PlayerData = _lineups[side][slot]
		if player.id == out_id:
			index = slot
			break
	if index < 0:
		return false
	var incoming: PlayerData = null
	for bench_player in _benches[side]:
		var candidate: PlayerData = bench_player
		if candidate.id == in_id:
			incoming = candidate
			break
	if incoming == null or incoming.id == out_id:
		return false
	_apply_sub(side, index, incoming)
	_sync_result()
	return true

func _take_action() -> bool:
	var ended := false
	if _carrier.position == "GK":
		ended = _action_pass(0.0)
	else:
		var roll := _rng.randf()
		var mods: Dictionary = _mods[_side]
		if _zone == 0:
			var long_window := float(mods["long_window"])
			var pass_limit := 0.97 - long_window
			if roll < pass_limit:
				ended = _action_pass(0.0)
			elif roll < pass_limit + long_window:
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
			var shot_line := clampf(SHOT_BASE + (_team_eff(_side, "finish") - 62.0) * 0.0012, 0.018, 0.07) * float(mods["shot_rate"])
			var cross_window := CROSS_SHARE * float(mods["cross_share"])
			if roll < shot_line:
				ended = _action_shot()
			elif roll < shot_line + 0.54:
				ended = _action_pass(0.6)
			elif roll < shot_line + 0.59:
				ended = _action_dribble()
			elif roll < shot_line + 0.59 + cross_window:
				ended = _action_cross()
			else:
				ended = _action_pass(0.6)
	_process_injuries()
	return ended

func _ranges(side: int) -> Dictionary:
	var counts: Dictionary = _counts[side]
	var df_end := int(counts["df"])
	var mf_end := df_end + int(counts["mf"])
	return {"df_end": df_end, "mf_start": df_end + 1, "mf_end": mf_end, "fw_start": mf_end + 1}

func _action_pass(progress: float) -> bool:
	var lineup: Array = _lineups[_side]
	var mods: Dictionary = _mods[_side]
	if _zone == 2 and _carrier.position != "GK" and _rng.randf() < KEY_PASS_SHARE * float(mods["key_share"]):
		return _action_key_pass()
	var passer := _carrier
	if _rng.randf() < float(FOUL_ZONE[_zone]) * FOUL_ON_PASS * float((_mods[_opp] as Dictionary)["foul_mod"]):
		return _pass_foul(passer)
	var receiver := _pick_receiver()
	var tries := 0
	while receiver == passer and tries < 4:
		receiver = _pick_receiver()
		tries += 1
	if receiver == passer:
		var bounds := _ranges(_side)
		receiver = lineup[int(bounds["mf_end"])]
		if receiver == passer:
			receiver = lineup[int(bounds["mf_start"])]
	_advance(0.065, 0.11)
	var passing := _eff_player(passer, W_PAS, _side)
	var p := PASS_BASE + (passing - 63.0) * 0.0022 - float(PASS_ZONE_PRESSURE[_zone]) - (_team_eff(_opp, "press") - 63.0) * 0.0014 + float(mods["pass_mod"])
	p = clampf(p, 0.50, 0.96)
	_stats[_side]["passes"] += 1
	if _rng.randf() < p:
		_stats[_side]["passes_completed"] += 1
		_last_passer = passer
		_carrier = receiver
		if _zone < 2:
			var advance_chance := float(PASS_ADVANCE[_zone]) + progress * 0.10 + (passing - 63.0) * 0.004 + float(mods["advance"])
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
	var bounds := _ranges(_side)
	var receiver := _pick_range(_side, int(bounds["fw_start"]), 10, W_FIN)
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
	var bounds := _ranges(_side)
	var receiver := _pick_range(_side, int(bounds["fw_start"]), 10, W_PAC)
	_advance(0.065, 0.10)
	var passing := _eff_player(passer, W_PAS, _side)
	var p := THROUGH_BASE + (passing - 63.0) * 0.0030 - (_team_eff(_opp, "defend") - 63.0) * 0.0035
	p = clampf(p, 0.25, 0.80)
	_stats[_side]["passes"] += 1
	if _rng.randf() < p:
		if _rng.randf() < OFF_SIDE_THROUGH + float((_mods[_side] as Dictionary)["offside_mod"]):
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
	var bounds := _ranges(_side)
	var receiver := _pick_range(_side, int(bounds["fw_start"]), 10, W_FIN)
	_advance(0.08, 0.12)
	var passing := _eff_player(passer, W_PAS, _side)
	var p := LONG_BALL_BASE + (passing - 63.0) * 0.0020 - (_team_eff(_opp, "defend") - 63.0) * 0.0035
	p = clampf(p, 0.24, 0.75)
	_stats[_side]["passes"] += 1
	if _rng.randf() < p:
		if _rng.randf() < OFF_SIDE_LONG + float((_mods[_side] as Dictionary)["offside_mod"]):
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
	var bounds := _ranges(_side)
	var opp_bounds := _ranges(_opp)
	var dribbler := _carrier
	var start := 1
	var end := int(opp_bounds["df_end"])
	if _zone == 0:
		start = int(opp_bounds["fw_start"])
		end = 10
	elif _zone == 1:
		start = int(opp_bounds["mf_start"])
		end = int(opp_bounds["mf_end"])
	var defender := _pick_range(_opp, start, end, W_TAC)
	_advance(0.09, 0.14)
	var attack_duel := _eff_player(dribbler, W_DRI, _side) * 0.62 + _eff_player(dribbler, W_PAC, _side) * 0.38
	var defend_eff := _eff_player(defender, W_TAC, _opp)
	var defend_duel := defend_eff * 0.55 + _eff_player(defender, W_MAR, _opp) * 0.45
	var win_p := clampf(0.46 + (attack_duel - defend_duel) * 0.0080, 0.12, 0.86)
	var foul_p := clampf(0.10 + (63.0 - defend_eff) * 0.0018, 0.04, 0.20)
	if _zone == 2:
		foul_p += 0.025
	foul_p *= float((_mods[_opp] as Dictionary)["foul_mod"])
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
				var taker := _best_kicker(_lineups[_side] as Array)
				_take_shot(taker, null, "free_kick", 0.0)
				return true
			_carrier = _pick_range(_side, int(bounds["mf_start"]), int(bounds["mf_end"]), W_PAS)
			_last_passer = null
			return false
		_carrier = _pick_range(_side, int(bounds["mf_start"]), int(bounds["mf_end"]), W_PAS)
		_last_passer = null
		_zone = mini(_zone + 1, 2)
		return false
	_stats[_opp]["tackles_won"] += 1
	_stats[_opp]["duels_won"] += 1
	_turnover_after_loss()
	return true

func _action_long_shot() -> bool:
	var bounds := _ranges(_side)
	var shooter := _pick_range(_side, int(bounds["mf_start"]), 10, W_FIN)
	_take_shot(shooter, _last_passer, "long", 0.0)
	return true

func _action_shot() -> bool:
	var shooter := _pick_shooter()
	_take_shot(shooter, _last_passer, "open", 0.0)
	return true

func _action_cross() -> bool:
	var crosser := _carrier
	var bounds := _ranges(_side)
	var receiver := _pick_range(_side, int(bounds["fw_start"]), 10, W_FIN)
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
	var opp_bounds := _ranges(_opp)
	var clearer := _pick_range(_opp, 1, int(opp_bounds["df_end"]), W_MAR)
	_emit("clearance", _opp, clearer, _stamp())
	_next_side = _opp
	_next_zone = 1
	return true

func _resolve_corner(side: int) -> void:
	_stats[side]["corners"] += 1
	var bounds := _ranges(side)
	var taker := _pick_range(side, int(bounds["mf_start"]), int(bounds["mf_end"]), W_PAS)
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
	var opp_bounds := _ranges(_opp)
	var clearer := _pick_range(_opp, 1, int(opp_bounds["df_end"]), W_MAR)
	_emit("clearance", _opp, clearer, _stamp())
	_next_side = _opp
	_next_zone = 1

func _take_shot(shooter: PlayerData, assister: PlayerData, scenario: String, bonus: float) -> void:
	var side := _side
	var opp := _opp
	var keeper: PlayerData = _lineups[opp][0]
	var opp_bounds := _ranges(opp)
	var defender := _pick_range(opp, 1, int(opp_bounds["df_end"]), W_MAR)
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
	var shape := float((_mods[side] as Dictionary)["xg_mod"]) + float((_mods[opp] as Dictionary)["concede_mod"])
	var raw_xg := base_xg + (fin - 63.0) * 0.0024 + pass_delta * 0.0012 - mark_delta * 0.0011 - gk_delta * 0.0018 + shape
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
	var step := _rng.randf_range(min_time, max_time) * float((_mods[_side] as Dictionary)["time_mod"])
	var remaining := maxf(_limit - _minute, 0.0)
	var used := minf(step, remaining)
	_minute += used
	_possession[_side] += used
	_pending_injury_time += used

func _process_injuries() -> void:
	var span := _pending_injury_time
	_pending_injury_time = 0.0
	if span <= 0.0:
		return
	var side := _side
	if (_benches[side] as Array).is_empty():
		return
	if _rng.randf() >= span * INJURY_PER_MINUTE:
		return
	var index := _rng.randi_range(1, 10)
	var player: PlayerData = _lineups[side][index]
	var roll := _rng.randf()
	var out := 1
	if roll >= 0.93:
		out = 4
	elif roll >= 0.80:
		out = 3
	elif roll >= 0.50:
		out = 2
	_emit("injury", side, player, _stamp(), {"out_matches": out})
	_force_sub(side, index)

func _force_sub(side: int, index: int) -> void:
	if int(_subs_used[side]) >= MAX_SUBS:
		return
	var bench_players: Array = _benches[side]
	if bench_players.is_empty():
		return
	var slot_line := str(_slot_lines[side][index])
	var best_index := -1
	var best_score := -1.0
	for bench_index in range(bench_players.size()):
		var candidate: PlayerData = bench_players[bench_index]
		var factor := TeamLineup.fit(slot_line, candidate.position)
		var score := TeamLineup.slot_score(slot_line, candidate) * factor
		if score > best_score:
			best_score = score
			best_index = bench_index
	if best_index < 0:
		return
	_apply_sub(side, index, bench_players[best_index])

func _auto_subs() -> void:
	for side in range(2):
		if side == _managed_side:
			continue
		for window in range(AUTO_SUB_MINUTES.size()):
			if bool(_auto_sub_windows[side][window]) or _minute < float(AUTO_SUB_MINUTES[window]):
				continue
			_auto_sub_windows[side][window] = true
			_auto_sub_for_side(side)

func _auto_sub_for_side(side: int) -> void:
	if int(_subs_used[side]) >= MAX_SUBS:
		return
	var bench_players: Array = _benches[side]
	if bench_players.is_empty():
		return
	var best_gain := 0.0
	var best_out := -1
	var best_in := -1
	for index in range(1, 11):
		var starter: PlayerData = _lineups[side][index]
		var slot_line := str(_slot_lines[side][index])
		var starter_score := TeamLineup.slot_score(slot_line, starter) * float(_fits[side][index])
		var decay := 1.0 - _minute * (1.0 - float(starter.stamina) / 100.0) * FATIGUE_PER_MINUTE * float((_mods[side] as Dictionary)["fatigue_mod"])
		for bench_index in range(bench_players.size()):
			var candidate: PlayerData = bench_players[bench_index]
			if TeamLineup.fit(slot_line, candidate.position) < 1.0:
				continue
			var gain := TeamLineup.slot_score(slot_line, candidate) - starter_score * decay
			if gain > best_gain:
				best_gain = gain
				best_out = index
				best_in = bench_index
	if best_out >= 0 and best_in >= 0:
		_apply_sub(side, best_out, bench_players[best_in])

func _apply_sub(side: int, index: int, incoming: PlayerData) -> void:
	var outgoing: PlayerData = _lineups[side][index]
	var bench_players: Array = _benches[side]
	bench_players.erase(incoming)
	_lineups[side][index] = incoming
	_fits[side][index] = TeamLineup.fit(str(_slot_lines[side][index]), incoming.position)
	if _carrier != null and _carrier.id == outgoing.id:
		_carrier = incoming
	if _last_passer != null and _last_passer.id == outgoing.id:
		_last_passer = incoming
	_subs_used[side] = int(_subs_used[side]) + 1
	_rebuild_side(side)
	_emit("sub", side, incoming, _stamp(), {"out": outgoing.name, "out_id": outgoing.id})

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

func _rebuild_side(side: int) -> void:
	_mods[side] = _build_mods(side)
	_pick_weights[side] = _build_weights(_lineups[side], side)
	_profiles[side] = _team_profile(_lineups[side], side)
	var lookup := {}
	for index in range(11):
		var player: PlayerData = _lineups[side][index]
		lookup[player.id] = float(_fits[side][index])
	_fit_by_id[side] = lookup

func _build_weights(lineup: Array, side: int) -> Array:
	var tables: Array = []
	var fits: Array = _fits[side]
	for kind in range(8):
		var cumulative := PackedFloat32Array()
		cumulative.resize(12)
		cumulative[0] = 0.0
		for index in range(11):
			cumulative[index + 1] = cumulative[index] + _weight(lineup[index], kind) * float(fits[index])
		tables.append(cumulative)
	return tables

func _team_profile(lineup: Array, side: int) -> Dictionary:
	var profile := {}
	var counts: Dictionary = _counts[side]
	var df_end := int(counts["df"])
	var mf_end := df_end + int(counts["mf"])
	var fits: Array = _fits[side]
	var finish := 0.0
	var pass_sum := 0.0
	var press := 0.0
	var defend := 0.0
	var tackle := 0.0
	var mark := 0.0
	var stamina := 0.0
	for index in range(1, df_end + 1):
		var player: PlayerData = lineup[index]
		var factor := float(fits[index])
		pass_sum += player.passing * factor
		defend += player.defensive_value() * factor
		tackle += player.tackling * factor
		mark += player.marking * factor
		press += (player.marking + player.tackling) * 0.5 * factor
	for index in range(df_end + 1, mf_end + 1):
		var player: PlayerData = lineup[index]
		var factor := float(fits[index])
		pass_sum += player.passing * factor
		press += (player.marking + player.tackling) * 0.5 * factor
		tackle += player.tackling * factor
		mark += player.marking * factor
	for index in range(mf_end + 1, 11):
		var player: PlayerData = lineup[index]
		var factor := float(fits[index])
		finish += player.finishing * factor
		press += (player.marking + player.tackling) * 0.5 * factor
	for index in range(11):
		var player: PlayerData = lineup[index]
		stamina += player.stamina * float(fits[index])
	profile["finish"] = finish / float(10 - mf_end)
	profile["pass"] = pass_sum / float(mf_end)
	profile["press"] = press / 10.0
	profile["defend"] = defend / float(df_end)
	profile["tackle"] = tackle / float(mf_end)
	profile["mark"] = mark / float(mf_end)
	profile["gk"] = float(lineup[0].goalkeeping) * float(fits[0])
	profile["stamina"] = stamina / 11.0
	return profile

func _build_mods(side: int) -> Dictionary:
	var tactics: TeamTactics = _tactics[side]
	var m := float(tactics.mentality - 1)
	var tempo := float(tactics.tempo - 1)
	var width := float(tactics.width - 1)
	var press := float(tactics.pressing - 1)
	var line := float(tactics.line - 1)
	var build := float(tactics.build_up - 1)
	var counts: Dictionary = _counts[side]
	var df_extra := float(int(counts["df"]) - 4)
	var mf_extra := float(int(counts["mf"]) - 4)
	var fw_extra := float(int(counts["fw"]) - 2)
	return {
		"advance": 0.028 * m + 0.014 * tempo + 0.012 * mf_extra + 0.016 * line - 0.016 * build,
		"key_share": maxf(0.3, 1.0 + 0.45 * m + 0.15 * tempo + 0.22 * fw_extra),
		"shot_rate": maxf(0.4, 1.0 + 0.22 * m + 0.20 * tempo + 0.30 * fw_extra),
		"cross_share": maxf(0.2, 1.0 + 0.55 * width),
		"long_window": maxf(0.0, 0.04 * (1.0 + 2.0 * build)),
		"pass_mod": -0.016 * tempo - 0.012 * build,
		"xg_mod": 0.008 * m - 0.005 * press,
		"concede_mod": 0.008 * m - 0.005 * press + 0.012 * line - 0.016 * df_extra - 0.003 * mf_extra,
		"press": 6.0 * press + 1.0 * mf_extra,
		"foul_mod": maxf(0.5, 1.0 + 0.22 * press),
		"fatigue_mod": maxf(0.6, 1.0 + 0.14 * press),
		"time_mod": maxf(0.6, 1.0 - 0.12 * tempo),
		"offside_mod": 0.06 * build,
	}

func _team_eff(side: int, key: String) -> float:
	var profile: Dictionary = _profiles[side]
	var mods: Dictionary = _mods[side]
	var stamina_avg := float(profile["stamina"])
	var decay := 1.0 - _minute * (1.0 - stamina_avg / 100.0) * FATIGUE_PER_MINUTE * float(mods["fatigue_mod"])
	var bonus := HOME_BONUS if side == 0 else 0.0
	var value := float(profile[key])
	if key == "press":
		value += float(mods["press"])
	return value * decay + bonus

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
	var factor := float((_fit_by_id[side] as Dictionary).get(int(player.id), 1.0))
	var decay := 1.0 - _minute * (1.0 - float(player.stamina) / 100.0) * FATIGUE_PER_MINUTE * float((_mods[side] as Dictionary)["fatigue_mod"])
	var bonus := HOME_BONUS if side == 0 else 0.0
	return _weight(player, kind) * factor * decay + bonus

func _pick_range(side: int, start: int, end: int, kind: int) -> PlayerData:
	var cumulative: PackedFloat32Array = _pick_weights[side][kind]
	var low := cumulative[start]
	var roll := low + _rng.randf() * (cumulative[end + 1] - low)
	for index in range(start + 1, end + 2):
		if roll <= cumulative[index]:
			return _lineups[side][index - 1]
	return _lineups[side][end]

func _pick_carrier() -> PlayerData:
	var bounds := _ranges(_side)
	var roll := _rng.randf()
	var df_end := int(bounds["df_end"])
	var mf_start := int(bounds["mf_start"])
	var mf_end := int(bounds["mf_end"])
	var fw_start := int(bounds["fw_start"])
	if _zone == 0:
		if roll < 0.10:
			return _lineups[_side][0]
		if roll < 0.50:
			return _pick_range(_side, 1, df_end, W_PAS)
		if roll < 0.93:
			return _pick_range(_side, mf_start, mf_end, W_PAS)
		return _pick_range(_side, fw_start, 10, W_FIN)
	if _zone == 1:
		if roll < 0.15:
			return _pick_range(_side, 1, df_end, W_PAS)
		if roll < 0.74:
			return _pick_range(_side, mf_start, mf_end, W_PAS)
		return _pick_range(_side, fw_start, 10, W_FIN)
	if roll < 0.08:
		return _pick_range(_side, 1, df_end, W_PAS)
	if roll < 0.52:
		return _pick_range(_side, mf_start, mf_end, W_PAS)
	return _pick_range(_side, fw_start, 10, W_FIN)

func _pick_receiver() -> PlayerData:
	var bounds := _ranges(_side)
	var roll := _rng.randf()
	var df_end := int(bounds["df_end"])
	var mf_start := int(bounds["mf_start"])
	var mf_end := int(bounds["mf_end"])
	var fw_start := int(bounds["fw_start"])
	if _zone == 0:
		if roll < 0.50:
			return _pick_range(_side, 1, df_end, W_PAS)
		if roll < 0.92:
			return _pick_range(_side, mf_start, mf_end, W_PAS)
		return _pick_range(_side, fw_start, 10, W_FIN)
	if _zone == 1:
		if roll < 0.15:
			return _pick_range(_side, 1, df_end, W_PAS)
		if roll < 0.65:
			return _pick_range(_side, mf_start, mf_end, W_PAS)
		return _pick_range(_side, fw_start, 10, W_FIN)
	if roll < 0.08:
		return _pick_range(_side, 1, df_end, W_PAS)
	if roll < 0.42:
		return _pick_range(_side, mf_start, mf_end, W_PAS)
	return _pick_range(_side, fw_start, 10, W_FIN)

func _pick_shooter() -> PlayerData:
	var bounds := _ranges(_side)
	var mf_start := int(bounds["mf_start"])
	var fw_start := int(bounds["fw_start"])
	var cumulative: PackedFloat32Array = _pick_weights[_side][W_FIN]
	var total := 0.0
	for index in range(mf_start, 11):
		total += (cumulative[index + 1] - cumulative[index]) * (1.4 if index >= fw_start else 1.0)
	var roll := _rng.randf() * total
	var running := 0.0
	for index in range(mf_start, 11):
		running += (cumulative[index + 1] - cumulative[index]) * (1.4 if index >= fw_start else 1.0)
		if roll <= running:
			return _lineups[_side][index]
	return _lineups[_side][10]

func _best_kicker(lineup: Array) -> PlayerData:
	var bounds := _ranges(_side)
	var start := int(bounds["mf_start"])
	var best: PlayerData = lineup[start]
	var best_score := -1.0
	for index in range(start, 11):
		var player: PlayerData = lineup[index]
		var score := player.finishing * 0.55 + player.passing * 0.45
		if score > best_score:
			best_score = score
			best = player
	return best

func _pick_defender_for_zone(side: int) -> PlayerData:
	var bounds := _ranges(side)
	var start := 1
	var end := int(bounds["df_end"])
	if _zone == 0:
		start = int(bounds["fw_start"])
		end = 10
	elif _zone == 1:
		start = int(bounds["mf_start"])
		end = int(bounds["mf_end"])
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

func _sync_result() -> void:
	var home_stats: Dictionary = _stats[0]
	var away_stats: Dictionary = _stats[1]
	_result.home_goals = int(home_stats["goals"])
	_result.away_goals = int(away_stats["goals"])
	_result.events = _events
	_result.chances = _chances
	_result.timeline = _timeline
	var total_time := float(_possession[0]) + float(_possession[1])
	var home_share := 0.5
	if total_time > 0.0:
		home_share = float(_possession[0]) / total_time
	var home_possession := clampi(int(round(home_share * 100.0)), 32, 68)
	home_stats["possession"] = home_possession
	away_stats["possession"] = 100 - home_possession
	_result.stats = {"home": home_stats, "away": away_stats}

func _finalize_result() -> void:
	_sync_result()
	var home_stats: Dictionary = _stats[0]
	var away_stats: Dictionary = _stats[1]
	home_stats["xg"] = snappedf(float(home_stats["xg"]), 0.01)
	away_stats["xg"] = snappedf(float(away_stats["xg"]), 0.01)
