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

Standings/competitions:
- Points, goal difference, tie-breakers correct.
- Promotions/relegations apply correctly.

Transfers:
- No infinite money exploits.
- AI clubs fill real needs.

Save/load:
- Round-trip preserves all state.

Performance:
- Match simulation under budget on target device.
- Live match stable fps.

## Manual testing

Each block includes a manual checklist in its handover. Device testing on the user's
Android phone is required before release.
