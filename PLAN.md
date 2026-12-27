# Towers · plan

**Now (2026-12-26):** the Godot fight in `fight/` is the main game; the browser game in `game/` stays playable but gets no new features. [Owner intent](docs/INTENT.md) outranks every proposal.

The goal is a watchable medieval pitched battle on Linux: people and AI agents place armies, say what they expect, command and bargain, and the soldiers have minds of their own.

| Done in `fight/` | Next | Later |
| --- | --- | --- |
| Close-up battles: 13 soldiers, 6 formations, 9 orders, gore, fear, fatigue | 500 soldiers at a playable speed. An owner's playtest: feel, sound, camera | Hundreds of men a side |
| Five battlefields in three sizes, terrain that matters | Friends command from a browser page | Sieges, castles, captains with their own agents |
| AI generals over MCP, bargaining, boards showing each one's orders and reasons | Tune prices so no army is best | Generals who learn from past wars |
| Whole wars: 2 to 4 lords, letters, pacts, betrayals (`arena/realm.py`) | Save and resume a war | Watch a battle again from its orders, desktop installer |

## Ready for what we want? (Claude's view, against [intent](docs/INTENT.md))

| Intent | Where it is |
| --- | --- |
| Fun to watch up close | Strong in stills and at 60 fps; nobody has judged it by eye and ear yet |
| See AI being bold or foolish | Works: reasons, letters and bargains are on screen. Tried twice with small models |
| Lots of strategy | Generals buy their own army with credits. Eight sample strategies each beat at least one other; the hammer won all seven of its fights on one seed |
| Big and long | Wars last 10 seasons; single battles are still about 50 a side |
| Friends over a network | Agents can join over LAN; people have no page to command from in this game |
| Learning generals | Not started |

## Reference

- [Current roadmap & queue](docs/ROADMAP.md)
- [Current handoff](docs/HANDOFF.md)
- [Phase 0 archive](docs/archive/phase0.md)
- [Foundation decision draft](docs/decisions/001-foundation.md)
