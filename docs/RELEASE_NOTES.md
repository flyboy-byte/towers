**Towers** is a medieval battle game: buy an army, place it, give orders by runner, and watch the men fight with nerves of their own.

## New in 0.2.0

- **A Linux download that just runs.** No Godot, no Python: unpack it and start `towers`.
- **One stroke commands.** Draw from your men to an enemy and they attack that company; draw to open ground and they go there; bend it and they take that way. Words by the pointer say what you get before you let go.
- **Orders that do what you meant.** Say roughly where, and the captains choose the front, the ranks and a safe way round. Men told to go break off and go. A company stays together at a river instead of splitting between two crossings.
- **Lines that behave like lines.** A man waits behind the friend in front of him and steps up when he falls. Steady men wait for an opening before they strike. Standing spears let the enemy come onto the points.
- **Every soldier has an answer.** Horse run down archers in the open, spears stop horse, archers wear down spears. Each soldier's card says who beats whom.
- **A computer general with a character:** careful, bold, wide, stubborn or watchful. Three of them sound the horn when they are losing; you choose whether to chase.
- **New command screen, placing screen and start screen**, a forest you can see your men in, a fair meadow, castle archers who stay on the wall.

Most of this has been tested by scripted battles, not by people. Tell us what feels wrong.

## Download

| | |
| --- | --- |
| **Android** | `towers-v0.2.0.apk`: open it on a 64-bit ARM phone or tablet. Installs over 0.1.1. **Not tried on a real phone yet**: please [report](https://github.com/flyboy-byte/towers/issues) what breaks, with the phone's name. |
| **Linux** | `towers-v0.2.0-linux-x86_64.tar.gz`: unpack, run `./towers`. Needs a graphics card with Vulkan. |

Both are the battle by itself: fight the computer, or watch it lead both sides. No account, no ads, no server.

**The whole game** has AI generals (GPT Sol, Claude, or any AI you connect over MCP), friends on your network, three-battle rivalries and whole wars. It needs Linux, Godot 4 and Python 3.11 or newer:

```sh
git clone https://github.com/flyboy-byte/towers && cd towers
fight/install.sh
```

## Check the download

- `sha256sum -c SHA256SUMS --ignore-missing`
- Android signing certificate, SHA-256: `ff739cf565d8fe3af4ff97e641f6336fa69ebcf3eec222a7a7c5ab9f8e3d837a`

MIT licence; the engine's and fonts' licences are in `licences.txt`.
