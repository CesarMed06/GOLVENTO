# GOLVENTO - Architecture

## Principles

- Match engine is independent of rendering. Visuals can change without rewriting simulation.
- Data-driven: clubs, players, competitions come from JSON packs, not hardcoded (packs planned).
- Offline-first: no network dependency for gameplay.
- Modular: each system lives in its own folder under game/.

## Module map

Status per module: Implemented, In development or Planned.

- game/match_engine (implemented): event-based simulation. `MatchEngine` plays the
  match as a chain of possessions over three zones (own third, middle, final third).
  Each action is a real event: short pass, through ball, long ball, cross, dribble,
  tackle, interception, clearance, shot, foul, card, corner or offside. Player picks
  are weighted by the attribute that fits the action, so finishing, passing,
  dribbling, tackling, marking, pace, stamina and goalkeeping all change the flow.
  Stamina decays with the minute and the home side gets a small bonus. Shots use a
  scenario base xG (open play, header, cross header, corner header, long shot, free
  kick) adjusted by the shooter, the assister, the defender and the keeper, capped at
  0.85. Each chance names a shooter, an assister, a defender and a keeper from the
  starting elevens; goal events keep the scorer and assist ids. `MatchResult` keeps
  the chance list, the goal events, the stats and a timeline of key events (kickoff,
  halftime, fulltime, shots, fouls, cards, corners, offsides, clearances). Stats are
  counted from those actions: shots, on target, goals, xG, off target, passes,
  passes completed, dribbles, dribbles won, tackles, tackles won, interceptions,
  clearances, blocks, saves, duels, duels won, fouls, yellow, red, corners, offsides
  and possession. Identities: on target = goals + opposing saves; shots = on target +
  opposing blocks + off target; duels = dribbles + tackles; duels won = dribbles won +
  tackles won.   `MatchSimulator.simulate()` is the facade and `match_rng()` builds a
  seed from world, season, division, matchday and both club ids so every fixture has
  its own independent stream. The engine is resumable: `play()` is `begin()` plus
  `run_to(90)`, `run_to(stop)` pauses at any minute, and `substitute(side, out_id,
  in_id)` makes a live change (up to five per team). Injuries roll at the end of
  actions and force a change when the bench has players; the side controlled by the
  manager gets no automatic tactical substitutions, while AI sides make their own at
  minutes 62 and 73 when a bench player improves the position. Tactics feed
  modifiers for advance, key passes, shot rate, crosses, long balls, pass accuracy,
  xG, xG conceded, pressing, fouls, fatigue, time per action and offside risk;
  formations set the line ranges used for picks and the DF/MF/FW counts.
- game/ui (implemented): UiKit theme and widgets, MenuView (career slots with corrupt
  save notice, new career club picker, settings), HomeView (club card, fixture,
  standings, squad, TACTICAS tab with formation, instructions and lineup editor,
  results, player sheet and match detail overlays), MatchView (live pixel match on its
  own engine with CAMBIOS substitution panel), main.gd flow controller.
- game/core (implemented): GameState (save structure validation, player_tactics with
  formation, instructions, starters and bench; validated when present, defaults for
  old saves), SaveManager (career
  slots, legacy migration, safe writes, backups, load error report, version
  migrations), GameSettings (sound and fullscreen preferences), Sfx sound helper.
- game/players (implemented): id, name, age, line position (GK/DF/MF/FW), role code
  (POR, DFC, LD, LI, MCD, MC, MCO, MD, MI, DC, ED, EI), attack, defense, overall,
  potential and eight attributes (finishing, passing, dribbling, tackling, marking,
  pace, stamina, goalkeeping). `weighted_overall()` uses role weight tables
  (`ROLE_WEIGHTS`); `attacking_value()` and `defensive_value()` feed the club ratings;
  `derive_attributes()` fills the eight attributes from attack, defense, overall, age
  and role biases when an old save has none. Contract, health, personality,
  appearance, growth and decline planned.
- game/clubs (implemented, basic): squad, attack rating (top 8 outfield by
  `attacking_value`), defense rating (best keeper by goalkeeping plus best four
  defenders by `defensive_value`), overall rating and starting eleven (through
  TeamLineup). Availability records: yellow count (a fifth yellow is a one-match ban
  and resets), bans and injuries counted in matches, all served matchday by matchday
  through `finish_matchday()`. Staff, facilities and finances planned.
- game/competitions (implemented, basic): leagues, double round-robin calendar,
  standings (points, W/D/L, goals, last-five form), zone mapping and legend zones per
  division (first: champion, Europe, two relegation places; second: direct promotion
  and playoffs, no relegation until a third tier exists). `simulate_matchday` gives
  AI clubs the tactics chosen by `AiCoach.tactics_for` against the opponent, uses the
  player's saved tactics for the managed club, and applies cards and injuries from
  each timeline to both squads. Cups, third tier and promotions/relegations planned.
- game/tactics (implemented, basic): TeamTactics (six formations with slots, lanes,
  lines and depths; six instructions in three steps with per-formation defaults),
  TeamLineup (auto and manual eleven plus seven substitutes, fit penalty out of
  position, warnings and team rating) and AiCoach (formation, mentality and
  instructions from the matchup; drops unavailable players). Individual roles and set
  pieces planned.
- game/transfers (planned): market, negotiations, AI club needs.
- game/finances (planned): budgets, salaries, revenue, debt.
- game/database_packs (planned): import, validation, versioning.
- game/stories (planned): scenarios, campaigns, difficulty rating.
- game/staff (planned): employees, delegation, automation.
- tools (implemented): offline art and sound generation scripts (not part of the
  game runtime).

## Data model (high level)

- Player: id (identity), name (unique inside a world), age, line position, role code,
  attack, defense, overall, potential and the eight attributes. The world generator
  builds 504 players from pools of 71 first names and 134 last names and retries on
  collisions; every club rolls a level, every player starts from that level with a
  small spread and the role bias shapes the eight attributes, then overall, attack
  and defense are derived from them.
- Club: id, name, division, squad.
- Competition: division, clubs, calendar, standings (points, W/D/L, goals, form) and
  zone mapping.
- Save: version, seed, season, player club id, leagues, last results. Save version 1
  is current; `SaveManager._migrate` accepts version 0 (missing header) and fills the
  version, and rejects unknown versions.
- Football Pack: metadata, competitions, clubs, players, graphics (planned).

## Simulation and calibration

- Current engine (December 2026, 2,000 simulated matches between first division
  clubs, seed 99, neutral tactics with AI substitutions and injuries active): 2.83
  goals per match, 24.6 shots per match, 36% of shots on target, 45% home wins, 22%
  draws, 33% away wins; 917 passes at 81% completion, 42.4 dribbles, 42.4 tackles,
  22.7 fouls, 3.8 yellow and 0.12 red cards, 7.9 corners, 3.6 offsides, 6.0 saves and
  5.0 blocks per match; 2.78 xG per match; home possession 50.7%. About 11.5 ms per
  match on desktop.
- Home advantage: +2.2 to the home effective attributes before the possession model.
- Fatigue: attribute decay grows with the minute and with (1 - stamina / 100).
- Shot outcome: xG from the scenario base adjusted by finishing, assisting pass and
  the defenders' marking and goalkeeping; then goal with probability xG, on target
  share from xG (blocked or saved otherwise, block chance 20%), and the rest miss.
  Saves, blocks, crosses and keeper saves can all lead to a corner.
- Attribute checks (240 matches per duel): finishing 85 vs 60 scores 477 vs 208
  goals; goalkeeping 88 vs 60 concedes 116 vs 222; passing 85 raises completion from
  79.9% to 83.6%; dribbling 85 wins 2,796 vs 2,419 duels; marking and tackling 85
  concedes 106 vs 226 xG; stamina 95 vs 35 scores 271 vs 185. Over ten seasons the
  four best-rated clubs average position 3.25 and 45.3 points against 10.25 and 14.0
  for the four weakest, produce the champion in 9 of 10 seasons and keep 2.26 goals
  per match.
- Tactic checks (240 matches per duel on equal squads): attacking vs defensive
  mentality 1.09 vs 0.62 xG; fast vs slow tempo 8.4 vs 7.7 shots and 78.3% vs 81.2%
  accuracy; wide vs narrow 3 vs 1 headed chances; high vs low pressing holds the
  opponent to 78.8% vs 80.8% accuracy with more fouls; high vs deep line concedes
  0.93 vs 0.86 xG; direct vs short build-up 77.0% vs 81.7% accuracy and more
  offsides; 5-3-2 vs 3-5-2 concedes 0.80 vs 0.91 xG; 4-3-3 vs 4-1-4-1 takes 8.9 vs
  7.5 shots. Formation fit: same line 1.0, one line away 0.72, two lines away 0.55,
  keeper outfield 0.40/0.45.

## Rendering

- Pixel art 2D in Godot with nearest filtering. The match engine produces a MatchResult
  with the chance list, goal events and stats; MatchView plays that chance list on a
  pixel pitch with 22 sprites (4-4-2 from the starting eleven), ticker, live stats and
  a full-time summary.
- Direct match flow: prepare_player_match() only simulates a preview and does not touch
  the state; complete_player_match(result) applies the matchday from the same RNG
  stream as play_next_matchday(), so live and simulated results are identical. It
  also returns the match seed and both tactic sets, so the live view rebuilds the
  same engine and can run it to the current minute while the clock advances.
- MatchView owns the resumable engine: the clock calls `run_to(minute)` so chances
  come out at their real minute, CAMBIOS pauses the match and swaps a starter for a
  bench player on the pitch, and SALTAR runs the engine to full time. Team lines on
  the pitch are built from the formation of each side, and injuries and substitutions
  from the timeline appear in the ticker.
- Art is original pixel art generated by tools/build_art.py (kits, crests, ball,
  emblem, pitch, UI tiles). Fonts: Pixelify Sans and Silkscreen (SIL OFL).
- UI numbers use Silkscreen for legibility; body text uses Pixelify Sans. Standings
  columns, zone badges, form badges and legend follow the BeSoccer layout; rows that
  open a detail view are built with flat button rows and share the tick sound. Zone
  badges use dark text on light zone colours and the legend is read from
  `League.legend_zones()`, so each competition lists its own zones.
- Player sheet: role chip, name and role with age; TITULAR or SUPLENTE chip in the
  header; MEDIA and POTENCIAL as two blocks; ATRIBUTOS as a two-column grid with the
  eight attributes; RESUMEN with the attack, defense, overall and potential bars.
- MatchView motion is visual only: every sprite faces the camera. Each team plays a
  4-4-2 defined by lane and depth from its own goal, with a depth range and a width
  per line (keeper, defense, midfield, attack). Lines shift toward the ball, widen
  with possession and narrow without it; the nearest outfielder presses the carrier
  from the goal side; the other players hold a compact block. Pairwise separation on
  targets and on current sprites keeps players spaced, and outfielders are clamped
  outside their own six-yard box. The ball is carried at the carrier's feet and
  passed with a real flight to a teammate ahead (with a chance of a turnover to the
  nearest opponent); passes never change the engine result. Each chance animates the
  assister, shooter, defender and keeper stored in the engine chance (matched by
  player id, with a proximity fallback), then play restarts from a central midfielder
  of the team that conceded. Goals show the scorer and assist in the banner, ticker
  and final summary. The ticker also reads the engine timeline: fouls, yellow and red
  cards (red always breaks through), corners and offsides, with a short hold so events
  do not overwrite each other. The live panel shows possession, shots, shots on target,
  xG and corners; the final overlay and the match detail add passes, accuracy,
  dribbles, tackles, fouls, corners, saves and cards when the stats carry them, so
  old saves still open. Outcomes come from the engine's chance list, never from the
  visuals. PAUSA freezes the clock, the celebration timer and the active Tween
  (passes and chance animations), and resumes from the same point.
- Audio: Sfx keeps a small pool of AudioStreamPlayers on the scene root and plays
  generated WAV effects (click, whistle, kick, save, miss, goal) from assets/audio/sfx.
- Desktop window: viewport is 720x1280 with a 506x900 window override; F11, Esc or
  the PANTALLA button toggle fullscreen and persist the choice through GameSettings.
  HomeView and MenuView keep a 684 px page centered on wide screens; MatchView
  centers its 720x1280 scene.
- Flow: the game opens on MenuView. It lists three career slots from
  user://careers/career_N.json; a legacy user://golvento_save.json is moved into slot 1
  on launch. Creating a career rolls one seed, previews the 24 clubs and builds the
  final state from that same seed and the chosen club. Inside a career, HomeView saves
  to its slot path; MENU returns to MenuView.
- Settings: GameSettings uses ConfigFile at user://settings.cfg for sound on/off,
  volume and fullscreen. Sfx checks the setting before playing.

## Save safety

- `save_state` writes `path.tmp`, reads it back, validates the structure with
  `GameState.is_valid_dict`, copies the current file to `path.bak` and renames the
  temp file over the main file. A failed write never replaces a good save.
- `load_state_report` returns the state plus an error code: `missing`, `unreadable`,
  `corrupt`, `unsupported_version` or `invalid`. If the main file cannot be loaded
  and `path.bak` is valid, the backup state is returned with `recovered = true`.
- `delete_career` removes the main file, the backup and any temp file.

## Testing

- Headless GDScript suite (tests/run_tests.gd, 311 checks), including a 2,000-match
  calibration run, a ten-season table spread, six attribute duels and ten tactic
  duels of 240 matches, discipline, AI coach, live substitutions and a live view
  test that drives the match engine through a real scene tree.
- Acceptance: thousands of simulated seasons with sane results, no crashes, coherent stats.
- Match engine tested without rendering.

## Android export

- Godot export templates + Android SDK. Planned for the polish block.
