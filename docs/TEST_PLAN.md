# GOLVENTO - Test Plan

## Levels

- Unit: individual functions (ratings, xG spread, standings sort, save validation).
- Integration: systems together (match engine + live flow, saves + career slots).
- Simulation acceptance: run N seasons/matches and check invariants.

## Actual suite (tests/run_tests.gd, 121 checks)

World generation:
- Two divisions of 12 clubs, 504 players, valid names, ages and overalls.
- All 504 players have different names and ids in a world; a second seed is also unique.

Calendar:
- 22 matchdays per division, six valid fixtures per round, every pair home and away.

Match engine (500 matches with seed 55):
- Average goals between 1.6 and 3.6; no scoreline above 10 goals.
- Goal events match the score and minutes are ordered.
- Shots >= on target >= goals; stats match the final score.
- Chance list matches the shot count; outcomes valid; minutes ordered.
- 28% to 46% of shots are on target (currently about 37%).
- Team xG equals the sum of the chance xG (tolerance 0.011); every chance xG is
  between 0.01 and 0.85.
- Every chance and goal names a shooter (not a keeper), an assister different from
  the shooter, a defender (not a keeper) and a keeper, all from the right squads.
- Possession stays between 32 and 68 and adds up to 100.

xG spread:
- 800 random trials: team total preserved (clamped to 0.01-0.85 per chance), no
  chance above 0.85, no chance below 0.01, heavy totals redistributed.

Defense rating:
- Three great keepers cannot replace the defense; rating equals best keeper plus the
  best four defenders for every first division club.

Live match flow:
- prepare_player_match() does not change the state.
- complete_player_match(result) produces the same tables and results as
  play_next_matchday() with the same seed.
- Matchday results keep the chances and stats.

Live match pause (real scene tree and Tween):
- Pause freezes a pass in flight without losing it; the clock stops; the pass finishes
  after unpausing.
- Chance actors map to the player ids of the engine chance.
- Pause freezes the chance animation and the celebration timer; both resume after
  unpausing.

Calibration (10,000 matches, seed 99):
- 1.9 to 3.3 goals per match (currently 2.46).
- 14 to 30 shots per match (currently 15.8).
- On-target share between 0.28 and 0.46 (currently 0.37).
- Home win share between 0.36 and 0.54 and above the away share (currently 0.47 home,
  0.28 draw, 0.25 away).
- Draw share between 0.18 and 0.32 (currently 0.28).

Standings/competitions:
- Points, goal difference, tie-breakers correct.
- Form badges keep only the last five games and never exceed season wins, draws or losses.
- Division one zones: champion, Europe (2-4), two relegation places (11-12).
- Division two zones: direct promotion (1-2), playoffs (3-4), no relegation places.
- Each division exposes its own legend zones.
- Promotions and relegations are not implemented yet (planned with the third tier).

Squad:
- Every player has a role code that matches the line on the pitch and a Spanish name.
- Every club covers all twelve roles.
- Default sort lists the best overall first; attack, defense, position and age sorts
  order as expected.

Career flow and settings:
- A new career can start at any club; the generated world is the same for that seed.
- Unknown club ids fall back to the default club.
- Career slots save, list and delete independently.
- A legacy single save migrates into slot 1 and is not migrated twice.
- Settings survive a save/load round-trip.

Save/load:
- Round-trip preserves all state, including roles and form.
- Old saves without roles or form still load.
- Safe save writes the main file with no leftover temp file.
- A second save keeps the previous file as backup; main has the latest matchday and
  backup the previous one.
- A corrupt main file falls back to the backup; two corrupt files report `corrupt`.
- Unknown versions report `unsupported_version`; missing structure reports `invalid`;
  a missing file reports `missing`; saving a null state fails.
- Saves without a version header are migrated.
- Deleting a career removes its file and backup.

## Not covered by the automated suite yet

- Transfers, finances, tactics, substitutions, match events (cards, fouls, offsides,
  injuries), youth academy, Football Packs and Android device runs are planned for
  later blocks.
- Performance on target devices (live match fps) is checked manually.
- Audio is generated and wired but not heard by the automated suite.

## Manual testing

Each block includes a manual checklist in its handover. Device testing on the user's
Android phone is required before release.

Visual checks done with a temporary offscreen render harness (removed after use):
- Standings zone badges: dark numbers on light zone colours are readable for ranks
  1-4; division two legend lists ASCENSO DIRECTO and PLAYOFFS only.
- Player sheet: role chip, name, TITULAR/SUPLENTE chip in the header, MEDIA and
  POTENCIAL blocks.
- Live match: goal banner shows scorer and assist from the engine chance; shooter,
  assister, defender and keeper match the named players.
