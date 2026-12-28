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

const ATTRIBUTE_KEYS := ["finishing", "passing", "dribbling", "tackling", "marking", "pace", "stamina", "goalkeeping"]

const ROLE_WEIGHTS := {
	"POR": {"goalkeeping": 0.70, "passing": 0.10, "marking": 0.08, "pace": 0.04, "stamina": 0.08},
	"DFC": {"marking": 0.28, "tackling": 0.27, "passing": 0.16, "pace": 0.11, "stamina": 0.13, "dribbling": 0.05},
	"LD": {"tackling": 0.20, "marking": 0.16, "pace": 0.22, "passing": 0.20, "dribbling": 0.12, "stamina": 0.10},
	"LI": {"tackling": 0.20, "marking": 0.16, "pace": 0.22, "passing": 0.20, "dribbling": 0.12, "stamina": 0.10},
	"MCD": {"tackling": 0.28, "marking": 0.24, "passing": 0.19, "stamina": 0.12, "pace": 0.11, "dribbling": 0.06},
	"MC": {"passing": 0.30, "dribbling": 0.16, "tackling": 0.15, "marking": 0.09, "stamina": 0.14, "pace": 0.10, "finishing": 0.06},
	"MCO": {"passing": 0.26, "dribbling": 0.22, "finishing": 0.24, "pace": 0.13, "stamina": 0.09, "tackling": 0.06},
	"MD": {"pace": 0.24, "dribbling": 0.24, "passing": 0.24, "finishing": 0.13, "stamina": 0.11, "tackling": 0.04},
	"MI": {"pace": 0.24, "dribbling": 0.24, "passing": 0.24, "finishing": 0.13, "stamina": 0.11, "tackling": 0.04},
	"DC": {"finishing": 0.42, "dribbling": 0.16, "pace": 0.15, "passing": 0.13, "stamina": 0.10, "marking": 0.04},
	"ED": {"dribbling": 0.28, "pace": 0.27, "finishing": 0.21, "passing": 0.16, "stamina": 0.08},
	"EI": {"dribbling": 0.28, "pace": 0.27, "finishing": 0.21, "passing": 0.16, "stamina": 0.08},
}

const ROLE_ATTRIBUTE_BIAS := {
	"POR": {"goalkeeping": 10, "finishing": -32, "dribbling": -20, "passing": -6, "tackling": -18, "marking": -8, "pace": -8, "stamina": 0},
	"DFC": {"goalkeeping": -34, "finishing": -12, "dribbling": -8, "passing": -2, "tackling": 8, "marking": 9, "pace": -3, "stamina": 4},
	"LD": {"goalkeeping": -36, "finishing": -8, "dribbling": 2, "passing": 5, "tackling": 4, "marking": 3, "pace": 8, "stamina": 5},
	"LI": {"goalkeeping": -36, "finishing": -8, "dribbling": 2, "passing": 5, "tackling": 4, "marking": 3, "pace": 8, "stamina": 5},
	"MCD": {"goalkeeping": -36, "finishing": -8, "dribbling": -2, "passing": 3, "tackling": 9, "marking": 8, "pace": -2, "stamina": 4},
	"MC": {"goalkeeping": -36, "finishing": 0, "dribbling": 3, "passing": 8, "tackling": 3, "marking": 1, "pace": 0, "stamina": 4},
	"MCO": {"goalkeeping": -36, "finishing": 6, "dribbling": 8, "passing": 7, "tackling": -6, "marking": -6, "pace": 2, "stamina": -2},
	"MD": {"goalkeeping": -36, "finishing": 1, "dribbling": 8, "passing": 6, "tackling": -6, "marking": -6, "pace": 8, "stamina": 0},
	"MI": {"goalkeeping": -36, "finishing": 1, "dribbling": 8, "passing": 6, "tackling": -6, "marking": -6, "pace": 8, "stamina": 0},
	"DC": {"goalkeeping": -36, "finishing": 10, "dribbling": 2, "passing": -4, "tackling": -10, "marking": -10, "pace": 2, "stamina": 2},
	"ED": {"goalkeeping": -36, "finishing": 4, "dribbling": 10, "passing": 2, "tackling": -10, "marking": -10, "pace": 9, "stamina": -1},
	"EI": {"goalkeeping": -36, "finishing": 4, "dribbling": 10, "passing": 2, "tackling": -10, "marking": -10, "pace": 9, "stamina": -1},
}

var id: int = 0
var name: String = ""
var age: int = 18
var position: String = "MF"
var role: String = ""
var attack: int = 50
var defense: int = 50
var overall: int = 50
var potential: int = 50
var finishing: int = 50
var passing: int = 50
var dribbling: int = 50
var tackling: int = 50
var marking: int = 50
var pace: int = 50
var stamina: int = 50
var goalkeeping: int = 50

func role_code() -> String:
	if role != "":
		return role
	return str(LINE_ROLES.get(position, "MC"))

func role_name() -> String:
	return str(ROLE_NAMES.get(role_code(), ""))

func role_weights() -> Dictionary:
	return ROLE_WEIGHTS.get(role_code(), ROLE_WEIGHTS["MC"])

func weighted_overall() -> float:
	var weights: Dictionary = role_weights()
	var total := 0.0
	for key in weights:
		total += float(weights[key]) * float(get(StringName(str(key))))
	return total

func attacking_value() -> float:
	match position:
		"DF":
			return passing * 0.32 + pace * 0.24 + dribbling * 0.16 + stamina * 0.16 + tackling * 0.12
		"MF":
			return passing * 0.30 + dribbling * 0.24 + finishing * 0.20 + pace * 0.16 + stamina * 0.10
		"FW":
			return finishing * 0.42 + dribbling * 0.22 + pace * 0.22 + passing * 0.14
	return 0.0

func defensive_value() -> float:
	match position:
		"GK":
			return float(goalkeeping)
		"DF":
			return marking * 0.35 + tackling * 0.35 + pace * 0.15 + stamina * 0.15
		"MF":
			return tackling * 0.34 + marking * 0.28 + stamina * 0.20 + pace * 0.18
		"FW":
			return tackling * 0.30 + marking * 0.28 + stamina * 0.24 + pace * 0.18
	return 50.0

func attack_score() -> float:
	if position == "GK":
		return clampf(passing * 0.45 + pace * 0.25 + stamina * 0.30 - 14.0, 10.0, 95.0)
	return attacking_value()

func defense_score() -> float:
	return clampf(defensive_value(), 10.0, 95.0)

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
		"finishing": finishing,
		"passing": passing,
		"dribbling": dribbling,
		"tackling": tackling,
		"marking": marking,
		"pace": pace,
		"stamina": stamina,
		"goalkeeping": goalkeeping,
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
	player.derive_attributes()
	for key in ATTRIBUTE_KEYS:
		var value = data.get(key)
		if _is_number(value):
			player.set(StringName(key), clampi(int(value), 15, 95))
	return player

func derive_attributes() -> void:
	var bias: Dictionary = ROLE_ATTRIBUTE_BIAS.get(role_code(), {})
	var atk := float(attack)
	var def := float(defense)
	var base := float(overall)
	finishing = clampi(int(round(atk * 0.70 + base * 0.30 + float(bias.get("finishing", 0)) * 0.7)), 15, 95)
	passing = clampi(int(round(base * 0.60 + atk * 0.20 + def * 0.20 + float(bias.get("passing", 0)) * 0.7)), 15, 95)
	dribbling = clampi(int(round(atk * 0.60 + base * 0.40 + float(bias.get("dribbling", 0)) * 0.7)), 15, 95)
	tackling = clampi(int(round(def * 0.70 + base * 0.30 + float(bias.get("tackling", 0)) * 0.7)), 15, 95)
	marking = clampi(int(round(def * 0.70 + base * 0.30 + float(bias.get("marking", 0)) * 0.7)), 15, 95)
	pace = clampi(int(round(base * 0.60 + atk * 0.20 + def * 0.20 + float(bias.get("pace", 0)) * 0.7)), 15, 95)
	stamina = clampi(int(round(base + float(bias.get("stamina", 0)) * 0.7 - (4.0 if age >= 31 else 0.0))), 15, 95)
	if position == "GK":
		goalkeeping = clampi(int(round(def * 0.75 + base * 0.25 + float(bias.get("goalkeeping", 0)) * 0.7)), 15, 95)
	else:
		goalkeeping = clampi(int(round(base * 0.25 + def * 0.15 - 6.0 + float(bias.get("goalkeeping", 0)) * 0.3)), 10, 60)

static func _is_number(value) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT
