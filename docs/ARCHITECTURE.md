# GOLVENTO - Architecture

## Principles

- Match engine is independent of rendering. Visuals can change without rewriting simulation.
- Data-driven: clubs, players, competitions come from JSON packs, not hardcoded.
- Offline-first: no network dependency for gameplay.
- Modular: each system lives in its own folder under game/.

## Module map

- game/match_engine: simulation core (events, positions, tactics, stats).
- game/players: attributes, evolution, injuries, contracts, appearance.
- game/tactics: formations, roles, instructions, set pieces.
- game/clubs: squad, staff, facilities, finances.
- game/transfers: market, negotiations, AI club needs.
- game/competitions: leagues, cups, scheduling, standings.
- game/finances: budgets, salaries, revenue, debt.
- game/database_packs: import, validation, versioning.
- game/stories: scenarios, campaigns, difficulty rating.
- game/staff: employees, delegation, automation.

## Data model (high level)

- Player: identity, attributes (grouped), career, contract, health, personality, appearance.
- Club: identity, squad, staff, finances, facilities, history.
- Competition: format, rules, participants, schedule.
- Football Pack: metadata (version, author, season), competitions, clubs, players, graphics.

## Rendering

- Pixel art 2D in Godot. Match engine outputs an event stream consumed by the renderer.
- Modular sprite pieces for player appearance.

## Testing

- Headless GDScript suite for unit/integration tests (GdUnit4 optional later).
- Acceptance: thousands of simulated seasons with sane results, no crashes, coherent stats.
- Match engine tested without rendering.

## Android export

- Godot export templates + Android SDK. Handled in Block 9.
