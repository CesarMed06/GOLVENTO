class_name ClubData
extends RefCounted

var id: int = 0
var name: String = ""
var division: int = 1
var players: Array[PlayerData] = []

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

func starting_eleven() -> Array[PlayerData]:
	var keepers: Array[PlayerData] = []
	var defenders: Array[PlayerData] = []
	var midfielders: Array[PlayerData] = []
	var forwards: Array[PlayerData] = []
	for player in players:
		match player.position:
			"GK":
				keepers.append(player)
			"DF":
				defenders.append(player)
			"MF":
				midfielders.append(player)
			"FW":
				forwards.append(player)
	var eleven: Array[PlayerData] = []
	eleven.append_array(_best(keepers, 1))
	eleven.append_array(_best(defenders, 4))
	eleven.append_array(_best(midfielders, 4))
	eleven.append_array(_best(forwards, 2))
	return eleven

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
	}

static func from_dict(data: Dictionary) -> ClubData:
	var club := ClubData.new()
	club.id = int(data["id"])
	club.name = str(data["name"])
	club.division = int(data["division"])
	club.players.clear()
	for player_entry in data["players"]:
		club.players.append(PlayerData.from_dict(player_entry))
	return club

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
