**Towers** is a medieval battle game: buy an army, place it, give orders by runner, and watch the men fight with nerves of their own.

## New in 0.3.0

- **A battle screen you can read at a glance.** Your companies stand in a column on the left with six orders right under them. Pick one and a sentence tells you whom they fight, at what odds and who stands by them. Alerts name the company by the number on its card.
- **A view and a mouse that stay in your hand.** Turn, move and zoom while you draw a line; the ground stays under the pointer. Slow motion is a slider. F2 switches to right-click orders, if you prefer those.
- **Orders that do what they say.** Fall back gives nine metres and stops, together. Hold keeps the ground. Shoot-and-back-off is for men who shoot. Redirect one company and the others carry on.
- **Lines that stay lines,** at any angle you draw them. Nobody walks past an enemy within arm's reach, and an attack given as one order lands as one blow.
- **Every company has a captain.** When your order is done he acts by himself; what you tell him to hold, he holds.
- **Time to save the day.** A company about to be overrun says so as the blows begin.
- **Lost? Go back** to just before your last big order and try another, or see the moment the line came apart.
- **Five computer generals** who fight like themselves every time, and remember your last battle.
- **Placing is quicker:** a plan is one line until you want more.

Most of this has been tested by scripts and by helpers clicking through it, hardly by people. Tell us what feels wrong: F9 keeps the moment.

## Download

| | |
| --- | --- |
| **Android** | `towers-v0.3.0.apk`: open it on a 64-bit ARM phone or tablet. Installs over 0.2.0. **Not tried on a real phone yet**: please [report](https://github.com/flyboy-byte/towers/issues) what breaks, with the phone's name. |
| **Linux** | `towers-v0.3.0-linux-x86_64.tar.gz`: unpack, run `./towers`. Needs a graphics card with Vulkan. |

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
