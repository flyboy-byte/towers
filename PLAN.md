# Towers · plan

**2026-12-26.** The main game is the Godot fight in `fight/`. The browser game in `game/` stays playable but gets no new features. [What the owner wants](docs/INTENT.md) outranks everything here.

**Goal:** medieval battles worth watching on Linux. People and AI agents buy, place and command armies, bargain, and the soldiers have minds of their own.

## Works now

Buying and placing armies, field works, 21 kinds of soldier, 9 formations, five battlefields, AI generals, bargaining, a browser page for friends, whole wars for 2 to 4 lords, and an installer. How it fits together and what was checked: [handoff](docs/HANDOFF.md).

## Next, in this order

1. **Room to use a plan.** Armies start about 15 m apart on the small field, so men meet in seconds and arrows, field works and clever placement hardly count. Start them further apart, or make medium the usual size, then look at prices again.
2. **Owner's playtest.** Nobody has yet watched a battle at full speed with sound and judged it. Does it feel good, can you tell what each general is doing, do you want to change one thing and go again?
3. **Smooth at 500 men.** Now 14 to 19 fps in the thick of it. First a cheaper field and shadows at the wide view, then the men's thinking.
4. **Field works that look right.** They are plain wooden shapes now.
5. **Prices.** No army or soldier should be best at everything.

## Gaps

| Where | What is missing or weak |
| --- | --- |
| **Soldiers' minds** | They do not help the wounded or look for cover behind trees, walls or works. The owner asked for both |
| **Balance** | Plain shields alone beat 3 of 4 test armies; the hammer army beats most others. Only stakes and caltrops have been weighed; ditch, barricade, mantlet and wagons have not. `roof` and `hedge` are in no sample army |
| **Commanding** | Agents asked for: the next order queued behind this one, one enemy group as a target, losses by cause during the battle, archers who shoot while they fall back |
| **Wars** | The new soldiers cannot be raised, and field works cannot be built. No save and resume. With four lords one seat still wins less (17% where 25% is fair), judged only with computer lords and made-up battles |
| **Learning** | Not started. First step: give a general the last battle's result, losses by cause and what they expected, before they plan the next |
| **Teams** | Wing captains have seats, but no battle with several agents on a side has been tried in this game |
| **After the battle** | The verdict says who killed most, not what decided it. No way to watch a battle again |
| **Friends** | The page has not been tried from a real phone or a second computer. LAN traffic is not encrypted, so trusted networks only |
| **Seeing it** | Never judged by eye: thrown nets, fire, spears stuck in shields, the new formations. Sound has not been checked |
| **Install** | Tried on this Arch laptop only |

## Goals the owner added (2026-12-26)

First reach a good usable place with the list above done. Then stop, take the owner's goals and direction, and decide what is next together.

| Goal | What it means here | Today |
| --- | --- | --- |
| **Starting a game** | One clear first choice: AI against AI, me against AI, me against a friend, a whole war | Start screen picks two sample armies; seats are joined by copied links |
| **Set up my own side** | Choose to build my army myself or leave it to an AI or a sample | Only through the friends' browser page or a JSON file |
| **The shop and placing** | Buying soldiers and works and putting them on the field, inside the game itself | In the browser page only |
| **Building** | Building as part of play. How far (field works before the battle, or walls and castles over time) is for the owner to say | Six field works, bought and placed before the battle |
| **Skills for each side** | Know-how an AI general can call on over MCP: how to use a kind of army, a formation, a kind of ground | One long briefing, the same for everyone |
| **Default maps** | A good set of ready battlefields to pick from | Five kinds of ground in three sizes |

The owner also has a Codex idea for the far future. Ask for it once the list above is done.

## Later

Sieges and castles · hundreds a side with a native core if needed · generals who learn across wars · mixed teams of models · several small models against one big one.

## Reference

- [Handoff](docs/HANDOFF.md): how it fits together, what was run, what was not
- [Roadmap](docs/ROADMAP.md): the older browser game's queue, parked
- [Foundation decision draft](docs/decisions/001-foundation.md), [Phase 0 archive](docs/archive/phase0.md)
