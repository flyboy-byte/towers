# Upstream reuse and licensing inventory

Status: **no code vendored**; the pictures of `fight/` are changed copies of CC0 photo scans, listed file by file in [fight/art/SOURCES.md](../fight/art/SOURCES.md). All code and primitive viewer geometry in this scaffold were authored for this project; no code/assets from the engines below were copied. Dependencies are separately installed. Review each upstream license and per-file notices before importing.

| Project | Why | License / notes | Status |
|---|---|---|---|
| [MCP Python SDK](https://github.com/modelcontextprotocol/python-sdk) | Protocol tools and Streamable HTTP | MIT; pin 1.29.0 for initial tests | Used, installed dependency |
| [HTTPX](https://github.com/encode/httpx), [Uvicorn](https://github.com/Kludex/uvicorn) | HTTP clients and server | BSD licenses; check notices | Used, installed dependencies |
| [Godot](https://godotengine.org/license/) | Optional replay viewer | MIT engine; separately installed | Used, headless smoke tested |
| [Poly Haven](https://polyhaven.com/license), [ambientCG](https://docs.ambientcg.com/license/), [MakeHuman](https://static.makehumancommunity.org/about/license.html), [Mossy Rock Environment Pack](https://opengameart.org/content/mossy-rock-environment-pack) | Scanned ground, bark, leaves, stone, skin and sky for `fight/` | CC0; origins, versions and changes in [SOURCES.md](../fight/art/SOURCES.md) | Used, changed copies in `fight/art/` |
| [0 A.D.](https://play0ad.com/new-release-0-a-d-release-28-boiorix/) / [Pyrogenesis](https://gitea.wildfiregames.com/0ad/0ad) | 3D ancient warfare simulation | GPLv2 (or later per code notices), CC BY-SA 3.0 art; confirm exact files | Candidate, not run |
| [OpenEnv 0ad bridge](https://github.com/0xrushi/openenv-0ad-bridge) | RL HTTP stepping + agent examples | GPL-3.0; check exact compatibility; omniscient snapshots | Candidate, not run |
| [Recoil](https://recoilengine.org/docs/guides/getting-started/headless-and-dedicated/) | Large RTS/headless simulation | Review engine, mod and art licenses separately | Alternative candidate |
| [Godot RTS Advanced Lite](https://godotengine.org/asset-library/asset/5562) | Existing Godot formations and simulation template | MIT free starter only; pro assets may differ | Candidate if necessary |
| [Quaternius](https://quaternius.com/) | Fantasy props and animated characters | CC0 for packs explicitly labeled CC0; retain sources | Candidate |
| [Godot Blood Effect](https://godotengine.org/asset-library/asset/5506) | Optional cosmetic 3D effects | MIT listing; compatibility Godot-specific | Candidate |
| [Jolt](https://github.com/jrouwe/JoltPhysics) | Existing physics if needed | MIT; Godot integrates it | Candidate |

If Pyrogenesis is selected, verify mod compatibility and filtered player observations before exposing the bridge. See [stack review](archive/STACK.md) first.

Prefer process-separated engine adapters. Separate processes do not automatically resolve license obligations; assess combined distribution before shipping. Original scaffold uses an MIT license as a provisional maintainer decision; third-party files retain their own terms. If the owner prefers copyleft, decide before accepting outside code. Keep upstream revisions, origin URLs, licenses, modifications and attribution in a manifest whenever adding files. Avoid copied proprietary game assets, book text, character designs, music or branding.
