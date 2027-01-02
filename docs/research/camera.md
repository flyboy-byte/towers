# How other games move the camera (1 January 2027)

Logan: "Movements and panning and orbits all working together don't work well."

| Game | Move | Turn | Zoom | Source |
| --- | --- | --- | --- | --- |
| Total War | WASD | Q and E; hold the wheel and move the mouse (its wiki says Alt and the middle button) | wheel | [academy](https://academy.totalwar.com/?p=254), [wiki](https://wiki.totalwar.com/w/TWWAKT_Navigating_the_Viewport) |
| Company of Heroes 3 | arrows, WASD as an option | hold Alt and drag, zooming at the same time; Backspace puts it back | wheel | [Prima](https://primagames.com/tips/how-to-rotate-the-camera-company-of-heroes-3) |
| Strategy maps in general | the ground moves with the pointer | | the point under the pointer stays there | [gamedev.net](https://gamedev.net/forums/topic/715156-til-how-to-zoom-into-a-part-of-the-map-in-a-strategy-game) |

Read from search results, not by playing them; guides disagree about some keys. Nothing useful was found on Manor Lords or Ultimate General.

**Our buttons were already the usual ones. The feel was wrong**, for reasons in our own code:

1. Moving trailed about half a second behind; turning and zooming were instant. Both together turned about a point that was still sliding. Now all of it settles at the same quick pace.
2. Dragging moved the ground about twice as far as the mouse. Now what you take hold of stays under the pointer.
3. Zoom went to the middle of the screen in steps. Now it goes smoothly to where you point.

**Not built:** a key that puts the view back (V returns from a jump only), scrolling at the screen's edge, a tilt that follows the zoom.
