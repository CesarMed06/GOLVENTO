class_name MatchSimulator
extends RefCounted

static func simulate(home: ClubData, away: ClubData, rng: RandomNumberGenerator) -> MatchResult:
	var engine := MatchEngine.new(home, away, rng)
	return engine.play()

static func match_rng(world_seed: int, season: int, division: int, matchday: int, home_id: int, away_id: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%d:%d:%d:%d:%d" % [world_seed, season, division, matchday, home_id, away_id]).hash()
	return rng
