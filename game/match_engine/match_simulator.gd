class_name MatchSimulator
extends RefCounted

static func simulate(home: ClubData, away: ClubData, rng: RandomNumberGenerator, home_tactics: TeamTactics = null, away_tactics: TeamTactics = null, managed_side: int = -1) -> MatchResult:
	var engine := MatchEngine.new(home, away, rng, home_tactics, away_tactics, managed_side)
	return engine.play()

static func create_engine(home: ClubData, away: ClubData, rng: RandomNumberGenerator, home_tactics: TeamTactics = null, away_tactics: TeamTactics = null, managed_side: int = -1) -> MatchEngine:
	return MatchEngine.new(home, away, rng, home_tactics, away_tactics, managed_side)

static func match_seed(world_seed: int, season: int, division: int, matchday: int, home_id: int, away_id: int) -> int:
	return ("%d:%d:%d:%d:%d:%d" % [world_seed, season, division, matchday, home_id, away_id]).hash()

static func match_rng(world_seed: int, season: int, division: int, matchday: int, home_id: int, away_id: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed(world_seed, season, division, matchday, home_id, away_id)
	return rng
