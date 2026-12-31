# A battle as the player feels it: review, 31 December 2026

**Status:** a review Logan asked for, read at `d2ddd5c`. Items 2 to 5 were built the same afternoon on Logan's word ([what came of it](#what-came-of-it)). Item 1, a beaten army that gives up by itself, was not adopted.

**Evidence and its limits.** 34 computer-against-computer battles with no screen, 24 of them timed second by second (8 matchups, 3 seeds, a temporary print on a copy of the game), still pictures of one battle up to 0:34, and the code. No person played, nothing was listened to, and the end screen was read in code, not seen.

## The judgment

Towers builds anticipation well and then has no ending. The reveal makes you take a side and the first clash looks like something. After that the day is decided without anyone saying so, goes on to the last man, and closes as a report.

| Measured, 24 battles | |
| --- | --- |
| Ended with "no one left standing" | 24 of 24 |
| Median first contact | 0:20 |
| Median time one side stays at twice the other | 0:54 |
| Median end | 1:30 |
| First side to get half again as many men standing won | 24 of 24 |
| Longest stretch after contact with almost nobody striking | 10 s at the median, 56 s at worst |

So in the typical battle the last third is clearing up, and in these battles nobody ever came back.

## The arc, stage by stage

| Stage | What you feel now | What is missing |
| --- | --- | --- |
| Opening | Anticipation. Two armies, two claims, "Who wins?" The best part | Most claims cannot be checked: in the timed matchups only one army's ever was. The argument has no referee |
| First contact | Satisfaction. It arrives at about 0:20 and the story camera gets close | Nothing to change here |
| Developing crisis | Tension, briefly. Frustration when help cannot arrive in time (PLAN row 3) | Watchers get stacked text ending in "(rally available)", an instruction they cannot use |
| Decisive moment | Nothing. It slides past | The turning point is announced only to a commander (`herald.gd` `_tick_player`), and only for the first flank or break |
| Aftermath | Waiting, then paperwork | No collapse, no beat on the field, and the winner hears the same solemn falling horn as a surrender (`sound.gd` `_poll_surrender`) |
| Rematch | Curiosity about your own change | The enemy says nothing and remembers nothing you can hear |

**Surprise** comes from flanks, cut-off riders and a fresh company going in. It is there and it is good. **The wish for another match** rests almost wholly on "what if I change one thing", which is strong, and hardly at all on the enemy.

## What to do, by impact for effort

### 1. Let a beaten army be beaten
The largest gain, and a challenge to the current design. Today a computer's army gives up only when a tenth is left, it is outnumbered five to one and nobody has been hurt for 15 seconds, so arrows keep it standing. It never fired in 24 battles. The owner asked for "no unreasonably unmotivated or over-motivated soldiers" and for knowing when to quit to be a choice; men dying one by one in a lost field are neither.

When a side is plainly beaten (far outnumbered, no unbroken company still out of the fight), its men should see it: some run for their own edge, the cornered yield, the sworn make their stand. All of those states exist. A person commanding chooses: sound the horn, or fight on. This gives the decisive moment a physical event (D5) and turns the dead stretch into a rout and a chase.

Risk: it changes who survives, so the reference table changes, and a trigger set too early kills comebacks and rescues. Start late, and count how often the side that would have won changes (it should be never).

### 2. Mark the turn for everyone
Once per battle, when the army breaks or a flank decides it: one horn, one line in plain cause and effect, and the camera goes there unless a person has taken it. When nobody is commanding, the picture may slow for two or three seconds. Never for a commander (D2).

### 3. Give the end five seconds on the field
Before the book opens: the camera finds the survivors and one remembered man, the winners' cheer is seen and heard, and each general says one line. Then the book. Cheap: the cheer state, `Heroes.pick` and the generals' voices exist. Winning and losing need different sounds.

### 4. Make the opening claims checkable
Give every ready army one `predict` entry the game can judge, such as "my pikes hold for 40 seconds". The calling-out on screen is already built. Data only, and it turns every battle into a bet that pays or fails in front of you. Worth doing first because it is nearly free.

### 5. A rival who says what happened last time
At the next reveal, one true line from the last chronicle: "Your riders got round me last time." Words first, with no change in behaviour, and never claim a change that was not made. This is the cheap front half of PLAN row 9.

## What I would not do
- Lengthen battles by making men tougher. The middle needs time to intervene, which row 3 is already chasing by better means.
- Add more alerts. Fewer, and one that matters.
- Add troops, maps or morale meters.

## A challenge to the order of work
Effort is on commanding, rightly, because Logan cannot yet trust it. But items 3 and 4 are small, do not touch commanding, and change how every battle feels. They can go alongside.

## Would change my mind
A person who watches the last thirty seconds with interest, or a played battle turned round from well behind. Either weakens item 1.

## What came of it

Built 31 December, unplayed. Presentation only: the three reference battles are unchanged.

| Item | Now |
| --- | --- |
| 2. Mark the turn | `fight/tide.gd`, for player and watcher alike: the lead changing hands, help that came while there was still somebody to help, an army down to its last quarter or with no whole company, the last man by name. Seven seconds apart at least. It says what was seen and in what order, never that one caused the other |
| 3. The end on the field | `fight/aftermath.gd`: about eight seconds, skipped with Enter, longer for whoever looks round. Won, lost and watched read, look and sound different |
| 4. Claims | Eleven ready armies now claim what their plan stands on (a company that must hold, a flank taken) instead of a count of kills. The seconds are a first guess, not tuned |
| 5. The rival | `fight/meetings.gd`: the last battle you commanded against that general, told as it was recorded. The computer's own generals say it; for anybody's AI the game says it |

## What a believable collapse would need

Not a threshold. When a company breaks today 48% of its men are dead, 16% have given up, 5% are running and 31% still stand (42 companies), so there is hardly anyone left to flee. Four things a body can do are missing, in this order:

1. **A front to fall back from.** Two lines stay two lines since that evening. Before, a man who turned had enemies on every side.
2. **Seeing it.** Men know their own company's trouble. They do not see the company beside them go. Fear should travel along the line by sight, and stop at men who stand firm.
3. **Going together.** A company steps back facing the enemy as long as somebody covers it (`--give-ground` is the first half), and runs when nobody does. The difference between a withdrawal and a rout is the men who stay behind.
4. **A reason to stop chasing.** Pursuers tire, scatter and come upon a fresh line. Without that every withdrawal is a slower death, and nobody would ever choose one.

Then a general's horn, a rescue and a last stand all mean something, and nobody needs to be told that he has surrendered.
