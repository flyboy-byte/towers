# Towers · plan

**2026-12-26.** The main game is the Godot fight in `fight/`. The browser game in `game/` stays playable but gets no new features. [What the owner wants](docs/INTENT.md) outranks everything here.

**Goal:** medieval battles worth watching on Linux. People and AI agents buy, place and command armies, bargain, and the soldiers have minds of their own.

## Works now

- **Before a battle:** choose who leads each side (a ready-made army, me, a friend, an AI agent), buy and place men and field works.
- **The battle:** 21 kinds of soldier, 9 formations, five kinds of ground. Badly hurt men leave the line, a friend helps them, and they come back; men on the ground are pulled up; tired front men change places; men under arrows look for cover.
- **Command:** orders now or for later ("when they arrive", "when the enemy wavers"), charges at one kind of enemy in one wing, bargaining, and reports that say what is killing your men.
- **Wars** for 2 to 4 lords, saved at every council. Lords raise the new soldiers and dig in on their own land.
- **Learning, first step:** a general gets its last three battles (what it expected, what happened, what killed its men) before planning the next.

How it fits together and what was checked: [handoff](docs/HANDOFF.md).

## Next, in this order

The owner's own look at a battle comes first: if the fighting feels off, that is fixed before anything below.

The owner then played GPT Sol and lost, 29 dead to 17, in 169 s. All four of the owner's knights ran. Since then men run only when badly hurt, caught alone, or when the army is nearly gone, and knights, sergeants, standard bearers and berserkers never do. The end screen now counts credits lost.

The owner's first real battle (2026-12-26): "a lot of fun". Placing men was too hard and commanding from a browser too complex, so both now happen on the field with the mouse, and every battle is written down.

1. **Me against a frontier model.** Works: pick GPT Sol, Claude Sonnet or Claude Opus on the start screen. Played once by the owner. Next: AI against AI from the same screen. Grok and Gemini still join by hand.
2. **Starting a game.** A whole war from the start screen (today only from the command line), and a set of ready maps.
3. **Skills for each side.** Know-how an AI general can look up over MCP: an army, a formation, a kind of ground.
4. **Wars that remember.** Promises, spared men who come back, and the story at the end. Steps are under [the far goal](#the-far-goal-wars-that-remember).
5. **Building.** Walls and castles. Needs the men's thinking in faster code first.

## Gaps

| Where | What is missing or weak |
| --- | --- |
| **500 men** | 18 to 45 fps on this laptop. The picture is cheap now (11 ms); the men's thinking and moving in Godot script is the limit. Castle sieges need that part in faster native code |
| **Balance** | Each sample army met each other once: `wall` won 9 of 10, `arrows` 8, `warband` 1. None is unbeaten. Ditch, barricade, mantlet and wagons have not been weighed. `roof` and `hedge` are in no sample army |
| **Commanding** | Archers cannot shoot while they fall back. A player can order one man; an AI only companies |
| **Hurt men** | Of 104 who left the line in six battles, 88 were dead by the end and 6 had come back. Judge by eye if that feels right |
| **Learning** | Nothing is kept once the war room closes, except in a saved war |
| **Teams** | Wing captains have seats, but no battle with several agents on a side has been tried in this game |
| **After the battle** | The verdict says who killed most, not what decided it. No way to watch a battle again |
| **Friends** | The page has not been tried from a real phone or a second computer. LAN traffic is not encrypted, so trusted networks only |
| **Seeing it** | Never judged by eye: hurt men being helped, thrown nets, fire, spears stuck in shields, the new formations. Sound has not been checked |
| **Install** | Tried on this Arch laptop only |

## The far goal: wars that remember

From a Codex proposal the owner shared on 2026-12-26 ("something we could drive to, but not necessarily a constraint"). A lord spares a rival's cavalry; two seasons later those riders save him, and a viewer can go back to the letter where it began. It builds on the wars we have. Quick single battles stay the easy way in.

| Step | What it adds | Today |
| --- | --- | --- |
| 1. Fair and saved | Same result whoever sends orders first; every soldier counted; stop and go on another day | Done |
| 2. Promises that count | A public pledge that names a place and a season, so everyone can see it kept or broken | Only general pacts for a few seasons |
| 3. A war you can look back on | Every letter, march, battle and mercy recorded and linked, with spared men followed home | A chronicle in plain sentences, not linked |
| 4. The story at the end | A timeline: one promise, one order, what came of it. If nothing dramatic happened, say so | The winner is announced |
| 5. Something scarce | One thing, such as grain for long marches, if roads and recruiting do not already force hard choices | Nothing |
| 6. A crown to fight over | An optional prize in the middle and a longer war | Nine places wins |
| 7. Rulers and generals apart | One agent rules, another fights | One agent does both |

Also from it: a cheap war where agents only rule and the computer fights, and a secret prediction from each lord, opened at the end. Not taken: four kinds of resource at once.

## Ideas from the owner, not started

- **The lull** (2026-12-26): in a large battle a side can decide to pull back, let medics heal, build more works, and maybe bring in new men. Proposed shape (Claude): a general sounds the horn and the men fall back to their own line. If the enemy lets them go, both sides get a minute or so to bind wounds, repair and build; if the enemy chases, it is a fighting retreat. In place of recruiting: credits held back before the battle buy men who arrive in the lull, so it is a choice and not a gift. Already there: falling back, hurt men resting, field works, bargaining. Missing: a surgeon, building during a battle, men who arrive later.

## Later

Sieges and castles · hundreds a side with a native core if needed · generals who learn across wars · mixed teams of models · several small models against one big one.

## Reference

- [Handoff](docs/HANDOFF.md): how it fits together, what was run, what was not
- [Roadmap](docs/ROADMAP.md): the older browser game's queue, parked
- [Foundation decision draft](docs/decisions/001-foundation.md), [Phase 0 archive](docs/archive/phase0.md)
