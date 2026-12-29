class_name TeamTactics
extends RefCounted

const FORMATION_ORDER := ["4-4-2", "4-3-3", "4-2-3-1", "3-5-2", "5-3-2", "4-1-4-1"]

const FORMATIONS := {
	"4-4-2": {
		"lines": ["GK", "DF", "DF", "DF", "DF", "MF", "MF", "MF", "MF", "FW", "FW"],
		"labels": ["POR", "LI", "DFC", "DFC", "LD", "MI", "MC", "MC", "MD", "DC", "DC"],
		"lanes": [0.50, 0.16, 0.38, 0.62, 0.84, 0.16, 0.38, 0.62, 0.84, 0.36, 0.64],
		"depths": [0.06, 0.20, 0.20, 0.20, 0.20, 0.40, 0.40, 0.40, 0.40, 0.66, 0.66],
	},
	"4-3-3": {
		"lines": ["GK", "DF", "DF", "DF", "DF", "MF", "MF", "MF", "FW", "FW", "FW"],
		"labels": ["POR", "LI", "DFC", "DFC", "LD", "MC", "MC", "MC", "EI", "DC", "ED"],
		"lanes": [0.50, 0.14, 0.37, 0.63, 0.86, 0.28, 0.50, 0.72, 0.20, 0.50, 0.80],
		"depths": [0.06, 0.20, 0.20, 0.20, 0.20, 0.40, 0.40, 0.40, 0.68, 0.68, 0.68],
	},
	"4-2-3-1": {
		"lines": ["GK", "DF", "DF", "DF", "DF", "MF", "MF", "MF", "MF", "MF", "FW"],
		"labels": ["POR", "LI", "DFC", "DFC", "LD", "MCD", "MCD", "MI", "MCO", "MD", "DC"],
		"lanes": [0.50, 0.14, 0.37, 0.63, 0.86, 0.36, 0.64, 0.20, 0.50, 0.80, 0.50],
		"depths": [0.06, 0.20, 0.20, 0.20, 0.20, 0.34, 0.34, 0.54, 0.54, 0.54, 0.70],
	},
	"3-5-2": {
		"lines": ["GK", "DF", "DF", "DF", "MF", "MF", "MF", "MF", "MF", "FW", "FW"],
		"labels": ["POR", "DFC", "DFC", "DFC", "LI", "MC", "MC", "MC", "LD", "DC", "DC"],
		"lanes": [0.50, 0.28, 0.50, 0.72, 0.10, 0.32, 0.50, 0.68, 0.90, 0.38, 0.62],
		"depths": [0.06, 0.20, 0.20, 0.20, 0.42, 0.42, 0.42, 0.42, 0.42, 0.68, 0.68],
	},
	"5-3-2": {
		"lines": ["GK", "DF", "DF", "DF", "DF", "DF", "MF", "MF", "MF", "FW", "FW"],
		"labels": ["POR", "LI", "DFC", "DFC", "DFC", "LD", "MC", "MC", "MC", "DC", "DC"],
		"lanes": [0.50, 0.10, 0.30, 0.50, 0.70, 0.90, 0.30, 0.50, 0.70, 0.38, 0.62],
		"depths": [0.06, 0.18, 0.18, 0.18, 0.18, 0.18, 0.42, 0.42, 0.42, 0.68, 0.68],
	},
	"4-1-4-1": {
		"lines": ["GK", "DF", "DF", "DF", "DF", "MF", "MF", "MF", "MF", "MF", "FW"],
		"labels": ["POR", "LI", "DFC", "DFC", "LD", "MCD", "MI", "MC", "MC", "MD", "DC"],
		"lanes": [0.50, 0.14, 0.37, 0.63, 0.86, 0.50, 0.14, 0.38, 0.62, 0.86, 0.50],
		"depths": [0.06, 0.20, 0.20, 0.20, 0.20, 0.32, 0.46, 0.46, 0.46, 0.46, 0.68],
	},
}

const OPTION_ROWS := [
	{"key": "mentality", "label": "MENTALIDAD", "options": ["DEFENSIVA", "EQUILIBRADA", "OFENSIVA"]},
	{"key": "tempo", "label": "RITMO", "options": ["LENTO", "NORMAL", "RAPIDO"]},
	{"key": "width", "label": "AMPLITUD", "options": ["ESTRECHA", "NORMAL", "ANCHA"]},
	{"key": "pressing", "label": "PRESION", "options": ["BAJA", "MEDIA", "ALTA"]},
	{"key": "line", "label": "LINEA", "options": ["BAJA", "NORMAL", "ALTA"]},
	{"key": "build_up", "label": "SALIDA", "options": ["CORTA", "MIXTA", "DIRECTA"]},
]

var formation := "4-4-2"
var mentality := 1
var tempo := 1
var width := 1
var pressing := 1
var line := 1
var build_up := 1
var starters: Array[int] = []
var bench: Array[int] = []

func formation_data() -> Dictionary:
	return FORMATIONS.get(formation, FORMATIONS["4-4-2"])

func counts() -> Dictionary:
	var lines: Array = formation_data()["lines"]
	var df := 0
	var mf := 0
	var fw := 0
	for entry in lines:
		match str(entry):
			"DF":
				df += 1
			"MF":
				mf += 1
			"FW":
				fw += 1
	return {"df": df, "mf": mf, "fw": fw}

func get_option(key: String) -> int:
	match key:
		"mentality":
			return mentality
		"tempo":
			return tempo
		"width":
			return width
		"pressing":
			return pressing
		"line":
			return line
		"build_up":
			return build_up
	return 1

func set_option(key: String, value: int) -> void:
	var clamped := clampi(value, 0, 2)
	match key:
		"mentality":
			mentality = clamped
		"tempo":
			tempo = clamped
		"width":
			width = clamped
		"pressing":
			pressing = clamped
		"line":
			line = clamped
		"build_up":
			build_up = clamped

func is_default() -> bool:
	return formation == "4-4-2" and mentality == 1 and tempo == 1 and width == 1 and pressing == 1 and line == 1 and build_up == 1

func to_dict() -> Dictionary:
	var starter_ids: Array = []
	for player_id in starters:
		starter_ids.append(player_id)
	var bench_ids: Array = []
	for player_id in bench:
		bench_ids.append(player_id)
	return {
		"formation": formation,
		"mentality": mentality,
		"tempo": tempo,
		"width": width,
		"pressing": pressing,
		"line": line,
		"build_up": build_up,
		"starters": starter_ids,
		"bench": bench_ids,
	}

static func from_dict(data) -> TeamTactics:
	var tactics := TeamTactics.new()
	if typeof(data) != TYPE_DICTIONARY:
		return tactics
	var source: Dictionary = data
	var saved_formation := str(source.get("formation", "4-4-2"))
	if FORMATIONS.has(saved_formation):
		tactics.formation = saved_formation
	for row in OPTION_ROWS:
		var info: Dictionary = row
		var key := str(info["key"])
		var value = source.get(key, 1)
		if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
			tactics.set_option(key, int(value))
	var saved_starters = source.get("starters", [])
	if typeof(saved_starters) == TYPE_ARRAY:
		for value in saved_starters:
			if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
				tactics.starters.append(int(value))
	var saved_bench = source.get("bench", [])
	if typeof(saved_bench) == TYPE_ARRAY:
		for value in saved_bench:
			if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
				tactics.bench.append(int(value))
	return tactics

func copy() -> TeamTactics:
	var other := TeamTactics.new()
	other.formation = formation
	other.mentality = mentality
	other.tempo = tempo
	other.width = width
	other.pressing = pressing
	other.line = line
	other.build_up = build_up
	other.starters = starters.duplicate()
	other.bench = bench.duplicate()
	return other
