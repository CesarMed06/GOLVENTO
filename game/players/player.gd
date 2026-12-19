class_name PlayerData
extends RefCounted

const ROLE_NAMES := {
	"POR": "Portero",
	"DFC": "Defensa central",
	"LD": "Lateral derecho",
	"LI": "Lateral izquierdo",
	"MCD": "Medio centro defensivo",
	"MC": "Medio centro",
	"MCO": "Medio centro ofensivo",
	"MD": "Medio derecho",
	"MI": "Medio izquierdo",
	"DC": "Delantero centro",
	"ED": "Extremo derecho",
	"EI": "Extremo izquierdo",
}

const LINE_ROLES := {"GK": "POR", "DF": "DFC", "MF": "MC", "FW": "DC"}

var id: int = 0
var name: String = ""
var age: int = 18
var position: String = "MF"
var role: String = ""
var attack: int = 50
var defense: int = 50
var overall: int = 50
var potential: int = 50

func role_code() -> String:
	if role != "":
		return role
	return str(LINE_ROLES.get(position, "MC"))

func role_name() -> String:
	return str(ROLE_NAMES.get(role_code(), ""))

func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"age": age,
		"position": position,
		"role": role,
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
	player.role = str(data.get("role", ""))
	if player.role == "":
		player.role = str(LINE_ROLES.get(player.position, "MC"))
	player.attack = int(data["attack"])
	player.defense = int(data["defense"])
	player.overall = int(data["overall"])
	player.potential = int(data["potential"])
	return player
