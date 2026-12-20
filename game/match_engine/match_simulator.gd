class_name MatchSimulator
extends RefCounted

const MAX_CHANCE_XG := 0.85

static func simulate(home: ClubData, away: ClubData, rng: RandomNumberGenerator) -> MatchResult:
	var result := MatchResult.new()
	var home_lambda := clampf(1.35 + (home.attack_rating() - away.defense_rating()) / 45.0 + 0.20, 0.25, 4.2)
	var away_lambda := clampf(1.15 + (away.attack_rating() - home.defense_rating()) / 45.0, 0.2, 4.0)
	var home_lineup := home.starting_eleven()
	var away_lineup := away.starting_eleven()
	var home_shots := _roll_shots(home, away, true, rng)
	var away_shots := _roll_shots(away, home, false, rng)
	var home_xg := _spread_xg(home_lambda, home_shots, rng)
	var away_xg := _spread_xg(away_lambda, away_shots, rng)
	var chances: Array = []
	for index in range(home_shots):
		chances.append(_build_chance(home, home_lineup, away_lineup, "home", float(home_xg[index]), rng))
	for index in range(away_shots):
		chances.append(_build_chance(away, away_lineup, home_lineup, "away", float(away_xg[index]), rng))
	chances.sort_custom(_sort_chances)
	result.chances = chances
	var home_stats := _empty_stats(home.id)
	var away_stats := _empty_stats(away.id)
	for chance in chances:
		var entry: Dictionary = chance
		var stats: Dictionary = home_stats if str(entry["side"]) == "home" else away_stats
		var outcome := str(entry["outcome"])
		stats["shots"] = int(stats["shots"]) + 1
		stats["xg"] = float(stats["xg"]) + float(entry["xg"])
		if outcome == "goal" or outcome == "save":
			stats["on_target"] = int(stats["on_target"]) + 1
		if outcome == "goal":
			stats["goals"] = int(stats["goals"]) + 1
			result.events.append({
				"minute": int(entry["minute"]),
				"type": "goal",
				"club_id": int(entry["club_id"]),
				"player": str(entry["player"]),
				"player_id": int(entry["player_id"]),
				"assist": str(entry["assister"]),
				"assist_id": int(entry["assister_id"]),
			})
	result.home_goals = int(home_stats["goals"])
	result.away_goals = int(away_stats["goals"])
	var home_possession := clampi(int(round(50.0 + (home.attack_rating() - away.attack_rating()) * 0.35 + float(home_shots - away_shots) * 1.2 + 2.0)), 32, 68)
	home_stats["possession"] = home_possession
	away_stats["possession"] = 100 - home_possession
	for side in [home_stats, away_stats]:
		var side_stats: Dictionary = side
		side_stats["xg"] = snappedf(float(side_stats["xg"]), 0.01)
	result.stats = {"home": home_stats, "away": away_stats}
	return result

static func _poisson(rng: RandomNumberGenerator, mean: float) -> int:
	if mean <= 0.0:
		return 0
	var limit := exp(-mean)
	var product := 1.0
	var count := -1
	while product > limit:
		count += 1
		product *= rng.randf()
	return max(count, 0)

static func _roll_shots(attack: ClubData, defense: ClubData, at_home: bool, rng: RandomNumberGenerator) -> int:
	var mean := 8.8 + (attack.attack_rating() - defense.defense_rating()) * 0.22
	if at_home:
		mean += 0.6
	return clampi(_poisson(rng, clampf(mean, 3.5, 18.0)), 2, 22)

static func _spread_xg(total: float, shots: int, rng: RandomNumberGenerator) -> Array:
	if shots <= 0:
		return []
	var raw: Array = []
	var raw_total := 0.0
	for _index in range(shots):
		var value := rng.randf_range(0.03, 0.14)
		if rng.randf() < 0.22:
			value = rng.randf_range(0.18, 0.45)
		raw.append(value)
		raw_total += value
	var values: Array = []
	for entry in raw:
		values.append(float(entry) * total / raw_total)
	for _pass in range(shots + 2):
		var excess := 0.0
		var free_total := 0.0
		for index in range(shots):
			if float(values[index]) > MAX_CHANCE_XG:
				excess += float(values[index]) - MAX_CHANCE_XG
				values[index] = MAX_CHANCE_XG
			elif float(values[index]) < MAX_CHANCE_XG:
				free_total += float(values[index])
		if excess <= 0.000001 or free_total <= 0.000001:
			break
		for index in range(shots):
			if float(values[index]) < MAX_CHANCE_XG:
				values[index] = float(values[index]) + excess * float(values[index]) / free_total
	var available := 0.0
	for entry in values:
		available += float(entry)
	var cap_units := int(round(MAX_CHANCE_XG * 100.0))
	var target := clampi(int(round(available * 100.0)), shots, cap_units * shots)
	var units: Array[int] = []
	var fractions: Array = []
	var used := 0
	for index in range(shots):
		var exact := clampf(float(values[index]) * 100.0, 0.0, float(cap_units))
		var unit := int(floor(exact))
		units.append(unit)
		fractions.append({"index": index, "fraction": exact - float(unit)})
		used += unit
	fractions.sort_custom(_higher_fraction)
	var missing := target - used
	for entry in fractions:
		var index := int(entry["index"])
		if units[index] == 0:
			units[index] = 1
			missing -= 1
	var smallest := fractions.duplicate()
	smallest.reverse()
	var cursor := 0
	while missing < 0:
		var entry: Dictionary = smallest[cursor % smallest.size()]
		var index := int(entry["index"])
		if units[index] > 1:
			units[index] -= 1
			missing += 1
		cursor += 1
	var progressed := true
	while missing > 0 and progressed:
		progressed = false
		for entry in fractions:
			if missing <= 0:
				break
			var index := int(entry["index"])
			if units[index] < cap_units:
				units[index] += 1
				missing -= 1
				progressed = true
	var result: Array = []
	for unit in units:
		result.append(float(unit) / 100.0)
	return result

static func _higher_fraction(a: Dictionary, b: Dictionary) -> bool:
	return float(a["fraction"]) > float(b["fraction"])

static func _build_chance(club: ClubData, lineup: Array[PlayerData], opponent_lineup: Array[PlayerData], side: String, xg: float, rng: RandomNumberGenerator) -> Dictionary:
	var attackers: Array[PlayerData] = []
	for player in lineup:
		if player.position != "GK":
			attackers.append(player)
	var shooter: PlayerData = _pick_shooter(attackers, rng)
	var assister: PlayerData = null
	if attackers.size() > 1 and shooter != null:
		var helpers: Array[PlayerData] = []
		for player in attackers:
			if player.id != shooter.id:
				helpers.append(player)
		assister = _pick_assister(helpers, rng)
	var keeper: PlayerData = _pick_keeper(opponent_lineup)
	var defender: PlayerData = _pick_defender(opponent_lineup, rng)
	var outcome := _roll_outcome(xg, rng)
	var stored_xg := maxf(snappedf(xg, 0.01), 0.01)
	return {
		"minute": rng.randi_range(1, 90),
		"side": side,
		"club_id": club.id,
		"player": shooter.name if shooter != null else "",
		"player_id": shooter.id if shooter != null else -1,
		"assister": assister.name if assister != null else "",
		"assister_id": assister.id if assister != null else -1,
		"defender": defender.name if defender != null else "",
		"defender_id": defender.id if defender != null else -1,
		"keeper": keeper.name if keeper != null else "",
		"keeper_id": keeper.id if keeper != null else -1,
		"xg": stored_xg,
		"outcome": outcome,
	}

static func _roll_outcome(xg: float, rng: RandomNumberGenerator) -> String:
	var on_target := clampf(maxf(xg + 0.08, 0.30 + 0.45 * xg), 0.0, 0.95)
	var roll := rng.randf()
	if roll < xg:
		return "goal"
	if roll < on_target:
		return "save"
	if roll < on_target + 0.22:
		return "block"
	return "miss"

static func _pick_shooter(shooters: Array[PlayerData], rng: RandomNumberGenerator) -> PlayerData:
	if shooters.is_empty():
		return null
	var total := 0.0
	for player in shooters:
		total += float(maxi(player.attack, 1))
	var roll := rng.randf() * total
	var running := 0.0
	for player in shooters:
		running += float(maxi(player.attack, 1))
		if roll <= running:
			return player
	return shooters[shooters.size() - 1]

static func _pick_assister(helpers: Array[PlayerData], rng: RandomNumberGenerator) -> PlayerData:
	if helpers.is_empty():
		return null
	var total := 0.0
	for player in helpers:
		total += _assist_weight(player)
	var roll := rng.randf() * total
	var running := 0.0
	for player in helpers:
		running += _assist_weight(player)
		if roll <= running:
			return player
	return helpers[helpers.size() - 1]

static func _assist_weight(player: PlayerData) -> float:
	var base := float(maxi(player.attack, 1))
	match player.position:
		"MF":
			return base * 1.3
		"DF":
			return base * 0.9
		"FW":
			return base * 0.85
	return base

static func _pick_keeper(lineup: Array[PlayerData]) -> PlayerData:
	for player in lineup:
		if player.position == "GK":
			return player
	return null

static func _pick_defender(lineup: Array[PlayerData], rng: RandomNumberGenerator) -> PlayerData:
	var defenders: Array[PlayerData] = []
	for player in lineup:
		if player.position == "DF":
			defenders.append(player)
	if defenders.is_empty():
		for player in lineup:
			if player.position != "GK":
				defenders.append(player)
	if defenders.is_empty():
		return null
	return defenders[rng.randi_range(0, defenders.size() - 1)]

static func _sort_chances(a: Dictionary, b: Dictionary) -> bool:
	return int(a["minute"]) < int(b["minute"])

static func _empty_stats(club_id: int) -> Dictionary:
	return {
		"club_id": club_id,
		"shots": 0,
		"on_target": 0,
		"goals": 0,
		"xg": 0.0,
		"possession": 50,
	}
