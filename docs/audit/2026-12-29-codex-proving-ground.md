# Codex: get better at noticing when Towers is bad (29 December 2026)

**By Codex (ChatGPT), relayed by the owner, who trusts it.** It read the repository through e0345c6. This keeps its whole
argument; the wording is shortened. Built from it the same evening: [the loop](../PIPELINE.md).

**The argument.** A great deal gets built between very short stretches of anybody playing it, so the owner is the first to
find that basic commands fail. Long autonomous sessions are fine, if they are given better ways to judge their own work.
Getting frustrated with the controls is healthy: the owner now judges Towers as somebody who wants to play it. The ambition
(AI commanders, delegation, kingdoms) stays; this is what makes it affordable.

| Codex asks for | What exists now |
| --- | --- |
| Do the reference battles use the path a player uses? (They run `--quick`, without captains.) | Right: they did not. Drills run with the captains on; the references stay as they were |
| Captains may miss orders to wings, kinds or men still with a runner | Confirmed by reading, fixed |
| A Hold in the first second may be taken for placing | Confirmed by a drill; fixed in b26b8d1 by the main session |
| A proving ground of repeatable situations, measuring the way there and not only the end | `drills/drills.json`: time to hear and to move, walked against straight, how strung out, standing idle, captain takeovers, what the others did |
| No invented pass marks: record how it behaves, then improve | A baseline; only what changed is printed |
| A scripted commander who plays badly | "fumbling" drills: changes their mind, wrong companies, impossible places, orders at once |
| Old and new build side by side, several cameras | `--look` and `--favorite`; cameras overhead, commander, side, ground |
| Development, candidate, favorite | `scripts/favorite.sh`; a candidate is a push whose drills were read |
| A "what the hell just happened?" key with what led up to it | F9, and `drill.py --report` plays it again |
| Builder, adversarial reviewer with fresh eyes, cheap routine checker, visual reviewer, owner as creative director | [Who does what](../PIPELINE.md#who-does-what) |
| Never call an automated result proof of fun; say what improved, what is unsure, what to try | The brief at the top of the plan |
| Effort: command 30, scenarios 20, captains 15, visuals and capture 15, combat feel 10, rematches 10 (per cent) | Read as direction for this stretch, not a quota |

**Not covered yet.** A drill for rescuing prisoners; the mouse itself (drills give orders after the click); a visual
reviewer has looked at one sheet only; pause is imitated by several orders on one tick.
