# What the audits found

**Scope of this snapshot.** The [29 December synthesis](audit/2026-12-29-command-and-purpose.md) routes newer findings directly to PLAN rows 3, 3F, 5, 6 and 10. For present priorities use those rows and D7. Earlier expansion ideas below carry no scheduling authority.

Every actionable finding from the audits in [audit/](audit/), sorted by what the player feels. The order of work is [the timeline](../PLAN.md); this is the detail behind its rows. New findings go on the timeline, not here. Status is from **reading the code on 2026-12-27**, not from playing: "built" never means played. C = command, T = troops, W = weekend, P = polish, E = expansion. Sections 7 on are for after the polish stages.

Use [why we play](VISION.md) to weigh future ideas against what players actually try again. The active queue stays in the plan.


## Are bowmen too strong? (29 December, measured, nothing changed)

- Against foot alone at equal cost, yes: 6-0 over spearmen, swordsmen, pikes, halberds and axes. Horse and knights beat them 6-0, and an army one third bows lost 2-4 to one with none (6 seeds, meadow, computer generals).
- **Where they stand already decides a fight.** 10 bowmen and 14 shields against 20 spearmen: bows behind the shields lose, bows at the side win, no bows lose badly (2 seeds). Nobody dies on the way in; it is settled in the melee, where the side volley breaks a third of the spears at about 50 s, not 70.
- Tried and left out: cover from the shield carried (`1bbbccc`, branch `worktree-agent-af49dd6f7b24d646b`) sinks mixed armies to 0-6. A shield that covers less from the side makes bows win from both places, so it is a boost for bows and position matters less.
- Still true: a shooter backs away at 1.65 m/s and spearmen walk 1.3. The 0.65 pace in that branch misses men told to fall back. Alone it does not change who wins.

## 1. Giving orders

[D2 · attention under pressure](DIRECTIONS.md#d2--watching-must-leave-room-to-command): shifting numbers, stale selection, off-screen reserves and staging without losing the shot were built on 2026-12-28 and are unplayed ([what and why](ASSESSMENT.md)). Open from it: say before a match that slow motion gives an AI more time to think; the friend's page; one alarm sound. [Other component candidates](COMPONENT_AUDIT.md) are proposals, not a second work queue.

Built 2026-12-27, not yet played: nothing / selected / everyone are separate; newer waiting orders replace older ones for the same companies, "later" never pushes out "now", a fifth is refused; click moves or attacks, with the targets outlined first, right-click opens the order wheel; Attack, Hold, a shape, Fall back, Join and All orders; flags and paths for moves, "Order received", "Too late" or "Order lapsed" on arrival, the captains' latest report on the panel; formation, target, timing, guard, fake retreat, swap, pause and speed; runner wait in battle time; charge marks; the last three captains' reports; a suggested answer when a picked company is cut off or flanked; a line of what you see and what is killing you; their offer counts down with Accept and Refuse.

Open:
- Hide the rest of the interface while only watching (P). Partly: Tab hides the plans and the plan boards have a minimal mode (`fight/intent.gd`)
- Generals keep thinking in real time while the player slows (C, W). Paused is fixed: orders are refused and battle wakes wait (`arena/warroom.py`), and the order gap is battle time. Still wall-clock: the 15 s between a called general's turns (`fightroom.py` `PACE`), so slow motion gives it more turns, and the 25 s an offer stays open, so it can lapse during a pause (`OFFER_LIFE`)
- Check the panel on a real screen and the phone's hold gesture (P)

## 2. Surrender and exchange

Built 2026-12-27, not yet played: men give up only when really in trouble, kneel and drop arms first; sworn quarter is automatic; one exchange offer at a lull with numbers and names, accept or refuse; the end screen counts stayed, fled, killed, hurt, gave up, exchanged, lost; the banner names cut off or flanked.

Open:
- Play it: how often men give up now; does a generals' answer arrive inside a lull (P, W)
- Compare the same collapse with and without terms before touching thresholds (P, W)
- Late rescue built (`fight/accord.gd`: Rally beside unguarded prisoners frees them); play it: is the window long enough, and can a last reserve pull it off (E)

## 3. Siege ending

Built 2026-12-27, not yet played: ring counts and progress of 10 with rising or falling; knocked-down men count for neither side; one unbroken last try at time-out (`--old-siege` restores the hard cut-off); the result says what it cost.

Open:
- Play it: tense or not, and whether the panel overlaps the phone's buttons (W, P)
- Cases to check by playing: empty ring, tied, overtime, breach with no troops (W, P)

## 4. Soldiers acting sensibly

Built 2026-12-27, not yet played: holding men help the friend in trouble; stuck riders break out away from the enemy; falling back keeps faces to close enemies; formations return after rest or fire; standard bearers keep behind; fire-pot and heavy spear throw; support work is counted; "cut off" is stricter and flank warnings easier.

Open:
- Ballista cap is 3 per 1000 credit, so up to 15 at 5000: play decides whether that is too many (T). Bolts now stop in works and woods (`fight/combat.gd`)
- Price against worth: recount from new battles before changing (T). The audit's suspects: ballista, halberd and archer cheap; shield, sword, lancer, berserker, sergeant, firepot, surgeon, carpenter, heavy spear and levy dear; axe and netman never bought
- "Room" per man (`places` in `fight/unit.gd`: horse 1.5, knight and lancer 2, levy 0.5) is read nowhere, so levies get no extra numbers; `arena/guide.py` still tells agents a horse takes 1.5 (T)

## 5. Saves and records

Open:
- A player who buys by hand picks a prediction from a short list (2026-12-29) and plans companies by right-click in camp (C, E)
- No in-game table of which soldier beats which; agents get one from `guide` (C)
- Battle log also records model calls (`build`, `engine`, `rules_version`, `content_version`, `competitors`, `purse`, `memory`, `champions`, `inputs` and `checkpoints` are now recorded; unavailable provider usage stays `unknown`) (W)
- Sort cut-short games: rematch, crash, timeout, dull (W). `arena/compare.py` lists them apart, with a reason only if the log has one
- Comparing AIs: same build, study off, same money, swap sides on one seed; keep that apart from the learning games (W)
- The AI studies your last games by default and you learn nothing about it: show its habits, or make fresh the default (C)

Done: learned history is keyed by stable `competitor_id` (`memory.json` v2) instead of colour (`arena/fightroom.py`), ignoring legacy red/blue keys so a new general on that colour inherits nothing, and `realmroom.py` reads `memory_for(side)` (W); saved wars keep their random state and format version, with legacy fallback and fresh credentials on reload (W); battle log records build revision (`git` short hash or `unknown`), Godot engine version if available, `rules_version`, `content_version`, `competitors`, purse, and memory mode (`studied`/`fresh`) (`arena/journal.py`); `arena.fairness` labels the count column `Seat appearances` and excludes siege battles from the general ranking; compared `arena/fightroom.py` and `fight/room.gd` on legal/illegal orders (budget, cooldown, invalid move, conditional order, surrender) and fixed `when` falsy non-dict acceptance in `warroom.py` and trailing-newline group regex in `room.gd`.

## 6. Nobody has tried

- The new movement of men and horses in a real charge and melee, at playing distance: only seen in side views and a few battle pictures (P)
- A full war by hand or with live agents on screen (W). Headless: computer lords, one battle by hand, and resuming a saved war all work (2026-12-27)
- A cousin or friend on a phone: reconnect, delay, setup (W); Android app on a real phone (P)
- Frame rate at 50, 100, 200 a side on the owner's screen; a second machine (W). Simulation timed without drawing: [scope](SCOPE-campaign-and-scale.md)
- One recorded close fight: banners against the new ground, what hides what, sound, missed clicks (P)
- An agent disconnecting mid-battle (W)

## 7. The duel and the rivalry (E)

[Match integrity audit](audit/2026-12-27-match-integrity.md) · All five findings fixed 2026-12-27. A general who came by a link is known only while that link lives, and nothing about them is kept on disk; the battle waits until the war room confirms studied or fresh; the score names what each round tested; round 3 is final; a failed round can be tried again or left cleanly; rescues are counted and told to the chronicle directly. Also fixed: in a rivalry a linked AI now changes sides with its army. Open: two copies of the same called model still share one history; a late rescue has not been seen in play.

Built 2026-12-27, merged, not yet played (the reveal was rebuilt 2026-12-28: twelve seconds in four parts, pausable):
- First Crossing preset duel (`ford` medium, 3,000 credits each, `crossing_host.json` vs `crossing_spear.json`, offline scripted rivals, any MCP/AI general can replace either, launchable from Front page or `--first-crossing`)
- Secret plans until both lock: `setup()` redacts plans in lobby until both sides lock (even from a hosting human); lobby shows only `Plan sealed` / `? men · ? credits` and hides 3D soldiers and field works until both lock
- Skippable reveal (`fight/duel.gd`): commander names, credit breakdown (men + works), headcounts, formations/composition, one checkable prediction each, countdown bar and Skip button
- Deployment-only mode (`--deploy-only` or Front/Lobby toggle): refuses orders, parley, champions and winner summaries after lock, dismisses hired generals on battle start, returns immediately from `wait_for_news`, records mode in journal, and shows session ceiling with `usage: unknown`
- Chronicle, the end screen (`fight/chronicle.gd`, facts from `fight/duel.gd`): objective, losses tally (killed/fled/yielded/exchanged/hurt/standing), deterministic prediction check (`TRUE` / `FALSE` / `UNCHECKED`, no invented causes), with a caption during the battle once a verdict is settled, and Rematch / Swap sides / Change one decision / Main menu. Standouts by name (`fight/heroes.gd`): kills, last stands, rescue, back from a wound, a standard kept; no bonuses

Open:
- Watch the new reveal moving: camera pace, whether 3 s a side is enough, the horn, and the cards on a phone (at 720 px wide they cover much of the field)
- Play First Crossing on a real screen (reveal layout, skip timing, Camp tweak flow, AI general replacing either seat); check that no model is called after lock, and that both frame rates and a hand-moved camera give the same result
- Fixed 2026-12-28 from a source audit (READ, then reference battles RAN): the story camera could call a false last stand from a half-finished count at first contact, and forgot a rescue or a rout that lost to a bigger shot; claims were judged by army order when both sides did a thing at once (now "both at once"), counted losses differently for the two sides, and showed the general's own words as the thing proved (now words made from the condition, theirs as a remark). One meaning of a loss (`Duel.fate`). UNCHECKED on screen: all of it
- Commander records (`arena/records.py`): favourite formation, surrenders and exchanges refused are not counted yet; the battle scrolls show the shield but no record
- Watcher's lines (`fight/herald.gd`, RAN headless 2026-12-28): judge in motion whether each comes early enough to be watched for, whether "open flank" is true to the eye, and whether they crowd the other captions
- Spectators see only what is needed: wide, short close-up of a consequence, back; show the seconds leading into an event; let the viewer pin a company; a manual camera always wins
- Rivalry between two AI generals is untried (player against computer RAN all three rounds). It starts from the end screen (`fight/rivalry.gd`); `arena/series.py` + `arena/fightroom.py` support optional blind draft (plans redacted in `setup()` until both lock), swap (other side, new plans), adapt (identical public recap for both), stable competitor IDs, and fresh/studied toggle; never forced

## 8. Sharing and replay (E)

Built 2026-12-27 (not yet played or exercised across all ending types). Command line only, no button in the game:
- Challenge file (`arena/challenge.py`, `challenges/first_crossing.json`): data-only `towers-challenge/v1` JSON (map, size, rules/content version, objective, purse, roles, seed policy, optional validated baseline plans); validated without running code; rejects tokens, secrets, local paths, URLs, control chars and unknown keys
- Match record (`arena/record.py`, `arena/journal.py`, `fight/fight.gd`): `towers-match/v1` with locked plans, injected `tick`, `effective_tick` and delivery time for orders/parley, stable IDs, checkpoints, fallbacks, wakes/unknown usage; private logs (tokens, local paths, thoughts, studied history) stripped on export
- Replay (`fight/replay.gd`, `arena/record.py`): same-build headless rerun (`--replay=`) with no models comparing outcome and checkpoints; plain event timeline returned when build, rules or content version differs

Open:
- Fixed 2026-12-28: a replay could part from the battle because champions' orders and waiting (`when`) orders were not recorded. Checkpoints every 10 s remain the test
- Fixed 2026-12-28: a second try never heard the rules of war the computers offered, so an unchanged retry could end with the other side winning. Now it repeats, also after a battle in the real war room (RAN)
- Take their army and the list of tries: not driven on the keep, in First Crossing, after a rivalry round or after orders given in battle; the narrow phone page not seen
- Watch again does not carry an exchange or quarter sworn during the battle (not tried; the checkpoint warning is what catches it). Bodies can come to rest in slightly different places; no living man was seen to differ for it
- Test replay with a delayed charge, a cancelled order, surrender then rescue, and a negotiated end
- First export: a result card with three timestamped moments; seeking later; no video pipeline yet

## 9. Friends, local models, scale (E)

- Built 2026-12-27 (offline scripted check, not yet tried with a real model/guest): [compatibility exercise](COMPATIBILITY.md) and `python3 -m arena.compat`. Still open: one real local-model match and one guest-machine match before claiming either works
- Built 2026-12-27 (never on a real phone): reconnect, landscape layout, seat revocation, side swap and a filtered watch link (`arena/seat/`, `arena/warroom.py`); revoke, swap and watch have no button in the game. Still open: try it on a phone, time invitation to first order, private authenticated access from outside the house
- Built 2026-12-27 (code only, not yet played): captain ownership, general override cancellation telling **both** sides (`override_wings`/`cancelled_captains` + `overridden` wake), and `timeout_policy` ("standing orders continue; soldiers use local judgement") in `arena/warroom.py` and `arena/fightroom.py`. Still open: same total team budget comparison, waiting time and real usage recorded; champions rare and opt-in
- Built 2026-12-27 (not yet played): "Hold until relieved" scenario (`fight/relief.gd`, `--relief` / `--relief-at=<sec>`, default map `ford`): smaller defence, reserve split from the same purse (`"reserve": true` or rear ~35%), published arrival time and zone, single scoring rule (held at arrival = 1-0 defender, broken earlier = overrun), kept out of duel rankings in `arena/fairness.py` and `arena/compare.py`
- Run headless once on 2026-12-27 (numbers in [scope](SCOPE-campaign-and-scale.md)), not yet with drawing: `python3 -m arena.measure` (+ `--measure=<sec>` in `fight/fight.gd`) for 50, 100, 200 a side headless and rendered (frame spikes p50/p95/p99/max, ticks/sec, peak RSS and Godot static peak memory, first-contact time). Still open: the rendered run, order delay at first contact (only a placeholder), and profile before any native code
- Campaign: show one consequence across battles (promise, release, save, the spared men return) with scripts first; add one scarce thing only if play shows a missing choice. Built, not played (`arena/realm.py` `rematches_for_battle`)
- A contributor should be able to add a challenge without editing code, and a second person run it: the file is validated (`arena/challenge.py`), but the game cannot load one yet

## 10. Fair comparisons (E)

Built 2026-12-27 (not yet run against a full tournament): `python3 -m arena.compare` separates `draft`, `command`, `learning`, `swarm`, `rule` (siege/relief), and `exhibition`; never pools builds, rules versions, model versions, or siege roles; flags buckets below a 12-battle screen; reports interruptions and draws separately. Still open: collect real controlled runs (3 seeds × 2 symmetric maps × sides swapped).

## 11. Left from before the audits

- From [the research on similar games](research/README.md), built 2026-12-28, unplayed: three verbs and one fitting shape with the rest under Tactics, slow time while drawing a line, go round as one order (`then`), a shared line for several companies, the man behind takes a fallen man's place, a standing spearman stops a horse in any shape, stakes that join end to end, a mark for the front of a closed line. Left out: number bonuses ([D5](DIRECTIONS.md)); left-drag boxing (drag moves the view on both screens). Not started: a real wheel for long lines (they keep their order, so few paths cross)

- Watch a close clash on a real screen and note what reads badly (review F-02; [the old guide](archive/BATTLE_EXPERIENCE.md))
- The browser game still steps by frame time and sees everything ([F-04](evidence/F-04-control.md)); parked with it

## Method (how to work)

Follow the [development strategy](DEVELOPMENT_STRATEGY.md). Keep one editor for `reins.gd` at a time and batch related work. Use scripted armies for repeats and only run a live Sol match with explicit authorization. Ask which decision mattered when someone plays. Protect saves before a new build. Keep the polish scope unless the owner changes it (P, W).
