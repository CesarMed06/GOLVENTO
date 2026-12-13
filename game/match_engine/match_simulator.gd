class_name MatchSimulator
extends RefCounted

static func simulate(home: ClubData, away: ClubData, rng: RandomNumberGenerator) -> MatchResult:
	var result := MatchResult.new()
	var home_lambda := clampf(1.35 + (home.attack_rating() - away.defense_rating()) / 45.0 + 0.25, 0.25, 4.2)
	var away_lambda := clampf(1.15 + (away.attack_rating() - home.defense_rating()) / 45.0, 0.2, 4.0)
	result.home_goals = _poisson(rng, home_lambda)
	result.away_goals = _poisson(rng, away_lambda)
	_add_goal_events(result, home, home.id, result.home_goals, rng)
	_add_goal_events(result, away, away.id, result.away_goals, rng)
	result.events.sort_custom(_sort_events)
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

static func _add_goal_events(result: MatchResult, club: ClubData, club_id: int, goals: int, rng: RandomNumberGenerator) -> void:
	var scorers: Array[PlayerData] = []
	for player in club.players:
		if player.position != "GK":
			scorers.append(player)
	if scorers.is_empty():
		return
	for _goal in range(goals):
		var scorer := _pick_scorer(scorers, rng)
		result.events.append({
			"minute": rng.randi_range(1, 90),
			"type": "goal",
			"club_id": club_id,
			"player": scorer.name,
		})

static func _pick_scorer(scorers: Array[PlayerData], rng: RandomNumberGenerator) -> PlayerData:
	var total := 0
	for player in scorers:
		total += player.attack
	var roll := rng.randi_range(1, total)
	var running := 0
	for player in scorers:
		running += player.attack
		if roll <= running:
			return player
	return scorers[scorers.size() - 1]

static func _sort_events(a: Dictionary, b: Dictionary) -> bool:
	return int(a["minute"]) < int(b["minute"])
