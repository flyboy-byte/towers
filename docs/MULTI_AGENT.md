# Many agents, one battle

**2026-12-27.** The owner asked for several agents on one team, "less than a general, but more than a haiku guy". The design is Claude's and is **proposed**. It is built in `arena/captains.py`, off by default, and has run only with scripted captains: no model has played one.

| Role | Who | Decides | Sees |
| --- | --- | --- | --- |
| **General** | One strong model, or a person | Army, plan, one goal per wing, taking a wing back, terms | Own army, sighted enemies, captains' lines |
| **Captain** (0 to 3 a side) | A hired Claude, or a friend's agent on a wing seat | How and when to carry out that goal with one wing; may ask for help, or refuse once | His wing and the enemy near it |
| **Champion** (0 to 2 a side) | Haiku | What one man does | That man |
| **Soldiers** | No model | Everything local | Their surroundings |

## How it works

- **Down:** the general may give each wing one goal, a sentence of up to 160 characters (`goals` in its plan, offered only when captains are on). After that it speaks by ordering: an order covering a wing overrides the captain, drops his queued order, holds the wing for 20 s (8 s for a captain nobody hired), and becomes his new goal.
- **Up:** `report(words, kind)`, one line of up to 120 characters, 4 a battle, 20 s apart. `help` and `refuse` (once) wake the general; a plain report waits until it next looks.
- **Orders:** the wing seats as before: 12 a battle, 10 s apart, own wing only, no plan, no parley. A hired captain orders for now, not for later, so a kept order cannot fire over the general's.
- **Slow, silent or gone:** nothing waits. The wing keeps its standing orders and its men use their own judgement. The watcher's panel says he has gone quiet.
- **What the watcher sees:** the captain's name on one banner of his wing and in the side panel with his goal; his battle cries, reports, refusal and "The general has my wing" as captions under his own name. A saved flank is not detected or announced.
- **Who is hired:** left first, then right, then centre, skipping a wing with no men and any wing seat a person or their own agent has used. A person can still join a wing from another machine: do it before the battle starts.
- **Model:** Claude Sonnet, or Haiku by choice beside the count. Both picks are remembered. No Opus captains. With a GPT Sol general or a person leading, the captains still spend the Claude plan.
- **Off:** with 0 captains, or Deploy-only, the battle is as before. A wing agent you connect yourself now also has `report`.

## What it costs

From the numbers in the code, for a 4 minute battle (an assumed length, not measured). A "turn" is one wake of a model; each order or report inside it is one more request.

| | Turns | Hard limit |
| --- | --- | --- |
| A hired general (wakes at most every 15 s) | about 8 to 16 | 120 orders |
| One hired captain (news at most every 25 s, a quiet wait lasts 55 s) | about 4 to 10, plus reading its briefing | 12 turns, then he is stopped |
| Three captains on one side | about 13 to 30 more | 36 turns, 36 orders, 12 reports |
| Three on both sides | twice that | six processes, 72 turns |

So three captains can cost two or three times what their general costs. Sonnet captains under a Sonnet general are the same price a turn.

## Where three captains may be worse than one general

- Each sees only his own part: a threat crossing from one wing to another is nobody's until too late.
- Nothing lets captains talk to each other. Two can both wait, or both charge.
- A wing is a third of the line, not a company the general chose. A mixed group across two wings gets split orders.
- A general that micromanages cancels them constantly, and you pay for both.
- Twelve turns run out in a long or paused battle; the last part is then fought on standing orders.

The test worth running: the same general with no captains and with three, and one concrete thing delegation saved or lost.

## Your hand on a captain or champion (proposed, not built)

**Today.** You can order your own companies. That takes the wing from a hired captain for 20 s, and then he carries your order on as his goal. A champion's man obeys your company order, and the champion may move him again 20 s later. You cannot give either a goal, ask anything, or keep your men from them. Clicking a man shows his card but not whether an agent is inside him. The same clicks work by touch.

**One rule when you both want the same men: your order wins, then the captain carries it on.** The wing is yours for 20 s; after that he goes on with your last order as his goal, and you can order again at any time. Built in the room on 2026-12-27. Chosen from the owner's own words, that orders give intent and the men handle the how: no button to remember, and the same for an AI general. A **Hand back** button was considered and left out.

The smallest set worth having:

| Control | Verdict |
| --- | --- |
| Pick him by picking his men, as now (banner, man or number key) | Keep. No new selection mode |
| Take back: just order them | Keep. Nothing to learn |
| **Hand back** button | Left out: the wing goes back by itself, with your order as the goal |
| "Understood" or one objection | Keep. It is his `report` and `refuse` |
| Goal in plain words | Later, through the talk box, if gestures prove too blunt |
| "What are you doing?" | Drop. Show his last line when picked; asking would cost a turn |
| A leash or boldness slider | Drop. One more setting; put it in the goal |
| Controls for champions | Later. Show "Bram is Haiku's" on his card; "guard this man" only if champions earn it |

**Cost and delay.** A new goal goes by runner and counts as one order, waking the captain once. If he is slow or gone, the men keep your last order. **Same for an AI general:** its order keeps a wing until it hands it back, and it sets goals by the same function (`give_goal`), so a person gets nothing extra.

**Next step:** show on the company's bar who leads it ("Yours" or the captain's name).
