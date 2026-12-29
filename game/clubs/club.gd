class_name ClubData
extends RefCounted

var id: int = 0
var name: String = ""
var division: int = 1
var players: Array[PlayerData] = []
var bans: Dictionary = {}
var injuries: Dictionary = {}
var yellows: Dictionary = {}

func attack_rating() -> float:
	var values: Array[float] = []
	for player in players:
		if player.position != "GK":
			values.append(player.attacking_value())
	return _top_average_float(values, 8)

func defense_rating() -> float:
	var keepers: Array[float] = []
	var defenders: Array[float] = []
	for player in players:
		if player.position == "GK":
			keepers.append(float(player.goalkeeping))
		elif player.position == "DF":
			defenders.append(player.defensive_value())
	var picked: Array[float] = []
	picked.append_array(_top_values_float(keepers, 1))
	picked.append_array(_top_values_float(defenders, 4))
	return _average_float(picked)

func overall_rating() -> float:
	var values: Array[float] = []
	for player in players:
		values.append(float(player.overall))
	return _top_average_float(values, 11)

func is_unavailable(player_id: int) -> bool:
	return int(bans.get(player_id, 0)) > 0 or int(injuries.get(player_id, 0)) > 0

func ban_matches(player_id: int) -> int:
	return int(bans.get(player_id, 0))

func injury_matches(player_id: int) -> int:
	return int(injuries.get(player_id, 0))

func finish_matchday(timeline: Array, club_id: int) -> void:
	for player_id in bans.keys():
		bans[player_id] = int(bans[player_id]) - 1
		if int(bans[player_id]) <= 0:
			bans.erase(player_id)
	for player_id in injuries.keys():
		injuries[player_id] = int(injuries[player_id]) - 1
		if int(injuries[player_id]) <= 0:
			injuries.erase(player_id)
	var new_bans := {}
	var new_injuries := {}
	for entry in timeline:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = entry
		if int(event.get("club_id", -1)) != club_id:
			continue
		var player_id := int(event.get("player_id", -1))
		if player_id < 0:
			continue
		match str(event.get("type", "")):
			"yellow":
				yellows[player_id] = int(yellows.get(player_id, 0)) + 1
				if int(yellows[player_id]) >= 5:
					yellows[player_id] = 0
					new_bans[player_id] = maxi(int(new_bans.get(player_id, 0)), 1)
			"red":
				new_bans[player_id] = maxi(int(new_bans.get(player_id, 0)), 1)
			"injury":
				new_injuries[player_id] = maxi(int(new_injuries.get(player_id, 0)), maxi(1, int(event.get("out_matches", 1))))
	for player_id in new_bans:
		bans[player_id] = maxi(int(bans.get(player_id, 0)), int(new_bans[player_id]))
	for player_id in new_injuries:
		injuries[player_id] = maxi(int(injuries.get(player_id, 0)), int(new_injuries[player_id]))

func starting_eleven() -> Array[PlayerData]:
	var selection := TeamLineup.select(self, TeamTactics.new())
	return selection["lineup"]

func _best(group: Array[PlayerData], count: int) -> Array[PlayerData]:
	var sorted: Array[PlayerData] = []
	for player in group:
		sorted.append(player)
	sorted.sort_custom(_by_overall)
	var picked: Array[PlayerData] = []
	for index in range(mini(count, sorted.size())):
		picked.append(sorted[index])
	return picked

static func _by_overall(a: PlayerData, b: PlayerData) -> bool:
	if a.overall != b.overall:
		return a.overall > b.overall
	return a.id < b.id

func to_dict() -> Dictionary:
	var player_data: Array = []
	for player in players:
		player_data.append(player.to_dict())
	return {
		"id": id,
		"name": name,
		"division": division,
		"players": player_data,
		"bans": _int_dict(bans),
		"injuries": _int_dict(injuries),
		"yellows": _int_dict(yellows),
	}

static func from_dict(data: Dictionary) -> ClubData:
	var club := ClubData.new()
	club.id = int(data["id"])
	club.name = str(data["name"])
	club.division = int(data["division"])
	club.players.clear()
	for player_entry in data["players"]:
		club.players.append(PlayerData.from_dict(player_entry))
	club.bans = _read_int_dict(data.get("bans"))
	club.injuries = _read_int_dict(data.get("injuries"))
	club.yellows = _read_int_dict(data.get("yellows"))
	return club

static func _int_dict(source: Dictionary) -> Dictionary:
	var result := {}
	for key in source:
		result[int(key)] = int(source[key])
	return result

static func _read_int_dict(source) -> Dictionary:
	var result := {}
	if typeof(source) != TYPE_DICTIONARY:
		return result
	var data: Dictionary = source
	for key in data:
		var value := int(data[key])
		if value > 0:
			result[int(key)] = value
	return result

func _top_average_float(values: Array[float], count: int) -> float:
	if values.is_empty():
		return 50.0
	return _average_float(_top_values_float(values, count))

func _top_values_float(values: Array[float], count: int) -> Array[float]:
	var sorted: Array[float] = []
	for value in values:
		sorted.append(value)
	sorted.sort()
	var top: Array[float] = []
	for index in range(sorted.size() - 1, max(sorted.size() - 1 - count, -1), -1):
		top.append(sorted[index])
	return top

func _average_float(values: Array[float]) -> float:
	if values.is_empty():
		return 50.0
	var total := 0.0
	for value in values:
		total += value
	return total / values.size()
