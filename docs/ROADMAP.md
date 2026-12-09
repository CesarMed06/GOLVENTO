# GOLVENTO - Roadmap

Development proceeds in blocks. Each block ends with tests and a commit. Do not start
the next block until the current one passes its acceptance criteria.

## Block 0 - Architecture (current)
Deliverables: project skeleton, GAME_DESIGN.md, ARCHITECTURE.md, ROADMAP.md,
TEST_PLAN.md, README.md, .gitignore, git init.
Acceptance: docs reviewed and consistent; repo builds (empty project opens in Godot).

## Block 1 - Playable prototype
1 country, 2 divisions of 12 clubs, ~500 players, calendar, standings, simulated matches,
save/load.
Acceptance: a full season plays end to end without crashes; results are plausible.

## Block 2 - Match engine
Attributes, positions, tactics, passing, shooting, defending, goals, stats, xG.
Acceptance: thousands of simulated matches; tactics affect outcomes; stats coherent.

## Block 3 - Pixel art representation
Pitch, 22 players, animations, live match, substitutions, events, replays.
Acceptance: live match runs at stable fps on target device; subs/tactics work mid-match.

## Block 4 - Manager
Squads, tactics UI, lineups, training, injuries, careers, board objectives.
Acceptance: full manager loop playable for a season.

## Block 5 - Market and AI
Transfers, contracts, salaries, negotiations, autonomous rival clubs.
Acceptance: market behaves realistically over multiple seasons; no exploits.

## Block 6 - Economy and development
Finances, youth academy, scouting, injuries, player evolution over decades.
Acceptance: 30+ season careers remain stable and interesting.

## Block 7 - Football world
More countries/divisions, cups, promotions, international competitions.
Acceptance: multi-country world simulates correctly.

## Block 8 - Football Packs
Importer, editor, versioning, local sharing.
Acceptance: a pack created externally loads and plays correctly.

## Block 9 - Polish and publish
Mobile UI, optimization, tests, ads, IAP, Android export.
Acceptance: exported APK installs and runs on device; store requirements met.

## Later
Stories/Challenges, Automation/Delegation, player career mode, referee/president modes.
