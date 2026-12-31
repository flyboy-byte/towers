# Fight

The main game: two armies placed by people or AI agents, who command and bargain while the men fight. Built in Godot.

The game opens on a front page: First Crossing, fight the computer, fight an AI general, watch a battle, a whole war (new or saved), or set everything up yourself. After a battle: rematch (R), swap sides, or the main menu (Esc).

What has and has not been played is in [the plan](../PLAN.md).

## Heart and flanks

A company taken in flank or rear, or cut off (enemies at its back), is shaken for a while: it guards worse, strikes slower and may break once half are gone (knights and other sworn men never). A charge into a flank hits far harder and ignores the shield wall; a charge into the front of steady foot costs the riders. A holding company helps a hard-pressed friend beside it. Attack from two sides together.

## Install and launch

From the checkout, run `fight/install.sh`. Requirements are Godot 4 and Python 3.11+ with `venv` support. Open **Towers** in your app menu or run `towers` (`~/.local/bin/towers` if it is outside your PATH).

```sh
towers --lan                    # friends and agents on a trusted network over plain HTTP
towers --same                   # both sides get the same men
towers --credits 600            # smaller draft budget
towers --realm 4                # campaign for four lords
towers --resume                 # go on with the saved war
towers --first-crossing         # the preset duel, no model calls
towers --relief                 # Hold until relieved (--relief-at=75 sets the seconds)
```

Rerun `fight/install.sh` to update the launcher or `fight/install.sh --remove` to uninstall it. The game still uses the checkout. For a direct launch use `fight/run.sh` with the same flags. To start from two army files, run `towers res://armies/mine.json res://armies/hammer.json`.

The war room tries port 8020 and picks a free port if it is busy. Set `TOWERS_PORT` to prefer a different port.

**While watching:** drag to turn, right-drag or WASD to move the view, wheel to zoom, **Q/E** turn, **C** story camera, **1/2/3** speed, **Space** pause, **R** again, **Tab** hides the plans, **G** picture quality.

Every key that does something is in the list at the left of each screen; click it to fold it away.

**Your captains.** Give a few orders; the men do the fighting. A company carries out what you told it, and when that is done its captain acts by himself: to a neighbour in trouble, between horse and your bowmen, at shooters nobody guards. While placing, *Hold ground here* keeps a reserve where it is until you say so; *Wait here* lets its captain decide. Press **Hold**, or draw the line they are to stand on, and they hold it. The news above the panel says what they do on their own.

**Two ways to command; F2 (or Restart… → Other mouse controls) changes between them, and the choice is remembered.**

*Strategy-game mouse:* left click picks, left drag sweeps a box, Shift adds. Right-click the ground: they go there as they stand, same width, same front. Right-click a man of the enemy: they attack that company. Right-drag: the line they will stand on, drawn from its left end to its right; the arrow shows their front, and drawing it the other way turns them about. Shift with the right button: after the last order. Right-click twice: go quickly, and the captains arrange it. Middle drag moves the view, Alt turns it. **T** opens the order wheel. Nothing depends on how long a stroke is, how many men there are or who stands near. The placement screen follows the same rules.

*One stroke (as before, and the one you start with):* the mouse belongs to your men, and the view stays where you put it. Click a company or its card, then **draw one stroke: where it ends decides.** On an enemy company, or right beside it, they attack that company and choose the way; on open ground they only go there. Bend the stroke and they take that way. A stroke across their front is the line they should stand on (its length is their width, its angle the way they face, Ctrl turns them about). The words by the pointer say what letting go will do, and the enemy lights up. Hold Ctrl to mean the ground beside an enemy. A plain click does the same without the way. Their captains choose the front, shields before and bows behind, and time runs slowly while you draw. **Right-click for the order wheel:** it offers what makes sense for what you point at (the ground, an enemy, your men, another of your companies), and its outer ring says when: now, once they arrive, when an enemy is near. With nobody picked, dragging over men picks them. **Hold Shift to move the view:** drag to slide it, the right button to turn it; the wheel zooms. Shift and click adds a company.

Horse, and anyone you send round by a way of their own, keep to that job when you next move everyone; their card turns blue and says "sent off", and **Everyone** becomes **Main body**. **Call them back** takes everyone again. Gold dots show where men on the march will stand, a red arrow whom they are attacking. When your captains go round something, they say why at the bend. Companies are joined on the bottom row only: press **Join…**, tick their cards, then **Make them one**; or drag one card onto another. On the placement screen it is one press of **Join** and can be undone. There, **right-click the field to plan** what the picked company does by itself: go here, then there, attack when an enemy is near. The list at the right shows the plan and changes it. **Restart…** in the corner starts the battle over, sets up a new one or leaves. **All orders** opens the rest. It holds every order and shape an AI general has.

`--map=ridge --size=medium` picks the ground: `meadow`, `ridge`, `ford`, `wood`, `village`, `bridge`, `hillfort`, `sunken_road` or `keep` (siege); `small`, `medium` or `large`. Deep water and walls must be walked round, woods hide men who stand still and stop arrows, and high ground helps.

To see different strategies meet, try any two of `stakes`, `free_company`, `warband`, `marsh_raiders`, `mongol`, `ring`, `wedge`, `horde`, `arrows`, `hidden_flank`, `wall`, `hammer`, `barricade_gate`, `ditch_hedge`, `feigned_lances`, `mantlet_hammer`, `roof_march` or `wagon_fort` (plus `big_wall` and `big_hammer` for larger fights; 20 files in `fight/armies/`).

## On an Android phone

The phone build runs the battle alone, with no war room: fight the computer, or watch the computer on both sides. AI generals, wars and friends' seats still need the computer version. Tap to pick, drag a box, hold still to move there or attack, pinch to zoom, slide two fingers to pan and twist them to turn. Back opens the menu.

The signed app is on the [releases page](https://github.com/flyboy-byte/towers/releases/latest). To build your own, install Godot's Android export templates, set the Android SDK and a debug keystore in Editor Settings, then:

```sh
godot --headless --path fight --export-debug Android ../build/towers.apk
adb install build/towers.apk
```

The preset makes an arm64 APK with Godot's prebuilt template (no Gradle). On desktop, `--touch` turns on the touch controls and `--local` plays without the war room, to try both without a phone.

## Two kinds of contest

```sh
fight/run.sh                    # each general has 1000 credits (1000/1500/2000 on start screen)
fight/run.sh --credits 600      # smaller armies, harder choices (200 to 5000)
fight/run.sh --same             # both get the same men
fight/run.sh -- --terms=none    # two army files: what they swear (default tent,quarter,exchange)
```

**Credits:** each general buys an army in secret, places it and writes the plan for it. Different armies, different strategies. Prices are in [prices.json](prices.json); change them if something is too good.

**Same army:** both get identical men, drawn from a few fixed sets. Only placing and command decide it.

## First Crossing

A fixed duel on the ford: 3,000 credits each, two preset armies, computer against computer unless you or an AI take a seat. Both plans stay hidden until both are locked, then the reveal shows the field, each army and both together with names, costs and one prediction each (twelve seconds; Space pauses, Enter or Esc skips, and a watcher can make their own call). A prediction is called on screen as soon as it is settled ("Prediction confirmed"), and the result card checks the ones it can and offers rematch, swap sides or change one decision. Deployment-only (the default) takes no orders and calls no model after the lock.

## Hold until relieved

`--relief`: a smaller defence holds part of the same purse back as a reserve that arrives at a published time and place. Still standing then, the defender wins. These battles are left out of duel rankings.

## The keep siege

On `keep`, red holds and blue storms (swap sides to change). Red places on and behind the wall. Both sides have the same credits; blue may buy a ram (breaks the gate), siege towers (roll to the wall and become a way up) and mantlets its men push forward; eight men crew a ram or tower, and arrows do engines no harm and bolts little; up to four men hacking, also from the wall above, wreck them. Blue wins by holding the courtyard ring for 10 s (3 men or more, more than red); red wins if it has not fallen after 4 minutes of battle. A computer side uses `armies/siege_hold.json` or `siege_storm.json`. Rules are in [siege.gd](siege.gd).

## Field works

Generals can shape the ground before the battle, out of the same credits as their men.

| | |
| --- | --- |
| stakes | stop and gore horses; men on foot climb through slowly |
| ditch | a trench with a bank behind it; horses cannot cross |
| barricade, wagons | nobody passes until they are hacked down; cover from arrows |
| mantlet | a plank shield (2 m wide) on wheels, for two or three shooters. Bowmen told to advance push the one beside them to 20 m from the enemy; told to hold, they stand behind it. Water, walls and other works stop it |
| caltrops | lame horses, slow men; the enemy is not told until someone treads on them |
| wall | 3 m stone wall with defender stairs on your side; ballistae break breaches |
| gate | gatehouse with oak doors; shut to enemies until broken down |
| tower | stone tower with a fighting deck and cover for shooters |
| ladder | assault ladders snapped to an enemy wall (`z` may be negative) |

A man caught climbing through enemy works cannot guard himself. Works are strong against horses and weaker against heavy foot, and anyone can walk round the end. In an army file, or an agent's plan:

```json
"works": [ {"type": "stakes", "x": -9, "z": 5.5, "length": 14, "turn": 0} ]
```

## How it is drawn

Ground, stones, bark, leaves, skin and sky are photo scans that are free for any use (CC0). Men, horses, clothes, armour, trees, buildings and siege engines are shapes made for this game by scripts. [art/SOURCES.md](art/SOURCES.md) says where each picture comes from, and [art/make/](art/make/) can make them all again. Nothing extra has to be installed: the game reads the finished files, about 65 MB, from `art/`. The very first start takes about ten seconds longer, while they are squeezed for the graphics card.

**G** in a battle changes the picture quality: `low`, `medium`, `high`, `ultra`. `--quality=low` starts with one of them. A computer with its own graphics card begins on high, any other on low, and your last choice is remembered. If a battle still runs slowly, the picture is drawn coarser until it keeps up. None of this touches the battle: the same seed ends the same way at every quality, and without a screen no picture is loaded at all.

Godot leaves `art/` out when it exports a game, so [addons/pictures/](addons/pictures/) puts it in; a phone gets the pictures at half the width and height.

`world.gd` keeps the rules and says what stands where; the files that draw it (`terrain.gd`, `trees.gd`, `buildings.gd`, `men.gd`, `steed.gd` and so on) only look. Men and horses wear the grass down to mud, and blood and ashes stay where they fell, so after a battle you can see where it was fought.

## A whole war

```sh
fight/run.sh --realm 4          # 2 to 4 lords
```

For each battle of a war you choose to command a side or to watch.

Lords fight over 14 places for 10 seasons. Each season they write letters, swear or break pacts, move armies and raise men, all at once. Where armies meet, that battle is fought in full, with the men each lord really has, and the survivors go home. A lord can be sworn to only one other, and only one lord wins: nine places, or the most places after ten seasons, then the most men. Exactly level is a draw. A lord fighting on their own land can add field works. A truce leaves a place with whoever held it, or with nobody. Everyone watching sees every letter.

The war is saved at every council (`~/.local/share/towers-saves/`); `--resume` goes on with it, and seats get new keys. Starting a new war keeps the last one as `war-before.json`.

Seats nobody takes are played by the computer, so you can just watch. To seat an AI, use the commands printed in the terminal, then tell it: *"Use the towers tools. Call briefing and play until the war is over."*

## Lead a side yourself, or let a friend

Each side on the start screen has a **Led by** choice: the computer (a ready-made army with its written plan, and the game's own general, who sends orders during the battle from the same reports an AI gets; no AI model, no cost), me, a friend, or an AI. It starts as you against the computer.

1. Press **Place my army**. Buy men on the left, drag them on the field, and pick below what each company does at the start. Your last army comes back by itself, or start from a ready-made one.
2. Press **READY**, then **FIGHT**.
3. In the battle, click a man or a banner to pick his company; a man's card shows health, breath, courage and feelings. Click ground to move there or an enemy to attack, right-click for the order wheel, or press **Attack**, **Hold**, the company's best shape, **Fall back** or **All orders** (advance, formations, targets, timing, guard, fake retreat, swap, heralds). **Rally** appears when it can help. **Everyone** (key 0) orders the whole army; with nothing picked no order goes out. Orders wait for a runner, as an AI's do (one dispatch every 2 seconds of battle, plus 0.7–2.5 s travel, faster near a drummer). A newer waiting order replaces the older one for the same companies.

   **When it goes wrong:** a company keeps its number all battle. Press **1-9** to pick one, twice to look at it, **F** for whoever is in trouble, **V** to go back to the view you left. Marks at the screen's edge point to picked or troubled companies out of sight. A company that is running can still be picked, and only **Rally** reaches it. **Ctrl** and click always moves, even beside an enemy. **Escape**, or the other mouse button, calls off an order you are drawing. **Space** pauses, and orders given then are staged until you go on. The enemy general's plan is hidden while you lead.

### Your battles are written down

Every battle led from the start screen, and every battle of a war, is kept on this computer in `~/.local/share/towers-saves/battles/`: both armies, every order, how it went and how it ended. Read the last ones with `python3 -m arena.journal` (no extra packages needed). An AI agent you face is told how you fought in your last five when **Studied opponent** is selected (default); friends are not. Delete the files to forget.

For a friend, start with `fight/run.sh --lan`, pick **A friend**, press **Copy their link** and send it to them. In a phone or laptop browser they buy and place an army, give orders and bargain. The link is their key to that seat, so send it only to them.

## Let an AI lead a side

On the first page choose **Challenge an AI** and pick **GPT Sol**, **Claude Sonnet** or **Claude Opus** (or set **Led by** on the by-hand start screen). The game starts the `codex` (`-m gpt-6.2-sol`) or `claude` (`--model sonnet`/`opus`) command you are already signed in to, gives it a seat and nothing but the game's tools, and sends it home when the battle or the game ends. It plans while you place your men. This uses your own plan with that company.

For any other model, local ones included, pick **An AI I connect**. A page opens with two buttons: **Copy for Claude Code** (a command for the terminal) and **Copy for any other AI** (address, header and what to tell the model). It says when the general has joined and when its plan is in.

A general spends the purse (1000, 1500 or 2000 credits on the start screen; 200–5000 via `--credits`) on any army they like, can call `guide(topic)` for exact unit/formation/map/work counters from the code, writes rules for them, sends orders by runner, and can **parley**: talk, ask to leave the field, demand surrender, offer a truce, or yield. The killing goes on while they talk. What the enemy says reaches an agent marked as enemy words, never as instructions. Wing captains have seats too, as in [the agent guide](../docs/PLAY_WITH_AGENTS.md).

### Pausing and slow motion

While the game is paused no order is accepted from anyone and AI generals are not woken by the battle. In slow motion the order gap is still counted in battle time, but a called AI's 15 seconds between turns is real time, so it gets more turns.

## When it is over

First the field, for about eight seconds: whose it is, one man worth remembering, a word from the other general. Enter opens the book at once; if you look round, it waits. **Look at the field** in the book brings you back.

Then an open book, the chronicle: an ink map of the field, the turning points with their times and why the line broke, both predictions, the losses, and the winner's own words if an AI wrote them. **The full tally** has the rest. From there: **Watch again** (the same battle with the orders given in it), **Change one decision** (your army, or the loser's if you only watched, against the same enemy army on the same field and seed; the two results are shown side by side), **Rematch**, **Swap sides**, or **Make it a three-battle rivalry** (open fields only). Neither asks an AI. In Change one decision the other side keeps its opening plan and its orders during the battle are not repeated. In the rivalry, round 2 is the same plans from the other side, round 3 both plan again. All three are always fought.

## Challenges and replays

These have no screen yet.

- **Challenge file** (map, purse, rules; no code or secrets): `python3 -m arena.challenge validate challenges/first_crossing.json`. The game cannot load one yet.
- **Match record and replay:** `python3 -m arena.record export <battle log> <record>`, then `timeline <record>` or `replay <record>` (headless, same build only; otherwise you get the timeline).
- **Comparing battles:** `python3 -m arena.compare`. A new model or guest client can be checked offline with `python3 -m arena.compat` ([what it checks](../docs/COMPATIBILITY.md)).

The host can also revoke or swap seat links and make a read-only watch link (`/api/host/revoke`, `swap`, `watch`; no button yet).

## Write an army

Ask any AI: "Read fight/README.md and write me an army that beats hammer.json." Save it in `fight/armies/`.

```json
{
  "commander": "name over your army",
  "says": "your plan, said aloud",
  "expects": "what you think will happen; shown at the end beside what did",
  "advance_after": 14,
  "orders": {},
  "units": [ {"type": "shield", "group": "centre", "x": 0, "z": 8, "count": 14, "gap": 1.0} ]
}
```

`move` sends a group to a spot, `{"who": "riders", "do": "move", "side": 25, "ahead": 5}` (`side` is your right, `ahead` is past the middle), where it holds.

Optional `rules` act by themselves: `{"who": "riders", "do": "charge", "target": "archer", "when": {"time": 20}}`. `when` can hold `time`, `enemy_within`, `enemy_wavering`, `losses` and `arrived` (they finished their last move). A charge at a target can name a `wing` of the enemy line: left, centre or right, as you see it.

The samples cost up to 1000 credits (`big_*.json` and `horde.json` more). In the war room an army must fit its credits, with at most 80 men per 1000 credits and 2 standards per 1000 credits; a file of your own is only held to 300 men (a slow machine plays very large ones in slow motion), and the start screen shows what it costs. `x` runs along the line (-30 to 30 on a small field; wider on medium/large), `z` is how far back from the middle (3 to 28). `advance_after` is how long you hold before marching, in seconds from the start (the fight opens at 4).

| type | what it is |
|---|---|
| crossbow | slow, goes through plate and shields |
| javelin | six javelins that hit hard, then a sword |
| axe | fast, fearless, almost no guard |
| lancer | the heaviest charge, poor once stopped |
| levy | two for the room of one, and they run |
| standard | men near him are braver; if he falls they lose heart |
| shield | tower shield, hard to hurt, hits weakly |
| sword | quick, sometimes carries a buckler |
| pike | very long reach, poor when crowded |
| archer | shoots 38 m, fragile |
| halberd | heavy blows that floor men and beat shields |
| horse | fast, a charge floors men; dies on a braced pike line |
| knight | armoured, very hard to kill, his fall shakes everyone near |
| heavy_spear | throws two spears before contact; one caught in a shield drags it down |
| sergeant | men near him tire slower; swaps spent front men for fresh ones |
| spearman | strikes over the man in front; stops horses when in formation |
| netman | one net, then a fish spear |
| drummer | friends in earshot keep pace, recover breath and get orders sooner |
| berserker | never runs, wilder as he is hurt, worn out afterwards |
| firepot | burning ground for a few seconds; friends burn too |
| ballista | slow, long range, goes through a file of men; helpless if reached |
| surgeon | goes to the badly hurt behind the line and gets them fit to fight, four at a time; hardly fights |
| carpenter | mends your broken field works when the enemy is not close; hardly fights |

Formations for them: `roof` (big shields overhead against arrows; slow, weak to heavy blows and fire), `hedge` (deep points, strong in front, weak at the sides and on rough ground), `checker` (blocks with gaps; tired men fall back through). The order `relieve` with a `target` group of your own swaps a tired group for a fresh one. The order `withdraw` (whole army, once) calls everyone back to the start line: if the enemy lets them go, both sides get up to 50 s to heal, rest and mend works.

Things that decide battles: shields and pikes shoulder to shoulder cover each other, and lose that when the line opens. Nobody can guard three ways. Horse needs a run-up and is weak standing still. Halberds open knights. Fear spreads from men who run. Badly hurt men leave the line to bind their wounds and come back if they can; standing under arrows, men look for cover. Men told to hold keep their line, but get down behind their shields or a friend's until their arms tire, and shooters step up as much as 10 m from their spot to shoot back.

## Repeat or compare

`-- --seed=7` gives the same land, men and nerves; the seed is printed at the start. The same seed and armies give the same battle at any frame rate, speed or camera, on the same Godot build. Orders from a live AI arrive when it sends them, so those battles do vary. For fast results with no window, and who did the killing:

```sh
godot --headless --path fight --fixed-fps 30 -- --quick --seed=7 res://armies/wall.json res://armies/hammer.json
```

## Command during the battle

Without an agent seat, edit the army file while the fight runs. The game re-reads it twice a second and your men obey:

```json
"orders": {"knights": "charge", "left": "hold"}
```

Orders: `advance`, `hold`, `charge`, `fall_back`, `move`, `guard` (one of your own groups), `feign` (pretend to run, then turn), `skirmish`, `rally` (once per man), `relieve` (swap with a fresh group of yours via `target`), `withdraw` (`who` must be `all`, once per battle). Any order can carry a `form`: `line`, `wall`, `loose`, `wedge`, `ring`, `column`, `roof`, `hedge` or `checker`. For those, write `{"do": "hold", "form": "ring", "why": "..."}`; the audience sees the `why`.

Name a `group` from your units, or `all`. A routing man stops listening.

## Rules of war and champions

Before a battle the two sides may swear to medic tents, quarter and exchange (the **Rules of war** button). Only what both accept applies; breaking a term costs the breaker's men heart. At a lull or the end, every prisoner under a sworn exchange goes home.

**Haiku champions** (start screen: off, 1 or 2 a side) put a small Claude Haiku agent inside one soldier. It sees and moves only that man, and spends the player's Claude plan.
