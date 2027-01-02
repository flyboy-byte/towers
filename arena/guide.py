"""Compact game-code reference an AI general can look up over MCP with guide(topic).

Every number comes from fight/*.gd, fight/prices.json, and arena/fightroom.py.
Kept short so small models can read one topic without filling their context.
"""
import json
from pathlib import Path

from .accord import RULES

PRICES = json.loads((Path(__file__).parents[1] / "fight/prices.json").read_text())

TOPICS = ("index", "new", "formations", "soldiers", "ground", "works", "timing", "accord", "human")

FORMATIONS = {
    "line": {
        "effect": "2 ranks (1 if <=7 men), gap 1.2 m (mounted >=1.9 m). Balanced default.",
        "counter": "Flank/rear (+50% dmg, -morale) or match with a tighter/countering shape.",
    },
    "wall": {
        "effect": "Gap 1.0 m, 3 ranks if >24 men. Shield/pike beside 2+ shields or 1+ pike: +35% block. Stops horses (0.45x charge dmg). Never breaks into a run.",
        "counter": "Arrows into dense line, firepots (break form), halberds/crossbows, flank/rear.",
    },
    "loose": {
        "effect": "Gap 2.5 m, staggered. Far fewer arrow and bolt hits.",
        "counter": "Horse/lancer charge (rides through 3 men, knocks down) and straight melee.",
    },
    "wedge": {
        "effect": "Point forward. Mounted wedge rides through up to 5 men (vs 3) before stopping.",
        "counter": "Braced pike/spearman wall or hedge, stakes, ditch.",
    },
    "ring": {
        "effect": "Circle; shields/points outside, shooters inside. Guards every side when surrounded.",
        "counter": "Arrows, firepots, ballista bolts, or surround and grind down.",
    },
    "column": {
        "effect": "3 wide. Fast through bridges, gates, and narrow gaps.",
        "counter": "Ballista down the file (hits up to 7), ambush flank. Change form before contact.",
    },
    "roof": {
        "effect": "Gap 0.9 m square. Big shields (shield, heavy_spear, spearman) overhead stop 95% arrows (65% piercing) from any side. Speed 0.55x, attack cooldown 1.3x.",
        "counter": "Halberd/knight (0.4x block, +30% dmg), firepot (+70% fire dmg, breaks form), flank.",
    },
    "hedge": {
        "effect": "Gap 0.95 m, deep block for pike/spearman. +35% front block, stops horses. Speed 0.75x, turn locked +/-0.6 rad. Breaks on wood (>0.3), water (>0.05), or >0.6 m slope per 3 m.",
        "counter": "Flank/rear, lure onto rough ground (hillfort scarp, woods, ford), arrows/firepot/ballista.",
    },
    "checker": {
        "effect": "Blocks of 6 with gaps. Spent men swap with fresh blocks up to 8 m behind (6 swaps per cycle vs 2).",
        "counter": "Push fast foot or cavalry through the gaps before reliefs settle.",
    },
}

SOLDIERS = {
    "shield": "21 cr. Tower shield, 208 hp, 0.8 block; +0.35 block in wall/roof. Beat with halberd, axe, crossbow, heavy_spear, firepot, or flank.",
    "sword": "19 cr. Quick (1.6 m/s), 160 hp, 0.45 block. Good flanker. Loses head-on to wall, halberd, knight, or braced horse charge.",
    "pike": "19 cr. 3.0 m reach, kills charging horse (270 dmg), 0.1 block. Safe in wall/hedge/ring or behind shields. Beat with arrows, loose swords, flank, rough ground.",
    "spearman": "22 cr. 2.3 m reach, 0.6 block, 1.4x vs horse, stops charge (200 dmg) in wall/hedge. Beat with halberd, crossbows, firepot, flank.",
    "halberd": "25 cr. 240 hp, 2.4 m reach, floors men, 1.5x dmg & cuts block (0.6x) vs knights/roof. Beat with arrows, crossbows, fast flankers.",
    "axe": "23 cr. Fast (1.75 m/s), high dmg (36-54), fearless, 0.12 block. Arrows eat him; beat with archers, crossbows, horses.",
    "levy": "14 cr. Half room (0.5), 104 hp, low nerve (-0.15). Cheap screen/mass; breaks easily and spreads fear.",
    "archer": "16 cr. 38 m range, 2.5 s pause, 112 hp. Weak in melee; beat with horse, loose approach, roof, woods, mantlet/barricade.",
    "crossbow": "22 cr. 32 m range, 7 s reload, piercing (knight deflect 0.15x vs 0.6x, shield cover 0.6x). Reach fast with horse or loose foot.",
    "javelin": "22 cr. Fast (1.9 m/s), 6 throws at 15 m (30-46 dmg), then sword. Rush past range or soak with shields.",
    "horse": "33 cr. 2.2 m/s, 1.5 room, charge 50-80 dmg, knocks down loose men. Stopped by pike/spearman wall, stakes, ditch, woods (-50% speed), netman.",
    "lancer": "43 cr. 2.35 m/s, 2.0 room, huge charge (95-145 dmg), weak stopped (12-20). Same counters as horse; trap after first pass.",
    "knight": "43 cr. 672 hp, 2.0 room, 0.65 block, never flees, tires fast (-0.06 stamina/hit), deflects 60% arrows. Death shakes allies (-0.22 morale). Beat with halberd, crossbow, ballista, surround.",
    "heavy_spear": "30 cr. 205 hp, 0.68 block, 2 thrown spears (3.2-12 m); a spear stuck in an enemy shield cuts block to 0.3x for 6-9 s.",
    "sergeant": "45 cr. Never flees, 7 m aura (+stamina/morale), swaps tired front men at 0.7 stamina (vs 0.3), up to 4 per cycle. Snipe or isolate.",
    "standard": "30 cr. Never flees, 9 m bravery aura, +0.3/+20% rally within 14 m. Killing him shocks allies within 14 m (-0.22 morale).",
    "netman": "24 cr. 1 net (1.2-5.5 m) holds horse 3 s / foot 4 s (no guard, no strike), then 2.2 m spear. Kill before contact.",
    "drummer": "28 cr. Rear support; 14 m aura: +15% march/form speed, +stamina, runner time x0.55. Fragile if reached.",
    "berserker": "29 cr. Never flees; hurt gives up to +40% dmg, +50% speed, -45% cooldown; 0.05 block. Worn out (0.12 stamina) for 14 s after 5 s fight ends. Shoot him.",
    "firepot": "40 cr. 3 pots at 14 m, 1.8 m fire for 4 s; hurts friends too, breaks forms, 1.7x vs roof, damages works. Loose spacing or fast rush.",
    "ballista": "75 cr. 55 m range, 9 s reload, 110-150 piercing dmg down a file (up to 7 men), 0.5 m/s, helpless under 6 m. Flank with fast foot/horse.",
    "surgeon": "40 cr. Rear support; heals 4 hurt resting men at a time to 85% hp (best in a lull). Hardly fights.",
    "carpenter": "32 cr. Mends damaged/broken works when enemy is >8 m away. Hardly fights.",
}

SOLDIER_GROUPS = {
    "quick_counters": {
        "beats_horse": ["pike", "spearman", "stakes", "ditch", "netman", "caltrops"],
        "beats_knight": ["halberd", "crossbow", "ballista", "surround"],
        "beats_shield_wall": ["halberd", "axe", "crossbow", "heavy_spear", "firepot", "flank"],
        "beats_roof": ["halberd", "knight", "firepot"],
        "beats_arrows": ["roof", "loose", "wood", "mantlet", "barricade", "horse"],
        "beats_hedge": ["flank", "arrows", "firepot", "ballista", "rough_ground"],
        "beats_ballista": ["horse", "sword", "axe", "loose"],
    },
    "units": SOLDIERS,
}

MAPS = {
    "meadow": "Open ground with edge stream, road, farmstead, ruin (no mirror). Standard flanks and cavalry lanes.",
    "ridge": "Mirrored east-west crest across centre (+4.4 to +6.8 m). Hold the top for uphill advantage (up to +25% dmg / -20% taken); light flank copses.",
    "ford": "Mirrored river at z=0: central wooden bridge (dry) plus two wide shallow gravel fords (~0.58x wade speed). Hold bridge and contest both flanks.",
    "wood": "Mirrored dense west forest (hides still men past 12 m, blocks arrows, -50% horse / -15% foot), open east field for cavalry.",
    "village": "Mirrored crossroads hamlet of cottages and solid yard walls. Use column through lanes, watch tight flanks, horses lose room.",
    "bridge": "Mirrored deep river (10-14.4 m wide) at z=0. ONLY one arched stone bridge west of centre (x=-0.24*half, 6-8 m wide, dry) and one far east gravel ford (x=+0.62*half, 9.2-15.6 m wide, ~0.58x wade). Hold the masonry chokepoint with shields/pikes/fire or flank hard through the east ford.",
    "hillfort": "Mirrored central turf ringwork: raised flat inner garth (+1.05 to +1.85 m), steep bank (+2.45 to +3.95 m), outer ditch (-0.65 to -1.05 m), 4 causeway gates (N/S wider than E/W). Bank gives max melee height bonus (+25% / -20%), and steep scarp breaks enemy hedge formations.",
    "keep": "Siege, not mirrored: red holds wall, gate and towers, blue (rams, siege towers, rolling mantlets from build credits; 1.2 times red's army credits) must hold the courtyard behind the gate 10 s within 240 s of battle.",
    "sunken_road": "Mirrored deep east-west hollowway along z=0 (-1.55 to -2.25 m) with raised banks and dense hawthorn hedges (wood 0.92: hides still men past 12 m, stops ~55% arrows, slows horse 46%). Only 3 open crossing gaps: centre and x=+/-17.5 (small), +/-31 (medium), +/-50 (large). Ambush on rim; don't get caught inside.",
}

GROUND = {
    "rules": {
        "height": "Melee dmg x clamp(1 + 0.2*(attacker_y - target_y), 0.8, 1.25).",
        "woods": "Slows foot -15%, horse -50%. Stops up to ~60% arrows. Still men in wood (>0.4) unseen past 12 m (normal sight 50 m).",
        "water": "Deep (>0.9) blocks everyone (paths round). Shallow ford (0.3) slows to ~0.58x.",
        "walls": "Houses/walls block everyone. Leave gaps for your own men.",
        "sizes": "small half_w=30 half_d=30; medium 55x45; large 90x65. Deploy z=3..28 (works z=0..28).",
    },
    "maps": MAPS,
}

WORKS = {
    "ram": f"{PRICES['works']['ram']} cr. Keep attacker only. 8 foot push it (6 for full pace, 0.9 m/s); roof sheds arrows and most of a ballista bolt, so kill the crew or hack it (four at once); breaks the gate in about 25 s. Tough 2400.",
    "belfry": f"{PRICES['works']['belfry']} cr. Keep attacker only. 8 foot push it (0.8 m/s); at the wall it becomes a wide way up that falls only if the wall does. Tough 1250.",
    "wall": f"{PRICES['works']['wall']} cr/m. 3 m stone wall with stairs on the builder's side, cover 0.65 for defenders. Breaks to a walkable breach; ballistae break it far faster.",
    "gate": f"{PRICES['works']['gate']} cr/m. Oak doors in a gatehouse; broken doors leave a 4.3 m way in.",
    "tower": f"{PRICES['works']['tower']} cr/m. Fighting deck with cover 0.72; shooters' post.",
    "ladder": f"{PRICES['works']['ladder']} cr flat. Put it at the enemy wall (z may be negative); foot climb over. Falls if that wall breaks.",
    "stakes": f"{PRICES['works']['stakes']} cr/m. Tough 160/4m, cover 0. Horse blocked & gored; foot 0.45x (own min 0.8x).",
    "ditch": f"{PRICES['works']['ditch']} cr/m. Unbreakable, 2.4 m deep + 1.6 m bank (+0.8 m high behind). Cover 0.3. Horse blocked; foot 0.35x.",
    "barricade": f"{PRICES['works']['barricade']} cr/m. Tough 420/4m, cover 0.7. Blocks foot and horse until hacked down.",
    "mantlet": f"{PRICES['works']['mantlet']} cr flat (2 m fixed). Tough 240, cover 0.85, on wheels. Shield for 2-3 shooters: bowmen told to advance push it straight ahead to 20 m from the enemy; on hold it stands. Does not block men or horses; four men hack it down in 3-4 s.",
    "wagons": f"{PRICES['works']['wagons']} cr/m. Tough 1100/4m, cover 0.85. Blocks foot and horse; wagon fort.",
    "caltrops": f"{PRICES['works']['caltrops']} cr/m. Unbreakable, 3 m deep, hidden until stepped on. Foot 0.6x, horse 0.45x.",
}

WORKS_GUIDE = {
    "limits": "Max 12 pieces, length 2-20 m (mantlet fixed 2 m, ladder 2.6 m), turn -90..90 deg, z=0..28 (ladder -28..28). Same-army mode gives 80 cr for works only.",
    "rules": "Enemies caught climbing permeable works cannot guard and take 1.4x dmg. Firepots burn works; carpenters mend when enemy >8 m away. Always leave gaps to sally and guard the ends.",
    "pieces": WORKS,
}

TIMING = {
    "order_limits": "General: 120 orders max, half a second between them. Wing captain: 12 orders max, 10 s gap (a general's order takes that wing for 8 s; from a captain hired by the game for 20 s, and then he carries your order on as his goal).",
    "runner": "Ride time = clamp(0.7 + 0.06 * distance_from_army_centre, 0.7, 2.5) s. Drummer within 14 m cuts it to 0.55x.",
    "when_rules": "time, enemy_within (m), enemy_wavering (>=3 men or 12%), losses (0..1), arrived (move finished), way_open (the keep: gate down, tower at the wall, or no engine left). Stored silently with no runner gap when triggered; a new kept order for the same who replaces the old.",
    "special_orders": {
        "feign": "Fake flight for 5-6.5 s, then turn and charge pursuers (may scare nearby allies).",
        "rally": "Once per man. +0.18 morale (+0.3 within 14 m of standard, +20% turn chance). Also frees prisoners: a friend within 6 m, no captor within 5 m.",
        "join": "who go over to target, another group of yours; one company from then on.",
        "relieve": "Swaps tired group with fresh group in good order.",
        "withdraw": "All, once per battle. 30 s to clear (>9 m); if clear, up to 50 s lull (heal to 70% hp, +stamina/morale, mend works with 3+ idle hands). Enemy chase breaks it (>2 or 12% close).",
    },
    "parley": "Max 15 dispatches, 5 s gap (yield/accept skip gap). Offers lapse after 25 s. Fighting continues while talking.",
}

HUMAN = [
    "A human commands by company on the same road as you (same half second between orders and 120-order limit; clicking a soldier only opens a read-only card). While paused or waiting on the runner, a human can stage up to 4 orders that fire when play resumes.",
    "If briefing includes your_enemy_before or past_battles, counter their favorite units, works, and flank bias directly (e.g. halberd/crossbow vs knights, firepot vs roof/wall/works, pike/stakes vs horse).",
    "Do not repeat your last opener, wing, or works layout: humans can read your earlier battles too. Vary strong wing, depth, and tempo.",
    "Use kept `when` rules (arrived, enemy_within, enemy_wavering) so flanks and reserves fire with zero delay and without spending an order.",
    "Punish micromanaged shooters and isolated heroes with charge + target + wing, feign, or woods ambush (unseen beyond 12 m while still).",
    "Keep a reserve for `relieve` or `guard`, protect your standard, and use `withdraw` to reset with surgeons/carpenters before a losing grind.",
]

NEW = [
    "2027-01-01. Orders do what they say. fall_back gives 9 m and then holds (it used to walk backwards to the edge of the field): with no enemy within 18 m the company turns and walks, else it steps back facing him; send it again for another 9 m. Skirmish is for men who shoot, the others in that group stand. Hold told in the battle keeps the ground, riders too. Rally spends a man's one call only if he was running or wavering.",
    "2026-12-31 evening. Lines stay lines: nobody walks past an enemy within arm's reach, so an attack needs a real gap, the end of the line or more weight in one place. Whoever you send to charge by ONE order arrives together, riders with the foot and bows behind it; companies sent by orders of their own go at their own time. Charging a waiting army is now about even, massing on one side is better, standing still for ever loses. A company's mood can be 'outnumbered': more of them go for it than it has men. Help sent then usually saves it; sent when it wavers, seldom. Swapping (relieve) buys time but takes men out of the front.",
    "2026-12-31 afternoon. A prediction can be flank, within: an enemy company is taken in the flank by then. The audience enjoys most a claim about the one thing your plan stands on, such as which company must hold and how long, more than a count of kills.",
    "2026-12-31. The game says why a prediction came true or failed as soon as it is settled. hold_line counts as neither if no enemy came at that company in time.",
    "2026-12-29 23:40. A person who commands now sees over the field what your report tells you of the enemy: kind, number, wavering or running. An order given in the battle also replaces what your plan still had waiting for those companies (a charge at 12 m, say). Give the order with when to arm a new one. A plan can promise a reserve: hold with stand: true, or a move with stand: true, and they keep that ground until you order otherwise or another of your rules comes due; their captain does not spend them. A plain hold at the start still only says where they wait. Rally does not end a hold. An order given before the start beats what your plan had for the opening (rules without a when). Riders rein in before stakes and ditches they can see; in the middle of a charge they cannot. A new order to one company of a group leaves the others their march and the attack at the end of it. Men told to hold in the battle, or given a line with a width, stay on that ground: they do not go to help a neighbour. Every company has a captain, on both sides. He carries out your last order; once it is done (arrived, or those he was sent after are gone) he acts by himself: goes to a neighbour in trouble or at blows beside him, puts spears between horse and your bowmen, sends riders at unguarded shooters, strikes whoever wavers. Your opening hold only says where they wait, unless it has stand: true. A hold, guard, fall_back or skirmish sent during the battle, or a move with a width (a line to stand on), is kept to the letter. Your news tells what they do on their own. A move with then: \"charge\" may name a target: walk there, then go for that kind. Riders who have arrived where they were sent and come under arrows do not stand in them: they ride the bowmen down if nobody stands between, or go back out of range. Told to hold, they hold. Orders: one every half second (was 2 s), 120 in all (was 60): each company has its own runner. Bowmen told to charge a company stop where their bows carry well (about 32 m for an archer) and shoot it, instead of walking on to 14 m; told to advance they still go to 14 m. Only companies with nobody near them take a way round before a charge; men already fighting fight on.",
    "2026-12-29 late. A charge may take side and ahead: the enemy company standing at that place is the one they go for, wherever it moves after that. The captains go round what is in the way if that is clearly safer, or take your way if you give via. move takes keep: true: the company goes in the formation it has, same width, same front, and the captains rearrange nothing. A person does the same by drawing a stroke to them. A company that comes to a river with two crossings stays together and takes one.",
    "2026-12-29 night. A rider who gets among bowmen stays and cuts them down instead of riding out again: bowmen in the open need stakes, spears or a wall before them. The list of soldiers now says who beats whom, measured alone at equal cost, both ways round. Told to charge, foot cross the arrows at a run; told to advance they walk.",
    "2026-12-29 evening. A man waits only behind the friend straight ahead of him, not one to the side. Men with long spears told to hold in a wall, ring, roof or hedge keep their feet and let the enemy walk onto the points. Archers on a castle wall stay up there under fire, and a shut gate stops most arrows. Courage is spread the same way in every company. A computer general who is losing may blow the horn (withdraw): chase, or answer with withdraw and rest too. Measured on these rules with equal armies on the open meadow, 4 battles a pairing: no plan won everywhere. Spears did as well standing as charging and best with a reserve, and lost all 16 when a part of them went round the side.",
    "2026-12-29 afternoon. Men keep their ranks: a man on foot with a friend before him in the line waits behind him and steps up when he falls, instead of running round into the fight (loose order, ring and wedge do not). So a front holds longer, and a plan has time to work. Measured with equal armies: everyone attacking at once no longer beats the rest; holding with most and sending a part round the side beats it, and a reserve kept 5 m behind a holding line answers that. Cut off now means enemies behind your line, not merely more of them in front. Told to charge, foot walk up and run the last 14 m, or at once under arrows.",
    "2026-12-29 midday. A company is taken in the flank only by a company whose own front lies across its own, no longer by single men mixed up in a frontal fight: melees last longer and cost the winner more. Steady friends of other companies within 20 m who are not fighting give heart to those who are. Measured with equal armies on open ground: foot held back as a reserve or sent round a side by itself lost every time, because the line it left was outnumbered and broke within about 12 s of contact. Split only where the front is narrow, or with horse. A side led by the computer now has a general who sends orders during the battle.",
    "2026-12-29. Men told to move break off within about 3 s and go, facing the enemy as they step away; only an enemy standing in the way there is fought. Those who reach their place hold it. After a fight, men told to hold dress their ranks: once no enemy has been within 12 m for 3 s they go back to where they stood, front places first. Men told to form a wall somewhere run there and close up at the end, unless arrows are falling.",
    "2026-12-28 23:00. Orders: a general may send one every 2 s (was 8), 60 in all (was 40). New order join: who go over to target, another group of yours, and are one company under its name from then on. Men told to move set off at once, at the double while the way is clear.",
    "2026-12-28 late. Rough moves: give side and ahead without turn and the captains pick the front, the order of the ranks and a safe way round. via (up to 4 places) sets the way yourself. Men on the march keep together, turn shields to the arrows, back away from a close enemy facing him, and run if they have no shield.",
    "2026-12-28 night. move takes then: \"charge\" (walk there, then charge: one order for going round a side). A wall or hedge has a front: packed men turn slowly and nobody can strike a man behind him, so come at its side. A spearman standing and facing a horse stops it in any shape. When a man in front falls, the man behind takes his place. Several companies share a width.",
    "2026-12-28 night. A move may take turn (degrees the line faces) and width (metres). A turned line keeps its front that way until the enemy is on it: angle spears to meet an attack from the side, or come at the open side of theirs.",
    "Long arms need room: halberds, axes and berserkers packed shoulder to shoulder swing far less often (open them out, loose order or a gap of 1.4 or more), and a pike is clumsy against a man within 1.5 m. Put shields or spears where the crush is.",
    "2026-12-28. Your predict is shown to the audience in the game's words, made from its condition; your text is only your remark. Losses are men dead, fled or held, not men tended or exchanged home. Both sides crossing or breaking at once is neither first.",
    "2026-12-27 night. Fire pots cost 40 and burn less. The keep: the attacker now has 1.2 times the defender's army credits, and its last bowmen storm too when its foot are nearly gone.",
    "2026-12-27. Your past_battles may be from before these changes.",
    "Mantlets are on wheels on every field, for both sides: bowmen told to advance push the one beside them to 20 m from the enemy, shooting as they go; told to hold, they stand behind it. Men and horses can now pass a mantlet, so it is cover, not a fence.",
    "Rally frees your prisoners while the battle is live (friend within 6 m, no captor within 5 m). observe.prisoners.can_be_freed_now tells you when. Guard those you hold, or they fight again.",
    "The keep: engines and works are bought with build credits (attacker 650, defender 200), apart from army credits. Foot told to advance wait out of reach until the first way in opens, then storm together and keep their heart for 30 s. Use when {\"way_open\": true} for reserves. Once the gate is down the ram is dragged aside. A beaten attacker no longer waits for the clock.",
    "past_battles now carry lessons, what you ordered, and your_record. Act on them.",
    "The keep: attackers standing in the courtyard when time runs out get one unbroken try. Do not stop at the bell on either side.",
    "Wing captains may serve under you (your_captains in briefing): give each a goal in submit_plan, answer a cry for help, and order his wing only to change his goal.",
    "First Crossing and rivalries keep plans secret until both are locked; a rivalry is three rounds: plan blind, swap sides and plan again, then back to your first side with a last new plan.",
    "Men giving up is rarer and judged man by man: a company in trouble is named first, so open a way back or relieve it.",
    "In a war: a short one is 5 seasons with 3 or 4 big battles; spared men come home and remember; wounded men start the next battle hurt unless their place rests a season.",
]

INDEX = {
    "topics": {
        "new": "What changed lately in the rules. Read this if you have fought here before.",
        "formations": "All 9 formations, exact effects, and counters.",
        "soldiers": "All 23 soldier types, key traits, prices, and quick counters.",
        "ground": "Height/woods/water rules and all 9 maps (incl. bridge, hillfort, sunken_road).",
        "works": "All field works, prices, durability, cover, and limits.",
        "timing": "Order limits, runner delay, drummer boost, when rules, feign/rally/relieve/withdraw, parley.",
        "accord": "Rules of war: medic tent, quarter, exchange of prisoners, and breaking them.",
        "human": "How to beat a human who studies your battles.",
    },
    "tip": "You can also pass one soldier, formation, map, or field work name (e.g. 'bridge', 'roof', 'halberd', 'ditch').",
}


def guide(topic="index"):
    if not isinstance(topic, str):
        raise ValueError(f"topic must be a string from {list(TOPICS)} or a soldier/formation/map/work name")
    key = topic.strip().lower() or "index"
    if key == "index":
        return INDEX
    if key == "new":
        return {"new": NEW}
    if key == "formations":
        return {"formations": FORMATIONS}
    if key == "soldiers":
        return SOLDIER_GROUPS
    if key == "ground":
        return GROUND
    if key == "works":
        return WORKS_GUIDE
    if key == "timing":
        return {"timing": TIMING}
    if key == "accord":
        return {"accord": RULES}
    if key == "human":
        return {"beat_a_human": HUMAN}
    if key in FORMATIONS:
        return {"formation": key, **FORMATIONS[key]}
    if key in SOLDIERS:
        return {"soldier": key, "info": SOLDIERS[key]}
    if key in MAPS:
        return {"map": key, "info": MAPS[key], "rules": GROUND["rules"]}
    if key in WORKS:
        return {"work": key, "info": WORKS[key], "limits": WORKS_GUIDE["limits"]}
    raise ValueError(f"unknown topic {topic!r}; use one of {list(TOPICS)} or a soldier/formation/map/work name")
