# Towers · the timeline

**2026-12-29, evening.** Goal at the top, work in hand at the bottom of the timeline. **This is a map, not a law:** it keeps big dreams from getting lost or from burying us, and it changes whenever play, evidence or the owner says so. What the owner says now outranks it, and so does [what the owner wants](docs/INTENT.md).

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
| Minds and friends: local models, two players, wars | The first question: can small minds together beat a big one | 13-19 |

## The timeline

Read it from the bottom up. *From*: **owner**, **review** ([28 December](docs/audit/2026-12-28-direction-review.md), trusted by the owner).

| # | What the player gets | Where it stands, and done when | From |
| --- | --- | --- | --- |
| | **FAR: after the polish** | | |
| 17-19 | Independent kingdoms, a great castle; soldiers with motives and generals with war diaries ([feelings](docs/FEELINGS.md), [learning](docs/LEARNING.md)); any map, rain, night, winter | Loose dreams. A field you made can be fought on | owner |
| 16 | Small local models together against one big one, same total budget | One fair match, and what working together saved or lost | owner |
| 15 | Two people command one army | Waits for you to raise it | review |
| 14 | A local model leads one wing ([brief](docs/BRIEFS.md#d-a-local-model-as-a-general)) | Built, only a scripted stand-in has answered. Needs your choice of download | owner |
| 13 | Phone and friend's page | 0.1.1 is out, 0.2.0 follows with a Linux download. A battle on a real phone | owner |
| | **LATER: reasons to come back** | | |
| 12 | Forty men you would hate to lose, over 3 or 4 battles | A retreat to save men feels right | review |
| 11 | Send a friend a challenge ([brief](docs/BRIEFS.md#c-watch-it-again-and-challenge-a-friend)) | Command line only. A friend opens your file and fights it | owner |
| 10 | Try an idea in seconds: 20 swords against 60 levies | What if exists. From idea to fight in under a minute | review |
| 9 | A rival who remembers how you beat it, and says so | You change your army because of what it knows | review |
| | **NEXT: polish the game we have** | | |
| 8 | A reason to leave a good position | Needs your yes if it is something new on the meadow. Waiting is sometimes wrong | review |
| 6 | Battles long enough for a second and third decision | You asked for long battles (26 December); they run about 90 s and the first company breaks 23 s after contact. So a company held back mostly comes too late (spears excepted): find why lines break so soon. A computer general who is losing now sounds the horn, both sides can rest and meet again. Play it | owner |
| 5 | Fifty men whose clash convinces: contact, turning, gore, sound somebody has listened to ([brief](docs/BRIEFS.md#e-one-battle-that-looks-and-sounds-great-the-main-work)) | Done today: blood, fallen men on the ground, shields, archers who stand differently, sound order. Left: polearms through friends in mid-swing, a listener. 50 men impress more than 500 do now | owner |
| 4 | Placing as quick as ordering | Mouse, manuscript look, prediction, start screen, who beats whom on each card: built. You plan longer than you must | owner |
| 3 | **Telling men what to do is easy** (your top worry, 29 December: "it just don't work to command troops") | One stroke, and where it ends decides: attack that very company, or only go there. Built, unplayed. Beside it, on F2, a strategy-game mouse that guesses nothing (29 December, unplayed): play both, keep the better. After your play that evening: every company has a captain who acts by himself once your order is done, bowmen told to attack shoot from where their bows carry, riders do not sit under arrows, nobody leaves a fight to walk round, orders leave at once (unplayed). Next: judge the bottom panel as a whole. You never fix an order by hand | owner |

### In hand now (the bottom). Find causes, never force balance by numbers. Free to take: rows 10, 4, 3

| Work | Where it stands | Done when |
| --- | --- | --- |
| Computer general: five characters (careful, bold, wide, stubborn, watchful). Offline | Built. Over 24 battles each, careful, wide, stubborn and watchful do as well as no general; bold loses about 3 men more. Believable, not stronger | Each is believable and you can tell them apart |
| You and an AI get the same orders and sight ([audit](docs/audit/2026-12-29-order-parity.md)) | Orders agree in both rule checkers. Left: you see enemies beyond 50 m that an AI is not told of | Nothing hidden either way |
| Bridge | 6 wins to 10 in 16 mirror battles: no clear favourite, not proven fair | 32 more battles |

### Waiting for your play (rows 1 and 2)

Nobody has played anything built since your village win on 28 December. After you play, each finding gets a row ([battles](docs/BATTLES.md)).
**Look for:** do the ranks look right (`--brawl` is the old way)? In a bad moment, did you find the company, and did it do what you meant? Was placing quick? Can you see your men in the wood? Does the computer's general react like someone? After losing, what did you want to try next?

## How it moves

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
