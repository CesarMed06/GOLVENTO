# GOLVENTO - Test Plan

## Levels

- Unit: individual functions (ratings, attribute derivation, xG per chance, standings
  sort, save validation).
- Integration: systems together (match engine + live flow, saves + career slots).
- Simulation acceptance: run N seasons/matches and check invariants.

## Actual suite (tests/run_tests.gd, 239 checks)

World generation:
- Two divisions of 12 clubs, 504 players, valid names, ages and overalls.
- All 504 players have different names and ids in a world; a second seed is also unique.

Attributes:
- Every attribute stays between 15 and 95; attack and defense scores stay in range;
  stored overall matches the role-weighted attributes.
- Keepers have far better goalkeeping than outfielders, forwards finish better than
  defenders and defenders mark better than forwards in every squad.
- Every role weight table adds up to one; goalkeeping dominates a keeper's overall;
  finishing boosts a striker more than a defender.
- Old saves without attributes derive sensible values: finishing over tackling for a
  striker, high goalkeeping for a keeper, passing over finishing for a midfielder.

Calendar:
- 22 matchdays per division, six valid fixtures per round, every pair home and away.

Match engine (500 matches with seed 55):
- Average goals between 1.6 and 3.6; no scoreline above 12 goals.
- Goal events match the score and minutes are ordered.
- Shots, shots on target and goals are ordered and match the score.
- Chance list matches the shot count, outcomes are valid and minutes are ordered;
  between 28% and 46% of shots are on target.
- Team xG equals the sum of the chance xG (tolerance 0.011).
- Every chance and goal names a shooter (not a keeper), an assister different from
  the shooter, a defender (not a keeper) and a keeper, all from the right squads.
- Possession stays between 32 and 68 and adds up to 100.
- Rich stats add up in every match: on target = goals + opposing saves; shots = on
  target + opposing blocks + off target; passes completed <= passes; dribbles and
  tackles won never exceed their totals; duels = dribbles + tackles; duels won =
  dribbles won + tackles won; fouls >= yellow + red; no negative counters; teams
  attempt at least 100 passes.

Match timeline (120 matches):
- Timeline runs from kickoff at minute 0 to fulltime at minute 90 with halftime,
  ordered minutes and known event types only.
- Every chance appears in the timeline with the same minute, scorer, xG, side and
  outcome.
- Timeline goals match the score and the goal events.
- Yellow and red cards in the timeline match the card stats; corners, fouls and
  offsides in the timeline match the stats.
- Every timeline event names a player from the right squad.

Chance xG (300 matches):
- No chance above 0.85 xG; every chance keeps at least 0.01 xG.
- Team xG equals the sum of its chance xG for every match.
- Open chances are worth more than headers, and headers more than long shots; an
  average chance is worth between 0.06 and 0.16 xG.

Attribute effects (six duels of 240 matches between synthetic teams):
- Finishing 85 vs 60: more goals and xG.
- Goalkeeping 88 vs 60: fewer goals conceded.
- Passing 85: higher completion and more completed passes.
- Dribbling 85: more one-on-ones won.
- Marking and tackling 85: less xG conceded.
- Stamina 95 vs 35: more goals over ninety minutes.

Match seeds:
- Same match details produce the same seed; season, division, matchday, world seed and
  clubs change it.
- Replaying a match seed reproduces the same chances.
- Every match in a matchday has its own seed: the player's club choice does not shift
  other results.

Defense rating:
- Three great keepers cannot replace the defense; rating equals the best keeper by
  goalkeeping plus the best four defenders by defensive value for every first
  division club.
- Attack rating equals the eight best outfield attacking values.

Live match flow:
- prepare_player_match() does not change the state and returns a timeline.
- The prepared live match equals the simulated fixture of the same matchday (score,
  xG, passes, shots).
- complete_player_match(result) produces the same tables and results as
  play_next_matchday() with the same seed.
- Matchday results keep the chances and stats.

Live match pause (real scene tree and Tween):
- Pause freezes a pass in flight without losing it; the clock stops; the pass finishes
  after unpausing.
- Chance actors map to the player ids of the engine chance.
- Pause freezes the chance animation and the celebration timer; both resume after
  unpausing.

Calibration (2,000 matches, seed 99):
- 2.0 to 3.2 goals per match (currently 2.71).
- 18 to 32 shots per match (currently 24.4).
- On-target share between 0.30 and 0.44 (currently 0.35).
- Home win share between 0.38 and 0.54 and above the away share (currently 0.45 home,
  0.23 draw, 0.31 away).
- Draw share between 0.18 and 0.32 (currently 0.23).
- Team xG within 8% of real goals (currently 2.76 vs 2.71).
- 750 to 1,050 passes per match (currently 917) at 72% to 88% completion (currently
  81%).
- 24 to 70 dribbles and 24 to 70 tackles per match, with won below total; 8 to 32
  interceptions; 15 to 30 fouls; 2.0 to 5.5 yellow cards and under 0.45 red cards;
  6 to 14 corners; 1.5 to 6.0 offsides; 4 to 11 saves and under 10 blocks.
- Home possession average between 50% and 56%.

Table spread (10 seasons with seed 1025, first division):
- Every table stays consistent across seasons.
- The four best-rated clubs finish well above the four weakest (average position 3.08
  vs 10.13) and take clearly more points (44.4 vs 16.1).
- The champion comes from the top-rated group in at least seven of ten seasons
  (currently 9).
- Goals per match stay between 1.8 and 3.6 across seasons.

Standings/competitions:
- Points, goal difference, tie-breakers correct.
- Form badges keep only the last five games and never exceed season wins, draws or losses.
- Division one zones: champion, Europe (2-4), two relegation places (11-12).
- Division two zones: direct promotion (1-2), playoffs (3-4), no relegation places.
- Each division exposes its own legend zones.
- Matchday results record their matchday.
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
- Round-trip preserves all state, including roles, form and the eight attributes.
- Old saves without roles, form or attributes still load and derive attributes.
- Safe save writes the main file with no leftover temp file.
- A second save keeps the previous file as backup; main has the latest matchday and
  backup the previous one.
- A corrupt main file falls back to the backup; two corrupt files report `corrupt`.
- Unknown versions report `unsupported_version`; missing structure reports `invalid`;
  a save with a non-numeric attribute reports `invalid`; a missing file reports
  `missing`; saving a null state fails.
- Saves without a version header are migrated.
- Deleting a career removes its file and backup.

## Not covered by the automated suite yet

- Transfers, finances, tactics, substitutions, injuries, youth academy, Football
  Packs and Android device runs are planned for later blocks.
- Performance on target devices (live match fps) is checked manually.
- Audio is generated and wired but not heard by the automated suite.

## Manual testing

Each block includes a manual checklist in its handover. Device testing on the user's
Android phone is required before release.

Visual checks done with a temporary offscreen render harness (removed after use):
- Standings zone badges: dark numbers on light zone colours are readable for ranks
  1-4; division two legend lists ASCENSO DIRECTO and PLAYOFFS only.
- Player sheet: role chip, name, TITULAR/SUPLENTE chip in the header, MEDIA and
  POTENCIAL blocks, two-column attribute grid and summary bars.
- Live match: goal banner shows scorer and assist from the engine chance; shooter,
  assister, defender and keeper match the named players; ticker shows timeline
  events; live panel includes corners.
- Final overlay and match detail: full stat sheet with passes, accuracy, dribbles,
  tackles, fouls, corners, saves and cards.
