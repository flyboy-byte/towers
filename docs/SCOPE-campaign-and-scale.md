# Campaign and big battles: scope (2026-12-27)

From reading the code and one headless timing run. Status is in [the plan](../PLAN.md): C1, C2 and C3 are built, not played; a short war opens with all the land taken, so 3 or 4 battles come every time (RAN, scripted lords). A person can be a lord (Me) and give orders on the map, seeing only what an AI lord sees. One whole war of 3 lords RAN headless to its end: 4 battles.

**Owner, 2026-12-27:** wars are **short** (about 20 minutes, 3 or 4 big battles). In a war he picks, **per battle**, to command or to watch. How big battles should get **depends**: not decided; see the numbers on his own screen first.

## Campaign

**Exists:** 2 to 4 lords, fourteen places, seasons, letters, pacts, public pledges, spared men, saves that now reload truly, a war map screen and an end story.

**Why it is not fun yet (from reading, not playing):**
- **Too long.** The audit's scripted wars averaged about 26 battles. At 3 to 4 minutes each that is about 90 minutes.
- **You cannot command by hand in a war.** The hand controls are switched off there (`fight.gd`, `if not realm`).
- **Never played start to finish** by a person or by live generals.

| Step | What you get | Size |
| --- | --- | --- |
| C1 Short war | pick the length; lopsided battles settle in a line of text, you watch only the ones that matter | medium |
| C2 Command your battles | the new controls work in a war | small |
| C3 Consequences you see | the men you spared turn up again, with the letter that was sent | medium |
| C4 One whole war | played through, saved and resumed, fixes from that | play time |

## Big battles

**Measured** (headless, this laptop with helpers running, seed 7, 40 s, simulation only, no drawing):

| A side | Ticks a second | Against real time (30 needed) |
| --- | --- | --- |
| 50 | 134 | 4.5 times faster |
| 100 | 88 | 2.9 times |
| 200 | 55 | 1.8 times |

So 200 a side keeps up at normal speed but **not at the 2.5 fast-forward**. Drawing was not measured in this run: that needs the real screen. (Before the newest graphics work, this laptop drew 250 a side at 18 to 45 fps.) The frame-spike figures from this run mean nothing (fixed frame step).

| Step | What you get | Size |
| --- | --- | --- |
| S1 Measure on your screen | frame rate at 50, 100, 200 with drawing | a few minutes of your time |
| S2 Speed up what is slow | profile the simulation first; native code only if that is not enough | medium, large if native |
| S3 Readable at size | orders by wing, banners and camera that cope with many companies | medium |
| S4 A reason to be big | a second front or a relief column, not just more men | medium (relief exists) |

## Order proposed

S1, then S2 and S3 as S1 shows, then C4. More than 200 a side only if 200 is smooth and you want it.
