class_name GameState
extends RefCounted

const SAVE_VERSION := 1

var seed: int = 0
var season: int = 1
var player_club_id: int = 0
var leagues: Array[League] = []
var last_results: Array = []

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
	var rng := _matchday_rng()
	for current_league in leagues:
		for entry in current_league.calendar[current_league.matchday]:
			var home := current_league.get_club(int(entry["home"]))
			var away := current_league.get_club(int(entry["away"]))
			var result := MatchSimulator.simulate(home, away, rng)
			if current_league == league and (home.id == player_club_id or away.id == player_club_id):
				return {
					"home": home,
					"away": away,
					"result": result,
					"matchday": league.matchday,
					"division": league.division,
					"league_name": league.division_name(),
				}
	return {}

func complete_player_match(result: MatchResult) -> Array:
	var league := get_player_league()
	if result == null or league == null or league.is_finished():
		return []
	return _simulate_matchday(player_club_id, result)

func _simulate_matchday(override_club_id: int, override_result: MatchResult) -> Array:
	var results: Array = []
	var rng := _matchday_rng()
	for league in leagues:
		results.append_array(league.simulate_matchday(rng, override_club_id, override_result))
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
	return state

func _matchday_rng() -> RandomNumberGenerator:
	var league := get_player_league()
	var index := 0
	if league != null:
		index = league.matchday
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%d:%d" % [seed, season, index]).hash()
	return rng
