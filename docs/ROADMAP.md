# GOLVENTO - Roadmap

Development proceeds in blocks. Each block ends with tests and a commit. Do not start
the next block until the current one passes its acceptance criteria.

## Block 0 - Architecture (done)
Deliverables: project skeleton, GAME_DESIGN.md, ARCHITECTURE.md, ROADMAP.md,
TEST_PLAN.md, README.md, .gitignore, git init.
Acceptance: docs reviewed and consistent; repo builds (empty project opens in Godot).

## Block 1 - Playable prototype (done)
1 country, 2 divisions of 12 clubs, 504 players, calendar, standings, simulated matches,
save/load.

## Block 2 - Pixel matchday (done)
Chance-based match engine (shots, xG, goals, events, possession, stats), pixel UI kit,
club crests and kits, home screen with standings, squad and results, live match view
with 22 players, clock, scoreboard, ticker, live stats, pause/speed/skip and a
full-time summary. Headless suite: 43 checks.

## Block 3 - Manager basics (done)
First pass (done): BeSoccer-style standings with W/D/L, GF/GA/DG, last-five form
badges and zone legend; Spanish positional roles (POR, DFC, LD, LI, MCD, MC, MCO,
MD, MI, DC, ED, EI); squad sorting and player sheet; results with crests and a
match detail view with scorers and stats; tagline removed.
Second pass (done): main menu with three career slots (create at any club, continue,
delete with confirmation); persistent settings (sound, fullscreen); legacy save
migration; readability pass (larger text and form badges, brighter muted colours,
desktop window 506x900); squad with MEDIA first, default sort by overall and extra
sorting by attack and defense.
Third pass (done): standings legend with ASCENSO DIRECTO and PLAYOFFS in division two;
sort chips with a pixel arrow for the active direction and no clipped labels; player
sheet status renamed to ONCE INICIAL (best eleven by overall in 1-4-4-2); live match
movement reworked: team lines by lane and depth, ball-driven shifting, one presser
on the carrier, pairwise spacing so players do not pile up, outfielders kept out of
the six-yard box, real pass flights with turnovers, keeper on his line, chance
animation with assister, shooter, defender and keeper, midfield restart after each
chance.
Fourth pass (done, audit fixes): shot outcomes rebalanced (37% on target, xG as goal
probability); xG spread keeps the team total with the 0.85 cap; defense rating uses
one keeper and four defenders; pause freezes passes, animations, celebration timer and
clock; chances and goal events carry shooter, assister, defender and keeper ids and
MatchView animates those exact players; safe saves with temp file, validation, backup,
recovery and distinct load errors; unique player names per world; division two shows
no relegation places and each league exposes its own legend zones; zone badge contrast
and player sheet header redesigned; 10,000-match calibration (2.46 goals, 47% home
wins, 28% draws, 25% away wins); architecture docs mark implemented and planned
modules; suite at 121 checks.
Fifth pass (done): event-based match engine (possessions by thirds, passes, through
balls, crosses, dribbles, tackles, interceptions, clearances, fouls, cards, corners,
offsides, scenario-based xG, stamina fatigue and home bonus); eight player attributes
(finishing, passing, dribbling, tackling, marking, pace, stamina, goalkeeping) with
role weights, role biases in world generation, derived overall, attack and defense,
and derivation for old saves; club ratings from the real attributes; per-match seeds
so every fixture has its own stream and live and simulated results match; rich stats
counted from actions (passes, duels, interceptions, clearances, blocks, saves, fouls,
cards, corners, offsides) with additive identities; match timeline of key events;
live ticker with fouls, cards, corners and offsides; corners in the live panel; full
stat sheet in the final overlay and the match detail; two-column attribute grid in
the player sheet; 2,000-match calibration (2.71 goals, 24.4 shots, 45% home, 23%
draw, 31% away); ten-season table spread and six attribute-effect duels; suite at
239 checks.
Sixth pass (done, Block C): formations (4-4-2, 4-3-3, 4-2-3-1, 3-5-2, 5-3-2, 4-1-4-1)
with real line ranges in the engine; six instructions in three steps (mentality,
tempo, width, pressing, defensive line, build-up) with measurable effects; TACTICAS
tab with formation, instructions and lineup editor (eleven, seven substitutes,
out-of-position warning, team rating, suspended and injured list); suspensions (red
card or fifth yellow) and injuries (one to four matches) saved and served matchday by
matchday; resumable match engine (play, run_to, substitute) with live CAMBIOS panel,
tired-player and injury substitutions, five changes per team; AI coach picks
formation, mentality and instructions from the matchup and makes its own changes;
2,000-match calibration at 2.83 goals, 24.6 shots, 45/22/33 and ten tactic duels;
unit suite at 311 checks and full E2E at 121 checks.
Acceptance: tactics change match outcomes; subs work mid-match; manager loop playable
for a season.

## Block 4 - Market and AI
Transfers, contracts, salaries, negotiations, autonomous rival clubs.
Acceptance: market behaves realistically over multiple seasons; no exploits.

## Block 5 - Economy and development
Finances, youth academy, scouting, injuries, player evolution over decades.
Acceptance: 30+ season careers remain stable and interesting.

## Block 6 - Football world
More countries/divisions, cups, promotions, international competitions.
Acceptance: multi-country world simulates correctly.

## Block 7 - Football Packs
Importer, editor, versioning, local sharing.
Acceptance: a pack created externally loads and plays correctly.

## Block 8 - Polish and publish
Mobile UI, optimization, tests, ads, IAP, Android export.
Acceptance: exported APK installs and runs on device; store requirements met.

## Later
Stories/Challenges, Automation/Delegation, player career mode, referee/president modes.
