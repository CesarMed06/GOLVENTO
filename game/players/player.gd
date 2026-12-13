class_name PlayerData
extends RefCounted

var id: int = 0
var name: String = ""
var age: int = 18
var position: String = "MF"
var attack: int = 50
var defense: int = 50
var overall: int = 50
var potential: int = 50

func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"age": age,
		"position": position,
		"attack": attack,
		"defense": defense,
		"overall": overall,
		"potential": potential,
	}

static func from_dict(data: Dictionary) -> PlayerData:
	var player := PlayerData.new()
	player.id = int(data["id"])
	player.name = str(data["name"])
	player.age = int(data["age"])
	player.position = str(data["position"])
	player.attack = int(data["attack"])
	player.defense = int(data["defense"])
	player.overall = int(data["overall"])
	player.potential = int(data["potential"])
	return player
