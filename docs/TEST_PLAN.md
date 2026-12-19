# GOLVENTO - Test Plan

## Levels

- Unit: individual functions (valuation, age curve, standings sort, etc.).
- Integration: systems together (match engine + tactics, transfer negotiation).
- Simulation acceptance: run N seasons/matches and check invariants.

## Acceptance criteria by area

Match engine:
- No crashes over 10,000 simulated matches.
- Average goals per match within plausible range.
- Tactics measurably affect outcomes.
- Stats (possession, shots, xG) coherent with events.
- Shots >= shots on target >= goals; goals match the score.
- Chance list matches the shot count; outcomes are valid; minutes are ordered.
- xG totals match the sum of the chances; possession stays between 32 and 68 and
  adds up to 100.

Live match flow:
- prepare_player_match() does not change the state.
- complete_player_match(result) produces the same tables and results as
  play_next_matchday() with the same seed.
- Matchday results keep the chances and stats.

Standings/competitions:
- Points, goal difference, tie-breakers correct.
- Promotions/relegations apply correctly.
- Form badges keep only the last five games and never exceed season wins, draws or losses.
- Zone mapping matches the division (champion/Europe in division one; promotion/playoff
  in division two; two relegation places in both).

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

Transfers:
- No infinite money exploits.
- AI clubs fill real needs.

Save/load:
- Round-trip preserves all state, including roles and form.
- Old saves without roles or form still load.

Performance:
- Match simulation under budget on target device.
- Live match stable fps.

## Manual testing

Each block includes a manual checklist in its handover. Device testing on the user's
Android phone is required before release.

Visual live match checks (done with a temporary offscreen render harness, then removed):
- Start formation shows two clear 4-4-2 blocks with the keepers on their lines.
- During play the ball stays at the carrier's feet, passes fly to a teammate and
  players hold spacing; no outfield player enters the six-yard box.
- Goal, save, miss and block animate the assister, shooter, defender and keeper.
- After each chance play restarts from a central midfielder of the team that conceded.
- Scoreboard, ticker, stats, speed buttons and full-time overlay stay in sync.
