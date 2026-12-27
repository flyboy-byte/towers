# Towers · plan

**2026-12-26.** Main game: the Godot 4 fight in `fight/` with its war room in `arena/fightroom.py` (`game/` stays playable with no new features). [What the owner wants](docs/INTENT.md) outranks everything here.

**Goal:** medieval pitched battles worth watching on Linux, where skill decides (not luck) and people and AI agents buy, place, command, and bargain while soldiers fight with minds of their own. **Limits:** medieval only (no Romans, no gladiators); people and horses only; original art; no debug/eval access for players.

## What works

- **Play solo or with AI:** front page, camp (buy/place/opening rules), live orders, parley, rematch/swap/menu. Called generals (`codex` / `claude`) and MCP agents work; owner played 7 live battles against GPT Sol (Sol 5, owner 2).
- **The battle:** 23 soldier types, 9 formations, 9 fields (incl. Keep siege), 10 field/siege works, fixed 30 Hz deterministic sim (`--seed`). Men leave to bind wounds, get pulled up, swap spent front ranks, dodge fire, take cover, waver, flee, or make a last stand.
- **The lull:** once per battle, `withdraw` calls everyone back; if unchased, up to 50 s to heal, rest, and mend works.
- **Wars (`--realm`):** 2–4 lords, letters, public pledges, pacts, spared men returning, end story, saved at every council (purse 1000/1500/2000 for single battles).
- **Battle log & learning:** every battle saved locally under `~/.local/share/towers-saves/battles/` (`python3 -m arena.journal`). AI gets last 3 own battles and (with **Studied opponent**) last 5 of the player's.

Details & test notes: [handoff](docs/HANDOFF.md) · [command audit](docs/audit/2026-12-26-command.md) · [troop audit](docs/audit/2026-12-26-troops.md).

## What is not proven

- **Visuals, FPS & sound (F-02):** real-screen review of the new looks, fields, Keep siege, war map, and audio. 500 men runs 18–45 fps on laptop graphics (GDScript tick is the limit; no native core yet).
- **Balance & sieges:** Keep siege, works prices, all 6 sample armies, `axe`/`netman`/`lancer`/`carpenter` (0 bought in the 7 live battles), hurt-man survival, and lulls (0 triggered in 7 live battles).
- **Multi-user & agents:** friend browser seat (`arena/seat/`) on a real phone/LAN, Opus, two called generals at once, wing captains, and a full human-played war.
- **Missing:** battle replays, persistent learning outside a saved war, non-Arch Linux installs.

## Next five things, in order

1. **Fix `ballista`, `cut off` false alarms, and `shaken` visibility.**
   *Why:* In the 7 live battles, 5 ballistae skipped walls, woods, and shields and decided whole games (88 kills, 13.3 dmg/cr). `cut off` fired 30× (even on lone steady or all-knight companies) while `taken in the flank` fired 0×—and `Intent.MOOD` paints them white with no text.
2. **Level the human vs AI command interface & fix Pause.**
   *Why:* Both sides share the 8 s / 40-order cap, but the human lost key info (`intent.gd` caps at 9 companies and hides flank/breath/`news`/`your_dead_by`), lacks `form`/`guard`/`feign`/`relieve`/`when`/`talk`, and `reins.gd` clears the `Space`/`1`/`2`/`3` hint while wall-clock cooldowns keep ticking during pause.
3. **Fix solo-company officers & broken unit promises (`drummer`, `sergeant`, `standard`, `firepot`, `heavy_spear`, `guide.py`).**
   *Why:* `camp.gd` puts every bought unit in its own company, so solo drummers charge into melee and solo sergeants never swap ranks. Firepots discard impact dmg and refuse to throw near friends; heavy spears are blocked by rank 1; `places` is dead code; `guide.py` has stale claims (`axe` fearless, `knight` 14 m shock, "6 works").
4. **Measure hurt men, blocking/healing, balance & FPS (100 / 250 / 500 men).**
   *Why:* Log `blocked`, `healed`, `rested_returned`, and hurt-man outcomes before tuning prices (`shield`, `surgeon`, `levy`, `lancer`, `halberd`, `archer`) or deciding on a native core.
5. **Playtest real sessions: F-02 visual/audio check, one Keep siege, one LAN phone rematch, one full war.**
   *Why:* None of these have been walked through with real people on real screens yet.

## Owner's horizon (kept in mind)

- **Believable, independent minds:** soldiers act sensibly on their own all battle; orders give intent, men handle the how.
- **Tactics & scale:** 500 men smoothly on a laptop, then real castle sieges (computer armies planning them).
- **Lull expansion:** reserve credits held back for reinforcements and building new works during a lull.
- **Wars that remember:** add one scarce resource (e.g. grain), a central crown objective, separate ruler/general agents, and cheap watchable wars (pledges, spared men, and end story are already built, awaiting a real war).
- **Matchups:** several small local models vs one frontier model; mixed-model teams; wing captains with conflicting orders; learning across wars.
