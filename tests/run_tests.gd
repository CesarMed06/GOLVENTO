extends SceneTree

const TEST_SAVE_PATH := "user://golvento_test_save.json"

var failures := 0
var checks := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_world_generation()
	_test_attributes()
	_test_calendar()
	_test_match_simulation()
	_test_match_timeline()
	_test_defense_rating()
	_test_chance_xg()
	_test_attribute_effects()
	_test_match_seeds()
	_test_live_match_flow()
	_test_full_season()
	_test_table_spread()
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

func _test_attributes() -> void:
	print("\n[attributes]")
	var state := GameState.create_new(1019)
	var in_range := true
	var keepers_best := true
	var finishers := true
	var markers := true
	var scores_ok := true
	var overall_ok := true
	for league in state.leagues:
		for club in league.clubs:
			var gk_goalkeeping := 0
			var outfield_goalkeeping := 0
			var fw_finishing := 0.0
			var df_finishing := 0.0
			var fw_count := 0
			var df_count := 0
			var df_marking := 0.0
			var fw_marking := 0.0
			for player in club.players:
				for key in PlayerData.ATTRIBUTE_KEYS:
					var value := int(player.get(StringName(str(key))))
					if value < 15 or value > 95:
						in_range = false
				if player.position == "GK":
					gk_goalkeeping = maxi(gk_goalkeeping, player.goalkeeping)
				else:
					outfield_goalkeeping = maxi(outfield_goalkeeping, player.goalkeeping)
				if player.position == "FW":
					fw_finishing += player.finishing
					fw_marking += player.marking
					fw_count += 1
				elif player.position == "DF":
					df_finishing += player.finishing
					df_marking += player.marking
					df_count += 1
				if player.attack < 10 or player.attack > 95 or player.defense < 10 or player.defense > 95:
					scores_ok = false
				if player.attack_score() < 10.0 or player.attack_score() > 95.0 or player.defense_score() < 10.0 or player.defense_score() > 95.0:
					scores_ok = false
				if absf(player.weighted_overall() - float(player.overall)) > 1.0:
					overall_ok = false
			if gk_goalkeeping < outfield_goalkeeping + 15:
				keepers_best = false
			if fw_finishing / float(fw_count) < df_finishing / float(df_count) + 6.0:
				finishers = false
			if df_marking / float(df_count) < fw_marking / float(fw_count) + 6.0:
				markers = false
	_check(in_range, "every player attribute stays between 15 and 95")
	_check(keepers_best, "keepers have far better goalkeeping than outfielders in every squad")
	_check(finishers, "forwards finish better than defenders in every squad")
	_check(markers, "defenders mark better than forwards in every squad")
	_check(scores_ok, "attack and defense scores stay in range for every player")
	_check(overall_ok, "stored overall matches the role-weighted attributes")
	var weights_ok := true
	for role in PlayerData.ROLE_WEIGHTS:
		var total := 0.0
		var table: Dictionary = PlayerData.ROLE_WEIGHTS[role]
		for key in table:
			total += float(table[key])
		if absf(total - 1.0) > 0.001:
			weights_ok = false
	_check(weights_ok, "every role weight table adds up to one")
	var keeper_a := _make_test_player(701, "GK", 50, 50)
	keeper_a.goalkeeping = 90
	var keeper_b := _make_test_player(702, "GK", 50, 50)
	keeper_b.passing = 90
	keeper_b.pace = 90
	_check(keeper_a.weighted_overall() > keeper_b.weighted_overall() + 15.0, "goalkeeping dominates the overall rating of a keeper")
	var striker := _make_test_player(703, "FW", 50, 50)
	striker.role = "DC"
	striker.finishing = 90
	var stopper := _make_test_player(704, "DF", 50, 50)
	stopper.role = "DFC"
	stopper.finishing = 90
	_check(striker.weighted_overall() > stopper.weighted_overall() + 8.0, "the same finishing boosts a striker more than a defender")
	var legacy := {"id": 900, "name": "Old Save", "age": 24, "position": "FW", "role": "DC", "attack": 82, "defense": 40, "overall": 72, "potential": 80}
	var derived := PlayerData.from_dict(legacy)
	_check(derived.finishing > derived.tackling + 15 and derived.finishing >= 60 and derived.finishing <= 95 and derived.goalkeeping <= 60, "old saves without attributes derive sensible values from attack and defense")
	var legacy_keeper := {"id": 901, "name": "Old Keeper", "age": 30, "position": "GK", "role": "POR", "attack": 30, "defense": 85, "overall": 70, "potential": 72}
	var derived_keeper := PlayerData.from_dict(legacy_keeper)
	_check(derived_keeper.goalkeeping >= 70 and derived_keeper.goalkeeping > derived_keeper.finishing + 30, "old keepers derive high goalkeeping")
	var legacy_mid := {"id": 902, "name": "Old Mid", "age": 33, "position": "MF", "role": "MC", "attack": 70, "defense": 65, "overall": 68, "potential": 68}
	var derived_mid := PlayerData.from_dict(legacy_mid)
	_check(derived_mid.passing >= derived_mid.finishing and derived_mid.stamina <= 68 and derived_mid.goalkeeping <= 60, "old midfielders derive passing and age-adjusted stamina")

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
	var rich_ok := true
	var passes_total := 0
	var shots_total := 0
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
			var other: Dictionary = away_stats if stats == home_stats else home_stats
			if int(stats["shots"]) < int(stats["on_target"]) or int(stats["on_target"]) < int(stats["goals"]):
				stats_ok = false
			if float(stats["xg"]) <= 0.0:
				stats_ok = false
			shots_total += int(stats["shots"])
			passes_total += int(stats["passes"])
			total_on_target += int(stats["on_target"])
			if int(stats["goals"]) != result.home_goals and stats == home_stats:
				stats_ok = false
			if int(stats["goals"]) != result.away_goals and stats == away_stats:
				stats_ok = false
			if int(stats["on_target"]) != int(stats["goals"]) + int(other["saves"]):
				rich_ok = false
			if int(stats["shots"]) != int(stats["goals"]) + int(other["saves"]) + int(other["blocks"]) + int(stats["off_target"]):
				rich_ok = false
			if int(stats["passes_completed"]) > int(stats["passes"]) or int(stats["passes"]) < 100:
				rich_ok = false
			if int(stats["dribbles_won"]) > int(stats["dribbles"]) or int(stats["tackles_won"]) > int(stats["tackles"]):
				rich_ok = false
			if int(stats["duels"]) != int(stats["dribbles"]) + int(stats["tackles"]) or int(stats["duels_won"]) != int(stats["dribbles_won"]) + int(stats["tackles_won"]):
				rich_ok = false
			if int(stats["fouls"]) < int(stats["yellow"]) + int(stats["red"]):
				rich_ok = false
			for key in ["shots", "on_target", "goals", "off_target", "passes", "passes_completed", "dribbles", "dribbles_won", "tackles", "tackles_won", "interceptions", "clearances", "blocks", "saves", "duels", "duels_won", "fouls", "yellow", "red", "corners", "offsides"]:
				if int(stats[key]) < 0:
					rich_ok = false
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
			if float(entry["xg"]) <= 0.0 or float(entry["xg"]) > MatchEngine.MAX_CHANCE_XG + 0.0001:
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
	var on_target_ratio := float(total_on_target) / maxf(1.0, float(shots_total))
	_check(average > 1.6 and average < 3.6, "average goals per match are plausible (%.2f)" % average)
	_check(max_goals <= 12, "no absurd scorelines")
	_check(events_ok, "goal events match the score and minutes are valid")
	_check(stats_ok, "shots, shots on target and goals are ordered and match the score")
	_check(chances_ok, "chances match the shot count and have valid outcomes")
	_check(possession_ok, "possession stays between 32 and 68 and adds up to 100")
	_check(xg_ok, "team xG equals the sum of the chance xG")
	_check(on_target_ratio >= 0.28 and on_target_ratio <= 0.46, "between 28 and 46 percent of shots are on target (%.2f)" % on_target_ratio)
	_check(actors_ok, "every chance and goal names a shooter, assister, defender and keeper from the right squads")
	_check(rich_ok, "passes, duels, shots and cards add up from real events in every match")
	_check(passes_total / 500 >= 700 and passes_total / 500 <= 1100, "teams attempt a realistic number of passes per match (%d)" % (passes_total / 500))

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
	if position == "GK":
		player.goalkeeping = defense
		player.marking = defense
		player.tackling = defense
	else:
		player.marking = defense
		player.tackling = defense
		player.pace = defense
		player.stamina = defense
		player.finishing = attack
		player.passing = attack
		player.dribbling = attack
	return player

func _test_match_timeline() -> void:
	print("\n[match timeline]")
	var league := GameState.create_new(1026).leagues[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var structure_ok := true
	var shots_ok := true
	var cards_ok := true
	var counts_ok := true
	var actors_ok := true
	var events_ok := true
	for match_index in range(120):
		var home := league.clubs[match_index % 12]
		var away := league.clubs[(match_index + 5) % 12]
		if away.id == home.id:
			away = league.clubs[(match_index + 6) % 12]
		var result := MatchSimulator.simulate(home, away, rng)
		var timeline: Array = result.timeline
		if timeline.is_empty():
			structure_ok = false
			continue
		var first: Dictionary = timeline[0]
		var last: Dictionary = timeline[timeline.size() - 1]
		if str(first["type"]) != "kickoff" or int(first["minute"]) != 0 or str(last["type"]) != "fulltime" or int(last["minute"]) != 90:
			structure_ok = false
		var halftime_seen := false
		var previous_minute := 0
		var shot_entries: Array = []
		var card_counts := {home.id: {"yellow": 0, "red": 0}, away.id: {"yellow": 0, "red": 0}}
		var corner_counts := {home.id: 0, away.id: 0}
		var foul_counts := {home.id: 0, away.id: 0}
		var offside_counts := {home.id: 0, away.id: 0}
		var goal_shots := 0
		for entry in timeline:
			var event: Dictionary = entry
			var minute := int(event["minute"])
			if minute < 0 or minute > 90 or minute < previous_minute:
				structure_ok = false
			previous_minute = minute
			var type := str(event["type"])
			if type == "halftime":
				halftime_seen = true
			if type == "kickoff" or type == "halftime" or type == "fulltime":
				continue
			var club_id := int(event.get("club_id", -1))
			if club_id != home.id and club_id != away.id:
				structure_ok = false
				continue
			var club: ClubData = home if club_id == home.id else away
			var player_id := int(event.get("player_id", -1))
			var player := _find_player(club, player_id)
			if player == null:
				actors_ok = false
			match type:
				"shot":
					shot_entries.append(event)
					if str(event.get("outcome", "")) == "goal":
						goal_shots += 1
				"yellow":
					card_counts[club_id]["yellow"] += 1
				"red":
					card_counts[club_id]["red"] += 1
				"corner":
					corner_counts[club_id] += 1
				"foul":
					foul_counts[club_id] += 1
				"offside":
					offside_counts[club_id] += 1
				"clearance":
					pass
				_:
					structure_ok = false
		if not halftime_seen:
			structure_ok = false
		if shot_entries.size() != result.chances.size():
			shots_ok = false
		else:
			for index in range(shot_entries.size()):
				var timeline_shot: Dictionary = shot_entries[index]
				var chance: Dictionary = result.chances[index]
				if int(timeline_shot["minute"]) != int(chance["minute"]) or str(timeline_shot["outcome"]) != str(chance["outcome"]) or absf(float(timeline_shot["xg"]) - float(chance["xg"])) > 0.001 or int(timeline_shot["player_id"]) != int(chance["player_id"]) or str(timeline_shot["side"]) != str(chance["side"]):
					shots_ok = false
		if goal_shots != result.home_goals + result.away_goals or result.events.size() != goal_shots:
			events_ok = false
		for club_id in [home.id, away.id]:
			var stats: Dictionary = result.stats["home"] if club_id == home.id else result.stats["away"]
			if int(stats["yellow"]) != int(card_counts[club_id]["yellow"]) or int(stats["red"]) != int(card_counts[club_id]["red"]):
				cards_ok = false
			if int(stats["corners"]) != int(corner_counts[club_id]) or int(stats["fouls"]) != int(foul_counts[club_id]) or int(stats["offsides"]) != int(offside_counts[club_id]):
				counts_ok = false
	_check(structure_ok, "timeline runs from kickoff to fulltime with ordered minutes and known event types")
	_check(shots_ok, "every chance appears in the timeline with the same minute, scorer, xG and outcome")
	_check(events_ok, "timeline goals match the score and the goal events")
	_check(cards_ok, "yellow and red cards in the timeline match the card stats")
	_check(counts_ok, "corners, fouls and offsides in the timeline match the stats")
	_check(actors_ok, "every timeline event names a player from the right squad")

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
		var keepers: Array[float] = []
		var defenders: Array[float] = []
		for player in sample.players:
			if player.position == "GK":
				keepers.append(float(player.goalkeeping))
			elif player.position == "DF":
				defenders.append(player.defensive_value())
		keepers.sort()
		defenders.sort()
		var expected := float(keepers[keepers.size() - 1])
		for index in range(4):
			expected += float(defenders[defenders.size() - 1 - index])
		expected /= 5.0
		if absf(sample.defense_rating() - expected) > 0.01:
			matches = false
	_check(matches, "defense rating is the best keeper plus the best four defenders")
	var attack_values: Array[float] = []
	for player in league.clubs[0].players:
		if player.position != "GK":
			attack_values.append(player.attacking_value())
	attack_values.sort()
	var expected_attack := 0.0
	for index in range(8):
		expected_attack += float(attack_values[attack_values.size() - 1 - index])
	expected_attack /= 8.0
	_check(absf(league.clubs[0].attack_rating() - expected_attack) < 0.01, "attack rating uses the eight best attacking values")

func _test_chance_xg() -> void:
	print("\n[chance xg]")
	var league := GameState.create_new(1024).leagues[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var capped := true
	var positive := true
	var total_ok := true
	var samples := {}
	var all_sum := 0.0
	var all_count := 0
	for match_index in range(300):
		var home := league.clubs[match_index % 12]
		var away := league.clubs[(match_index + 3) % 12]
		var result := MatchSimulator.simulate(home, away, rng)
		for side in ["home", "away"]:
			var chance_sum := 0.0
			for chance in result.chances:
				var entry: Dictionary = chance
				if str(entry["side"]) != side:
					continue
				var xg := float(entry["xg"])
				chance_sum += xg
				all_sum += xg
				all_count += 1
				if xg > MatchEngine.MAX_CHANCE_XG + 0.0001:
					capped = false
				if xg < 0.01:
					positive = false
				var scenario := str(entry.get("scenario", "open"))
				var bucket := "open"
				if scenario == "long":
					bucket = "long"
				elif scenario == "free_kick":
					bucket = "free_kick"
				elif scenario == "open":
					bucket = "open"
				else:
					bucket = "header"
				if not samples.has(bucket):
					samples[bucket] = {"sum": 0.0, "count": 0}
				var sample: Dictionary = samples[bucket]
				sample["sum"] = float(sample["sum"]) + xg
				sample["count"] = int(sample["count"]) + 1
			var side_stats: Dictionary = result.stats[side]
			if absf(chance_sum - float(side_stats["xg"])) > 0.011:
				total_ok = false
	var avg_open := float((samples["open"] as Dictionary)["sum"]) / maxf(1.0, float((samples["open"] as Dictionary)["count"]))
	var avg_header := float((samples["header"] as Dictionary)["sum"]) / maxf(1.0, float((samples["header"] as Dictionary)["count"]))
	var avg_long := float((samples["long"] as Dictionary)["sum"]) / maxf(1.0, float((samples["long"] as Dictionary)["count"]))
	var avg_all := all_sum / maxf(1.0, float(all_count))
	_check(capped, "no chance goes above the 0.85 xg cap")
	_check(positive, "every chance keeps at least 0.01 xg")
	_check(total_ok, "team xg equals the sum of its chance xg for every match")
	_check(avg_open > avg_long * 1.8 and avg_header > avg_long * 1.4 and avg_open > avg_header, "open chances are worth more than headers, and headers more than long shots (%.3f / %.3f / %.3f)" % [avg_open, avg_header, avg_long])
	_check(avg_all > 0.06 and avg_all < 0.16, "an average chance is worth a realistic amount of xg (%.3f)" % avg_all)

func _synthetic_team(club_id: int, boosts: Dictionary, groups: Array) -> ClubData:
	var club := ClubData.new()
	club.id = club_id
	club.name = "Synthetic %d" % club_id
	var plan := ["GK", "DF", "DF", "DF", "DF", "MF", "MF", "MF", "MF", "FW", "FW"]
	for index in range(11):
		var player := PlayerData.new()
		player.id = club_id * 100 + index
		player.name = "Syn %d %d" % [club_id, index]
		player.position = plan[index]
		player.role = str(PlayerData.LINE_ROLES[plan[index]])
		for key in PlayerData.ATTRIBUTE_KEYS:
			player.set(StringName(str(key)), 60)
		if plan[index] in groups:
			for key in boosts:
				player.set(StringName(str(key)), int(boosts[key]))
		player.attack = 60
		player.defense = 60
		player.overall = 60
		player.potential = 60
		club.players.append(player)
	return club

func _duel_totals() -> Dictionary:
	return {"goals": 0, "xg": 0.0, "xg_against": 0.0, "passes": 0.0, "passes_completed": 0.0, "dribbles": 0.0, "dribbles_won": 0.0}

func _add_duel(entry: Dictionary, result: MatchResult, side: String) -> void:
	var stats: Dictionary = result.stats[side]
	var other: Dictionary = result.stats["away" if side == "home" else "home"]
	entry["goals"] = int(entry["goals"]) + int(stats["goals"])
	entry["xg"] = float(entry["xg"]) + float(stats["xg"])
	entry["xg_against"] = float(entry["xg_against"]) + float(other["xg"])
	entry["passes"] = float(entry["passes"]) + float(stats["passes"])
	entry["passes_completed"] = float(entry["passes_completed"]) + float(stats["passes_completed"])
	entry["dribbles"] = float(entry["dribbles"]) + float(stats["dribbles"])
	entry["dribbles_won"] = float(entry["dribbles_won"]) + float(stats["dribbles_won"])

func _duel(a: ClubData, b: ClubData, matches: int, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var totals := {"a": _duel_totals(), "b": _duel_totals()}
	for index in range(matches):
		var a_home := index % 2 == 0
		var home: ClubData = a if a_home else b
		var away: ClubData = b if a_home else a
		var result := MatchSimulator.simulate(home, away, rng)
		_add_duel(totals["a" if a_home else "b"], result, "home")
		_add_duel(totals["b" if a_home else "a"], result, "away")
	return totals

func _test_attribute_effects() -> void:
	print("\n[attribute effects]")
	var base := _synthetic_team(1, {}, [])
	var matches := 240
	var finishers := _duel(_synthetic_team(2, {"finishing": 85}, ["FW", "MF"]), base, matches, 501)
	_check(int(finishers["a"]["goals"]) > int(finishers["b"]["goals"]) * 1.25 and float(finishers["a"]["xg"]) > float(finishers["b"]["xg"]) * 1.3, "better finishing produces more goals and xG (%d vs %d)" % [int(finishers["a"]["goals"]), int(finishers["b"]["goals"])])
	var keepers := _duel(_synthetic_team(3, {"goalkeeping": 88}, ["GK"]), base, matches, 502)
	_check(int(keepers["b"]["goals"]) < int(keepers["a"]["goals"]) * 0.85, "a better goalkeeper concedes fewer goals (%d vs %d)" % [int(keepers["b"]["goals"]), int(keepers["a"]["goals"])])
	var passers := _duel(_synthetic_team(4, {"passing": 85}, ["DF", "MF", "FW"]), base, matches, 503)
	var a_accuracy := float(passers["a"]["passes_completed"]) / maxf(1.0, float(passers["a"]["passes"]))
	var b_accuracy := float(passers["b"]["passes_completed"]) / maxf(1.0, float(passers["b"]["passes"]))
	_check(a_accuracy > b_accuracy + 0.02 and float(passers["a"]["passes_completed"]) > float(passers["b"]["passes_completed"]) * 1.05, "better passing completes more passes (%.3f vs %.3f)" % [a_accuracy, b_accuracy])
	var dribblers := _duel(_synthetic_team(5, {"dribbling": 85}, ["MF", "FW"]), base, matches, 504)
	_check(float(dribblers["a"]["dribbles_won"]) > float(dribblers["b"]["dribbles_won"]) * 1.08, "better dribblers win more one-on-ones (%.0f vs %.0f)" % [float(dribblers["a"]["dribbles_won"]), float(dribblers["b"]["dribbles_won"])])
	var defenders := _duel(_synthetic_team(6, {"marking": 85, "tackling": 85}, ["DF", "MF"]), base, matches, 505)
	_check(float(defenders["a"]["xg_against"]) < float(defenders["b"]["xg_against"]) * 0.8, "better markers and tacklers concede less xG (%.1f vs %.1f)" % [float(defenders["a"]["xg_against"]), float(defenders["b"]["xg_against"])])
	var fresh := _synthetic_team(7, {"stamina": 95}, ["GK", "DF", "MF", "FW"])
	var tired := _synthetic_team(8, {"stamina": 35}, ["GK", "DF", "MF", "FW"])
	var stamina := _duel(fresh, tired, matches, 506)
	_check(int(stamina["a"]["goals"]) > int(stamina["b"]["goals"]) * 1.2, "better stamina keeps a team stronger over ninety minutes (%d vs %d)" % [int(stamina["a"]["goals"]), int(stamina["b"]["goals"])])

func _test_match_seeds() -> void:
	print("\n[match seeds]")
	var a := MatchSimulator.match_rng(500, 1, 1, 0, 3, 7)
	var b := MatchSimulator.match_rng(500, 1, 1, 0, 3, 7)
	_check(a.seed == b.seed, "same match details produce the same seed")
	_check(MatchSimulator.match_rng(500, 2, 1, 0, 3, 7).seed != a.seed and MatchSimulator.match_rng(500, 1, 2, 0, 3, 7).seed != a.seed and MatchSimulator.match_rng(500, 1, 1, 1, 3, 7).seed != a.seed, "season, division and matchday change the seed")
	_check(MatchSimulator.match_rng(501, 1, 1, 0, 3, 7).seed != a.seed and MatchSimulator.match_rng(500, 1, 1, 0, 7, 3).seed != a.seed, "world seed and clubs change the seed")
	var league := GameState.create_new(1022).leagues[0]
	var home := league.clubs[0]
	var away := league.clubs[1]
	var first := MatchSimulator.simulate(home, away, MatchSimulator.match_rng(1022, 1, 1, 0, home.id, away.id))
	var second := MatchSimulator.simulate(home, away, MatchSimulator.match_rng(1022, 1, 1, 0, home.id, away.id))
	var identical := first.home_goals == second.home_goals and first.away_goals == second.away_goals and first.chances.size() == second.chances.size()
	if identical:
		for index in range(first.chances.size()):
			var ca: Dictionary = first.chances[index]
			var cb: Dictionary = second.chances[index]
			if int(ca["minute"]) != int(cb["minute"]) or str(ca["outcome"]) != str(cb["outcome"]) or absf(float(ca["xg"]) - float(cb["xg"])) > 0.001 or int(ca["player_id"]) != int(cb["player_id"]):
				identical = false
	_check(identical, "replaying a match seed reproduces the same chances")
	var career_a := GameState.create_new(1023, 1)
	var career_b := GameState.create_new(1023, 14)
	career_a.play_next_matchday()
	career_b.play_next_matchday()
	var untouched := career_a.last_results.size() == career_b.last_results.size() and career_a.last_results.size() == 12
	if untouched:
		for index in range(career_a.last_results.size()):
			var ra: Dictionary = career_a.last_results[index]
			var rb: Dictionary = career_b.last_results[index]
			if int(ra["home_id"]) != int(rb["home_id"]) or int(ra["away_id"]) != int(rb["away_id"]) or int(ra["home_goals"]) != int(rb["home_goals"]) or int(ra["away_goals"]) != int(rb["away_goals"]):
				untouched = false
			if float((ra["stats"]["home"] as Dictionary)["xg"]) != float((rb["stats"]["home"] as Dictionary)["xg"]) or int((ra["stats"]["home"] as Dictionary)["passes"]) != int((rb["stats"]["home"] as Dictionary)["passes"]):
				untouched = false
	_check(untouched, "every match in a matchday has its own seed (player club choice does not shift other results)")

func _test_live_match_flow() -> void:
	print("\n[live match flow]")
	var direct := GameState.create_new(1007)
	var live := GameState.create_new(1007)
	var untouched := true
	var same_live_result := true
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
		if result.timeline.is_empty():
			untouched = false
		live.complete_player_match(result)
		direct.play_next_matchday()
		var setup_home := setup["home"] as ClubData
		var setup_away := setup["away"] as ClubData
		var matching_entry := {}
		for entry in direct.last_results:
			var row: Dictionary = entry
			if int(row["division"]) == int(setup["division"]) and int(row["home_id"]) == setup_home.id and int(row["away_id"]) == setup_away.id:
				matching_entry = row
				break
		if matching_entry.is_empty():
			same_live_result = false
		elif int(matching_entry["home_goals"]) != result.home_goals or int(matching_entry["away_goals"]) != result.away_goals:
			same_live_result = false
		elif float((matching_entry["stats"]["home"] as Dictionary)["xg"]) != float(result.stats["home"]["xg"]) or int((matching_entry["stats"]["home"] as Dictionary)["passes"]) != int(result.stats["home"]["passes"]) or int((matching_entry["stats"]["away"] as Dictionary)["shots"]) != int(result.stats["away"]["shots"]):
			same_live_result = false
		guard += 1
	_check(untouched, "preparing a live match does not change the state")
	_check(same_live_result, "the prepared live match equals the simulated fixture")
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

func _test_table_spread() -> void:
	print("\n[top vs bottom]")
	var state := GameState.create_new(1025)
	var league := state.get_league(1)
	var rated: Array = []
	for club in league.clubs:
		rated.append({"id": club.id, "rating": club.overall_rating()})
	rated.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["rating"]) > float(y["rating"]))
	var top_ids := {}
	var bottom_ids := {}
	for index in range(4):
		top_ids[int((rated[index] as Dictionary)["id"])] = true
		bottom_ids[int((rated[rated.size() - 1 - index] as Dictionary)["id"])] = true
	var seasons := 10
	var top_rank := 0.0
	var bottom_rank := 0.0
	var top_points := 0.0
	var bottom_points := 0.0
	var champions_top := 0
	var consistent := true
	var goals_total := 0
	var matches_total := 0
	for _season in range(seasons):
		while not state.is_season_finished():
			state.play_next_matchday()
		var table := league.standings_table()
		for index in range(table.size()):
			var row: Dictionary = table[index]
			var club_id := int(row["club_id"])
			if int(row["points"]) != int(row["won"]) * 3 + int(row["drawn"]) or int(row["played"]) != 22:
				consistent = false
			if top_ids.has(club_id):
				top_rank += float(index + 1)
				top_points += float(row["points"])
				if index == 0:
					champions_top += 1
			if bottom_ids.has(club_id):
				bottom_rank += float(index + 1)
				bottom_points += float(row["points"])
		for entry in state.last_results:
			var result_entry: Dictionary = entry
			goals_total += int(result_entry["home_goals"]) + int(result_entry["away_goals"])
			matches_total += 1
		state.reset_season()
	var sample := 4.0 * float(seasons)
	var goals_per_match := float(goals_total) / float(maxi(matches_total, 1))
	_check(consistent, "every table stays consistent across seasons")
	_check(top_rank / sample < bottom_rank / sample - 3.0, "the best-rated clubs finish well above the weakest over ten seasons (%.2f vs %.2f)" % [top_rank / sample, bottom_rank / sample])
	_check(top_points / sample > bottom_points / sample + 8.0, "the best-rated clubs take clearly more points than the weakest (%.1f vs %.1f)" % [top_points / sample, bottom_points / sample])
	_check(champions_top >= 7, "the champion comes from the top-rated group in at least seven of ten seasons (%d)" % champions_top)
	_check(goals_per_match > 1.8 and goals_per_match < 3.6, "goals per match stay stable across seasons (%.2f)" % goals_per_match)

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
		var attributes_ok := true
		for league in state.leagues:
			var loaded_league := loaded.get_league(league.division)
			for club in league.clubs:
				var loaded_club := loaded_league.get_club(club.id)
				for index in range(club.players.size()):
					if club.players[index].role_code() != loaded_club.players[index].role_code():
						roles_ok = false
					for key in PlayerData.ATTRIBUTE_KEYS:
						if int(club.players[index].get(StringName(str(key)))) != int(loaded_club.players[index].get(StringName(str(key)))):
							attributes_ok = false
				if league.standings[club.id]["form"] != loaded_league.standings[club.id]["form"]:
					form_ok = false
		_check(roles_ok, "player roles survive the roundtrip")
		_check(form_ok, "team form survives the roundtrip")
		_check(attributes_ok, "player attributes survive the roundtrip")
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
					for key in PlayerData.ATTRIBUTE_KEYS:
						player_dict.erase(key)
		var legacy := GameState.from_dict(legacy_data)
		var legacy_ok := legacy != null
		if legacy != null:
			for league in legacy.leagues:
				for club in league.clubs:
					for player in club.players:
						if player.role_code() == "" or player.role_name() == "":
							legacy_ok = false
						if player.goalkeeping < 10 or player.goalkeeping > 95 or player.finishing < 15 or player.finishing > 95 or player.stamina < 15:
							legacy_ok = false
						if player.position == "GK" and player.goalkeeping < 40:
							legacy_ok = false
					if not (league.standings[club.id] as Dictionary).has("form"):
						legacy_ok = false
		_check(legacy_ok, "old saves without roles, form or attributes still load")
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
	payload["leagues"][0]["clubs"][0]["players"][0]["finishing"] = "high"
	_write_text(base, JSON.stringify(payload))
	var bad_attribute := SaveManager.load_state_report(base)
	_check(bad_attribute["state"] == null and str(bad_attribute["error"]) == "invalid", "saves with a non-numeric attribute are rejected")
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
	var next_season := GameState.create_new(1006)
	while not next_season.is_season_finished():
		next_season.play_next_matchday()
	var last_before: int = int((next_season.last_results[0] as Dictionary)["home_goals"])
	next_season.reset_season()
	next_season.play_next_matchday()
	var different := false
	for entry in next_season.last_results:
		var row: Dictionary = entry
		if int(row["matchday"]) == 0 and int(row["home_goals"]) != int(last_before):
			different = true
	_check(different or int((next_season.last_results[0] as Dictionary)["home_goals"]) != int((next_season.last_results[1] as Dictionary)["home_goals"]), "a new season uses new match seeds")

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
	view._next_timeline = (setup["result"] as MatchResult).timeline.size()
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
	print("\n[calibration 2k matches]")
	var league := GameState.create_new(1020).leagues[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var club_count := league.clubs.size()
	var matches := 2000
	var keys := ["goals", "shots", "on_target", "xg", "off_target", "passes", "passes_completed", "dribbles", "dribbles_won", "tackles", "tackles_won", "interceptions", "clearances", "blocks", "saves", "duels", "fouls", "yellow", "red", "corners", "offsides"]
	var totals := {}
	for key in keys:
		totals[key] = 0.0
	var home_wins := 0
	var draws := 0
	var away_wins := 0
	var possession_home := 0.0
	for index in range(matches):
		var home := league.clubs[index % club_count]
		var away := league.clubs[(index + 1 + index % (club_count - 1)) % club_count]
		var result := MatchSimulator.simulate(home, away, rng)
		if result.home_goals > result.away_goals:
			home_wins += 1
		elif result.home_goals < result.away_goals:
			away_wins += 1
		else:
			draws += 1
		for side in ["home", "away"]:
			var stats: Dictionary = result.stats[side]
			for key in keys:
				totals[key] = float(totals[key]) + float(stats[key])
			if side == "home":
				possession_home += float(stats["possession"])
	var n := float(matches)
	var goals_per_match := float(totals["goals"]) / n
	var shots_per_match := float(totals["shots"]) / n
	var on_target_share := float(totals["on_target"]) / float(totals["shots"])
	var home_share := float(home_wins) / n
	var draw_share := float(draws) / n
	var away_share := float(away_wins) / n
	var xg_per_match := float(totals["xg"]) / n
	var pass_share := float(totals["passes_completed"]) / float(totals["passes"])
	print("     2k: goals %.2f | shots %.1f | on target %.2f | xg %.2f | home %.2f draw %.2f away %.2f | passes %.0f (%.0f%%) | dribbles %.1f | tackles %.1f | fouls %.1f | cards %.1f/%.2f | corners %.1f | offsides %.1f | saves %.1f" % [goals_per_match, shots_per_match, on_target_share, xg_per_match, home_share, draw_share, away_share, float(totals["passes"]) / n, pass_share * 100.0, float(totals["dribbles"]) / n, float(totals["tackles"]) / n, float(totals["fouls"]) / n, float(totals["yellow"]) / n, float(totals["red"]) / n, float(totals["corners"]) / n, float(totals["offsides"]) / n, float(totals["saves"]) / n])
	_check(goals_per_match > 2.0 and goals_per_match < 3.2, "2k matches average plausible goals (%.2f)" % goals_per_match)
	_check(shots_per_match > 18.0 and shots_per_match < 32.0, "2k matches average plausible shots (%.1f)" % shots_per_match)
	_check(on_target_share > 0.30 and on_target_share < 0.44, "2k matches keep on-target share between 0.30 and 0.44 (%.2f)" % on_target_share)
	_check(home_share > 0.38 and home_share < 0.54 and home_share > away_share, "home advantage stays moderate (home %.2f away %.2f)" % [home_share, away_share])
	_check(draw_share > 0.18 and draw_share < 0.32, "draw share stays plausible (%.2f)" % draw_share)
	_check(absf(xg_per_match - goals_per_match) / goals_per_match < 0.08, "team xG tracks real goals over the long run (%.2f vs %.2f)" % [xg_per_match, goals_per_match])
	_check(float(totals["passes"]) / n > 750.0 and float(totals["passes"]) / n < 1050.0, "2k matches average realistic passes (%.0f)" % (float(totals["passes"]) / n))
	_check(pass_share > 0.72 and pass_share < 0.88, "pass completion stays realistic (%.2f)" % pass_share)
	_check(float(totals["dribbles"]) / n > 24.0 and float(totals["dribbles"]) / n < 70.0 and float(totals["dribbles_won"]) < float(totals["dribbles"]), "dribbles and duels are plausible (%.1f per match)" % (float(totals["dribbles"]) / n))
	_check(float(totals["tackles"]) / n > 24.0 and float(totals["tackles"]) / n < 70.0 and float(totals["tackles_won"]) < float(totals["tackles"]), "tackles are plausible (%.1f per match)" % (float(totals["tackles"]) / n))
	_check(float(totals["interceptions"]) / n > 8.0 and float(totals["interceptions"]) / n < 32.0, "interceptions are plausible (%.1f per match)" % (float(totals["interceptions"]) / n))
	_check(float(totals["fouls"]) / n > 15.0 and float(totals["fouls"]) / n < 30.0, "fouls are plausible (%.1f per match)" % (float(totals["fouls"]) / n))
	_check(float(totals["yellow"]) / n > 2.0 and float(totals["yellow"]) / n < 5.5 and float(totals["red"]) / n < 0.45, "cards are plausible (%.2f yellow, %.2f red per match)" % [float(totals["yellow"]) / n, float(totals["red"]) / n])
	_check(float(totals["corners"]) / n > 6.0 and float(totals["corners"]) / n < 14.0, "corners are plausible (%.1f per match)" % (float(totals["corners"]) / n))
	_check(float(totals["offsides"]) / n > 1.5 and float(totals["offsides"]) / n < 6.0, "offsides are plausible (%.1f per match)" % (float(totals["offsides"]) / n))
	_check(float(totals["saves"]) / n > 4.0 and float(totals["saves"]) / n < 11.0 and float(totals["blocks"]) / n < 10.0, "saves and blocks are plausible (%.1f saves, %.1f blocks per match)" % [float(totals["saves"]) / n, float(totals["blocks"]) / n])
	_check(possession_home / n > 50.0 and possession_home / n < 56.0, "the home side averages a small possession edge (%.1f)" % (possession_home / n))
