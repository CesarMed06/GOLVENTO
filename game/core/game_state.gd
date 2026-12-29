class_name GameState
extends RefCounted

const SAVE_VERSION := 1

var seed: int = 0
var season: int = 1
var player_club_id: int = 0
var leagues: Array[League] = []
var last_results: Array = []
var player_tactics: TeamTactics = TeamTactics.new()

static func create_new(seed_value: int, chosen_club_id: int = -1) -> GameState:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var world := WorldGenerator.build(rng)
	var state := GameState.new()
	state.seed = seed_value
	state.season = 1
	state.leagues = world["leagues"]
	state.player_club_id = int(world["player_club_id"])
	if chosen_club_id >= 0:
		for league in state.leagues:
			if league.get_club(chosen_club_id) != null:
				state.player_club_id = chosen_club_id
				break
	return state

func get_player_league() -> League:
	for league in leagues:
		for club in league.clubs:
			if club.id == player_club_id:
				return league
	return null

func get_league(division: int) -> League:
	for league in leagues:
		if league.division == division:
			return league
	return null

func get_player_club() -> ClubData:
	var league := get_player_league()
	if league == null:
		return null
	return league.get_club(player_club_id)

func get_next_player_fixture() -> Dictionary:
	var league := get_player_league()
	if league == null or league.is_finished():
		return {}
	for fixture in league.calendar[league.matchday]:
		if int(fixture["home"]) == player_club_id or int(fixture["away"]) == player_club_id:
			return fixture
	return {}

func play_next_matchday() -> Array:
	return _simulate_matchday(-1, null)

func prepare_player_match() -> Dictionary:
	var league := get_player_league()
	if league == null or league.is_finished():
		return {}
	var fixture := get_next_player_fixture()
	if fixture.is_empty():
		return {}
	var home := league.get_club(int(fixture["home"]))
	var away := league.get_club(int(fixture["away"]))
	var match_seed := MatchSimulator.match_seed(seed, season, league.division, league.matchday, home.id, away.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed
	var home_tactics: TeamTactics = null
	var away_tactics: TeamTactics = null
	var managed_side := -1
	if home.id == player_club_id:
		home_tactics = player_tactics
		away_tactics = AiCoach.tactics_for(away, home)
		managed_side = 0
	elif away.id == player_club_id:
		home_tactics = AiCoach.tactics_for(home, away)
		away_tactics = player_tactics
		managed_side = 1
	var result := MatchSimulator.simulate(home, away, rng, home_tactics, away_tactics, managed_side)
	return {
		"home": home,
		"away": away,
		"result": result,
		"matchday": league.matchday,
		"division": league.division,
		"league_name": league.division_name(),
		"match_seed": match_seed,
		"home_tactics": home_tactics,
		"away_tactics": away_tactics,
		"managed_side": managed_side,
	}

func complete_player_match(result: MatchResult) -> Array:
	var league := get_player_league()
	if result == null or league == null or league.is_finished():
		return []
	return _simulate_matchday(player_club_id, result)

func _simulate_matchday(override_club_id: int, override_result: MatchResult) -> Array:
	var results: Array = []
	for league in leagues:
		results.append_array(league.simulate_matchday(seed, season, override_club_id, override_result, player_club_id, player_tactics))
	last_results = results
	return results

func simulate_rest_of_season() -> void:
	while not is_season_finished():
		play_next_matchday()

func is_season_finished() -> bool:
	for league in leagues:
		if not league.is_finished():
			return false
	return true

func get_champion(division: int) -> ClubData:
	for league in leagues:
		if league.division == division:
			return league.champion()
	return null

func reset_season() -> void:
	season += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%d" % [seed, season]).hash()
	for league in leagues:
		league.begin_new_season(rng)
	last_results = []

func to_dict() -> Dictionary:
	var league_data: Array = []
	for league in leagues:
		league_data.append(league.to_dict())
	return {
		"version": SAVE_VERSION,
		"seed": seed,
		"season": season,
		"player_club_id": player_club_id,
		"leagues": league_data,
		"last_results": last_results,
		"player_tactics": player_tactics.to_dict(),
	}

static func from_dict(data: Dictionary) -> GameState:
	var state := GameState.new()
	state.seed = int(data["seed"])
	state.season = int(data["season"])
	state.player_club_id = int(data["player_club_id"])
	state.leagues.clear()
	for league_entry in data["leagues"]:
		state.leagues.append(League.from_dict(league_entry))
	state.last_results = data.get("last_results", [])
	state.player_tactics = TeamTactics.from_dict(data.get("player_tactics", {}))
	return state

static func is_valid_dict(data: Dictionary) -> bool:
	if not _is_number(data.get("version")) or int(data.get("version")) != SAVE_VERSION:
		return false
	if not _is_number(data.get("seed")) or not _is_number(data.get("season")) or int(data.get("season")) < 1:
		return false
	if not _is_number(data.get("player_club_id")):
		return false
	var leagues_value = data.get("leagues")
	if typeof(leagues_value) != TYPE_ARRAY or (leagues_value as Array).is_empty():
		return false
	var club_ids := {}
	for league_entry in leagues_value:
		if typeof(league_entry) != TYPE_DICTIONARY:
			return false
		if not _valid_league(league_entry, club_ids):
			return false
	if not club_ids.has(int(data.get("player_club_id"))):
		return false
	if data.has("last_results") and typeof(data.get("last_results")) != TYPE_ARRAY:
		return false
	if data.has("player_tactics") and not _valid_tactics(data.get("player_tactics")):
		return false
	return true

static func _valid_tactics(value) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = value
	var formation = data.get("formation", "4-4-2")
	if typeof(formation) != TYPE_STRING or not TeamTactics.FORMATIONS.has(str(formation)):
		return false
	for key in ["mentality", "tempo", "width", "pressing", "line", "build_up"]:
		if data.has(key):
			if not _is_number(data.get(key)) or int(data.get(key)) < 0 or int(data.get(key)) > 2:
				return false
	for key in ["starters", "bench"]:
		if data.has(key):
			if typeof(data.get(key)) != TYPE_ARRAY:
				return false
			for entry in data[key]:
				if not _is_number(entry):
					return false
	return true

static func _valid_league(data: Dictionary, club_ids: Dictionary) -> bool:
	if not _is_number(data.get("division")) or not _is_number(data.get("matchday")):
		return false
	if int(data.get("matchday")) < 0:
		return false
	var clubs_value = data.get("clubs")
	if typeof(clubs_value) != TYPE_ARRAY or (clubs_value as Array).is_empty():
		return false
	var local_ids := {}
	for club_entry in clubs_value:
		if typeof(club_entry) != TYPE_DICTIONARY:
			return false
		if not _valid_club(club_entry, club_ids):
			return false
		local_ids[int((club_entry as Dictionary).get("id"))] = true
	var standings_value = data.get("standings")
	if typeof(standings_value) != TYPE_ARRAY or (standings_value as Array).size() != local_ids.size():
		return false
	var table_ids := {}
	for row in standings_value:
		if typeof(row) != TYPE_DICTIONARY:
			return false
		var row_dict: Dictionary = row
		var club_id := int(row_dict.get("club_id", -1))
		if not local_ids.has(club_id) or table_ids.has(club_id):
			return false
		table_ids[club_id] = true
		for key in ["played", "won", "drawn", "lost", "gf", "ga", "points"]:
			if not _is_number(row_dict.get(key)):
				return false
		if row_dict.has("form"):
			if typeof(row_dict.get("form")) != TYPE_ARRAY:
				return false
			for entry in row_dict["form"]:
				if typeof(entry) != TYPE_STRING:
					return false
	var calendar_value = data.get("calendar")
	if typeof(calendar_value) != TYPE_ARRAY or (calendar_value as Array).is_empty():
		return false
	for round_entry in calendar_value:
		if typeof(round_entry) != TYPE_ARRAY:
			return false
		for fixture in round_entry:
			if typeof(fixture) != TYPE_DICTIONARY:
				return false
			var fixture_dict: Dictionary = fixture
			if not _is_number(fixture_dict.get("home")) or not _is_number(fixture_dict.get("away")):
				return false
	return true

static func _valid_club(data: Dictionary, club_ids: Dictionary) -> bool:
	if not _is_number(data.get("id")) or not _is_number(data.get("division")):
		return false
	if typeof(data.get("name")) != TYPE_STRING or str(data.get("name")) == "":
		return false
	var club_id := int(data.get("id"))
	if club_ids.has(club_id):
		return false
	club_ids[club_id] = true
	var players_value = data.get("players")
	if typeof(players_value) != TYPE_ARRAY or (players_value as Array).is_empty():
		return false
	for player_entry in players_value:
		if typeof(player_entry) != TYPE_DICTIONARY:
			return false
		var player_dict: Dictionary = player_entry
		if not _is_number(player_dict.get("id")) or typeof(player_dict.get("name")) != TYPE_STRING or str(player_dict.get("name")) == "":
			return false
		if not _is_number(player_dict.get("age")):
			return false
		var position := str(player_dict.get("position", ""))
		if not (position in ["GK", "DF", "MF", "FW"]):
			return false
		for key in ["attack", "defense", "overall", "potential"]:
			if not _is_number(player_dict.get(key)):
				return false
		for key in PlayerData.ATTRIBUTE_KEYS:
			if player_dict.has(key) and not _is_number(player_dict.get(key)):
				return false
	for map_key in ["bans", "injuries", "yellows"]:
		if data.has(map_key):
			if typeof(data.get(map_key)) != TYPE_DICTIONARY:
				return false
			for value in (data.get(map_key) as Dictionary).values():
				if not _is_number(value) or int(value) < 0:
					return false
	return true

static func _is_number(value) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT
