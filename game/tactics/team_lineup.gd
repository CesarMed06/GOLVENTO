class_name TeamLineup
extends RefCounted

const BENCH_SIZE := 7

static func fit(slot_line: String, player_line: String) -> float:
	if slot_line == player_line:
		return 1.0
	if slot_line == "GK":
		return 0.40
	if player_line == "GK":
		return 0.45
	var distance := absi(line_number(slot_line) - line_number(player_line))
	if distance <= 1:
		return 0.72
	return 0.55

static func line_number(line: String) -> int:
	match line:
		"GK":
			return 0
		"DF":
			return 1
		"MF":
			return 2
		"FW":
			return 3
	return 2

static func slot_score(slot_line: String, player: PlayerData) -> float:
	match slot_line:
		"GK":
			return float(player.goalkeeping) * 0.85 + player.weighted_overall() * 0.15
		"DF":
			return player.defensive_value() * 0.72 + float(player.overall) * 0.28
		"MF":
			return float(player.passing) * 0.30 + float(player.dribbling) * 0.22 + float(player.tackling) * 0.14 + float(player.stamina) * 0.12 + float(player.overall) * 0.22
		"FW":
			return player.attacking_value() * 0.66 + float(player.finishing) * 0.20 + float(player.overall) * 0.14
	return 50.0

static func select(club, tactics: TeamTactics) -> Dictionary:
	var data: Dictionary = tactics.formation_data()
	var lines: Array = data["lines"]
	var available: Array = []
	for player in club.players:
		if not club.is_unavailable(player.id):
			available.append(player)
	var lineup: Array[PlayerData] = []
	lineup.resize(11)
	var used := {}
	var manual := _manual_starters_ok(available, tactics.starters)
	if manual:
		for slot in range(11):
			var chosen := _available_by_id(available, tactics.starters[slot])
			lineup[slot] = chosen
			used[chosen.id] = true
	else:
		for slot in range(11):
			var slot_line := str(lines[slot])
			var best: PlayerData = null
			var best_score := -1.0
			for player in available:
				var candidate: PlayerData = player
				if used.has(candidate.id):
					continue
				var score := slot_score(slot_line, candidate) * fit(slot_line, candidate.position)
				if best == null or score > best_score + 0.0001 or (absf(score - best_score) <= 0.0001 and (candidate.overall > best.overall or (candidate.overall == best.overall and candidate.id < best.id))):
					best = candidate
					best_score = score
			if best == null:
				best = _emergency_player(club, used)
			lineup[slot] = best
			used[best.id] = true
	var fits: Array[float] = []
	var warnings: Array = []
	for slot in range(11):
		var factor := fit(str(lines[slot]), lineup[slot].position)
		fits.append(factor)
		if factor < 1.0:
			warnings.append(slot)
	var bench: Array[PlayerData] = []
	if manual:
		for player_id in tactics.bench:
			var picked := _available_by_id(available, int(player_id))
			if picked != null and not used.has(picked.id) and bench.size() < BENCH_SIZE:
				bench.append(picked)
				used[picked.id] = true
		if bench.size() < BENCH_SIZE:
			_fill_bench(bench, available, used)
	else:
		_fill_bench(bench, available, used)
	return {
		"lineup": lineup,
		"bench": bench,
		"fits": fits,
		"warnings": warnings,
		"rating": rating(lineup, fits),
	}

static func rating(lineup: Array[PlayerData], fits: Array) -> int:
	var total := 0.0
	for slot in range(mini(11, lineup.size())):
		var factor := 1.0
		if slot < fits.size():
			factor = float(fits[slot])
		total += lineup[slot].weighted_overall() * factor
	return clampi(int(round(total / maxf(1.0, float(mini(11, lineup.size()))))), 1, 99)

static func _fill_bench(bench: Array[PlayerData], available: Array, used: Dictionary) -> void:
	if bench.size() >= BENCH_SIZE:
		return
	var keeper: PlayerData = null
	for player in available:
		var candidate: PlayerData = player
		if used.has(candidate.id) or candidate.position != "GK":
			continue
		if keeper == null or candidate.goalkeeping > keeper.goalkeeping:
			keeper = candidate
	if keeper != null:
		bench.append(keeper)
		used[keeper.id] = true
	var rest: Array = []
	for player in available:
		var candidate: PlayerData = player
		if used.has(candidate.id):
			continue
		rest.append(candidate)
	rest.sort_custom(_by_overall)
	for player in rest:
		if bench.size() >= BENCH_SIZE:
			break
		var candidate: PlayerData = player
		bench.append(candidate)
		used[candidate.id] = true

static func _by_overall(a: PlayerData, b: PlayerData) -> bool:
	if a.overall != b.overall:
		return a.overall > b.overall
	return a.id < b.id

static func _manual_starters_ok(available: Array, starters: Array[int]) -> bool:
	if starters.size() != 11:
		return false
	var seen := {}
	for player_id in starters:
		if seen.has(player_id):
			return false
		seen[player_id] = true
		if _available_by_id(available, player_id) == null:
			return false
	return true

static func _available_by_id(available: Array, player_id: int) -> PlayerData:
	for player in available:
		var candidate: PlayerData = player
		if candidate.id == player_id:
			return candidate
	return null

static func _emergency_player(club, used: Dictionary) -> PlayerData:
	var fallback: PlayerData = null
	for player in club.players:
		var candidate: PlayerData = player
		if used.has(candidate.id):
			continue
		if fallback == null or candidate.overall > fallback.overall:
			fallback = candidate
	return fallback
