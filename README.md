# GOLVENTO

Football without limits.

A mobile football manager built with pixel art and a deep, data-driven simulation.
Offline-first. Android first.

## Status

Early development. Architecture and design phase (Block 0).

## Tech stack

- Engine: Godot 4 (GDScript)
- Platform: Android (APK/AAB)
- Data: JSON football packs, validated on import
- Testing: GdUnit4

## Project structure

```
game/          # gameplay modules (match engine, players, tactics, ...)
assets/        # sprites, animations, stadiums, UI, audio
tests/         # automated tests
docs/          # design, architecture, roadmap, test plan
```

## Running

Open the project in Godot 4. Export presets for Android will be added in a later block.

## License

Code and original assets: see LICENSE. Football data packs created by users remain
their responsibility (see docs/GAME_DESIGN.md).
