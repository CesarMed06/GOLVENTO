extends SceneTree

const TEST_SAVE_PATH := "user://golvento_test_save.json"

var failures := 0
var checks := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_world_generation()
	_test_calendar()
	_test_match_simulation()
	_test_defense_rating()
	_test_xg_spread()
	_test_live_match_flow()
	_test_full_season()
	_test_squad_roles()
	_test_zones_and_form()
	_test_save_load()
	_test_save_safety()
	_test_determinism()
	_test_club_choice()
	_test_career_slots()
	_test_settings()
	_test_squad_sorting()
	await _test_live_pause()
	_test_calibration()
	if failures == 0:
		print("\nALL TESTS PASSED (%d checks)" % checks)
		quit(0)
	else:
		print("\nTESTS FAILED (%d failures out of %d checks)" % [failures, checks])
		quit(1)

func _check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("ok   " + message)
	else:
		failures += 1
		print("FAIL " + message)

func _test_world_generation() -> void:
	print("\n[world generation]")
	var state := GameState.create_new(1001)
	_check(state.leagues.size() == 2, "two divisions exist")
	var total_players := 0
	var players_valid := true
	var names_valid := true
	var seen_names := {}
	var seen_ids := {}
	var unique_names := true
	var unique_ids := true
	for league in state.leagues:
		_check(league.clubs.size() == 12, "division %d has 12 clubs" % league.division)
		for club in league.clubs:
			total_players += club.players.size()
			if club.name == "":
				names_valid = false
			for player in club.players:
				if player.name == "" or player.age < 17 or player.age > 35 or player.overall < 40 or player.overall > 95:
					players_valid = false
				if seen_names.has(player.name):
					unique_names = false
				seen_names[player.name] = true
				if seen_ids.has(player.id):
					unique_ids = false
				seen_ids[player.id] = true
	_check(total_players == 504, "world has 504 players")
	_check(names_valid, "every club has a name")
	_check(players_valid, "every player has valid name, age and overall")
	_check(unique_names, "all 504 players have different names")
	_check(unique_ids, "all 504 players have different ids")
	var other := GameState.create_new(1011)
	var other_names := {}
	var other_unique := true
	for league in other.leagues:
		for club in league.clubs:
			for player in club.players:
				if other_names.has(player.name):
					other_unique = false
				other_names[player.name] = true
	_check(other_unique, "a second world also generates unique names")
	_check(state.get_player_club() != null, "player club exists")
	_check(state.get_player_league().division == 2, "player starts in division two")

func _test_calendar() -> void:
	print("\n[calendar]")
	var state := GameState.create_new(1002)
	for league in state.leagues:
		_check(league.calendar.size() == 22, "division %d plays 22 matchdays" % league.division)
		var pair_counts := {}
		var valid_rounds := true
		for round_fixtures in league.calendar:
			if round_fixtures.size() != 6:
				valid_rounds = false
			var seen: Array[int] = []
			for fixture in round_fixtures:
				var home := int(fixture["home"])
				var away := int(fixture["away"])
				if home == away or home in seen or away in seen:
					valid_rounds = false
				seen.append(home)
				seen.append(away)
				var key := "%d-%d" % [home, away]
				pair_counts[key] = int(pair_counts.get(key, 0)) + 1
		_check(valid_rounds, "division %d rounds are valid" % league.division)
		var every_pair_twice := true
		for club in league.clubs:
			for other in league.clubs:
				if club.id == other.id:
					continue
				var home_key := "%d-%d" % [club.id, other.id]
				var away_key := "%d-%d" % [other.id, club.id]
				if int(pair_counts.get(home_key, 0)) != 1 or int(pair_counts.get(away_key, 0)) != 1:
					every_pair_twice = false
		_check(every_pair_twice, "division %d plays every opponent home and away" % league.division)

func _test_match_simulation() -> void:
	print("\n[match simulation]")
	var league := GameState.create_new(1003).leagues[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var home := league.clubs[0]
	var away := league.clubs[1]
	var goals := 0
	var max_goals := 0
	var events_ok := true
	var stats_ok := true
	var chances_ok := true
	var possession_ok := true
	var xg_ok := true
	var actors_ok := true
	var total_shots := 0
	var total_on_target := 0
	for _match in range(500):
		var result := MatchSimulator.simulate(home, away, rng)
		goals += result.home_goals + result.away_goals
		max_goals = max(max_goals, result.home_goals + result.away_goals)
		if result.events.size() != result.home_goals + result.away_goals:
			events_ok = false
		var home_stats: Dictionary = result.stats["home"]
		var away_stats: Dictionary = result.stats["away"]
		for side_stats in [home_stats, away_stats]:
			var stats: Dictionary = side_stats
			if int(stats["shots"]) < int(stats["on_target"]) or int(stats["on_target"]) < int(stats["goals"]):
				stats_ok = false
			if float(stats["xg"]) <= 0.0:
				stats_ok = false
			total_shots += int(stats["shots"])
			total_on_target += int(stats["on_target"])
		if int(home_stats["goals"]) != result.home_goals or int(away_stats["goals"]) != result.away_goals:
			stats_ok = false
		var home_possession := int(home_stats["possession"])
		if home_possession < 32 or home_possession > 68 or home_possession + int(away_stats["possession"]) != 100:
			possession_ok = false
		var home_chance_shots := 0
		var away_chance_shots := 0
		var home_xg := 0.0
		var away_xg := 0.0
		var previous_minute := 0
		for chance in result.chances:
			var entry: Dictionary = chance
			var minute := int(entry["minute"])
			if minute < 1 or minute > 90 or minute < previous_minute:
				chances_ok = false
			previous_minute = minute
			var outcome := str(entry["outcome"])
			if outcome != "goal" and outcome != "save" and outcome != "block" and outcome != "miss":
				chances_ok = false
			if float(entry["xg"]) <= 0.0 or float(entry["xg"]) > 0.85 + 0.0001:
				chances_ok = false
			var side := str(entry["side"])
			var attackers: ClubData = home if side == "home" else away
			var defenders: ClubData = away if side == "home" else home
			var shooter_id := int(entry.get("player_id", -1))
			var shooter := _find_player(attackers, shooter_id)
			if shooter == null or shooter.position == "GK":
				actors_ok = false
			var assister_id := int(entry.get("assister_id", -1))
			if assister_id == shooter_id:
				actors_ok = false
			if assister_id >= 0 and _find_player(attackers, assister_id) == null:
				actors_ok = false
			var keeper_id := int(entry.get("keeper_id", -1))
			var keeper := _find_player(defenders, keeper_id)
			if keeper == null or keeper.position != "GK":
				actors_ok = false
			var defender_id := int(entry.get("defender_id", -1))
			var defender := _find_player(defenders, defender_id)
			if defender == null or defender.position == "GK":
				actors_ok = false
			if side == "home":
				home_chance_shots += 1
				home_xg += float(entry["xg"])
			else:
				away_chance_shots += 1
				away_xg += float(entry["xg"])
		if home_chance_shots != int(home_stats["shots"]) or away_chance_shots != int(away_stats["shots"]):
			chances_ok = false
		if absf(home_xg - float(home_stats["xg"])) > 0.011 or absf(away_xg - float(away_stats["xg"])) > 0.011:
			xg_ok = false
		var previous_event_minute := 0
		for event in result.events:
			var event_entry: Dictionary = event
			var minute := int(event_entry["minute"])
			if minute < 1 or minute > 90 or minute < previous_event_minute:
				events_ok = false
			previous_event_minute = minute
			var scorer_id := int(event_entry.get("player_id", -1))
			var scorer_club: ClubData = home if int(event_entry["club_id"]) == home.id else away
			var scorer := _find_player(scorer_club, scorer_id)
			if scorer == null or scorer.position == "GK":
				actors_ok = false
			if str(event_entry.get("player", "")) != (scorer.name if scorer != null else ""):
				actors_ok = false
			if int(event_entry.get("assist_id", -1)) == scorer_id:
				actors_ok = false
	var average := float(goals) / 500.0
	var on_target_ratio := float(total_on_target) / maxf(1.0, float(total_shots))
	_check(average > 1.6 and average < 3.6, "average goals per match are plausible (%.2f)" % average)
	_check(max_goals <= 10, "no absurd scorelines")
	_check(events_ok, "goal events match the score and minutes are valid")
	_check(stats_ok, "shots, shots on target and goals are ordered and match the score")
	_check(chances_ok, "chances match the shot count and have valid outcomes")
	_check(possession_ok, "possession stays between 32 and 68 and adds up to 100")
	_check(xg_ok, "team xG equals the sum of the chance xG")
	_check(on_target_ratio >= 0.28 and on_target_ratio <= 0.46, "between 28 and 46 percent of shots are on target (%.2f)" % on_target_ratio)
	_check(actors_ok, "every chance and goal names a shooter, assister, defender and keeper from the right squads")

func _find_player(club: ClubData, player_id: int) -> PlayerData:
	if player_id < 0:
		return null
	for player in club.players:
		if player.id == player_id:
			return player
	return null

func _make_test_player(id: int, position: String, attack: int, defense: int) -> PlayerData:
	var player := PlayerData.new()
	player.id = id
	player.name = "Test %d" % id
	player.position = position
	player.attack = attack
	player.defense = defense
	player.overall = 55
	player.potential = 60
	return player

func _test_defense_rating() -> void:
	print("\n[defense rating]")
	var club := ClubData.new()
	club.id = 900
	for index in range(3):
		club.players.append(_make_test_player(index + 1, "GK", 50, 95))
	for index in range(4):
		club.players.append(_make_test_player(10 + index, "DF", 50, 50))
	for index in range(4):
		club.players.append(_make_test_player(20 + index, "MF", 60, 40))
	club.players.append(_make_test_player(30, "FW", 70, 30))
	_check(absf(club.defense_rating() - 59.0) < 0.01, "three great keepers cannot replace the defense")
	var state := GameState.create_new(1018)
	var league := state.get_league(1)
	var matches := true
	for sample in league.clubs:
		var keepers: Array[int] = []
		var defenders: Array[int] = []
		for player in sample.players:
			if player.position == "GK":
				keepers.append(player.defense)
			elif player.position == "DF":
				defenders.append(player.defense)
		keepers.sort()
		defenders.sort()
		var expected := float(keepers[keepers.size() - 1])
		for index in range(4):
			expected += float(defenders[defenders.size() - 1 - index])
		expected /= 5.0
		if absf(sample.defense_rating() - expected) > 0.01:
			matches = false
	_check(matches, "defense rating is the best keeper plus the best four defenders")

func _test_xg_spread() -> void:
	print("\n[xg spread]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 321
	var keep_total := true
	var capped := true
	var positive := true
	for _trial in range(800):
		var shots := rng.randi_range(2, 22)
		var total := rng.randf_range(0.2, 4.2)
		var values := MatchSimulator._spread_xg(total, shots, rng)
		if values.size() != shots:
			keep_total = false
		var total_sum := 0.0
		for entry in values:
			var value := float(entry)
			total_sum += value
			if value < 0.01:
				positive = false
			if value > MatchSimulator.MAX_CHANCE_XG + 0.0001:
				capped = false
		var expected := clampf(total, float(shots) * 0.01, MatchSimulator.MAX_CHANCE_XG * shots)
		if absf(total_sum - expected) > 0.011:
			keep_total = false
	_check(keep_total, "spread xg keeps the team total without losing xg")
	_check(capped, "no single chance goes above 0.85 xg")
	_check(positive, "every chance keeps at least 0.01 xg")
	var heavy := MatchSimulator._spread_xg(4.2, 2, rng)
	var heavy_sum := 0.0
	for entry in heavy:
		heavy_sum += float(entry)
	_check(absf(heavy_sum - 1.7) < 0.011 and float(heavy[0]) <= 0.85 and float(heavy[1]) <= 0.85, "a heavy total is redistributed without breaking the cap")

func _test_live_match_flow() -> void:
	print("\n[live match flow]")
	var direct := GameState.create_new(1007)
	var live := GameState.create_new(1007)
	var untouched := true
	var guard := 0
	while not direct.is_season_finished() and guard < 30:
		var direct_league := direct.get_player_league()
		var before_matchday := direct_league.matchday
		var before_results := direct.last_results.size()
		var before_points := int(direct_league.standings[direct.player_club_id]["points"])
		var setup := live.prepare_player_match()
		if setup.is_empty():
			untouched = false
			break
		var live_league := live.get_player_league()
		if live_league.matchday != before_matchday:
			untouched = false
		if live.last_results.size() != before_results:
			untouched = false
		if int(live_league.standings[live.player_club_id]["points"]) != before_points:
			untouched = false
		var result: MatchResult = setup["result"]
		if result.chances.size() != int(result.stats["home"]["shots"]) + int(result.stats["away"]["shots"]):
			untouched = false
		live.complete_player_match(result)
		direct.play_next_matchday()
		guard += 1
	_check(untouched, "preparing a live match does not change the state")
	var same := true
	for index in range(direct.leagues.size()):
		var table_a := direct.leagues[index].standings_table()
		var table_b := live.leagues[index].standings_table()
		for row_index in range(table_a.size()):
			var row_a: Dictionary = table_a[row_index]
			var row_b: Dictionary = table_b[row_index]
			if int(row_a["points"]) != int(row_b["points"]):
				same = false
			if int(row_a["gf"]) != int(row_b["gf"]):
				same = false
			if int(row_a["ga"]) != int(row_b["ga"]) or int(row_a["played"]) != int(row_b["played"]):
				same = false
			if str(row_a["club_name"]) != str(row_b["club_name"]):
				same = false
	_check(same, "live match flow produces the same tables as direct simulation")
	_check(direct.get_player_league().matchday == 22 and live.get_player_league().matchday == 22, "both flows complete all matchdays")
	var results_ok := live.last_results.size() == direct.last_results.size()
	if results_ok:
		for index in range(direct.last_results.size()):
			var entry_a: Dictionary = direct.last_results[index]
			var entry_b: Dictionary = live.last_results[index]
			if int(entry_a["home_goals"]) != int(entry_b["home_goals"]) or int(entry_a["away_goals"]) != int(entry_b["away_goals"]):
				results_ok = false
			if str(entry_a["home"]) != str(entry_b["home"]) or str(entry_a["away"]) != str(entry_b["away"]):
				results_ok = false
			if not entry_b.has("chances") or not entry_b.has("stats"):
				results_ok = false
	_check(results_ok, "matchday results match and keep chances and stats")

func _test_full_season() -> void:
	print("\n[full season]")
	var state := GameState.create_new(1004)
	var guard := 0
	while not state.is_season_finished() and guard < 30:
		state.play_next_matchday()
		guard += 1
	_check(state.is_season_finished(), "season reaches the end")
	for league in state.leagues:
		_check(league.matchday == 22, "division %d completes 22 matchdays" % league.division)
		var total_played := 0
		var totals_ok := true
		for club in league.clubs:
			var row: Dictionary = league.standings[club.id]
			total_played += int(row["played"])
			if int(row["played"]) != 22:
				totals_ok = false
			if int(row["points"]) != int(row["won"]) * 3 + int(row["drawn"]):
				totals_ok = false
		_check(totals_ok, "division %d standings are consistent" % league.division)
		_check(total_played == 264, "division %d plays 132 matches" % league.division)
		var champion := league.champion()
		_check(champion != null, "division %d has a champion" % league.division)
		var table := league.standings_table()
		_check(int(table[0]["points"]) >= int(table[1]["points"]), "champion leads the table")

func _test_squad_roles() -> void:
	print("\n[squad roles]")
	var state := GameState.create_new(1008)
	var valid := true
	var names_ok := true
	var complete := true
	var line_roles := {
		"GK": ["POR"],
		"DF": ["DFC", "LD", "LI"],
		"MF": ["MCD", "MC", "MCO", "MD", "MI"],
		"FW": ["DC", "ED", "EI"],
	}
	for league in state.leagues:
		for club in league.clubs:
			var roles := {}
			for player in club.players:
				var code := player.role_code()
				roles[code] = true
				var allowed: Array = line_roles.get(player.position, [])
				if not (code in allowed):
					valid = false
				if player.role_name() == "":
					names_ok = false
			for needed in ["POR", "DFC", "LD", "LI", "MCD", "MC", "MCO", "MD", "MI", "DC", "ED", "EI"]:
				if not roles.has(str(needed)):
					complete = false
	_check(valid, "every player role matches the line on the pitch")
	_check(names_ok, "every role has a Spanish display name")
	_check(complete, "every club covers all twelve roles")

func _test_zones_and_form() -> void:
	print("\n[zones and form]")
	var state := GameState.create_new(1009)
	var first := state.get_league(1)
	var second := state.get_league(2)
	_check(first.zone_for_rank(1) == "champion" and first.zone_for_rank(2) == "europa" and first.zone_for_rank(4) == "europa" and first.zone_for_rank(5) == "", "division one zones: champion and Europe")
	_check(first.zone_for_rank(10) == "" and first.zone_for_rank(11) == "relegation" and first.zone_for_rank(12) == "relegation", "division one zones: two relegation places")
	_check(second.zone_for_rank(1) == "promotion" and second.zone_for_rank(2) == "promotion" and second.zone_for_rank(3) == "playoff" and second.zone_for_rank(4) == "playoff" and second.zone_for_rank(5) == "", "division two zones: promotion and playoff")
	_check(second.zone_for_rank(11) == "" and second.zone_for_rank(12) == "", "division two has no relegation places without a third tier")
	_check(first.legend_zones() == ["champion", "europa", "relegation"] and second.legend_zones() == ["promotion", "playoff"], "each division exposes its own legend zones")
	var guard := 0
	var form_valid := true
	while not state.is_season_finished() and guard < 30:
		state.play_next_matchday()
		guard += 1
		for league in state.leagues:
			for club in league.clubs:
				var row: Dictionary = league.standings[club.id]
				if (row["form"] as Array).size() > 5:
					form_valid = false
	_check(form_valid, "form never keeps more than the last five games")
	var final_valid := true
	var counts_valid := true
	for league in state.leagues:
		for club in league.clubs:
			var row: Dictionary = league.standings[club.id]
			var form: Array = row["form"]
			if form.size() != 5:
				final_valid = false
			var wins := 0
			var draws := 0
			var losses := 0
			for entry in form:
				match str(entry):
					"V":
						wins += 1
					"E":
						draws += 1
					"D":
						losses += 1
					_:
						final_valid = false
			if wins > int(row["won"]) or draws > int(row["drawn"]) or losses > int(row["lost"]):
				counts_valid = false
	_check(final_valid, "after a full season every club shows five form badges")
	_check(counts_valid, "form badges never exceed the season wins, draws or losses")
	var result_entry: Dictionary = state.last_results[0]
	_check(result_entry.has("matchday") and int(result_entry["matchday"]) == 21, "matchday results record their matchday")

func _test_save_load() -> void:
	print("\n[save and load]")
	var state := GameState.create_new(1005)
	state.play_next_matchday()
	state.play_next_matchday()
	state.play_next_matchday()
	var saved := SaveManager.save_state(state, TEST_SAVE_PATH)
	_check(saved, "save file is written")
	var loaded := SaveManager.load_state(TEST_SAVE_PATH)
	_check(loaded != null, "save file loads")
	if loaded != null:
		_check(loaded.seed == state.seed and loaded.season == state.season, "header data survives the roundtrip")
		_check(loaded.get_player_league().matchday == 3, "matchday survives the roundtrip")
		var original_points := 0
		var loaded_points := 0
		for club in state.get_player_league().clubs:
			original_points += int(state.get_player_league().standings[club.id]["points"])
			loaded_points += int(loaded.get_player_league().standings[club.id]["points"])
		_check(original_points == loaded_points, "standings survive the roundtrip")
		var roles_ok := true
		var form_ok := true
		for league in state.leagues:
			var loaded_league := loaded.get_league(league.division)
			for club in league.clubs:
				var loaded_club := loaded_league.get_club(club.id)
				for index in range(club.players.size()):
					if club.players[index].role_code() != loaded_club.players[index].role_code():
						roles_ok = false
				if league.standings[club.id]["form"] != loaded_league.standings[club.id]["form"]:
					form_ok = false
		_check(roles_ok, "player roles survive the roundtrip")
		_check(form_ok, "team form survives the roundtrip")
		var legacy_data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
		for league_entry in legacy_data["leagues"]:
			var league_dict: Dictionary = league_entry
			for standing_row in league_dict["standings"]:
				var row_dict: Dictionary = standing_row
				row_dict.erase("form")
			for club_entry in league_dict["clubs"]:
				var club_dict: Dictionary = club_entry
				for player_entry in club_dict["players"]:
					var player_dict: Dictionary = player_entry
					player_dict.erase("role")
		var legacy := GameState.from_dict(legacy_data)
		var legacy_ok := legacy != null
		if legacy != null:
			for league in legacy.leagues:
				for club in league.clubs:
					for player in club.players:
						if player.role_code() == "" or player.role_name() == "":
							legacy_ok = false
					if not (league.standings[club.id] as Dictionary).has("form"):
						legacy_ok = false
		_check(legacy_ok, "old saves without roles or form still load")
		loaded.play_next_matchday()
		_check(loaded.get_player_league().matchday == 4, "loaded state can continue")
	_remove_test_file(TEST_SAVE_PATH)

func _test_save_safety() -> void:
	print("\n[save safety]")
	var base := "user://golvento_test_safe.json"
	_remove_test_file(base)
	var state := GameState.create_new(1017)
	state.play_next_matchday()
	state.play_next_matchday()
	_check(SaveManager.save_state(state, base), "safe save writes the main file")
	_check(FileAccess.file_exists(base) and not FileAccess.file_exists(base + ".tmp"), "safe save leaves no temp file behind")
	state.play_next_matchday()
	_check(SaveManager.save_state(state, base), "second safe save succeeds")
	_check(FileAccess.file_exists(base + ".bak"), "second save keeps a backup of the previous file")
	var report := SaveManager.load_state_report(base)
	var primary := report["state"] as GameState
	_check(primary != null and primary.get_player_league().matchday == 3 and not bool(report["recovered"]), "main save holds the latest matchday")
	var backup_report := SaveManager.load_state_report(base + ".bak")
	var backup := backup_report["state"] as GameState
	_check(backup != null and backup.get_player_league().matchday == 2, "backup keeps the previous matchday")
	_write_text(base, "{not valid json")
	var recovered := SaveManager.load_state_report(base)
	var recovered_state := recovered["state"] as GameState
	_check(recovered_state != null and recovered_state.get_player_league().matchday == 2 and bool(recovered["recovered"]), "a corrupt main file falls back to the backup")
	_write_text(base + ".bak", "also broken")
	var broken := SaveManager.load_state_report(base)
	_check(broken["state"] == null and str(broken["error"]) == "corrupt", "corrupt files report a corrupt error")
	_remove_test_file(base + ".bak")
	_check(SaveManager.save_state(state, base), "save works again after corruption")
	var payload: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	payload["version"] = 99
	_write_text(base, JSON.stringify(payload))
	var future := SaveManager.load_state_report(base)
	_check(future["state"] == null and str(future["error"]) == "unsupported_version", "unknown save versions are rejected")
	payload = JSON.parse_string(JSON.stringify(state.to_dict()))
	payload.erase("leagues")
	_write_text(base, JSON.stringify(payload))
	var invalid := SaveManager.load_state_report(base)
	_check(invalid["state"] == null and str(invalid["error"]) == "invalid", "structurally invalid saves are rejected")
	payload = JSON.parse_string(JSON.stringify(state.to_dict()))
	payload.erase("version")
	_write_text(base, JSON.stringify(payload))
	var legacy := SaveManager.load_state_report(base)
	_check(legacy["state"] != null and str(legacy["error"]) == "", "saves without a version header are migrated")
	_remove_test_file(base)
	var missing := SaveManager.load_state_report(base)
	_check(missing["state"] == null and str(missing["error"]) == "missing", "missing saves report a missing error")
	_check(not SaveManager.save_state(null, base), "saving a null state fails")
	var dir := "user://golvento_test_safe_careers"
	_wipe_test_careers(dir)
	_check(SaveManager.save_career(state, 1, dir), "career slot saves with backup support")
	state.play_next_matchday()
	SaveManager.save_career(state, 1, dir)
	var slot_path := SaveManager.slot_path(1, dir)
	_check(SaveManager.delete_career(1, dir) and not FileAccess.file_exists(slot_path) and not FileAccess.file_exists(slot_path + ".bak"), "deleting a career removes its file and backup")
	_wipe_test_careers(dir)

func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()

func _remove_test_file(path: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))

func _test_determinism() -> void:
	print("\n[determinism]")
	var first := GameState.create_new(1006)
	var second := GameState.create_new(1006)
	for _matchday in range(10):
		first.play_next_matchday()
		second.play_next_matchday()
	var same := true
	for index in range(first.leagues.size()):
		var table_a := first.leagues[index].standings_table()
		var table_b := second.leagues[index].standings_table()
		for row_index in range(table_a.size()):
			if int(table_a[row_index]["points"]) != int(table_b[row_index]["points"]):
				same = false
			if str(table_a[row_index]["club_name"]) != str(table_b[row_index]["club_name"]):
				same = false
	_check(same, "same seed produces the same table")

func _test_club_choice() -> void:
	print("\n[new career club choice]")
	var base := GameState.create_new(1014)
	var picked := GameState.create_new(1014, 3)
	_check(picked.player_club_id == 3 and picked.get_player_league().division == 1, "a new career can start in a chosen first division club")
	var home_picked := GameState.create_new(1014, 20)
	_check(home_picked.player_club_id == 20 and home_picked.get_player_league().division == 2, "a new career can start in a chosen second division club")
	var same_world := true
	for league_index in range(base.leagues.size()):
		var base_league := base.leagues[league_index]
		var picked_league := picked.leagues[league_index]
		for club_index in range(base_league.clubs.size()):
			if base_league.clubs[club_index].overall_rating() != picked_league.clubs[club_index].overall_rating():
				same_world = false
			if base_league.clubs[club_index].players[0].name != picked_league.clubs[club_index].players[0].name:
				same_world = false
	_check(same_world, "choosing a club keeps the generated world of that seed")
	var fallback := GameState.create_new(1014, 999)
	_check(fallback.player_club_id == base.player_club_id, "an unknown club id falls back to the default club")

func _test_career_slots() -> void:
	print("\n[career slots]")
	var dir := "user://golvento_test_careers"
	var legacy_path := "user://golvento_test_legacy.json"
	_wipe_test_careers(dir)
	_remove_test_file(legacy_path)
	var state_a := GameState.create_new(1012)
	state_a.play_next_matchday()
	_check(SaveManager.save_state(state_a, legacy_path), "legacy save file is written")
	_check(SaveManager.migrate_legacy_save(dir, legacy_path), "legacy save moves into the first career slot")
	_check(not FileAccess.file_exists(legacy_path), "legacy save file is removed after migration")
	_check(not SaveManager.migrate_legacy_save(dir, legacy_path), "migration does not run twice")
	var migrated := SaveManager.load_career(1, dir)
	_check(migrated != null and migrated.get_player_league().matchday == 1, "migrated career keeps its progress")
	var state_b := GameState.create_new(1013, 3)
	state_b.play_next_matchday()
	state_b.play_next_matchday()
	_check(SaveManager.save_career(state_b, 2, dir), "second career slot saves")
	var slots := SaveManager.career_slots(dir)
	_check(slots.size() == SaveManager.SLOT_COUNT, "menu lists every career slot")
	if slots.size() == 3:
		var first: Dictionary = slots[0]
		var second: Dictionary = slots[1]
		var third: Dictionary = slots[2]
		var first_state := first["state"] as GameState
		var second_state := second["state"] as GameState
		_check(first_state != null and first_state.player_club_id == state_a.player_club_id, "slot one returns the migrated career")
		_check(second_state != null and second_state.get_player_club().id == 3 and second_state.get_player_league().matchday == 2, "slot two returns the chosen club career")
		_check(third["state"] == null and str(third.get("error", "")) == "missing", "empty slot has no state")
	_check(SaveManager.delete_career(2, dir), "career slot can be deleted")
	_check(SaveManager.load_career(2, dir) == null, "deleted slot is empty")
	_wipe_test_careers(dir)

func _wipe_test_careers(dir: String) -> void:
	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var path := SaveManager.slot_path(slot, dir)
		for suffix in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))

func _test_settings() -> void:
	print("\n[settings]")
	var path := "user://golvento_test_settings.cfg"
	GameSettings.sound_enabled = false
	GameSettings.sound_volume = 0.4
	GameSettings.fullscreen = true
	_check(GameSettings.save_settings(path), "settings file is written")
	GameSettings.sound_enabled = true
	GameSettings.sound_volume = 0.65
	GameSettings.fullscreen = false
	GameSettings.load_settings(path)
	_check(not GameSettings.sound_enabled and is_equal_approx(GameSettings.sound_volume, 0.4) and GameSettings.fullscreen, "settings load back")
	GameSettings.sound_enabled = true
	GameSettings.sound_volume = 0.65
	GameSettings.fullscreen = false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _test_squad_sorting() -> void:
	print("\n[squad sorting]")
	var state := GameState.create_new(1015)
	var view := HomeView.new(state)
	var squad: Array[PlayerData] = []
	for player in state.get_player_club().players:
		squad.append(player)
	view.squad_sort_key = "overall"
	view.squad_sort_ascending = false
	squad.sort_custom(view._compare_players)
	var overall_ok := true
	for index in range(squad.size() - 1):
		if squad[index].overall < squad[index + 1].overall:
			overall_ok = false
	_check(overall_ok, "default squad sort lists the best overall first")
	view.squad_sort_key = "attack"
	view.squad_sort_ascending = false
	squad.sort_custom(view._compare_players)
	var attack_ok := true
	for index in range(squad.size() - 1):
		if squad[index].attack < squad[index + 1].attack:
			attack_ok = false
	_check(attack_ok, "attack sort lists the best attacker first")
	view.squad_sort_key = "defense"
	view.squad_sort_ascending = false
	squad.sort_custom(view._compare_players)
	var defense_ok := true
	for index in range(squad.size() - 1):
		if squad[index].defense < squad[index + 1].defense:
			defense_ok = false
	_check(defense_ok, "defense sort lists the best defender first")
	view.squad_sort_key = "position"
	view.squad_sort_ascending = true
	squad.sort_custom(view._compare_players)
	_check(squad[0].position == "GK" and squad[squad.size() - 1].position == "FW", "position sort starts with keepers and ends with forwards")
	view.squad_sort_key = "age"
	view.squad_sort_ascending = true
	squad.sort_custom(view._compare_players)
	_check(squad[0].age <= squad[squad.size() - 1].age, "age sort lists the youngest first")
	view.free()

func _test_live_pause() -> void:
	print("\n[live match pause]")
	var state := GameState.create_new(1016)
	var setup := state.prepare_player_match()
	var view := MatchView.new(setup)
	root.add_child(view)
	await process_frame
	view._next_chance = (setup["result"] as MatchResult).chances.size()
	view._pass_ball()
	await process_frame
	var ball_before: Vector2 = view._ball.position
	var had_pass := view._pending_pass_index >= 0 and view._ball_busy
	view._on_pause_pressed()
	await create_timer(0.45).timeout
	var pass_held := view._paused and view._ball.position.is_equal_approx(ball_before) and view._pending_pass_index >= 0
	_check(had_pass and pass_held, "pause freezes a pass in flight without losing it")
	var minute_before: float = view._minute
	await create_timer(0.15).timeout
	_check(is_equal_approx(view._minute, minute_before), "pause stops the match clock")
	view._on_pause_pressed()
	await create_timer(0.55).timeout
	_check(not view._ball.position.is_equal_approx(ball_before), "the pass finishes after unpausing")
	var home_club := setup["home"] as ClubData
	var lineup := home_club.starting_eleven()
	var chance := {
		"minute": 10,
		"side": "home",
		"club_id": home_club.id,
		"player": lineup[5].name,
		"player_id": lineup[5].id,
		"assister": lineup[6].name,
		"assister_id": lineup[6].id,
		"defender": "",
		"defender_id": -1,
		"keeper": "",
		"keeper_id": -1,
		"xg": 0.4,
		"outcome": "goal",
	}
	view._paused = false
	view._freeze_timer = 0.0
	view._play_chance_animation("home", "goal", chance)
	await process_frame
	var shooter_index := view._find_player_index("home", lineup[5].id)
	var assister_index := view._find_player_index("home", lineup[6].id)
	_check(shooter_index >= 0 and assister_index >= 0 and shooter_index != assister_index, "chance actors map to the real players")
	var shooter_sprite: Sprite2D = view._players[shooter_index]["sprite"]
	var shooter_before: Vector2 = shooter_sprite.position
	view._on_pause_pressed()
	await create_timer(0.4).timeout
	_check(view._paused and shooter_sprite.position.is_equal_approx(shooter_before), "pause freezes the chance animation")
	view._on_pause_pressed()
	await create_timer(0.4).timeout
	_check(not shooter_sprite.position.is_equal_approx(shooter_before), "the chance animation resumes after unpausing")
	view._freeze_timer = 0.8
	view._on_pause_pressed()
	var freeze_before: float = view._freeze_timer
	await create_timer(0.3).timeout
	_check(is_equal_approx(view._freeze_timer, freeze_before), "pause freezes the celebration timer")
	view._on_pause_pressed()
	await create_timer(0.15).timeout
	_check(view._freeze_timer < freeze_before, "the celebration timer resumes after unpausing")
	root.remove_child(view)
	view.free()

func _test_calibration() -> void:
	print("\n[calibration 10k matches]")
	var league := GameState.create_new(1020).leagues[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var club_count := league.clubs.size()
	var matches := 10000
	var total_goals := 0
	var home_goals := 0
	var away_goals := 0
	var total_shots := 0
	var total_on_target := 0
	var home_wins := 0
	var draws := 0
	var away_wins := 0
	for index in range(matches):
		var home := league.clubs[index % club_count]
		var away := league.clubs[(index + 1 + index % (club_count - 1)) % club_count]
		var result := MatchSimulator.simulate(home, away, rng)
		total_goals += result.home_goals + result.away_goals
		home_goals += result.home_goals
		away_goals += result.away_goals
		if result.home_goals > result.away_goals:
			home_wins += 1
		elif result.home_goals < result.away_goals:
			away_wins += 1
		else:
			draws += 1
		var home_stats: Dictionary = result.stats["home"]
		var away_stats: Dictionary = result.stats["away"]
		total_shots += int(home_stats["shots"]) + int(away_stats["shots"])
		total_on_target += int(home_stats["on_target"]) + int(away_stats["on_target"])
	var goals_per_match := float(total_goals) / float(matches)
	var shots_per_match := float(total_shots) / float(matches)
	var on_target_share := float(total_on_target) / float(total_shots)
	var home_share := float(home_wins) / float(matches)
	var draw_share := float(draws) / float(matches)
	var away_share := float(away_wins) / float(matches)
	print("     10k: goals %.2f | shots %.1f | on target %.2f | home %.2f draw %.2f away %.2f | home goals %.0f away goals %.0f" % [goals_per_match, shots_per_match, on_target_share, home_share, draw_share, away_share, float(home_goals) / float(matches), float(away_goals) / float(matches)])
	_check(goals_per_match > 1.9 and goals_per_match < 3.3, "10k matches average plausible goals (%.2f)" % goals_per_match)
	_check(shots_per_match > 14.0 and shots_per_match < 30.0, "10k matches average plausible shots (%.1f)" % shots_per_match)
	_check(on_target_share > 0.28 and on_target_share < 0.46, "10k matches keep on-target share between 0.28 and 0.46 (%.2f)" % on_target_share)
	_check(home_share > 0.36 and home_share < 0.54 and home_share > away_share, "home advantage stays moderate (home %.2f away %.2f)" % [home_share, away_share])
	_check(draw_share > 0.18 and draw_share < 0.32, "draw share stays plausible (%.2f)" % draw_share)
