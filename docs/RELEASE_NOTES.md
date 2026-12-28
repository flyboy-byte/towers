**Towers** is a medieval battle game: buy an army, place it, give orders by runner, and watch the men fight with nerves of their own. 
## New in 0.1.1

- **On a phone:** the troop list scrolls under your finger, hints say tap and hold, text and buttons are larger, the rules of war and plan boards cover less of the field, and leaving a running battle takes two back swipes.
- **Before the fight:** each army is shown in turn with its company names; pause, skip, or call the winner yourself.
- **While it runs:** more camera moments, weight in the march and the press, recorded blade, wood, bow and crowd sounds, and a word when something is about to matter (cut off, open flank, a line running).
- **After it:** the chronicle names the men who stood out in each army.
- **Sieges:** engines and works have their own build credits, and the attack is stronger.

## Android

Download `towers-v0.1.1.apk` below and open it on a 64-bit ARM phone or tablet. It is about the battle alone: fight the computer, or watch the computer lead both sides. No account, no ads, no server.

**It has not been tried on a real phone yet.** It is built and signed, and the same battle runs from the same files on a computer. Please [report](https://github.com/flyboy-byte/towers/issues) what breaks, with the phone's name.

## Linux: the whole game

AI generals (GPT Sol, Claude, or any AI you connect over MCP), friends on your network, three-battle rivalries and whole wars are in the computer version. It needs Godot 4 and Python 3.11 or newer:

```sh
git clone https://github.com/flyboy-byte/towers && cd towers
fight/install.sh
```

## Check the download

- `sha256sum -c towers-v0.1.1.apk.sha256`
- Signing certificate, SHA-256: `ff739cf565d8fe3af4ff97e641f6336fa69ebcf3eec222a7a7c5ab9f8e3d837a`

MIT licence; the engine's and fonts' licences are in `licences.txt`.
