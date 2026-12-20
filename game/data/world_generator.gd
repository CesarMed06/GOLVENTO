class_name WorldGenerator
extends RefCounted

const FIRST_NAMES := [
	"Aarón", "Adrián", "Aitor", "Alberto", "Álvaro", "Andrés", "Ángel", "Arturo",
	"Asier", "Biel", "Bruno", "César", "Cristian", "Dani", "Darío", "Diego",
	"Edgar", "Elián", "Emilio", "Enzo", "Eric", "Esteban", "Fabio", "Félix",
	"Fernando", "Gabriel", "Gael", "Gonzalo", "Guille", "Héctor", "Hugo", "Iker",
	"Iván", "Izan", "Javier", "Joel", "Jorge", "José", "Juan", "Kai",
	"Leo", "Lorenzo", "Lucas", "Luis", "Manuel", "Marco", "Martín", "Mateo",
	"Miguel", "Nacho", "Nael", "Nico", "Óliver", "Óscar", "Pablo", "Rai",
	"Raúl", "Rodrigo", "Rubén", "Samuel", "Sergio", "Simón", "Teo", "Thiago",
	"Tomás", "Unai", "Valentín", "Víctor", "Xavi", "Yago", "Álex",
]

const LAST_NAMES := [
	"Abad", "Acosta", "Aguilar", "Alfaro", "Almeida", "Amador", "Aranda", "Arenas",
	"Arroyo", "Arteaga", "Barbero", "Bastida", "Benítez", "Bermejo", "Bravo", "Bustos",
	"Cabrera", "Cáceres", "Calvo", "Campos", "Cano", "Cárdenas", "Carrasco", "Carrillo",
	"Casado", "Castaño", "Córdoba", "Cortés", "Cuadrado", "Cuesta", "Delgado", "Domínguez",
	"Duarte", "Egea", "Escobar", "Esteban", "Fajardo", "Falcón", "Ferrer", "Fuentes",
	"Galán", "Gallego", "Garrido", "Gil", "Giménez", "Godoy", "Guardado", "Guzmán",
	"Herrera", "Hidalgo", "Ibáñez", "Iglesias", "Jimeno", "Laguna", "Lara", "Leal",
	"Lobo", "Lozano", "Lucena", "Marín", "Márquez", "Medina", "Mena", "Méndez",
	"Mesa", "Molina", "Montero", "Montiel", "Morales", "Muñoz", "Nieto", "Núñez",
	"Ocampo", "Ochoa", "Olmos", "Ortega", "Osorio", "Pacheco", "Padilla", "Palacios",
	"Pardo", "Pavón", "Peralta", "Pérez", "Pineda", "Prado", "Prieto", "Quintana",
	"Quintero", "Ramos", "Redondo", "Rey", "Reyes", "Rico", "Rivas", "Robles",
	"Rojas", "Romero", "Rubio", "Ruiz", "Sáez", "Salas", "Salazar", "Salgado",
	"Sánchez", "Santos", "Sanz", "Sarmiento", "Sastre", "Segura", "Serra", "Serrano",
	"Solano", "Soler", "Soria", "Suárez", "Toledo", "Torres", "Trujillo", "Valdés",
	"Valera", "Vallejo", "Varela", "Vargas", "Vázquez", "Vega", "Velasco", "Vicente",
	"Vidal", "Villa", "Villalba", "Zamora", "Zapata", "Zorrilla",
]

const DIVISION_ONE := [
	"Atlético Verdemar", "CF Sierra Norte", "Deportivo Alameda", "Unión del Puerto",
	"Sporting Rías", "CD Monteverde", "Racing del Sur", "Estrella del Valle",
	"CD Ribera Alta", "CF Mirador", "Deportivo Marisma", "Club Alborada",
]

const DIVISION_TWO := [
	"CD Llanuras", "Sporting Costa", "Atlético Bruma", "CD Encinar",
	"Unión del Pasaje", "Racing Estepa", "CD Peñalta", "Atlético Sombra",
	"Náutico Cobalto", "Deportivo Fuente", "CF Cantil", "Club Bellavista",
]

const POSITION_PLAN := [
	"GK", "GK", "GK",
	"DF", "DF", "DF", "DF", "DF", "DF", "DF",
	"MF", "MF", "MF", "MF", "MF", "MF", "MF",
	"FW", "FW", "FW", "FW",
]

const ROLE_PLAN := [
	"POR", "POR", "POR",
	"DFC", "DFC", "DFC", "DFC", "DFC", "LD", "LI",
	"MC", "MC", "MC", "MCD", "MCO", "MD", "MI",
	"DC", "DC", "ED", "EI",
]

static func build(rng: RandomNumberGenerator) -> Dictionary:
	var all_clubs: Array[ClubData] = []
	var used_names := {}
	var next_player_id := 1
	for division in range(1, 3):
		var names: Array = DIVISION_ONE if division == 1 else DIVISION_TWO
		for club_index in range(names.size()):
			var club := ClubData.new()
			club.id = (division - 1) * 12 + club_index + 1
			club.name = str(names[club_index])
			club.division = division
			var club_bonus := rng.randi_range(-5, 5)
			for index in range(POSITION_PLAN.size()):
				club.players.append(_make_player(next_player_id, rng, division, club_bonus, str(POSITION_PLAN[index]), str(ROLE_PLAN[index]), used_names))
				next_player_id += 1
			all_clubs.append(club)
	var division_one_clubs: Array[ClubData] = []
	var division_two_clubs: Array[ClubData] = []
	for club in all_clubs:
		if club.division == 1:
			division_one_clubs.append(club)
		else:
			division_two_clubs.append(club)
	var first_league := League.new(1)
	first_league.setup(division_one_clubs, rng)
	var second_league := League.new(2)
	second_league.setup(division_two_clubs, rng)
	var leagues: Array[League] = [first_league, second_league]
	return {
		"leagues": leagues,
		"player_club_id": division_two_clubs[6].id,
	}

static func _make_player(id: int, rng: RandomNumberGenerator, division: int, club_bonus: int, position: String, role: String, used_names: Dictionary) -> PlayerData:
	var player := PlayerData.new()
	player.id = id
	var full_name := ""
	var attempts := 0
	while attempts < 200:
		full_name = str(FIRST_NAMES[rng.randi_range(0, FIRST_NAMES.size() - 1)]) + " " + str(LAST_NAMES[rng.randi_range(0, LAST_NAMES.size() - 1)])
		if not used_names.has(full_name):
			break
		attempts += 1
	if used_names.has(full_name):
		full_name = "%s %d" % [full_name, id]
	used_names[full_name] = true
	player.name = full_name
	player.age = rng.randi_range(17, 35)
	player.position = position
	player.role = role
	var division_bonus := 7 if division == 1 else 0
	var base := rng.randi_range(48, 80) + division_bonus + club_bonus
	player.overall = clampi(base, 42, 88)
	player.attack = player.overall + rng.randi_range(-8, 8)
	player.defense = player.overall + rng.randi_range(-8, 8)
	match position:
		"GK":
			player.attack -= 18
			player.defense += 8
		"DF":
			player.attack -= 6
			player.defense += 6
		"MF":
			player.attack += 2
			player.defense += 2
		"FW":
			player.attack += 8
			player.defense -= 8
	match role:
		"POR":
			player.defense += 2
		"DFC":
			player.defense += 3
		"LD", "LI":
			player.attack += 2
			player.defense += 2
		"MCD":
			player.defense += 4
			player.attack -= 3
		"MC":
			player.attack += 1
			player.defense += 1
		"MCO":
			player.attack += 4
			player.defense -= 3
		"MD", "MI":
			player.attack += 3
			player.defense -= 2
		"ED", "EI":
			player.attack += 3
			player.defense -= 2
		"DC":
			player.attack += 3
	player.attack = clampi(player.attack, 20, 95)
	player.defense = clampi(player.defense, 20, 95)
	if player.age <= 23:
		player.potential = clampi(player.overall + rng.randi_range(3, 14), player.overall, 95)
	else:
		player.potential = clampi(player.overall + rng.randi_range(0, 4), player.overall, 95)
	return player
