# GOLVENTO

Football without limits.

A mobile football manager built with pixel art and a deep, data-driven simulation.
Offline-first. Android first.

## Status

Playable prototype (Block 1). One fictitious country, two divisions of 12 clubs,
504 players, calendar, standings, match simulation and local saves.

## Tech stack

- Engine: Godot 4 (GDScript)
- Platform: Android (APK/AAB)
- Data: JSON football packs, validated on import
- Testing: headless GDScript suite (GdUnit4 may come later)

## Project structure

```
game/          # gameplay modules (match engine, players, tactics, ...)
assets/        # sprites, animations, stadiums, UI, audio
tests/         # automated tests
docs/          # design, architecture, roadmap, test plan
```

## Running

Open the project in Godot 4 and press F5. The first launch creates a new career.
Jugar partido plays the next matchday, Simular temporada completes the season, and
Guardar / Cargar use a local save file. Export presets for Android come in a later block.

## Tests

```
godot --headless --path . -s tests/run_tests.gd
```

## License

Code and original assets: see LICENSE. Football data packs created by users remain
their responsibility (see docs/GAME_DESIGN.md).
