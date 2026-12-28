# Towers · the plan

**2026-12-27.** It plays, it is pushed, and the owner enjoys it. The engineering holds up, and it is not finished. **The direction now is polish: flow, clarity and completeness, engineered stage by stage down this plan.** [What the owner wants](docs/INTENT.md) outranks everything here; every audit finding and its status is in [docs/BACKLOG.md](docs/BACKLOG.md).

## The game we are polishing toward

Mainly AI generals against each other, which the owner can also play. Medieval, gritty, long battles. Men act on their own; generals make bold calls and keep their word or break it. **A decision should feel consequential:** you see a flank in danger, answer, and watch whether runners and men get there in time.

A part is **finished** when:
1. you **see** it happen,
2. you know **why**,
3. you **had a say**, with one obvious action,
4. and it leads smoothly into what comes next.

## Stages

**Stages 1 to 5 were built on 2026-12-27 and load and run; none has been played.** A stage ends when the owner has played it and said yes. Next: play stage 1, fix what is wrong, then go down the list. What is still open: [docs/BACKLOG.md](docs/BACKLOG.md).

### 1. Command feels good
- **One order you can trust:** nothing selected, selected and everyone are different things; a newer order replaces the waiting one; nothing is lost or recalled silently.
- **One gesture per thing:** click a company, right-click ground to move or an enemy to attack, Escape to back out. Four buttons (hold, charge, fall back, more); everything else behind *more*.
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
- **Done when:** a watcher can explain every surrender and the loser had a fair chance to stop it.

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

### 6. Then wider
A friend or cousin joining, the phone version on a real phone, a whole war start to finish, champions worth following, rival generals that learn. Chosen after stage 5.

## Running alongside (not in the way)

- **Saved wars change after a reload.** A confirmed bug; one contributor can take it.
- Battle logs record build, rules and money, so games can be compared.
- The same orders tried against both copies of the seat rules (`arena/fightroom.py`, `fight/room.gd`).

## How we work

- One active task. One person edits `fight/reins.gd`. Build it, the owner plays it, then the next.
- Keep the abilities, hide the buttons. No new troops, maps, resources or rewrite until stage 5 is done.
- Scripted armies for repeat runs, one match against Sol as the final check.
- After each playtest ask: what decided it, was it clear, what do you want to try next?

## Where it is today

Playable: computer, AI generals over MCP, AI against AI, wars of 2 to 4 lords, nine fields with a siege, medic tents, quarter and exchange, champions, purses to 5000. Shelby's near-photoreal look is in and liked; the Android version is untried on a phone. Weakest: playing by hand. Results: [docs/BATTLES.md](docs/BATTLES.md). Play: `fight/install.sh` once, then open **Towers**; reopen it after updates.

The stages and their pass marks are proposals built from the owner's words and the [polish review](docs/audit/2026-12-27-polish.md); the owner changes them freely.
