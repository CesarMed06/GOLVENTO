class_name AiCoach
extends RefCounted

static func tactics_for(club: ClubData, opponent: ClubData) -> TeamTactics:
	var tactics := TeamTactics.new()
	var attack := club.attack_rating()
	var defense := club.defense_rating()
	var edge := 0.0
	if opponent != null:
		edge = opponent.overall_rating() - club.overall_rating()
	var style := club.id % 3
	if edge >= 4.0:
		tactics.formation = "4-1-4-1" if style == 1 else "5-3-2"
		tactics.mentality = 0
		tactics.tempo = 1 if style == 2 else 0
		tactics.width = 0 if style == 0 else 1
		tactics.pressing = 1 if style == 2 else 0
		tactics.line = 0
		tactics.build_up = 1 if style == 1 else 2
	elif edge <= -4.0:
		tactics.formation = "4-2-3-1" if style == 1 else "4-3-3"
		tactics.mentality = 2
		tactics.tempo = 2 if style == 0 else 1
		tactics.width = 1 if style == 1 else 2
		tactics.pressing = 1 if style == 2 else 2
		tactics.line = 1
		tactics.build_up = 0 if style == 1 else 1
	elif attack - defense >= 3.0:
		tactics.formation = "4-2-3-1" if style == 2 else "4-3-3"
		tactics.mentality = 2
		tactics.tempo = 2
		tactics.width = 2 if style == 0 else 1
		tactics.pressing = 1 if style == 2 else 2
		tactics.line = 1
		tactics.build_up = 1
	elif defense - attack >= 3.0:
		tactics.formation = "4-1-4-1" if style == 1 else "5-3-2"
		tactics.mentality = 0
		tactics.tempo = 1 if style == 2 else 0
		tactics.width = 1
		tactics.pressing = 1
		tactics.line = 0
		tactics.build_up = 2 if style == 0 else 1
	else:
		tactics.formation = "4-4-2"
		match style:
			0:
				tactics.tempo = 2
				tactics.pressing = 2
			1:
				tactics.width = 2
				tactics.build_up = 2
			2:
				tactics.width = 0
				tactics.line = 0
	return tactics
