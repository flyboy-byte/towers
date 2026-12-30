# Trying the game without a player

So that the owner is not the first to find that the men do not listen. The design is
[Codex's](audit/2026-12-29-codex-proving-ground.md). It costs no model calls, and nothing goes to the owner's battle logs.

## The loop

1. **Change something.**
2. **`scripts/drill.py`** (all drills, under two minutes). Only what differs from the baseline is printed.
3. **Read each changed number** and ask which broke: the order, the march, or staying with it. A change you meant:
   `scripts/drill.py --save` and commit the baseline with it.
4. **Look**, when bodies or routes changed: `scripts/drill.py --look redirect`, one sheet of six pictures.
   `--favorite` draws or measures the build the owner last liked.
5. **A complaint becomes a drill.** From F9: `scripts/drill.py --report <folder>` (under
   `~/.local/share/godot/app_userdata/*/reports/`), then write it into `drills/drills.json`.

A drill is not a test that passes. A green run does not mean it is fun, or even that the mouse works.

## Reading a line

| Number | Meaning |
| --- | --- |
| `heard_s`, `moved_s` | seconds to the runner arriving and to the company visibly setting off (-1: never) |
| `walked_m` against `net_m` | a big gap is wandering |
| `loose_m` | the most strung out they got on the way |
| `idle_s` | standing, out of the fight, with somewhere to be |
| `short_m` | how far from where they were sent |
| `took_over` | a captain gave them new work, so long after the order |
| `drift_m` | how far a company nobody ordered went |

A drill in `drills.json`: `seconds`, `orders` (`t`, `who`, `do`, and `side`, `ahead`, `width`, `target`, as a general
gives them), and if wanted `map`, `general` (`blue` for a computer enemy), `where`, `chaos`, `camera`, `shots`.

## Keeping it cheap

- Scripts measure, agents read the few lines that changed. No agent reads a battle log.
- One picture sheet, not a folder of frames.
- Run the drills you touched by name (`scripts/drill.py hold redirect`), all of them before a push.
- A second agent is worth paying for on a change to how men obey, not on a fix.

## Who does what

- **Builder:** changes it and reads the drills.
- **A reviewer who did not build it** (Codex, or a fresh session), for broad changes: given the diff, the drill output
  and what the owner asked for. Its job is to find where that intent was missed.
- **The owner:** says whether it feels right. No work waits for that.
