# Write a general

A general is one JSON file here. Ask any AI: "Read this and write me a general that beats hammer.json."
Pick a preset on the start screen, or send a custom plan from a friend link or an AI seat over MCP (see `game/play.sh`).

```json
{
  "general": "name",
  "says": "the plan, spoken aloud",
  "expects": "what will happen if you are right",
  "rules": [
    { "when": { "enemy_within": 45 }, "who": "infantry", "do": "charge", "say": "Now!" }
  ]
}
```

- **who:** `all`, `knights`, `squires`, `horse`, `infantry`, `crossbows`, `reserve`, `left`, `right`, `centre`, one company (`knights_centre`, `squires_left`, `infantry_right`), or a list.
- **do:** `hold`, `advance`, `charge` (crossbows shoot; keeps picking new targets), `fall_back`.
- **target** (for charge): `archers` or `horse`. Default is the nearest.
- **when** (all must be true; omit for the start): `time` in seconds, `enemy_within` in metres, `enemy_wavering: true`, `losses` as a share of your army.

Soldiers keep their common sense whatever the plan says: they answer an enemy that reaches them, and shooters step back from swordsmen.

Each rule fires once. A later rule replaces an earlier one for the same men. Orders take a moment to arrive. Each army has knights (centre and both wings), squires (wings), two blocks of men-at-arms and one of crossbows, and a shieldwall in reserve.

Optional wing captains (`left`, `centre`, `right`) can take their own seats under each general — see [SUBAGENTS.md](SUBAGENTS.md).

On the start screen each side also picks an army (balanced, horse, foot or bows), all at the same cost.
