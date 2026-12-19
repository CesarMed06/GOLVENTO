class_name MatchSimulator
extends RefCounted

static func simulate(home: ClubData, away: ClubData, rng: RandomNumberGenerator) -> MatchResult:
	var result := MatchResult.new()
	var home_lambda := clampf(1.35 + (home.attack_rating() - away.defense_rating()) / 45.0 + 0.25, 0.25, 4.2)
	var away_lambda := clampf(1.15 + (away.attack_rating() - home.defense_rating()) / 45.0, 0.2, 4.0)
	var home_shots := _roll_shots(home, away, true, rng)
	var away_shots := _roll_shots(away, home, false, rng)
	var home_xg := _spread_xg(home_lambda, home_shots, rng)
	var away_xg := _spread_xg(away_lambda, away_shots, rng)
	var chances: Array = []
	for index in range(home_shots):
		chances.append(_build_chance(home, "home", float(home_xg[index]), rng))
	for index in range(away_shots):
		chances.append(_build_chance(away, "away", float(away_xg[index]), rng))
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
		mean += 0.9
	return clampi(_poisson(rng, clampf(mean, 3.5, 18.0)), 2, 22)

static func _spread_xg(total: float, shots: int, rng: RandomNumberGenerator) -> Array:
	var raw: Array = []
	var raw_total := 0.0
	for _index in range(shots):
		var value := rng.randf_range(0.03, 0.14)
		if rng.randf() < 0.22:
			value = rng.randf_range(0.18, 0.45)
		raw.append(value)
		raw_total += value
	var values: Array = []
	var scale := total / raw_total
	for entry in raw:
		values.append(minf(float(entry) * scale, 0.85))
	return values

static func _build_chance(club: ClubData, side: String, xg: float, rng: RandomNumberGenerator) -> Dictionary:
	var shooters: Array[PlayerData] = []
	for player in club.players:
		if player.position != "GK":
			shooters.append(player)
	var shooter: PlayerData = null
	if not shooters.is_empty():
		shooter = _pick_shooter(shooters, rng)
	var outcome := "miss"
	if rng.randf() < xg:
		outcome = "goal"
	elif rng.randf() < clampf(0.55 + xg, 0.55, 0.9):
		outcome = "save"
	elif rng.randf() < 0.45:
		outcome = "block"
	var stored_xg := maxf(snappedf(xg, 0.01), 0.01)
	return {
		"minute": rng.randi_range(1, 90),
		"side": side,
		"club_id": club.id,
		"player": shooter.name if shooter != null else "",
		"xg": stored_xg,
		"outcome": outcome,
	}

static func _pick_shooter(shooters: Array[PlayerData], rng: RandomNumberGenerator) -> PlayerData:
	var total := 0
	for player in shooters:
		total += player.attack
	var roll := rng.randi_range(1, total)
	var running := 0
	for player in shooters:
		running += player.attack
		if roll <= running:
			return player
	return shooters[shooters.size() - 1]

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
