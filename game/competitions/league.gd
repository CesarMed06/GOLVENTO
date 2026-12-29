class_name League
extends RefCounted

const POINTS_WIN := 3
const POINTS_DRAW := 1

var division: int = 1
var clubs: Array[ClubData] = []
var calendar: Array = []
var standings: Dictionary = {}
var matchday: int = 0

func _init(division_id: int = 1) -> void:
	division = division_id

func setup(club_list: Array[ClubData], rng: RandomNumberGenerator) -> void:
	clubs = club_list
	calendar = _build_calendar(rng)
	_reset_table()
	matchday = 0

func begin_new_season(rng: RandomNumberGenerator) -> void:
	calendar = _build_calendar(rng)
	_reset_table()
	matchday = 0

func division_name() -> String:
	return "Primera División" if division == 1 else "Segunda División"

func is_finished() -> bool:
	return matchday >= calendar.size()

func zone_for_rank(rank: int) -> String:
	var total := clubs.size()
	if total == 0 or rank < 1 or rank > total:
		return ""
	if division == 2:
		if rank <= 2:
			return "promotion"
		if rank <= 4:
			return "playoff"
		return ""
	if rank == 1:
		return "champion"
	if rank <= 4:
		return "europa"
	if rank >= total - 1:
		return "relegation"
	return ""

func legend_zones() -> Array[String]:
	var zones: Array[String] = []
	if division == 2:
		zones.append_array(["promotion", "playoff"])
	else:
		zones.append_array(["champion", "europa", "relegation"])
	return zones

func get_club(club_id: int) -> ClubData:
	for club in clubs:
		if club.id == club_id:
			return club
	return null

func simulate_matchday(world_seed: int, season: int, override_club_id: int = -1, override_result: MatchResult = null, player_club_id: int = -1, player_tactics: TeamTactics = null) -> Array:
	if is_finished():
		return []
	var results: Array = []
	for fixture in calendar[matchday]:
		var home := get_club(int(fixture["home"]))
		var away := get_club(int(fixture["away"]))
		var result: MatchResult
		if override_result != null and override_club_id >= 0 and (home.id == override_club_id or away.id == override_club_id):
			result = override_result
		else:
			var rng := MatchSimulator.match_rng(world_seed, season, division, matchday, home.id, away.id)
			var home_tactics: TeamTactics = null
			var away_tactics: TeamTactics = null
			var managed_side := -1
			if player_tactics != null and home.id == player_club_id:
				home_tactics = player_tactics
				away_tactics = AiCoach.tactics_for(away, home)
				managed_side = 0
			elif player_tactics != null and away.id == player_club_id:
				home_tactics = AiCoach.tactics_for(home, away)
				away_tactics = player_tactics
				managed_side = 1
			else:
				home_tactics = AiCoach.tactics_for(home, away)
				away_tactics = AiCoach.tactics_for(away, home)
			result = MatchSimulator.simulate(home, away, rng, home_tactics, away_tactics, managed_side)
		fixture["home_goals"] = result.home_goals
		fixture["away_goals"] = result.away_goals
		fixture["played"] = true
		_apply_result(home.id, away.id, result.home_goals, result.away_goals)
		home.finish_matchday(result.timeline, home.id)
		away.finish_matchday(result.timeline, away.id)
		results.append({
			"division": division,
			"matchday": matchday,
			"home_id": home.id,
			"away_id": away.id,
			"home": home.name,
			"away": away.name,
			"home_goals": result.home_goals,
			"away_goals": result.away_goals,
			"events": result.events,
			"chances": result.chances,
			"stats": result.stats,
		})
	matchday += 1
	return results

func standings_table() -> Array:
	var rows: Array = []
	for club in clubs:
		var row: Dictionary = standings[club.id].duplicate()
		row["club_name"] = club.name
		row["goal_difference"] = int(row["gf"]) - int(row["ga"])
		rows.append(row)
	rows.sort_custom(_compare_rows)
	return rows

func champion() -> ClubData:
	var table := standings_table()
	if table.is_empty():
		return null
	return get_club(int(table[0]["club_id"]))

func to_dict() -> Dictionary:
	var club_data: Array = []
	for club in clubs:
		club_data.append(club.to_dict())
	return {
		"division": division,
		"clubs": club_data,
		"calendar": calendar,
		"standings": standings.values(),
		"matchday": matchday,
	}

static func from_dict(data: Dictionary) -> League:
	var league := League.new(int(data["division"]))
	league.clubs.clear()
	for club_entry in data["clubs"]:
		league.clubs.append(ClubData.from_dict(club_entry))
	league.calendar = data["calendar"]
	league.matchday = int(data["matchday"])
	league.standings.clear()
	for row in data["standings"]:
		var form: Array = []
		for entry in row.get("form", []):
			form.append(str(entry))
		league.standings[int(row["club_id"])] = {
			"club_id": int(row["club_id"]),
			"played": int(row["played"]),
			"won": int(row["won"]),
			"drawn": int(row["drawn"]),
			"lost": int(row["lost"]),
			"gf": int(row["gf"]),
			"ga": int(row["ga"]),
			"points": int(row["points"]),
			"form": form,
		}
	return league

func _reset_table() -> void:
	standings.clear()
	for club in clubs:
		standings[club.id] = {
			"club_id": club.id,
			"played": 0,
			"won": 0,
			"drawn": 0,
			"lost": 0,
			"gf": 0,
			"ga": 0,
			"points": 0,
			"form": [],
		}

func _apply_result(home_id: int, away_id: int, home_goals: int, away_goals: int) -> void:
	var home_row: Dictionary = standings[home_id]
	var away_row: Dictionary = standings[away_id]
	home_row["played"] += 1
	away_row["played"] += 1
	home_row["gf"] += home_goals
	home_row["ga"] += away_goals
	away_row["gf"] += away_goals
	away_row["ga"] += home_goals
	if home_goals > away_goals:
		home_row["won"] += 1
		away_row["lost"] += 1
		home_row["points"] += POINTS_WIN
		_record_form(home_row, "V")
		_record_form(away_row, "D")
	elif home_goals < away_goals:
		away_row["won"] += 1
		home_row["lost"] += 1
		away_row["points"] += POINTS_WIN
		_record_form(home_row, "D")
		_record_form(away_row, "V")
	else:
		home_row["drawn"] += 1
		away_row["drawn"] += 1
		home_row["points"] += POINTS_DRAW
		away_row["points"] += POINTS_DRAW
		_record_form(home_row, "E")
		_record_form(away_row, "E")

func _record_form(row: Dictionary, outcome: String) -> void:
	var form: Array = row["form"]
	form.append(outcome)
	while form.size() > 5:
		form.pop_front()

func _build_calendar(rng: RandomNumberGenerator) -> Array:
	var ids: Array[int] = []
	for club in clubs:
		ids.append(club.id)
	_shuffle(ids, rng)
	var rounds: Array = []
	var count := ids.size()
	if count < 2:
		return rounds
	var rotation: Array[int] = ids.duplicate()
	for round_index in range(count - 1):
		var fixtures: Array = []
		for index in range(int(count / 2)):
			var home: int = rotation[index]
			var away: int = rotation[count - 1 - index]
			if round_index % 2 == 1:
				var swap: int = home
				home = away
				away = swap
			fixtures.append({
				"home": home,
				"away": away,
				"home_goals": -1,
				"away_goals": -1,
				"played": false,
			})
		rounds.append(fixtures)
		_rotate(rotation)
	var second_half: Array = []
	for fixtures in rounds:
		var mirrored: Array = []
		for fixture in fixtures:
			mirrored.append({
				"home": fixture["away"],
				"away": fixture["home"],
				"home_goals": -1,
				"away_goals": -1,
				"played": false,
			})
		second_half.append(mirrored)
	rounds.append_array(second_half)
	return rounds

func _shuffle(values: Array[int], rng: RandomNumberGenerator) -> void:
	for index in range(values.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var temp := values[index]
		values[index] = values[other]
		values[other] = temp

func _rotate(values: Array[int]) -> void:
	if values.size() < 3:
		return
	var last: int = values.pop_back()
	values.insert(1, last)

func _compare_rows(a: Dictionary, b: Dictionary) -> bool:
	if int(a["points"]) != int(b["points"]):
		return int(a["points"]) > int(b["points"])
	if int(a["goal_difference"]) != int(b["goal_difference"]):
		return int(a["goal_difference"]) > int(b["goal_difference"])
	if int(a["gf"]) != int(b["gf"]):
		return int(a["gf"]) > int(b["gf"])
	return str(a["club_name"]) < str(b["club_name"])
