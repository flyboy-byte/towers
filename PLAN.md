# Towers · plan

**2026-12-26.** The main game is the Godot fight in `fight/`. The browser game in `game/` stays playable but gets no new features. [What the owner wants](docs/INTENT.md) outranks everything here.

**Goal:** medieval battles worth watching on Linux. People and AI agents buy, place and command armies, bargain, and the soldiers have minds of their own.

## Works now

- **Before a battle:** choose who leads each side (a ready-made army, me, a friend, an AI agent), buy and place men and field works.
- **The battle:** 23 kinds of soldier, 9 formations, five kinds of ground. Badly hurt men leave the line, a friend helps them, and they come back; men on the ground are pulled up; tired front men change places; men under arrows look for cover.
- **Command:** orders now or for later ("when they arrive", "when the enemy wavers"), charges at one kind of enemy in one wing, bargaining, and reports that say what is killing your men.
- **The lull:** once a battle a general can order the whole army to withdraw. If the enemy lets it go, both sides get up to 50 s to heal, rest and mend field works; if not, it is a fighting retreat. Surgeons heal the hurt, carpenters mend works.
- **Purse:** 1000, 1500 or 2000 credits a side, chosen on the start screen.
- **Wars** for 2 to 4 lords, saved at every council. Lords raise the new soldiers and dig in on their own land.
- **Learning, first step:** a general gets its last three battles (what it expected, what happened, what killed its men) before planning the next.

How it fits together and what was checked: [handoff](docs/HANDOFF.md).

## Next, in this order

**Gameplay (2026-12-26):** flanks, rear attacks and isolation now cost a company its heart, and the end screen says what turned the battle. Next: the owner plays and judges it.

The owner's own look at a battle comes first: if the fighting feels off, that is fixed before anything below.

The owner then played GPT Sol and lost, 29 dead to 17, in 169 s. All four of the owner's knights ran. Since then men run only when badly hurt, caught alone, or when the army is nearly gone, and knights, sergeants, standard bearers and berserkers never do. The end screen now counts credits lost.

The owner's first real battle (2026-12-26): "a lot of fun". Placing men was too hard and commanding from a browser too complex, so both now happen on the field with the mouse, and every battle is written down.

1. **Me against a frontier model.** Works: pick GPT Sol, Claude Sonnet or Claude Opus on the start screen. Played once by the owner. AI against AI: pick a general for each side on the same screen; tried only with stand-ins so far, not with two real models. Grok and Gemini still join by hand.
2. **Starting a game.** Done: a front page (fight the computer, fight an AI, watch, a whole war, set it up yourself), rematch, swap sides and main menu after a battle. The war was walked through with stand-ins only. More ready maps are being built.
3. **Skills for each side.** Done: AI generals have a `guide` tool; the player picks a fresh or a studied opponent.
4. **Wars that remember.** Promises, spared men who return and an end story are built; no full war has been played by hand.
5. **Building.** Walls, gates, towers, ladders and the Keep field are built, first version. Nobody has played a siege by hand, and computer armies do not plan one.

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

## From the audit of 2026-12-26 (commit 19929a5)

Fixed the same evening: a rematch with other men kept the old plan; a knight making his stand ignored "fall back"; a fifth waiting order vanished without a word; the start screen now says when a called general has studied your last battles; two called generals were tried together with stand-ins.

Still open, in order:

1. Watch one real rematch, with a friend on a phone (needs people).
2. A choice between a fresh opponent and one that has studied you, marked in the result.
3. The end screen names one order and what followed it.
4. Hurt men: count separately who left, was helped, came back and died later, before changing any numbers.
5. Balance: `wall` against `warband` and `arrows`, sides swapped, with and without works.
6. Frame rate at 100, 250 and 500 men on this laptop before any native code.
7. A general and wing captains with orders that contradict each other.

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

- **More for the lull:** credits held back before the battle that buy men who arrive in it, and building new works in it (today only mending).

## Later

Sieges and castles · hundreds a side with a native core if needed · generals who learn across wars · mixed teams of models · several small models against one big one.

## Reference

- [Handoff](docs/HANDOFF.md): how it fits together, what was run, what was not
- [Roadmap](docs/ROADMAP.md): the older browser game's queue, parked
- [Foundation decision draft](docs/decisions/001-foundation.md), [Phase 0 archive](docs/archive/phase0.md)
