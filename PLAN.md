# Towers · the timeline

**2026-12-28.** One page: where we are going at the top, what we are doing at the bottom. **We always work on the bottom row.** When it is done it moves to [Behind us](#behind-us) and the row above becomes the bottom. [What the owner wants](docs/INTENT.md) outranks everything here.

## The goal

> You spend three minutes placing an army and telling your captains what to do. The enemy shows something you did not expect. You send one desperate correction, your men nearly break, a company you forgot saves the battle, and you want the same enemy again at once.

Medieval, AI against AI or you against either, light, free, on your own computer. Skill and not luck. Why: [intent](docs/INTENT.md), [vision](docs/VISION.md), [direction D6](docs/DIRECTIONS.md#d6--a-general-who-plans-watches-and-corrects).

## The timeline

Read it from the bottom up. The number is the order of work. *From* says who asked: **owner**, **review** ([28 December](docs/audit/2026-12-28-direction-review.md), trusted by the owner), or **proposed** (nobody has chosen it yet).

| # | Area | What the player gets | Serves the goal by | Done when | From |
| --- | --- | --- | --- | --- | --- |
| | | **FAR: another kind of play.** Not before the polish below is done and the owner says it is fun | | | |
| 19 | campaign | Independent kingdoms, longer wars, a real siege of a great castle | More powers with their own aims | Not defined | owner |
| 18 | minds | Soldiers with motives, generals who keep a war diary ([feelings](docs/FEELINGS.md), [learning](docs/LEARNING.md)) | Minds worth arguing about | Not defined | owner |
| 17 | maps | Any map, your own included; rain, night, winter | New ground, new plans | A field you made can be fought on | owner |
| 16 | local AI | Small local models together against one big one, with the same total budget, compared strictly | The first question the project asked | One fair match, and what working together saved or lost | owner |
| 15 | two players | Two people commanding one army. Waits for the owner to raise it | "Hold on, my horse is halfway round" | Two people save each other once | review |
| 14 | local AI | A captain for one wing, by a local model. Needs the owner's choice of download. Results say: picks from a list, writes its own plan, or leads and adapts ([brief](docs/BRIEFS.md#d-a-local-model-as-a-general)) | You correct, they carry it out | You leave a wing alone and it holds | owner |
| 13 | phone | Phone and the friend's page: a real try, then v0.1.1 | Anyone can join | A battle on a real phone | owner |
| | | **LATER: reasons to come back** | | | |
| 12 | campaign | Forty men you would hate to lose: 3 or 4 battles with one army, its wounded, prisoners and dead, almost nothing to manage | "Your men nearly break" matters | A retreat to save men feels right | review |
| 11 | sharing | Send a friend a challenge; go from a turning point straight to placing ([brief](docs/BRIEFS.md#c-watch-it-again-and-challenge-a-friend)) | Argue about it, then prove it | A friend opens your file and fights it | owner |
| 10 | experiments | Experiments in seconds: 20 swordsmen against 60 levies, how narrow a crossing lets 50 beat 200 | Another idea at once | From the idea to the fight in under a minute | review |
| 9 | rivals | A rival who remembers how you beat it, and says so | "The same enemy again" | You change your army because of what it knows | review |
| | | **SOON: polish the game we have.** Moving, formations, placing, commanding | | | |
| 8 | balance | A reason to leave a good position: something worth holding on the ordinary meadow, and an enemy who can refuse a trap | "Something you did not expect" | Waiting is sometimes wrong | review |
| 7 | balance | Seven matchups that go as bodies would: spears against horse in front, loose spears caught moving, swords inside the points, spears from behind, packed men under arrows, bows caught by horse, tired horse on ready foot | A good plan beats a bad one | Each holds, or has a physical fix | review |
| 6 | speed | No slow motion with 400 men: measure standing, marching, first clash, long melee and rout, then fix the largest. 200 men ran at about 47 frames a second, 400 at 20; below 20 the battle itself slows | Corrections land in time | 400 men at full pace on this laptop | review |
| 5 | combat look | Fifty men whose clash convinces: contact, turning, gore, a sound mix somebody has listened to ([brief](docs/BRIEFS.md#e-one-battle-that-looks-and-sounds-great-the-main-work)) | It is worth watching | 50 impress more than 500 do now | owner |
| 4 | placing | Placing screens in the manuscript look, placing as quick as ordering ([brief](docs/BRIEFS.md#a-placing-your-army-and-the-by-hand-start-screen)) | The three minutes of planning are a pleasure | You plan longer than you must | owner |
| 3 | movement | Moves and formations you trust: men keep their shape while they walk, turn and meet the enemy, get past houses and each other, and re-form afterwards | A correction does what you meant | You send a company through a village and never fix it by hand | owner |
| 2 | play | What the owner's next battles show. Read [the logs](docs/BATTLES.md) and put each finding in its place here | Play decides | Every finding has a row or a reason | owner |
| | | **NOW: the bottom** | | | |
| **1** | command | **The whole command screen judged at once.** Few things showing, every order still findable. Captains say why they turn aside. Main body, sent off and truly everyone look different. `reins.gd` is split into parts on the way | One correction, made in time | A battle with no wondering who will move or why | review, owner |

**Beside any row:** a bug that spoils a battle is fixed at once. The big files are split where a row touches them, moving code only.

## How something gets on the timeline

Every audit, review, feature request and idea ends up here, as the owner asked on 2026-12-28.

1. **Read all of it** for where it points, before looking for bugs. Keep a long one in [docs/audit](docs/audit/).
2. **Give each idea one place:** part of a row that exists, a new row, or no, with the reason. Say which in the reply. Two rows that serve the same thing become one.
3. **Place it by these factors.** The first that separates two rows decides:
   1. **Same area as the work in hand?** It joins the bottom row and is done first. While we debug movement, anything the owner asks about movement goes there, ahead of the rest of that row.
   2. **Does it break play?** Fixed at once, whatever its area.
   3. **Polish or a new kind of play?** Moving, formations, placing and commanding come well before two players, local AI and wars.
   4. **Who asked?** The owner, or the owner's battles, before a review; a review before a proposal.
   5. **How much closer to [the goal](#the-goal)?**
   6. **Does another row need it first?** Then it goes below that row.
   7. **Size:** the smaller one first.
4. **Another area waits its turn.** The bottom row stays until it is done, unless the owner changes the area. Then the new area's rows move to the bottom and the old row waits just above, with what is left written in it.
5. **If it pulls against intent,** ask the owner one question. Keep the timeline under 20 rows: far ideas are merged, not piled up.

**A whole-project audit reopens the whole timeline** (owner, 2026-12-28). One request gets one place; an audit of everything means:

1. Reassess the goal, then every row already here: still right, wrong place, already done, or no longer worth it.
2. Give every item of the audit its place by the same factors, merged with what is there.
3. Reorder all of it, the bottom row too if the audit gives a good reason. Work half done is finished or its rest written down first.
4. Tell the owner what moved, what is new, what was dropped and why. Ask only where it pulls against intent.

## Behind us

Newest at the bottom. "Played" means by a person. [The state of every part](docs/archive/PLAN-2026-12-28.md#where-it-stands-2026-12-27), [battles](docs/BATTLES.md).

| When | What | Played |
| --- | --- | --- |
| 12-26 | The fight in Godot, AI generals over MCP, field works, talk and terms | Yes, on old versions |
| 12-27 | Siege, short wars, surrender and rescue, First Crossing, three-battle rivalry, phone app, manuscript menus, the chronicle | Siege only, on old rules |
| 12-28 | Look and sound pass, story camera, Watch again and What if, records, any AI can connect | Spearwork and building scene: liked |
| 12-28 | Drag to lead, captains choose front and way, 2 s between orders, men set off at once, Shift for the view | Yes: won, 29 of 42 standing, "it was fun" |
| 12-28 | Order wheel, company cards, Restart, joining, battle logs with movement | In that same battle |
| 12-28 | Opening plans by pointing, joining on the bottom row, end page keeps its buttons, two bugs from that battle | Not yet |

Tried and left out: weapons that break and are picked up (hardly visible, and it changed who wins).

## Keep this working

- A quick local duel is complete: no account, campaign or AI model needed, and quick to rematch.
- The same seed, armies and build give the same battle. Looks, sound and cameras never change who wins ([how](docs/ARCHITECTURE.md#things-that-break-easily)).
- People and AI give orders through the same door with the same limits. Plans stay secret until locked.
- Men act sensibly on their own. The owner called this idea perfect.
- Enemy words reach an agent only as enemy words. Agents are woken by events and scripted rivals cost nothing.
- Four quality levels; a manual camera beats the story camera. Light, Linux-first, free software, no Steam, no public server.

For a new thing ask: what does someone decide, what does a watcher see, what does it cost, and can I still start a quick duel without it?

## Where things are

[Play](fight/README.md) · [how the code fits](docs/ARCHITECTURE.md) · [briefs for coming rows](docs/BRIEFS.md) · [older audit findings](docs/BACKLOG.md), the detail behind rows · [lasting decisions](docs/DIRECTIONS.md) · [archive](docs/archive/)
