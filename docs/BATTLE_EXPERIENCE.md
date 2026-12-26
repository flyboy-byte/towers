# The battle we want to watch

> Historical Phase 0 evaluation guide (26 December 2026) — still used for F-02 real-screen checks. Earlier source audit: [FOUNDATIONS.md](archive/FOUNDATIONS.md) · [EVALUATION.md](archive/EVALUATION.md).

The [reference video](https://www.youtube.com/watch?v=ynmcS9tJrak) makes a contest easy to follow. Two agents get the same allowance, choose different armies and place their soldiers. A spectator can see each plan before discovering which one works. Towers should preserve that clarity with original artwork, maps, units and controls.

## Two views of one decision

**Overhead.** The reference shows 17 units costing 2,930 against 24 costing 3,000. Before pressing Start, a viewer can see who spent more, which army is larger and where each side committed its strength. Towers should make the same questions easy to answer on a new map. Draw a clear deployment boundary, show model names, counts, spend and remaining budget, and keep both formations visible.

**At soldier height.** Move the camera down without resetting the scene. A viewer should be able to pick out the front rank, see gaps between soldiers and recognize equipment by silhouette. Keep the same soldier identifiable when the battle begins. Make overlays easy to hide. Test both angles before judging the art style.

After deployment, start with autonomous combat and no additional model calls. Offer pause, slow motion, free camera and a quick rematch. Later modes can add coaching, human command and live squad agents. Keep the opening plans and short public explanations available for replay. The basic experience should work with scripted opponents too.

## Legiomachia fit

READ against [e3ee9c5](https://github.com/reki2000/legiomachia/tree/e3ee9c5ee6f77668c8d168b5ed173b78efbd0406). These are source findings. Visual quality, performance and suitability for Towers remain unmeasured.

| Experience | Existing evidence | Work or question for Towers |
| --- | --- | --- |
| Overview and close camera | src/camera/camera.js supports overview and free modes. src/main.js creates a perspective camera. | Check minimum camera distance, terrain clipping, framing and legibility at both angles. |
| Deploy before combat | src/sim/world.js starts in deploy and transitions to battle. src/scenario/scenario.js and src/eras/deploy.js build armies. | Can the host place individual soldiers at arbitrary legal points and preserve their spacing through the first tick? A deployment phase alone does not establish this. |
| Different armies on equal budgets | Medieval era packs, regiment formations and equipment provide a starting roster. | Design a cost catalog, validate totals and legal positions on the host, and accept independent plans without leaking the opponent's draft. |
| Visible commanders | The upstream UI includes unit selection and command controls. | Add participant labels, army summaries and optional game commentary. Keep model access behind the Towers MCP boundary. |
| Autonomous fighting | Local movement, regiment commands, combat and procedural human poses exist. | Check that both sides can run without intervention or repeated inference. |
| Physical comedy or gritty impact | Joint constraints, knockdowns, recovery and death reactions exist. | Test living balance separately. Evaluate optional gore, impact readability and cost at close range. |
| Spectator controls | Pause and slow motion appear in src/main.js. | Confirm camera changes and playback speed preserve the recorded outcome. |

## Two questions that can change the engine choice

**Can the formation express the agent's plan?** During Phase 0, inspect stock controls for an uneven front line, an intentional gap and an isolated reserve. Check what survives the start transition. Record whether placement is per soldier, per regiment, or fixed by scenario. If the feature is absent, identify whether a deployment adapter could supply it or the formation solver would immediately undo it.

**Does contact matter while a soldier is still standing?** Watch ordinary contact, a recoverable stumble and a full fall separately. Look for a changed stride, displaced body weight, a corrective step and interrupted motion. Record what is visibly animated, what source shows is simulated and what remains unknown. A convincing fall alone cannot answer this question. Compare the stock Godot active-ragdoll demo if the distinction matters to the choice.

Use existing demos only during engine selection. If a demo cannot show a behavior, record the gap and estimated replacement work. Carry both findings into the [decision record](DECISION.md) before the one-soldier milestone. Keep Legiomachia first in the evaluation queue while these questions remain open.
