# Can the viewer trust the rematch?

27 December 2026 · [Reviewed revision 1116afbe](https://github.com/flyboy-byte/towers/tree/1116afbe85cc97526f99de6d42ce53f089548bb8) · Independent source audit. Line references below refer to that revision.

## Decision

Keep the first human playthrough at the top of the plan. Before spending credits on a comparison, establish who played, what they knew and what counted. A great moment for Towers is when a local general loses the ford, gets the same public evidence as its opponent and visibly changes its mind. A viewer should be able to explain the change without opening a log.

READ — Two older concerns can be retired. The desktop picker includes “An AI I connect” (fight/front.gd 12–13). The button now promises three battles (fight/rivalry.gd, button). The manuscript verdict already has a map, dated events, predictions and a full tally. Use that page for the changes below. Keep the offline duel fast and the field unobstructed.

## 1 · High priority before a model comparison

### A. Two custom generals can share a memory key

READ — fight/fight.gd 470–481 sends the lead type “agent” for either connected general. arena/fightroom.py 583–596 prefers an explicit competitor ID, then the lead string, then the commander name. With ordinary leads and no explicit IDs, both keys are “agent” even when commanders have different names. remember (647–666, called at 905) appends qualifying histories to the same last-three list. The studied view reads that list at 1148. Study defaults on in fight/front.gd 22. Series start adds suffixes for identical names at fightroom.py 603–605, after the initial matchup. Those suffixes distinguish seats within the series but can recur with different entrants.

INFERRED — Two unrelated local models could both be told that each side’s earlier prediction was their own. This concerns past battle context. It does not establish disclosure of a current locked plan. Hosts supplying distinct IDs explicitly can avoid the collision.

Check with a disposable room and scripted clients. Give A and B distinct expectations and valid plans, finish with reports, start another studied battle, inspect each past_battles list. Swap colours, then replace B with C using the same connector. A should retain A’s history, B’s should follow B, C should start empty. Repeat with two instances of the same model. If normal setup already binds distinct durable IDs before the first read, narrow this finding to the fallback path.

Small fix — Have the host bind a participant identity before setup. Keep display name, connector and colour separate. Default an unidentified guest to session-only history. Never use a seat credential as an ID. Confirm the player can see which general is returning.

### B. Fresh is displayed before the host confirms it

READ — fight/front.gd 248–285 changes a static flag, sends a request on selection and sends another on launch. The completion callback ignores both transport result and HTTP status. Even an immediate request error runs the continuation. The room starts with study enabled (arena/fightroom.py 414), accepts updates at 677 and decides whether to show history at 1148. The Watch and First Crossing start callbacks do not themselves send the setting. Series start later uses Front.study (fight/fight.gd 359).

INFERRED — A failed update or delayed older selection can leave the host and visible choice out of sync. “Fresh opponent (fair match)” also promises more than suppressing Towers memory can guarantee about an external agent’s own context.

Check with a seeded history. Delay the studied selection until after fresh, then exercise a failed response and an immediately rejected request separately. The launch must either confirm fresh with no past_battles or show a retry before calling an agent. Return to Watch and First Crossing and verify the displayed policy matches setup. Offline scripted play must remain independent of the host.

Small fix — Commit the policy once with match creation and echo it before seats wake. Label it “Towers history off” or “Towers history on” on every AI matchup. Keep provider memory outside that promise.

## 2 · The score and the story

### C. The mirror can decide the trophy while the strategic score is tied

READ — fight/rivalry.gd 19–40 credits the swapped winner correctly and counts every round. arena/series.py 239–267 separates diagnostic mirror wins from strategic wins. Both are useful. The distinction disappears in the single rivalry headline. For red A vs blue B, red wins all three gives A, B, A. The book awards A 2–1 while strategic wins are A 2–0. For red, blue, blue the book awards A 2–1 while strategic wins are 1–1.

RAN — Independent JavaScript arithmetic check, not execution of either backend. For each of 27 triples from {red, blue, draw}, assign red +1, blue −1 and draw 0. Compare sign(r1 − r2 + r3) against sign(r1 + r3). Ten outcomes change winner versus tie classification. This is a count of possible sequences, not a measured frequency or evidence of a scoring bug.

Keep the entertaining three-round score. Put “Mirror · same plans, sides swapped” beside the second result and show the two fresh drafts separately in the tally. A win on the ford is a show result. Use a symmetric map and repeated paired trials for comparative claims. Include a draw and a same-model pairing in review.

### D. The host can describe a nonexistent fourth round

READ — arena/series.py 174–211 appends the adaptation result without changing kind. summary at 239–267 adds one to completed rounds unless kind is done. The host records each result (arena/fightroom.py 727–736). Godot refuses a further advance at fight/fight.gd 353, then sends stop on leaving (390–395). The normal three-result path therefore implies kind adapt, rounds_completed 3, round_number 4 before cleanup. This is metadata, with no evidence a fourth battle launches.

Check the host summary immediately after each verdict and before closing the book. Expect completed 1, 2, 3 and a terminal state at 3. Also skip the mirror and check the shorter path. Define current stage separately from completed count. Finalizing the last result should be idempotent. Verify a repeated result notification cannot add another entry.

### E. A failed transition can leave the next battle reversed

READ — fight/fight.gd 352–395 reverses leads and files on successful advance. If the move from mirror to adaptation fails, the failure branch clears Rivalry locally. The normal exit path only restores sides and sends stop when round_no is still positive. A cleared round skips both. The host may have processed the advance even if the reply was lost.

INFERRED — Next rematch may retain mirror seats or a stale host series. In a disposable match, fail the round-three request before delivery, then separately drop only its response. Leave via rematch and via home. Check both lead and army file, host kind, history owner and whether either agent is woken twice. Retain original assignments until cleanup is acknowledged. Offer retry and return to menu without silently starting another paid session.

## 3 · Keep the highlight reel honest

READ — fight/chronicle.gd 71–82 recognizes English HUD phrases and keeps the first rescue per side and first exchange. Lines 103–123 give the turning blow and break priority within three story slots. fight/accord.gd 261–271 tracks rescued soldiers and 518–535 tracks exchanges. Its roster at 661–692 exports exchanged and lost counts but no distinct rescue count. The human story adds rescued at 707–710. fight/fight.gd 952 sends both story and accord. A limited highlight list is reasonable. Inferring a rescue from prose is fragile.

Give the book a typed event at the existing transition, with game time, side, position and count. Keep the short highlights. Put total distinct rescued in the structured tally alongside exchanged. A rescued soldier who later dies belongs to both an event and a final outcome. Never sum those categories as headcount.

Play the specific late rescue twice. Leave one guard on the prisoners, rally, then drive the guard off and rally again. Verify the same injured soldiers rejoin, then rescue a second group and exchange a third. Change the visible wording. Map, totals and report should agree regardless of phrasing. Check that watchers understand why the first attempt failed before adding a new garrison or rebellion system.

## 4 · One evening of evidence

| Pass | Player decision | What a watcher should be able to tell | Stop and fix if |
| --- | --- | --- | --- |
| Quick battle by hand | Select one wing, redirect it, release selection | Which troops heard the order and when they moved | An unintended company changes course |
| First Crossing, offline | Choose deployment only, skip or watch reveal | Who bought what and which prediction failed | A later ordinary battle inherits the restriction |
| Standard open field, two scripted seats | Start the rivalry from the verdict, swap and adapt | Which commander carried each plan and which choice changed | Colour substitutes for identity or mirror looks like a new draft |
| Chronicle and exit | Find a rescue, open tally, rematch | Why the line broke and what happened to survivors | A story claim cannot be reconciled with events |
| Small screen and rendered scale | Read and dismiss the book, then compare 50, 100 and 200 per side on the same machine | Names, score and next action stay visible during the busiest moment | Input is hidden or frame time makes orders hard to issue |

First Crossing deliberately has no rivalry button (fight/fight.gd 964–967). The plan’s previous “any open-field battle” wording was too broad. Keep the cheap standalone ending. A short link to set up a standard rivalry would help if players look for it there. Do not silently carry live orders or additional model usage into a deployment-only match.

Split work by ownership. One person owns host identity and history including the setup handshake. One owns the series lifecycle across both languages. The book designer can review labels and the rescue sequence with the player while those changes settle. Preserve the existing simulation and reference battles. Only after offline checks pass should a separately authorized live matchup be considered.

## Evidence limits

READ — Pinned plan, intent, architecture, backlog, front end, battle orchestration, rivalry, chronicle, accord, HUD, room and series sources. RAN — independent score enumeration only. INFERRED — user-facing consequences and proposed checks above. UNCHECKED — runtime reproduction, host integration, graphics, sound, phone, real agents and frame times. The execution environment failed to start. No subscription calls, game changes or new assets. Existing project-reported checks are not independent results from this audit.
