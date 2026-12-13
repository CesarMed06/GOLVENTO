class_name ClubData
extends RefCounted

var id: int = 0
var name: String = ""
var division: int = 1
var players: Array[PlayerData] = []

func attack_rating() -> float:
	var values: Array[int] = []
	for player in players:
		if player.position != "GK":
			values.append(player.attack)
	return _top_average(values, 8)

func defense_rating() -> float:
	var values: Array[int] = []
	for player in players:
		if player.position == "GK" or player.position == "DF":
			values.append(player.defense)
	values.sort()
	var top: Array[int] = []
	for index in range(values.size() - 1, max(values.size() - 6, -1), -1):
		top.append(values[index])
	return _average(top)

func overall_rating() -> float:
	var values: Array[int] = []
	for player in players:
		values.append(player.overall)
	return _top_average(values, 11)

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

func _top_average(values: Array[int], count: int) -> float:
	if values.is_empty():
		return 50.0
	values.sort()
	var total := 0.0
	var taken := 0
	for index in range(values.size() - 1, max(values.size() - 1 - count, -1), -1):
		total += values[index]
		taken += 1
	return total / taken

func _average(values: Array[int]) -> float:
	if values.is_empty():
		return 50.0
	var total := 0.0
	for value in values:
		total += value
	return total / values.size()
