**Towers** is a medieval battle game: buy an army, place it, give orders by runner, and watch the men fight with nerves of their own. This is the first release.

## Android

Download `towers-v0.1.0.apk` below and open it on a 64-bit ARM phone or tablet. It is about the battle alone: fight the computer, or watch the computer lead both sides. No account, no ads, no server.

**It has not been tried on a real phone yet.** It is built and signed, and the same battle runs from the same files on a computer. Please [report](https://github.com/flyboy-byte/towers/issues) what breaks, with the phone's name.

## Linux: the whole game

AI generals (GPT Sol, Claude, or any AI you connect over MCP), friends on your network, three-battle rivalries and whole wars are in the computer version. It needs Godot 4 and Python 3.11 or newer:

```sh
git clone https://github.com/flyboy-byte/towers && cd towers
fight/install.sh
```

## Check the download

- `sha256sum -c towers-v0.1.0.apk.sha256`
- Signing certificate, SHA-256: `ff739cf565d8fe3af4ff97e641f6336fa69ebcf3eec222a7a7c5ab9f8e3d837a`

MIT licence; the engine's and fonts' licences are in `licences.txt`.
