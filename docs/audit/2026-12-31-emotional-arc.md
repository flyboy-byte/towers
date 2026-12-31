# A battle as the player feels it: review, 31 December 2026

**Status:** a review Logan asked for. Nothing here is adopted or built. Read at `d2ddd5c`.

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
