# Ready to build

One brief for each coming step of [the plan](../PLAN.md#the-timeline), written so a person or an agent can start cold. The plan says the order and what is done; this says how. When a step is finished, delete its brief and change its line in the plan. Written 2026-12-27 from reading the code. **The designs are proposals by Claude**; the owner chose the manuscript look, the rest is theirs to change.

Every brief obeys [AGENTS.md](../AGENTS.md): looks never change who wins, the three reference battles stay the same, Look only (no colours of its own), pictures looked at before it goes in.

**Read the live plan before selecting a brief.** For the leading movement problem start with [formation cases](COMMAND_FLOW.md#formation-cases). Brief D is parked. The spectacle brief can run alongside command work.

## A. Placing your army, and the by-hand start screen

**The player gets** one book from the first page to the last. Placing is done (2026-12-29): small pieces for panels over the field are in `fight/page.gd`. The by-hand start screen wears the common look too (2026-12-29). The battle panel and the rules-of-war button still have the old brown look; the battle panel waits for the owner's eye.

- **Start here:** the old look comes from one place. `Lobby.INK`, `GOLD`, `GOLD_BRIGHT`, `INK_MUTED` and `Camp.text`, `button`, `choice`, `dress` (`fight/camp.gd:1085` on) are used by `reins.gd`, `duel.gd`, `accord_panel.gd`, `warbar.gd`, `touch.gd` and `hud.gd` too. Make those helpers take their colours and boxes from `look.gd` first: most of the change is then done, everywhere at once.
- **Layout, if placing changes:** `camp_screen.gd` `_build`, `_fill_shop`; `camp_marks.gd` `_draw_over`.
- **Placing:** the field stays the biggest thing. Shop as a narrow page on the left (picture, price, one line on what beats it), the picked company's card at the bottom, money left at the top. The prediction list is in (`CLAIMS` in `fight/camp.gd`). Still lacking: which soldier beats which.
- **Careful:** `camp.gd` and `camp_screen.gd` hold look and rules. Change what is drawn, not `_hire`, `_fits`, `_take`, `_send`. Panels over the field must not swallow drags. The touch layout uses the same code.
- **Done when:** buy, place, set openings, undo, presets, READY and coming back with the last army all work by button in both layouts, and pictures at 1600x900 and 720x800 are not crowded.

## C. Watch it again, and challenge a friend

**The player gets** a "Watch again" button, and a small file to send: "beat this".

- **Already there:** Watch again on the end screen (`fight/what_if.gd`, built 2026-12-28) reruns the battle just fought from memory and warns if it parts from it. `arena/record.py` turns a log into a record and checks build and rules; `arena/challenge.py` validates a challenge without running anything.
- **Past battles, next:** a page listing logs that can be replayed, once a battle repeats exactly every time ([backlog, section 8](BACKLOG.md#8-sharing-and-replay-e)). Talk, truces, prisoners and champions during a battle must also be in `inputs`; only `order` and `parley` with an ending are replayed.
- **Challenge:** "Save as a challenge" on the chronicle writes the file (map, size, purse, seed, terms; no names, paths or plans); "Open a challenge" on the front page takes a file, runs it through `validate_challenge` in the room, shows what it asks, and sets up the match. A file from a friend is data from a stranger: size limit, no text shown as markup, never a path or address.
- **Done when:** a battle with orders from both sides replays to the same result on screen every time, and a challenge saved here opens in a fresh copy of the game.

## D. A local model as a general

**Deferred under D7.** This is preserved context. No model selection is pending.

**Built, not played:** `arena/local_general.py`, [how to use it](PLAY_WITH_AGENTS.md#a-free-rival-on-your-own-machine-the-fight). Only a scripted stand-in has answered it.

- **Left:** three battles with a real local model, without an illegal plan or a stall, with orders that can be followed on screen. Then tune the openings and the order list to what it chooses.
- **Only if reactivated:** a model program and a download of several GB. This laptop has 15 GB of memory and no graphics card of its own; a second machine would be the better test.
- **Wing captains:** the script can lead one, but the game shows no join link for a wing seat (`fight/connect.gd`).

## E. One battle that looks and sounds great (the main work)

The order is now [the plan's timeline](../PLAN.md#the-timeline); the notes below say where and what is fragile.

**The player gets** a battle they would show a friend. The owner asked for gore and physics; only blood and death effects exist.

- **Order:** (1) the moment two lines meet: men brace, stagger, shields and spears hit, a sound that lands with it; (2) companies that move as one body, turning and closing gaps; (3) falling that depends on the blow; (4) the story camera close to the break the chronicle will name.
- **Where:** `fight/figure.gd`, `gear.gd`, `fx.gd`, `crowd.gd`, `lod.gd`, `broadcast.gd`, the camera in `camera.gd`.
- **Careful:** some of these files still throw the global dice in a fixed order ([why](ARCHITECTURE.md#things-that-break-easily)): new effects need dice of their own, or battles end differently. Measure frame time on low quality before and after, since that is what this laptop runs.
- **Done when:** the same battle filmed before and after is plainly better at a glance, the results are the same, and it is no slower.

## F. What brings a knight down

From Logan's battle of 1 January 2027: 12 knights killed 19 men and lost one. Three replays of it gave 0 or 1 dead knights each time. Logan noticed it in play too. Not started.

**The player gets** a reason not to buy knights every time, and a way to beat them with ordinary men who work together.

- **Known (read):** a knight costs 43, a spearman 22, a shield 21, an archer 16, a halberd 25. Our own cards say he "beats nearly everyone; halberds hold their own" for the same money. He has 672 hit points to a spearman's 180 (about 30 clean spear thrusts) and hits for 30 to 48 against 17 to 28. His plate stops 60% of the arrows that get past his guard, 15% of crossbow bolts; against a blow it is only the hit points. He can be floored by a halberd, or by a heavy blow (a shield bash counts) when more than two men are on him, 14% each time; a spear thrust never does it. (`fight/unit.gd` the numbers, `fight/combat.gd` `_wound` and `_arrive`.)
- **Try first, by bodies and not numbers ([D5](DIRECTIONS.md#d5--bodies-not-bonuses)):** several men at once on one knight pull him off his feet, and a knight on the ground is killed there; fighting in plate wears him out (he already tires twice as fast as others when he strikes: see whether that ever matters before the fight is over).
- **Do not** just lower his hit points or raise his price, and do not aim for an even win rate.
- **Careful:** the reference battles have knights in them. Seat rules and the cards exist twice (`arena/fightroom.py`, `fight/room.gd`).
- **Done when:** a lone knight in a crowd of spears goes down, knights in a body with friends at their sides still break a thin line, and the cards say what is true.

## What only the owner can do

These decide more than any brief: one quick battle played to the end, one short war as a lord, the frame rate on their screen, and, only if phone work resumes, the app on a real phone.
