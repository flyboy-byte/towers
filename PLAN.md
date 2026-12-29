# Towers · the plan

**2026-12-28.** The one status page. [What the owner wants](docs/INTENT.md) outranks everything here.

- **Done:** the whole game runs from the first page to the end screen, against the computer, Sol, Claude or any AI you connect, and it is all on `main`.
- **Played:** the owner, 2026-12-27: slow, attackers could never win the siege, poor sound. Balance and speed fixes since are not yet played.
- **Built 2026-12-28 evening, not yet played:** commanding under pressure, experiments on either side, a local model as a general. What and why: [the assessment](docs/ASSESSMENT.md).
- **Played:** the owner, 2026-12-28 evening, four battles against 52 swordsmen. Read from the logs: lost the first, then won three with spears on Hold. Three more from 21:51 on the hillfort: won one, lost two to 22 bows and 3 ballistas. "Way better than yesterday"; likes the spearwork and the building scene; still had little control over how troops move. Three more from 22:38 on the meadow, all lost. Then, 23:27 on the village with the new controls and Sol as the enemy: **won, 29 of 42 standing, "it was fun"**.

## Now: make that one fight fun

**38 spears, shields and halberds against 52 swordsmen on the meadow.** This is the first test of the loop under [the strategy](#the-strategy), not a replacement for it: if this small fight is worth arguing about and trying again, everything built on it is too. It comes first; the batches below keep their order and their goals, and independent work on them need not wait for a play session. Fun means: you see the threat, you put your line where and how you want it, the clash looks real, and you know why it ended as it did.

| From the owner's games | State, 2026-12-28 20:10 |
| --- | --- |
| Only Rally and Hold were clear | Built: Move, Attack, Go round left or right, and shapes in one press. Unplayed |
| Formations could not be angled and were hard to make | Built in battle: draw a line, its length is the width and its angle the facing. The same on the placement screen, with shapes and turn buttons. Unplayed |
| Moving around the field got lost | Built: the view stays put and only moves while Shift is held; every other click and drag is for the men. Unplayed |
| Spears looked like clubs | Built: gripped up the shaft, point level; heavy spearmen carry a spear. A thrust now stops on the shield or lands in the body, seen in stills. Played: the owner likes it |
| Spears should be good only when used right | Built from bodies, not bonuses: packed men turn slowly and strike only what is before them. Measured: attacked from the front and the side together, the wall keeps 28 of 38 men instead of 35, and still wins. Unplayed |
| No sense of what matters or why it ended | Built: one warning at a time of who is coming and where, the turning point said once, and an end screen that opens with why you won or lost. Unplayed |
| Walls and stakes cannot be seen while placing | Built: they show at once, also while dragged and after undo. Unplayed |
| A longer building scene: crews dig and build, a panning camera, stone sped up | Built: a panning scene of up to 14 seconds, any key skips, the battle clock waits. Played: the owner likes it |
| Little control over troop movement; soldiers should know the best way to carry out a rough command | Built: take hold of men and drag them, by any path, onto an enemy to attack. The captains choose front, ranks and a safe way round; men keep together and turn shields to the arrows (`fight/march.gd`). Replaying the owner's three battles on 4 seeds each gave mixed results, better in two and fewer enemy dead in the third. Unplayed |
| Moves still poor, bottom panel vague (three battles lost, 22:38 to 22:48) | Found in the logs: 8 s between orders, and men shuffled places for up to 8 s before setting off. Now 2 s for every general, 60 orders each; men set off as they stand and at the double. Five timed moves: 30 to 40 % sooner there. New panel: a card for each company with what it is doing, eight fixed buttons. Unplayed |
| Moving everyone spoilt the horse's flank | Built: horse, and men sent round, keep their own job when everyone else is moved. Unplayed |
| The AI had orders the player could not find | Built: right-click opens an order wheel for the ground, an enemy or your own men, with pictures and an outer ring for when. **All orders** shows every order and shape an AI general has, and each card shows breath as the AI is told it. `tests/test_same_orders.py` fails if one goes missing. Opening plans too: on the placement screen, right-click adds an order by pointing, and the plan of the company you picked is listed at the right with its moments, shapes and targets (`fight/plan_board.gd`). Unplayed |
| Merge companies, never by accident | Built: one press while placing, with Undo and Split up; in battle only on the bottom row: Join…, tick the cards, Make them one, or drag one card onto another. AI generals have the order `join` too. Unplayed |
| Restart did not work | R was switched off for a commander and nothing took its place. Now a Restart… button. Unplayed |
| Weapons that break and are picked up | Tried and left out: hardly visible in a crowd, and it changed who wins (branch `gem-break`) |

- **Next:** [the direction review, in order](#next-from-the-direction-review). [Live decisions](docs/DIRECTIONS.md), [command brief](docs/COMMAND_FLOW.md), [component audit](docs/COMPONENT_AUDIT.md), [engine review](docs/ENGINE_REVIEW.md) (no migration), [why we play](docs/VISION.md).

## Next, from the direction review

[D6](docs/DIRECTIONS.md#d6--a-general-who-plans-watches-and-corrects) says why. In this order; 3 and 5 can run beside the others.

| | Work | Done when | Batch |
| --- | --- | --- | --- |
| 1 | **The whole command screen judged at once:** cards, buttons, wheel, All orders, keys, dragging, plan board. Cut or fold what repeats. Captains say why they turn aside ("Going round: stakes ahead"). Main body, sent off and truly everyone look different | One battle is commanded with few things on screen and no wondering who will move or why | A |
| 2 | **A reason to leave a good position:** one place or thing worth holding on the ordinary meadow. Today a computer side with no general walks at you after 20 quiet seconds, so waiting pays | Holding still is sometimes wrong, and the enemy can refuse a trap | A |
| 3 | **Where the time goes,** measured standing, marching, at the first clash, in a long melee and in a rout. Below 20 frames a second the battle itself runs slow. Then fix the largest | 400 men no longer play in slow motion | F |
| 4 | **Seven matchups checked:** spears against horse in front, loose spears caught moving, swords inside the points, spears from behind, packed spears under arrows, bows caught by horse, tired horse on ready foot | Each goes the way a body would, or has a physical fix | C |
| 5 | **Big files split as they are touched:** picking, building orders, waiting orders, mouse and keys, previews, cards, time. Code moves only; reference battles the same | `reins.gd` and `fight.gd` are each a few clear parts | all |
| 6 | **A rival who remembers you,** and shows it: "You always hold the middle with spears. I brought bows." | You change your army because of what they know | D, E |
| 7 | **Experiments in seconds:** ready questions such as 20 swordsmen against 60 levies, or how narrow a crossing lets 50 beat 200 | From the idea to the fight in under a minute | B |
| 8 | **Forty men you would hate to lose:** three or four battles with the same army, its wounded, prisoners and dead, and almost nothing to manage | A retreat to save men feels right | E |
| 9 | **A captain for one wing,** a local model if possible, and results marked as picks from a list, writes its own plan, or leads and adapts | You leave a wing alone and it holds. The real model waits for the owner's choice of download | D |

Later, each a way to play and not a new system: plans only, live command, command with planning pauses, command through captains, and a strict comparison.

## The strategy

The game is a loop: **see it, act on it, argue about it, try again.** Work goes to the weakest join in that loop, in batches, and several can move at once.

| Batch | The player gets | Done | Next |
| --- | --- | --- | --- |
| **A. Save the battle you are watching** ([D2](docs/DIRECTIONS.md#d2--watching-must-leave-room-to-command)) | See trouble, reach the right men, get back to the show | Numbers for life, F and V, edge marks, receipts, steady camera, small panel, the rival's plan hidden | Phone and the friend's page; one alarm sound |
| **B. "Give me that army"** ([D1](docs/DIRECTIONS.md#d1--an-argument-worth-replaying)) | A loss turns into the next match | Take their army, a list of tries, the unused reserve named | From a turning point straight to camp; a challenge file for a friend |
| **C. 50 men who convince** | A clash worth showing someone | First pass (table below) | One ugly impact at a time, 25 against 25; formation turning |
| **D. A mind you trust** | A free rival, then a captain for one wing | `arena/local_general.py`, tried only with a scripted stand-in | A wing link in the game; a real model (the owner's choice of download) |
| **E. Somebody remembers** | A mercy or betrayal that matters next battle | Spared men return, lasting shields | One remembered act shown before the next choice |
| **F. Smooth on this laptop** | No slow motion at the sizes people buy | Measured: 200 men about 47 frames a second, 400 about 20 | Crowd drawing, then soldiers' acts |

## Batch C in detail

From the outside review (2026-12-28), merged with what was left. The bar: **50 men fighting should impress more than 500 do now**, before bigger armies. No new campaign rules; more troops wait.

| | Step | Built 2026-12-28, not yet watched by the owner | Left |
| --- | --- | --- | --- |
| 1 | **Soldiers with weight** | Spears lower, men set their feet against horse, braking stance, uneven stride, hurt men stoop and stumble, ranks push into the backs ahead, dirt where a heavy blow is stopped | Judge it moving; formation turning |
| 2 | **Camera as director** | Gate, assault, first blows, last stand, rescue, relief, cut off, a line running; stays out of walls; your control wins | Shot length and timing, from watching |
| 3 | **Commanding feels good** (now batch A) | See-through company while you drag, a messenger's flag to the company, a horn on a charge | Flag is easy to miss on short rides |
| 4 | **Siege show and sound** | Ram shout, gate dust, shields up on the approach, horn and roar for the assault, quiet before it, a beaten side sounds lower, recorded blades, wood, stone, bow and crowd ([sources](fight/sounds/PROVENANCE.md)) | Listen: nobody has heard the mix. Horns, deaths and music are still made up or missing |
| 5 | **Fast and fair** | Frame time unchanged (26 ms a frame, 419 men, before and after); reference battles unchanged | Quicker rematch and placing; frame rate on the owner's screen |

Check each look change on the same recorded battle before and after: same result, no slower.

**Also built 2026-12-28, not yet watched:** short lines for a watcher (cut off, open flank, bows alone, fresh men going in, prisoners in reach, an army running), in `fight/herald.gd`; silent when a person commands a side.

**Also built 2026-12-28, not yet played:** you, Sol, Sonnet and Opus keep one shield under any battle name, with a short record counted from the battle logs on the match-up page, the reveal and the chronicle (`arena/records.py`; match-up page seen in a still).

**After those:** richer ground and surroundings, placing screens in the manuscript look ([brief A](docs/BRIEFS.md#a-placing-your-army-and-the-by-hand-start-screen)), watch again and challenges ([brief C](docs/BRIEFS.md#c-watch-it-again-and-challenge-a-friend)), a local model as a general ([brief D](docs/BRIEFS.md#d-a-local-model-as-a-general)).

**Questions for an owner session, independent work can continue:** play the siege again; one short war as a lord; frame rate on their screen; whether the pike crowding rule is enough or weapons must really collide (costs speed).

## Gaps when work stopped (2026-12-28)

- **Rematch drift:** cause found and fixed 2026-12-28: champions' orders (and orders waiting for their moment) were never recorded, so a replay left them out. Four replayed battles with champion orders matched tick for tick.
- **Never watched or heard:** the new visuals, the end-screen buttons (Watch again, Change one decision) and the What if table, the named soldiers under "Remembered", the on-screen captions, the sound mix.
- **Phone:** v0.1.1 has not been tried on a real phone. It was built before Watch again and the What if rematch (`c8d49ed`), so it has neither.
- **Not started:** making a challenge file from a battle in the game and opening one there; soldiers who carry over between campaign battles; environment variations (rain, night, winter); a real local model (the program for it is built); a distributed command experiment.

## Where it stands (2026-12-27)

State is from reading the code and headless runs. "Played" means by the owner or anyone else, on the version that is on `main` now.

| Track | State | Played | Next |
| --- | --- | --- | --- |
| Every way in and out (audit, 2026-12-27) | RAN by pressing the real buttons: quick battle, watch, First Crossing, rematch, swap, change one decision, rivalry, a war with one battle by hand, resuming a saved war. Fixed: First Crossing's no-orders rule, purse and champions leaking into the next battle; name tags adrift in the opening shot | n/a | Same again after big changes |
| Command by hand (stage 1) | Built | No | Owner plays it |
| Reading the battle (stage 2) | Built | No | Play |
| Surrender, exchange, late rescue (stage 3) | Built | No | Play: how often men give up; can a rescue land |
| Worth watching | First pass of all five steps, 2026-12-28; stills looked at off-screen, motion and sound not | No | Owner watches a siege with sound on |
| Siege | 2026-12-27: the owner played it, attackers could never win. Now: engines and works have their own build credits (650 attack, 200 defend), attacker army 1.2x, fire pots toned down, foot wait for a way in and storm together, ram drags clear, a beaten assault ends early. Replays of the owner's battles: attackers kill far more, still lose with old plans | Yes (old rules) | Play it again |
| Evening flow, sound, blood, soldier behaviour (stage 5) | Built | No | Three battles in a row; listen |
| Short wars, command or watch per battle, spared men return | Built. In 120 scripted wars with 2, 3 or 4 lords, 119 had 3 or 4 battles and one had 2 | No | Play one: be a lord (Me), or watch four computers |
| First Crossing duel (secret plans, reveal, prediction checked) | Built. The reveal now goes field, one army, the other, both, with company names, pause, skip and a watcher's own call; claims are worded from their condition (2026-12-28; stills looked at off-screen, never watched moving or heard) | No | Play on a real screen |
| Three-round rivalry | Built: "Make it a three-battle rivalry" after a standard desktop open-field battle with a war room (First Crossing excluded); all three are always fought. Round 2 swaps sides, round 3 swaps back; both plan afresh every round (changed 2026-12-27, not run since) | No | Play one; then Sol against Sonnet |
| Commander records and shields | Built 2026-12-28 from the logs on this computer; nothing is told to an AI. Guests and the computer have none | No | Play some battles and see whether the two lines say anything worth reading |
| Watch again and What if | Built 2026-12-28: from the end screen, no AI asked (RAN headless, not seen on screen). Replays record champions' orders too since 2026-12-28 | No | Look at both screens |
| Challenge file, match record, replay | Command line; recorded orders now replay in the order and on the tick they were given | No | Try replay on the hard endings |
| Hold until relieved | Flag only (`--relief`) | No | Try it |
| Phone and friend seat (reconnect, revoke, swap, watch link) | Built; revoke, swap and watch have no button in the game | No real phone | Try on a phone |
| Wing captains (AI helpers under a general) | Built, off by default, 0 to 3 a side, Sonnet or Haiku ([design](docs/MULTI_AGENT.md)). No model has played one yet | No | One battle with 1 captain a side |
| Manuscript menus and battle scrolls | Built: front page, match-ups and score scrolls; one line in `fight/look.gd` changes the look. By-hand setup and deployment still have the old style | No | Bring those screens over |
| Chronicle (the end screen) | Built: an open book with an ink map of the field, dated turning points and why the line broke, predictions, losses, the AI winner's own words, the full tally behind a button; one page on a phone. Names up to two standouts from each army under "Remembered" (2026-12-28; RAN headless, not seen on screen). RAN on open field, siege and a three-round rivalry; pictures looked at | No | A live rescue, an AI's own words, a war, a real phone |
| Works assembled before battle | Built: bought stakes, ditches and engines go up in the four-second opening. Looks only, skippable; shorter on low quality, which is what a laptop without its own graphics card gets | No | Judge it on a real screen |
| Moving barricades on every map | Built: bowmen told to advance push the mantlet beside them, both sides, any field; on hold it stands. RAN on meadow, ford and village | No | Buy two, order the bows forward |
| Any AI, not only Sol and Claude | Built: "An AI I connect" stands beside them on every match-up; a page then gives the text to paste (Claude Code, or address and header for any MCP client or local model) and says when its plan is in. RAN with a scripted stand-in | No | A local model for real |
| AI generals | Work over MCP. The owner played GPT Sol on 2026-12-26 and 27, on earlier versions ([results](docs/BATTLES.md)) | Older version | Rematch after the controls pass |
| Big battles | Size **not decided**. Simulation timed, drawing not ([scope](docs/SCOPE-campaign-and-scale.md)) | No | Measure frame rate on their screen |
| Comparison report, compatibility exercise, scale measure | Built as commands | n/a | Real runs |
| Android app | v0.1.0: signed APK on the releases page, built by `.github/workflows/release.yml` when a tag is pushed (raise `version/code` and `version/name` first, and update `docs/RELEASE_NOTES.md`). On `main` since, not in that APK: troop list scrolls by finger, tap and hold wording, rules of war folded, larger interface, speech above the order panel, two back swipes to leave a battle (2026-12-28; RAN on a computer with simulated touch) | Never on a phone | Release v0.1.1, then install and try |
| Browser game (`game/`) and grid prototype | Parked; still run | n/a | Nothing |

## The game we are polishing toward

Mainly AI generals against each other, which the owner can also play. Medieval, gritty. Men act on their own; generals make bold calls and keep their word or break it. **A decision should feel consequential:** you see a flank in danger, answer, and watch whether runners and men get there in time.

A part is **finished** when you **see** it happen, know **why**, **had a say** with one obvious action, and it leads smoothly into what comes next.

## Do not drift

The risk is a big strategy game where agents happen to be selectable, or a scoreboard nobody wants to watch. **Grow the number of matchups a person can set up, share and come back to before growing the number of systems to learn.** A quick local duel stays complete on its own. ([Expansion audit](docs/audit/2026-12-27-expansion.md).)

Every new feature answers four questions: what decision does someone gain; what would a watcher see; what does it cost to set up, in credits, frame time and upkeep; and can I still start a quick duel and rematch without it?

## Keep this working

Already there and what makes it good. Later work must not break it. Sources: [INTENT](docs/INTENT.md) and the [audits](docs/audit/).

- A quick local duel is complete: no account, campaign, result file or AI model needed.
- Skill, not luck: the same seed, armies and build give the same battle at any frame rate, speed or camera. Looks, gore, sound and cameras never change who wins ([how](docs/ARCHITECTURE.md#things-that-break-easily)).
- Equal money, different ideas, plus the same-army contest. Plans stay secret until locked where the mode says so.
- Men act sensibly on their own, all through the battle. The owner called this idea perfect.
- People and AI give orders through the same door, with the same order limits and runners.
- Generals talk, bargain, surrender and keep or break their word; enemy words reach an agent only as enemy words.
- Any MCP client can take a seat. Scripted rivals cost nothing, and agents are woken by events, not polled.
- The look the owner likes, on four quality levels. A manual camera always wins over the story camera.
- Light, Linux-first, free software, no Steam, no public server.

## Ideas not yet chosen

None of these is decided. Proposed by Claude, Codex or an outside audit unless [INTENT](docs/INTENT.md) says the owner asked.

- **Gore and physics pass** (the owner asked for it; only blood and death effects exist so far).
- **Any map:** nine built-in fields today; no way to load your own (the owner asked for an engine that works with any map).
- **Soldiers with motives,** speeches and promises ([FEELINGS](docs/FEELINGS.md)); **generals that keep a war journal** ([LEARNING](docs/LEARNING.md)); **general and captains** as a named event ([MULTI_AGENT](docs/MULTI_AGENT.md)).
- More story after a battle: the men who broke the line by name, what each general would change next time, replay seeking.
- **Build time before battle** (the owner likes it, nothing decided): works go up on screen, and maybe a separate build allotment for sieges ([scope](docs/SCOPE-build-time.md)).
- One scarce thing in wars (such as food), only if play shows a missing choice.
- A courier batch: a few different orders sent as one dispatch.
- Speed-up: profile the simulation first, native code only if that is not enough ([Go experiment](docs/GO.md), parked).

## Stages

**Stages 1 to 5 were built on 2026-12-27 and load and run; none has been played.** A stage ends when the owner has played it and said yes. Open items: [docs/BACKLOG.md](docs/BACKLOG.md).

### 1. Command feels good
- **One order you can trust:** nothing selected, selected and everyone are different things; a newer order replaces the waiting one; nothing is lost or recalled silently.
- **One gesture per thing:** click a company, right-click ground to move or an enemy to attack, Escape to back out. Hold, charge, fall back, more; everything else behind *more*.
- **The order is visible:** flag and path, the runner leaving, the company acknowledging it, and a word when it fails.
- **Less on screen:** small panels, none while only watching.
- **Done when:** in four of five tries a flank can be moved, redirected and reinforced with no accidental army-wide order.

### 2. The battle can be read
- A short feed of what your captains report, the same words the AI gets.
- Company banners stand out against the new ground; a warning on the banner before it breaks.
- What is killing you, and what enemy you can see, in one line.
- For watching AI against AI: the camera finds the moment that matters, the general's reason sits beside it, the summary says what turned the fight.
- **Done when:** after a battle the owner can say why it was won without opening a log.

### 3. Surrender and exchange are moments
- A company is seen to be in trouble first: cause named, an answer possible (open a retreat, rally).
- Giving up is visible and much rarer; each man judged himself, nobody far off swept up.
- Sworn quarter is automatic, breaking it deliberate. One exchange offer at a lull, with numbers and names, then the walk home.
- **Late rescue:** a company has yielded; a reserve breaks through and brings Rally while the fight is live. Fit men it reaches reform with the health and breath they had, the wounded are tended, men still under guard stay held, each man counted once. A whole army that lays down arms still ends the battle. Camps, escapes and revolts are separate later experiments.
- **Done when:** a watcher can explain every surrender, the loser had a fair chance to stop it, and a last reserve can really save people.

### 4. The siege ends like a climax
- The ring on screen: both counts, progress of 10. Knocked-down men decide nothing.
- Attackers holding on at time-out get one unbroken try. The result shows what it cost.
- **Done when:** the last thirty seconds are tense and nobody is surprised by who won.

### 5. The whole evening flows
- Open, pick, place, fight, end screen, rematch: no dead ends, no hunting for buttons, placing as quick as ordering.
- The general remembers and says so at the rematch.
- Sound, deaths and the new graphics checked together; smooth at the army sizes actually bought.
- Soldiers stop doing the dumb things listed in the backlog.
- **Done when:** three battles in a row with nothing confusing or broken.

### 6. Rivalries
Not a bigger world yet: make a three-battle rivalry irresistible. These priorities can overlap where dependencies allow. Steps 1 to 3 and "Hold until relieved" were built early, on 2026-12-27, and are unplayed (see the table).

1. **First Crossing**, a fixed duel every release must still do well: same public rules, 3,000 credits each, both plans secret until both are locked, a short reveal (names, costs, one prediction each), then result, the prediction checked, and rematch / swap / change one thing. Works offline; no model calls after lock.
2. **Rematch series:** blind draft, swap sides, swap back; both plan afresh each time from the same recap. Each rival keeps its own memory, whatever colour it plays. Never forced.
3. **Share a challenge and replay it:** a small data file (map, purse, rules, no secrets or code) and a same-build replay another computer can run without a model.
4. **One real captain on another machine** against a scripted rival, surviving a disconnect.
5. **Local team against a flagship**, same total budget, with one concrete thing delegation saved or lost.
6. **One** of: "Hold until relieved", or one campaign story where spared men come back. Whichever play asks for.

If time is short, stop after step 2.

## How we work

- Follow the [development strategy](docs/DEVELOPMENT_STRATEGY.md). Batch related tasks and advance independent work. One editor at a time for `fight/reins.gd`. Gather questions about feel for a useful play session without blocking the next task.
- Keep the abilities, hide the buttons. No new troops, maps, resources or rewrite until stage 5 is done.
- Use scripted armies for repeats. A match against Sol can provide a live check when explicitly authorized.
- After each playtest ask: what decided it, was it clear, what do you want to try next?

The stages and their pass marks are proposals built from the owner's words and the [polish review](docs/audit/2026-12-27-polish.md); the owner changes them freely.

## Where things are

| For | Read |
| --- | --- |
| What the owner wants | [INTENT](docs/INTENT.md) |
| Every audit finding and its status | [BACKLOG](docs/BACKLOG.md), [audits](docs/audit/) |
| Wars and big battles | [SCOPE](docs/SCOPE-campaign-and-scale.md) |
| How to build the next steps | [BRIEFS](docs/BRIEFS.md) |
| How to play | [fight/README](fight/README.md) |
| How the code fits, what breaks easily | [ARCHITECTURE](docs/ARCHITECTURE.md) |
| Results so far | [BATTLES](docs/BATTLES.md) |
| Old plans, proposals and Phase 0 | [docs/archive/](docs/archive/) |

Play: `fight/install.sh` once, then open **Towers**; reopen it after updates.
