# Deep Dive 4: Simple, Readable Army Command

How games keep commanding an army simple for a beginner: number of visible orders, defaults, first ten minutes, pause/slow-motion, order feedback, alerts, group behavior, and how unit AI fills gaps between delayed orders.

Source tags: `OFFICIAL` | `DEVELOPER` | `PLAYER REPORT` | `INFERRED`.

---

## 1. Command complexity comparison

| Game | Core Visible Verbs | Delay / Runner Model | Pause / Slow-Mo | Alerts & Feedback | How Unit AI Fills Gaps |
| --- | --- | --- | --- | --- | --- |
| **Bad North** | **2 verbs:** Move/Defend tile, plus 1 special ability per class. | Instant, but short transit + slow-mo. | Auto **slow-mo** while issuing an order (huge beginner win!). | Clean color cues, minimal icons, readable silhouettes. | Squads auto-fight, volley, brace pikes, and block arrows on their tile. |
| **Manor Lords** | **Move (RMB-drag)** + **Stance** (*Balanced*, *Stand Ground*, *Push Forward*, *Give Ground*, *Missile Alert*). | Instant order, physical turning/forming time. | Pause + speed buttons. | Stance icon on card; banner shake on low morale. | Men hold lines, push enemies, absorb charges when set to *Stand Ground*. |
| **Company of Heroes 3** | Squad Move, Attack, Retreat (`T`), Cover snap, 1–2 abilities. | Instant. | **Tactical Pause** (freeze-frame + queue chained orders). | Loud voice lines + blinking side icons when pinned/flanked/taking losses. | Squads auto-snap to sandbags/walls, crouch under fire, return fire. |
| **Line War** | **Draw** Point, Line (1–3 deep), or Path; toggle *Move* vs *Engage*. | Small visual delay scaled by distance before units respond. | Adjustable speed / turn-like pacing. | Drawn vectors persist on map — always shows exact intent. | Units self-assign to the drawn line and **auto-entrench** when parked. |
| **Sid Meier's Gettysburg!** | Move, Charge, Fall Back, Formation (Line/Column/Skirmish), Rally. | **Instant** orders in base game (note: no physical couriers — that came in *Scourge of War*). | Full **Pause** anytime (feels like turn-based if desired). | Flags/bugle audio, morale states, brigade leaders rallying. | Regiments auto-fire, wheel toward close threats, or fall back when broken. |
| **Scourge of War / Grand Tactician** | Objective-based dispatches (Move to X, Face Y, Formation, Stance). | **Physical courier riders** / chain-of-command delay (Army → Corps → Div → Brigade). | Pause + time compression. | Dispatch envelope/runner icon; **bundles** multiple parameters into one courier. | Subordinate AI generals interpret orders, deploy skirmishers, and defend themselves. |
| **Kingdom Under Fire** | Mini-map regiment Move, Hold, Attack, Cast Spell (plus direct hero play). | Instant. | No pause in action view; strategic mini-map pauses or slows decision load. | Clear unit-matchup arrows on mini-map. | Regiments fight autonomously while you lead another unit. |
| **Towers (current code)** | Primary bar shows: `Move`, `Attack`, `Hold`, `Fall back`, `Go round left`, `Go round right`, `Rally!`, plus **6 `Shape` buttons** + `SPEEDS` + `More`. (`reins.gd:268-330`) | **`ORDER_GAP = 8.0 s`** battle seconds between runners (same as AI general, `MAX_ORDERS = 40`). | **Full Pause (`Space`)** + `0.3× Slow`, `1.0×`, `2.5× Fast`. | **Strong foundation:** runner readiness bar, queued/riding banner line, `"Cancel queued"`, `F` trouble alert, receipt text (`"Order staged"`, `"Runner on the way"`, `"Locked in the fight"`). | **Matches owner's vision:** shields up under arrows, brace vs charge, close gaps, help wounded (`care.gd`), withdraw/mend, feigned retreat, auto-skirmish. |

---

## 2. Primary sources
- [Bad North team page](https://www.badnorth.com/team) (`DEVELOPER`) — minimalist design by Plausible Concept (Oskar Stålberg & Richard Meredith); slow-mo command flow noted in search summaries.
- [Line War Game Overview](https://www.linewar.com/Home/Game) (`DEVELOPER`) — vector drawing + distance-scaled command delay.
- [Grand Tactician dev blog](https://www.grandtactician.com/thecivilwar/blog/) (`DEVELOPER`) — chain-of-command courier delay; local emergency reactions bypass full delay.
- [Company of Heroes 3 Tactical Pause (IGN)](https://www.ign.com/articles/company-of-heroes-3-how-to-master-tactical-pause-ign-first) (`PLAYER REPORT` / press guide) — freezing time & queuing orders makes real-time tactics approachable.
- [Manor Lords stances thread (Steam)](https://steamcommunity.com/app/1363080/discussions/0/4337608646498221260/) (`PLAYER REPORT`) — compact 5-stance model.
- [Kingdom Under Fire: The Crusaders battle guide](https://kuftc.blueside.net/eng/Guide/battle.asp) (`OFFICIAL`) — dual-layer regiment command.
- Note on *Sid Meier's Gettysburg!* & *Scourge of War*: official/guide redirect URLs failed HTTP resolution in our check; facts reflect search summaries only — flagged as secondary/unopened.

---

## 3. Why the owner said: *"it's too complex to command armies, I only know Rally and Hold"*

Looking at `fight/reins.gd`, **Towers already built the hard parts right** (Pause, receipts, `F` trouble finder, AI self-preservation, queued-order flag lines, hiding dropdowns behind `More`). The confusion comes from **surface noise and silent timing**, not missing features:

1. **Too many always-visible buttons on Row 2 + Row 3:** Once you click a company, **14+ controls** appear at once (`Move`, `Attack`, `Hold`, `Fall back`, `Go round left`, `Go round right`, `Rally!`, plus 6 `Shape` buttons, plus 4 speed buttons, plus `More`). A beginner freezes and clicks the two safe words they recognize (`Hold`, `Rally!`).
2. **8-second runner delay amplifies button anxiety:** Clicking `Move` → nothing happens immediately → player assumes the click failed → clicks something else → hits the 4-order queue cap or burns 2 runner slots with `Go round` (`reins.gd:412`).
3. **No "one-button breathing room" cue:** Many players don't realize `Space` pauses *without* wasting runner time (Wait: `reins.gd:1278` checks `if not paused` — paused time lets you stage orders cleanly, just like *CoH3*'s Tactical Pause!).
4. **Camp vs Battle mouse mismatch** (see `placement.md`): Having LMB-drag mean *box-select* in Camp and *pan camera* in Battle destroys beginner confidence in the first 30 seconds.

---

## 4. Concrete simplification plan for Towers

1. **Shrink the default active bar to 4 big verbs:** `Move` · `Attack` · `Hold` · `Rally!` (show `Rally!` highlighted when shaken, dim or hidden otherwise).
2. **Tuck `Fall back`, `Go round left/right`, and the 6 `Shape` buttons** into one compact toggle button (`Tactics ▾` or inside `More`) — OR show *only* 1 contextual shape (`Spear hedge` for spears/pikes, `Shield wall` for shields, `Spread out` for archers).
3. **Teach the first 10 seconds in-world:** When the battle opens and no order has been given yet, show a single tiny line: *"Press Space to pause & plan · Drag RMB to angle a line · 1–9 pick companies."* Hide it forever after their first 2 orders.
4. **Fix the double-cost surprise on `Go round`:** Either label it `"Flank left (2 orders)"` or turn it into a single compound waypoint order so one runner carries the whole maneuver — matching *Scourge of War*'s golden rule of **one dispatch per plan**.
5. **Make `Bad North`-style subtle slow-mo optional:** When dragging a line or hovering a target while live, gently slowing time to `0.3×` (toggleable) removes frantic misclicks without taking away real-time tension.
