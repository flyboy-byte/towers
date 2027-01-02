# Towers · the timeline

**2027-01-02.** Goal at the top, work in hand at the bottom of the timeline. **This is a map, not a law:** it keeps big dreams from getting lost or from burying us, and it changes whenever play, evidence or the owner says so. What the owner says now outranks it, and so does [what the owner wants](docs/INTENT.md).

## Logan’s two-minute brief

**2 January · reviewed through `5de8af1` · human controls first (3, 3F, 4).** Logan wants to watch a battle and still compete with an AI. A person has to notice trouble, find the right company and act while looking away costs time. Giving both sides the same orders only solves part of that.

**Landed.** Placing and fighting share a gesture. The company column puts orders under the roster. Hold, Relieve, Fall Back and Rally have clearer limits. F9 now records queued orders too. Logan’s last recorded camera complaint predates these changes. The combined experience still needs human judgment.

**One useful check.** While watching the horse, notice a flank failing. Turn, send a reserve beside the enemy, then return to the horse. Did the right men arrive, keep their assignment and leave everyone else alone? Use F9 on a surprise. Agents can trace the same case without waiting for Logan. Separate time spent noticing, aiming and marching before changing combat or AI.

[Work in hand](#current-work) · [Future command experiment](#command-attention)

<details>
<summary>Earlier play and experiment notes · 29 December–1 January (historical)</summary>

**1 January 2027, 19:30 · you played one battle on e7cc736 (40 bows, 20 shields, 20 spears): lost, 70 dead to 28**

**What it showed.** (1) Twelve knights killed 19 and lost one. Nothing you had opens plate, and our own cards say a knight beats nearly everybody for the same money. Next: what should bring an armoured man down with bodies, not numbers (surrounded, dragged off his feet, worn out; [brief](docs/BRIEFS.md#f-what-brings-a-knight-down)). (2) "Movements and panning and orbits all working together don't work well." **Fixed, unplayed:** moving trailed half a second behind turning; the ground now stays under the pointer, and zoom goes where you point ([how others do it](docs/research/camera.md)). (3) **Slowdown is a slider** beside Slow, kept between battles, and it also sets how slow time runs while you draw. Never between two people.
Tried and taken out: bows sent round by a drawn way stopping as soon as they can shoot. In three replays of your battle it lost more bows (23 to 27 left after a minute, against 33 to 36).

**31 December, 15:30 · the battle above is the only play of what follows**

**Today's question: do organized armies behave differently from crowds? Yes, and it is now the normal game** (`--loose` plays the old way). Three things follow, all by script:
1. **Lines stay lines.** Nobody walks past an enemy within arm's reach. Gaps, the end of the line and three sides at once still work.
2. **Attacking is a choice again.** One order to charge lands as one blow, riders and foot and bows. Against an army that waits and strikes at 8 m, head on: 4 of 10 on the final build (it was 1 of 12). Everything on one side: 2 of 4. Just before the last change to guarding the same two were 6 of 12 and 5 of 6, and attacking an army that never moves won 6 of 6; these counts are small.
3. **There is time to save a line, if you see it at once.** A company more men are coming for than it has shows "22 against 16" as the blows begin (F jumps there). Help sent on that saved the line 18 of 18 times; sent on the old "hard pressed", 1 of 12. Captains and computer generals see the same count, and AI generals read the mood "outnumbered".

**Best next battle:** plain `towers`, no switches. Keep one company back, watch for the numbers, send it. Then lose to somebody and press R.

**Same afternoon: the battle around the fighting** (looks and words only, the reference battles are the same, unplayed). A turning point is now told to a watcher as well as a commander: the lead changing hands, help that came in time, an army down to its last quarter, the last man by name. The end is a few breaths on the field before the book; won, lost and watched differ. A rival you have fought before says what happened last time, from the record. In the book, the button to see it happen again stands beside the reason you lost, and the advice names the company and the second. Not built: a beaten army giving up by itself ([what a believable collapse would need](docs/audit/2026-12-31-emotional-arc.md#what-a-believable-collapse-would-need)).
**Try:** lose to somebody, press R, and see whether the greeting makes you want to answer it. Nobody has listened to the new end sounds.

**29 December, 21:45 · played on e0345c6 (21:28, 30 riders, lost 27 to 23): "they were better"**

**What changed?** F2 switches between drawing one stroke and using right-click for move/attack, right-drag for a line. Both need a human verdict. Your 20:36 battle showed what failed after the click: bowmen told to attack walked up to knights, "everyone attack" pulled men out of a fight to walk round, and a company did nothing once its order was done. Now a captain takes over then, and orders leave faster.

**Earlier work list (historical).** The rule from Codex's review: for every "they don't listen", ask which broke: the click, the march, or staying with it.

1. Redirect one company, the rest carry on. **Fixed:** the others lost their attack and could walk to a wrong spot and wait there.
   From the 21:28 battle, **fixed, unplayed:** an early Hold now survives the opening attack, captain initiative and Rally (30 riders still assigned to Hold at 8 s in an isolated check); riders ran onto stakes they could see (10 dead); a captain sent riders at halberds.
   From the 23:16 loss to Ines, **fixed, unplayed:** his Hold on the spearmen was undone by the plan's own "attack when they are within 12 m". An order now replaces what the plan had waiting; the picked company shows any trigger still armed.
   **You see what the computer is told** (built, unplayed): a small blue tag over every enemy company in sight, what and how many, and whether it wavers. In the Ines battle her 10 riders came round under our own list of keys; tags stand clear of it.
   **A reserve you can trust** (built, unplayed): "hold this ground" in the plan is kept, "wait here" is not a promise. The company you picked shows "Holding · Rally on way".
2. When men cannot do what you said, they say why, over the company.
3. Is there time to save a failing line? **Measured 2026-12-31, by script only. Yes, if it is seen as the blows begin** ("Numbers in time" below); on the old warning mostly no, and here is why. 16 swordsmen holding against 22, a reserve of 10 standing 12 m behind (3 to 5 seeds): sent as the blows began they saved the line every time; sent after a warning, never. The line is gone 15 s after contact, help needs 6 s.
   *Warning:* the game warned before only 14 of 42 breaks (flank, cut off, all running). **Built, unplayed:** "hard pressed" on the marker you know, before 37 of 42, about 11 s ahead, false for 2 of 15 (`FightNerve.hard_pressed`). In the test above it still came too late.
   *Cause:* when a company breaks, 48% of its men are dead, 16% have given up, 5% are running, 31% still stand (42 companies, 11 battles). They are not broken, they are cut down. **Three experiments, all off unless asked for, all unplayed** (31 December, scripts only):
   - `--give-ground` (kept to compare, now on top of the fronts: attack on a waiting army 5 of 8, battles a fifth longer, help on the late warning 1 of 6 instead of 0): men leaned on by more weight than stands with them are pushed back, face to the enemy (`FightSoldier._press`). Whoever is pushed with a friend by him and no enemy at his side or back strikes half as often and guards better; whoever steps after him also strikes half as often (`_footing`, `Combat._cover`). 16 v 22 with 10 behind, same 40 seeds, won: no help 1 off, 2 on; help on the warning **1 off, 8 on**; help at first contact 18 and 19 of 20. Help round the side 5 of 40 on. Even fight (8 of 12), length of battles, flanks, front and back, 36 v 16 and three against one: same winners; the 16 last 13 s instead of 9 against 36. A shield wall beat a frontal charge 9 of 10 instead of 10. "Hold, then charge at 8 m" still beats "everyone charges" 16 of 16 (15 off).
     **Not enough, and why:** men of the line fight this way only an eighth of the time. Within some 5 s the two lines are one knot with enemies on every side, seen in pictures too, so there is no front to step back from. What keeps a front a front is the next entry.
   - **Direction (Codex, passed on by the owner, 31 December): organized armies must behave differently from disorganized crowds.** Formation, reserves, flanks and command all stand on that. First two steps, off by default, unplayed, no combat number touched:
     **Fronts that hold** (normal since 31 December, was `--keep-front`): of the men who got past an enemy, 64 to 80% did it in a duel, going after someone further in. Now a man deals with whoever stands before him (`_nearer`, `_keeps_front`), and only men who can reach a man weaken his guard, not those two ranks back (`Combat.at_him`). *Is it too solid?* Checked: men with an enemy at their back went from 27% to 14% in a deep column against a thin line, not to nothing; fallen men were replaced 11 of 14 times (9 of 15); nobody froze; three companies round one still win; a hole is used; the castle gate still falls, 4 of 4, some seconds later. A gap under 2.5 m between two standing companies is shut, since both can reach whoever goes through.
     **Attacks that arrive** (normal, was `--arrive-together`): whoever is told to charge **by one order** arrives as one blow; companies sent by orders of their own go at their own time (`_same_order`, `_ahead`). Lines at an angle, reserves behind, flank marches, castles and the ford behave (nine set-ups). *Why waiting won:* not breath (0 to 2% of it) and not the ground, but riders 5 s early, foot in pieces, bows 30 m behind and a running line drawing in on its middle. Striking after 5 s is now 37 men to 38. Walking up in order ("advance") still loses to a countercharge, 0 of 4: they get the run and you do not.
     **Numbers in time** (`FightNerve.outnumbered`): seen before 24 of 31 breaks, 15 s ahead, no false one among the 5 companies that held; "hard pressed" 15 of 31, 7 s ahead. 16 against 22 with 10 behind, help sent so long after the first blow won: 0 to 2 s 10 of 10, 4 s 4 of 5, 6 s 2 of 5. *After that* reinforcing still kills 7 more of them and swapping keeps the line 13 s longer, but neither wins.
     In pictures of one battle, 48 swordsmen after 35 s: one line with the two switches, loose clumps without.
     **The computer's general turns down a rescue that cannot arrive in time**, and of those it can make takes the one that matters most: what is lost, whom it leaves open, how sure it is, how fresh they are; a bold one risks more, a careful one less (on for everyone, unplayed). It weighs how fast a company is falling against how far help must walk, compares everybody who could go, sends one at a time and never foot after riders (`General._help`, `_left`, `_walk`). 36 paired battles: before, 9 of 18 rescues were fighting before the company broke; now 5 of 5. Battles won 14 and 15 of 36: wiser, not stronger. The captains had never counted their losses and so thought every line had 15 s left; they count now, the runner's time is the real one, and foot standing by goes in when the enemy is among the bowmen beside it. 12 battles before and after: same winners. "Fresh men left" overstates it: most of them were already charging.
   - **Shot at for a minute and nobody comes near:** an army without a general and with fewer bows now goes to them (`_stare`). One stood under arrows for 20 minutes.
   - **A hill is worth a race** (`General._higher`): a stubborn or watchful general who means to stand takes the crest first if he can be there before you. On the ridge the ring army won 3 of 3 instead of 2, with 28 left instead of 9. Bow armies stay back: with the crest they did worse.
   - **A feint is told when it springs**, not before: "the hook turn about, they only pretended to run".
   - **From the four helpers and the outside audit, not built** ([reports](docs/archive/2026-12-31-helpers/)): prisoners, tents and quarter in every quick duel, a banner in every army and heroes who come back next battle (each changes the rules or claims something untrue: men are new each battle). Computer generals racing for a crossing: next, for row 8. `--rear-waits` is gone. beaten armies that run off (`--army-breaks`, 8 battles: 8 shorter, same winners; it starts at a fixed share of losses, so it is Logan's choice). Swapping a tired company helps sword for sword and hurts when a shield wall is taken out.
   - `--cover`: a man set square behind his shield guards better, one just after his own swing worse (`Combat._cover`). Today it is the wrong way round: set men stop 34% of blows, men who have just swung 42%. Deaths in the first 20 s fall from 10 to 8, 42 of 45 match-ups keep their winner, flanks and charges stay deadly, but the 16 v 22 is still lost. Men waiting for an opening gave no clear gain.
   - `--live`: a man half dead and outnumbered gets out while he can, and once he turns he goes to stand behind the nearest steady company (`_has_cause`, `_regroup`). 42 battles: men who fight again 7 to 38, dead 48 to 44 a battle. Who wins does not change.
   *Comebacks today:* the side whose first company breaks still wins 10 of 42, never when it is by then more than a fifth of its strength behind (0 of 9). With more fresh men than the enemy at that moment it won 6 of 17, otherwise 4 of 25. The losing side has some 17 fresh men left on average. **So a comeback is made of men not yet used, not of men who run.** Captains swapping a losing company out by themselves changed no winner in 21 battles (left out). By hand, "Swap with…" on the warning won 6 of 10 sword fights where running in beside them won 1, and nothing in fights that were lopsided. Also open: what the losing general does with the fresh men he still has.
4. Lost? Change one thing and fight the same battle again (row 10).
   **First cut built, unplayed:** the end screen offers "Back to 0:42, before the last big order". Your orders are given again, the captains and the computer's general think afresh from the first second, and it hands you the army, paused. With no new order it went on exactly as the uninterrupted battle in three checks (20, 25 and 33 s; a runner on the road, an unfired trigger). Only against the computer's general, outside sieges. It is practice: the first result stands.
   **See it happen** (built, unplayed): when a company wavered or lost a third after arrows from the side or a blow in the flank, the end screen offers to show it, wide enough for both. Captions say only what was seen, in order, and only if the replay sees it again; none says what caused it.

**Where effort goes.** First, make a correction land as intended (3 and 3F). Beside that, make the result worth watching and retrying (5, 6, 10). Put public distribution aside. Local-model work has low priority. Keep the existing offline generals and agent matches useful.

**What surprised us?** Keeping a reserve cost men in the reported trials. We still don't know whether a commander could recognize trouble and get help there in time. Compare early and late relief before changing balance.

**When you feel like playing.** Draw two companies across a gap. Redirect just one as the enemy arrives. Did you fight the mouse, the march, or a captain changing the plan? If you lost, what would you try differently? No work waits on this.

**New: the game can be tried without you** ([the loop](docs/PIPELINE.md), from [Codex's audit](docs/audit/2026-12-29-codex-proving-ground.md)): 15 drills with the captains on, a commander who fumbles, pictures of a drill, F9 to keep a bad moment (press it the moment they do something stupid), and `scripts/favorite.sh keep` for a build you liked. An order to a kind of man or a wing now keeps the captains' hands off too. Drills give orders past the mouse, so a click that goes wrong does not show; under Hold, riders still rode 20 to 30 m; none of it says the game is fun.

**Every ready army stakes a claim the game can check** (31 December, unplayed). One `predict` line in each army file. Eleven of them now claim the thing their plan stands on, such as "its wall company does not break for 60 seconds" or "an enemy company is taken in the flank", where they used to count kills; you and an AI can claim a flank too. Settled during the fight with the reason, in the captions that were already there. The seconds are first guesses: set them once the combat experiments are decided (`fight/armies/*.json`), and not towards an even score.

**[A review of how a battle feels](docs/audit/2026-12-31-emotional-arc.md):** four of its five items are in. The fifth, a beaten army that breaks by itself, waits for a front that holds and men who can fall back.

**Proposed, not adopted:** [an audit of strategic depth](docs/audit/2026-12-31-strategic-depth.md). With identical armies in scripted battles, holding and then charging beat nearly everything, and reserves and flanks mostly cost more than they gave. Its five fixes start with making a front last long enough to be helped.

**Open choice.** How far can a captain bend your order? Now: a line you drew and a Hold are kept; sent roughly somewhere, he may act once there. Revisit if it needs babysitting.


</details>
## The goal

> You spend three minutes placing an army and telling your captains what to do. The enemy shows something you did not expect. You send one desperate correction, your men nearly break, a company you forgot saves the battle, and you want the same enemy again at once.

Medieval, AI against AI or you against either, light, free, on your own computer. Skill and not luck. Why: [intent](docs/INTENT.md), [vision](docs/VISION.md), [direction D6](docs/DIRECTIONS.md#d6--a-general-who-plans-watches-and-corrects).

## The directions

| We are improving | So that, toward the goal | Rows |
| --- | --- | --- |
| Command: placing, orders, movement, the same for you and an AI | Your correction does what you meant | 3, 4, in hand |
| Clever plans pay: ranks, balance, a computer general with a character | The enemy surprises you, and the forgotten company matters | 6-8, in hand |
| Worth watching: clash, gore, sound | "Your men nearly break" is something you see | 5 |
| Again: rivals, experiments, challenges, forty men you keep | You want the same enemy at once | 9-12 |
| Shared command, friends and wars (local models deferred) | The first question: can small minds together beat a big one | 13-19 |

## The timeline

Read it from the bottom up. *From*: **owner**, **review** ([28 December](docs/audit/2026-12-28-direction-review.md), trusted by the owner).

| # | What the player gets | Where it stands, and done when | From |
| --- | --- | --- | --- |
| | **FAR: after the polish** | | |
| 17-19 | Independent kingdoms, a great castle; soldiers with motives and generals with war diaries ([feelings](docs/FEELINGS.md), [learning](docs/LEARNING.md)); any map, rain, night, winter | Loose dreams. A field you made can be fought on | owner |
| 16 | Small local models together against one big one, same total budget | Low priority. Revisit when the owner wants the comparison again | owner |
| 15–16 idea | [What can one commander attend to?](#command-attention) | Parked. Revisit if a contest exposes a difference in access or the owner wants to compare command styles. | owner idea |
| 15 | Two people command one army | Waits for you to raise it | review |
| 14 | A local model leads one wing ([brief](docs/BRIEFS.md#d-a-local-model-as-a-general)) | Built, only a scripted stand-in has answered. Parked. No download or model selection needed now | owner |
| 13 | Phone and friend's page | Distribution and setup work parked. Reopen for a concrete play blocker or owner request | owner |
| | **LATER: reasons to come back** | | |
| 12 | Forty men you would hate to lose, over 3 or 4 battles | A retreat to save men feels right | review |
| 11 | Send a friend a challenge ([brief](docs/BRIEFS.md#c-watch-it-again-and-challenge-a-friend)) | Command line only. A friend opens your file and fights it | owner |
| 10 | Try an idea in seconds: 20 swords against 60 levies | What if exists. From idea to fight in under a minute | review |
| 9 | A rival who remembers how you beat it, and says so | Says so: built 31 December, unplayed. It does not change how it fights. Done when you change your army because of what it knows | review |
| | **NEXT: polish the game we have** | | |
| 8 | A reason to leave a good position | Needs your yes if it is something new on the meadow. Waiting is sometimes wrong | review |
| 6 | Battles long enough for a second and third decision | Earlier breaks made relief look hopeless. In the December scripts, help at the numerical warning saved 18/18 lines, at “hard pressed” 1/12. A human needs time to notice and act. Check how long that opportunity lasts across distances and whether another decision follows. | owner |
| 5 | Fifty men whose clash convinces: contact, turning, gore, sound somebody has listened to ([brief](docs/BRIEFS.md#e-one-battle-that-looks-and-sounds-great-the-main-work)) | Shelby's stride and gaits are in (#13): feet stay planted, men lean into turns, horses canter and gallop. Done today: blood, fallen men on the ground, shields, archers who stand differently, sound order. Left: polearms through friends in mid-swing, a listener. 50 men impress more than 500 do now | owner |
| 4 | Placing as quick as ordering | Placing shares the battle gesture and the plan folds to one line. Can you change one company, keep the others in place and start with the frontage you intended? | owner |
| 3F | **Move a formation without rebuilding it** | Two companies cross a pinch point, reform facing the threat and accept a change mid-march. Checked by script, unplayed: a redirected neighbour no longer cancels the others, two companies form up beyond the bridge, a Hold is kept. Separate route, spacing, final frontage and pursuit. [Field cases](docs/COMMAND_FLOW.md#formation-cases). | owner concern, proposed checks |
| 3 | **Telling men what to do is easy** | Company column and contextual orders built. Compare one stroke with F2 right-click/drag on the same emergency. Can you select, aim beside an enemy and confirm without losing sight of the fight? Trace a correct preview followed by a bad march under 3F. | owner |

<a id="current-work"></a>

### In hand now · controls first (3, 3F, 4), with timing and retry alongside

| Work | Where it stands | Done when |
| --- | --- | --- |
| Correct a failing flank (3, 3F) | Trace selection → preview → receipt → route → arrival → held assignment. Compare F2 modes on the same start. | A second order changes only the intended company. Report separately what a human still needs to judge. |
| Time to intervene (6) | Compare immediate relief, delayed relief and no relief on one seed. Then vary distance or ground. | Locate the last effective correction and distinguish delay from an already lost fight. |
| Retry (10) | Use an existing matchup. Change one deployment choice and preserve the rest. | The player can tell what stayed fixed, what changed and where the results diverged. |
| Computer general: five characters, each bound to a name, so Marshal Ines always fights like Marshal Ines (`General.KNOWN`). They differ in what ends their waiting: bold never waits, wide pins you while the horse goes round, stubborn keeps his ground, watchful waits for your mistake, careful shoots or comes on and sounds the horn early. Offline | Built 2026-12-31, unplayed. Before, careful, stubborn and watchful fought the very same battle, order for order, in 2 of 2 matchups; now all five differ in 3 of 3. Over 4 seeds Ines and Osanne lose about as many as a careful general would, Roderic (bold) about 4 more | Each is believable and you can tell them apart without being told |
| You and an AI get the same orders and sight ([audit](docs/audit/2026-12-29-order-parity.md)) | Orders agree in both rule checkers. Left: you see enemies beyond 50 m that an AI is not told of; an AI may set any number in a condition and name a wing, you pick from a list | Nothing hidden either way |
| Bridge | 6 wins to 10 in 16 mirror battles: no clear favourite, not proven fair | 32 more battles |

### What a player can tell us (3, 3F, 4, 6)

Earlier, the owner played e14cd89 at 20:36 and found it frustrating, mostly drawing strokes; riders sent somewhere stood there under arrows. Record concrete play findings in the existing log ([battles](docs/BATTLES.md)).
**Look for:** do the ranks look right (`--brawl` is the old way)? In a bad moment, did you find the company, and did it do what you meant? Was placing quick? Can you see your men in the wood? Does the computer's general react like someone? After losing, what did you want to try next?

<a id="command-attention"></a>

## Future experiment · the commander’s play window

**Preserved 2 January at Logan’s request. No implementation scheduled.** Keep the current contest available. First make it easy for a person to look away from a cavalry charge, save the left and find the charge again. We have no verdict that AI has an advantage. A model may read a report quickly yet lose the opportunity waiting for its next reply. A scripted general and an MCP agent may have very different access.

**Logan’s binoculars idea.** A general focuses on one part of the field. There it can inspect individuals and give precise orders. Elsewhere captains carry on with their last assignment and send reports. A message arrives that the left is buckling. Do you shift focus, send broad instructions through a captain, or trust them while you finish the charge? A spectator could follow that shift in a replay. Keep rival intentions private during play.

**When worth revisiting**, replay the same emergency with sides swapped. Record what each commander knew and when, who could issue which orders, how often they could intervene, and what captains did unattended. Compare the time from first available warning to order and from order to relief. If the gesture or march ate the opportunity, return to rows 3 and 3F.

Try one difference at a time against the existing rules. Narrow detailed sight or precise control to the focused area, limit orders per interval while keeping full sight, or give captains more authority. Apply comparable rules to both seats for a fair contest. For a swarm comparison, share the total command and model budget across helpers. Keep a variant only if it creates an interesting choice about whom to trust or where to look. Equal win rates alone tell us little.

## How it moves

Replace the brief above after a meaningful change in what Logan can do or what we believe. Keep it phone-sized. Include the build reviewed, evidence, one useful thing to try and any actual choice. Do not accumulate entries. For active tradeoffs and reasons to reopen parked work see [D7](docs/DIRECTIONS.md#d7--where-alpha-effort-goes). For the reasoning behind the rows see the [December synthesis](docs/audit/2026-12-29-command-and-purpose.md).

A map, not a law (owner, 28 December): your words, play and evidence come before the order here. Read an audit or idea for its direction, then say where it fits, what it changes, or why not.
The area in hand goes first; an audit of the whole project means every row is looked at again; two players, local AI and wars come well after moving, formations, placing and commanding.
Weigh, do not calculate. Leave the order for a bug or side-by-side work. Stop when a row stops paying and say why. Ask the owner when a change would alter what the game is.

## Behind us

[The state of every part on 27 December](docs/archive/PLAN-2026-12-28.md#where-it-stands-2026-12-27), [battles](docs/BATTLES.md). The rest is in git.

| When | What | Played by a person |
| --- | --- | --- |
| 12-26, 12-27 | The fight in Godot, AI generals, works, siege, wars, surrender and rescue, First Crossing, rivalry, phone app, chronicle | Old versions only; siege on old rules |
| 12-28 | Look and sound, story camera, Watch again and What if, records, drag to lead, order wheel, company cards, battle logs | Yes: won, 29 of 42 standing, "it was fun". Liked spearwork and the building scene |
| 12-28 night, 12-29 | Six-button command screen, sent off and Call them back, placing look and prediction, start screen, break off and re-form, see into the wood, fair meadow | Not yet |
| 12-29 | Computer general (11 wins of 24 against 12 without: not stronger). Flank means a company across yours | Not yet |
| 12-29 | Ranks: a man waits behind the friend before him; cut off means enemies at your back. Equal armies, 140 battles: everyone attacking wins 63% with swords, 50% with spears (was 17 of 18); reserve 53 and 58, round the side 50 and 29, charge 47 and 71, standing 38 and 42 | Not yet |
| 12-29 | Exact repeats (20 of 20). 400 men at 40 to 52 frames a second on automatic quality, measured before ranks | Measured, not played |
| 12-29 evening | Causes found and fixed, nobody's strength or bonus touched: standing spears plant their feet (standing wins as often as charging, 10 of 16 each); wall archers stay on the wall and the gate stops arrows (prepared storm wins 8 of 12, was 7 of 8; it brings two thirds more money); courage spread in every company; nobody is knocked into the river and stuck. riders among bowmen stay and cut them down (17 horse against 35 archers lost, now win); Ranks cost about 1% at 400 men | Not yet |
| 12-29 night | An attack is on the very company pointed at (was: any of that kind on that side; a bent stroke forgot the target). A drag in a crowd keeps the men already picked. A drawn line faces the nearest danger. Companies cross a river together (72 battles 40 to 32, castles 8 of 16 each). Releases: one command, a Linux download | Not yet |

Tried and left out: men striking more slowly at whoever watches them, and waiting 2 or 4 s for an opening (first company still breaks 20 s after contact, 72 battles); tired men stepping back one at a time (battles no longer); riders steering round their own foot when they leave a melee (no quicker: all get clear in about 5 s either way); a general who keeps a company back (3 to 5 men worse a battle, near, early or small: the line breaks 23 s after contact); weapons that break and are picked up (hardly visible).

## Keep this working

- A quick local duel needs no account, campaign or AI model, and is quick to rematch. Light, Linux-first, free software, no Steam, no public server.
- Same seed, armies and build give the same battle; looks, sound and cameras never change who wins ([how](docs/ARCHITECTURE.md#things-that-break-easily)). A manual camera beats the story camera.
- People and AI give orders through the same door with the same limits (not yet true: see in hand). Plans stay secret until locked.
- Men act sensibly on their own (the owner: perfect). Enemy words reach an agent only as enemy words. Scripted rivals cost nothing.
- For a new thing ask: what does someone decide, what does a watcher see, what does it cost, can I still start a quick duel without it?

[Play](fight/README.md) · [how the code fits](docs/ARCHITECTURE.md) · [briefs](docs/BRIEFS.md) · [older findings](docs/BACKLOG.md) · [lasting decisions](docs/DIRECTIONS.md) · [archive](docs/archive/)
