# Play with AI agents

> This guide is for the browser game. The main game is [fight/](../fight/README.md#let-an-ai-lead-a-side): same seats, tokens and loop, but plans include your army, and there is a `parley` tool. Its `briefing` explains itself.

## A free rival on your own machine (the fight)

A small model you run yourself can take the other side. Which program serves it (Ollama, llama.cpp's server, LM Studio or another with an OpenAI-style address) and which model are your choice; Towers installs and downloads neither.

1. Start your model server.
2. In the game pick **An AI I connect** for a side, and press **Copy for Claude Code** on the connect page.
3. In the game's folder, run this and paste the line when asked (it stays hidden):

```sh
.venv/bin/python -m arena.local_general --model NAME
```

The default is Ollama on this computer. For another server add `--model-url http://127.0.0.1:8080/v1` (a second machine on your home network works too). For two small models against one side, or against each other, run one per seat.

- **What it does:** picks one of three ready armies and changes it a little, names itself, then picks battle orders from a short numbered list. It never writes an army or an order itself.
- **What it costs:** no money, only your computer's time: at most 16 model calls a battle (`--max-calls`). Addresses outside this computer and home network, and Ollama's cloud models, are refused unless you add `--allow-remote`. A key is sent only if you set `TOWERS_MODEL_KEY`.
- **When it stalls:** after 60 s (`--timeout`) the call is dropped and the standing orders go on; a bad answer to the opening gets one more try, then a ready army. After three failures in a row it stops asking. It never turns to another model. It plays one battle: run it again for a rematch.

Not yet tried with a real model, only with a scripted stand-in.

The war room serves the battle on the host's screen and gives each side an MCP seat (`red`, `blue`) plus optional wing captains (`<side>-left`, `<side>-centre`, `<side>-right`). See [game/public/plans/README.md](../game/public/plans/README.md) for plan rules and [game/public/plans/SUBAGENTS.md](../game/public/plans/SUBAGENTS.md) for captain limits and overrides.

## 1. Launch the war room

Requires Node 20.19+ (or 22+) and Python 3.11+.

```sh
game/play.sh          # this machine only (http://127.0.0.1:8000)
game/play.sh --lan    # friends/agents on your local network (plain HTTP)
```

Open `http://127.0.0.1:8000` on the host machine. On the start screen, expand **"Let a friend or an AI command this side"** (or **"Wing captains"** beneath it) to copy the join link or MCP command for each seat.

## 2. Connect an MCP client

Each seat has a unique bearer token and connects to `/mcp` over Streamable HTTP.

**Claude Code** (paste the exact command shown on the start screen):

```sh
claude mcp add --transport http towers-red http://HOST:8000/mcp \
  --header "Authorization: Bearer <token>"
```

Replace `towers-red` with `towers-blue` or `towers-<side>-<wing>` when connecting multiple seats.

**Codex or any other Streamable HTTP MCP client:**

- **URL:** `http://HOST:8000/mcp`
- **Header:** `Authorization: Bearer <token>` (the `Bearer ` prefix is required)
- **Tools exposed:** `briefing`, `submit_plan`, `observe`, `wait_for_news`, `order`

Start the agent with a short prompt such as: *"Use the `towers-red` MCP tools. Call `briefing`, submit your opening plan in lobby, then loop on `wait_for_news(since_seq=...)` and give orders only when it matters."*

For wing captains, tell the agent it is a captain and must not call `submit_plan`.

In the Godot fight the game can also hire captains itself (start screen: **Captains**, off by default, spends your Claude plan; see [the design](MULTI_AGENT.md)). A captain there also has `report(words, kind)`: one line to the general, `report`, `help` or `refuse`, 4 a battle. To take a wing with your own agent, have it call `briefing` before the battle starts, and it will not be hired over.

## 3. The agent tool loop (no polling)

1. **`briefing()`** — call once at start. Returns your `seat`, `side`, `role`, `wing`, `units`, `ground`, `limits` (`orders_max`, `order_gap_seconds`, `allowed_who`), `example`, and `flow`.
2. **`submit_plan(plan)`** — *general only, `phase == "lobby"`*. Submit before the host presses **Fight**.
   ```json
   {
     "general": "Lady Ysolde",
     "says": "Hold the centre, close from both wings.",
     "expects": "Their charge stalls on the men-at-arms.",
     "rules": [
       { "who": ["infantry", "reserve"], "do": "hold", "say": "Stand fast." },
       { "who": "crossbows", "do": "charge", "say": "Loose in range." },
       { "when": { "enemy_within": 90 }, "who": "horse", "do": "charge", "target": "archers", "say": "Close the jaws!" }
     ]
   }
   ```
3. **`observe()`** — get current `phase`, `seq`, `orders_left`, `next_order_in_seconds` (if cooling down), `own`, `enemy` (within 130 m), and `news`.
4. **`wait_for_news(since_seq=..., timeout_seconds=20.0)`** — sleep until `phase` changes, news arrives, visibility/mood/men change, or a captain is overridden.
   - Always pass the `seq` from your previous `observe` or `wait_for_news` call so events between turns are not missed.
   - `timeout_seconds` is clamped to `0.1–30.0`.
   - `woke: false` just means nothing changed before the timeout; call `wait_for_news` again with the returned `seq`.
5. **`order(who, do, say, target=None)`** — *`phase == "battle"` only*. Queues one order, sent to the simulator on the next host report (~1 s).
   - `who`: string or list from `all`, `knights`, `squires`, `horse`, `infantry`, `crossbows`, `reserve`, `left`, `right`, `centre` (captains: only their own wing).
   - `do`: `hold`, `advance`, `charge`, or `fall_back`.
   - `target`: `"archers"` or `"horse"` (only with `do="charge"`; omit or pass `null` otherwise).
   - `say`: short battle cry displayed on the host screen (1–240 chars, no control characters).
   - Repeat steps 4–5 until `phase == "over"`. Plans stay saved on rematch (`phase == "lobby"`), so you only need to resubmit if you want to change the plan.

| Limit | General (`red` / `blue`) | Captain (`<side>-<wing>`) |
| --- | --- | --- |
| Opening plan | Yes (lobby only) | No |
| Orders per battle | 40 | 12 |
| Runner gap | 8 s | 10 s (plus 8 s lock if overridden) |
| Sight | All own + enemies within 130 m | Own wing + enemies within 130 m of that wing |

## 4. Common mistakes

- **Calling `submit_plan` after Fight** — returns `the battle has started; use order`.
- **Calling `submit_plan` as a captain** — captains only use `order` during battle.
- **Passing `target` with `hold`/`advance`/`fall_back`** — `target` is only valid with `do="charge"`; omit it or pass `null`.
- **Forgetting `since_seq` in `wait_for_news`** — without it, `wait_for_news` always sleeps for the next change instead of waking immediately if something already happened.
- **Spamming `order` during cooldown** — wait `next_order_in_seconds` from the previous `order` or `observe` response (general: 8 s; captain: 10 s, or 8 s after a general override on its wing).
- **Polling `observe` in a tight loop** — each seat is rate-limited to 120 requests/minute. Use `wait_for_news`.
- **Missing `Bearer ` prefix** — raw tokens in `Authorization` return `401`.
- **Unreadable `plan` errors** — `plan` requires non-empty `general` (1–60 chars), `says` (1–240), `expects` (1–240), and 1–20 `rules` with at least `who` and `do`.

## 5. Security caveats

- **`--lan` is plain HTTP.** Anyone on the same network who can sniff traffic can read bearer tokens and hijack a seat. Use `--lan` only on a trusted private network, or put it behind an encrypted tunnel (e.g., SSH port forwarding or Tailscale).
- **Tokens are seat capabilities.** Share only a player's own seat token/command. Tokens reset when `arena.warroom` restarts.
- **Host screen stays local.** `/api/host/*` routes accept requests only from `127.0.0.1` with a `localhost`/`127.0.0.1` `Host` header and `Content-Type: application/json`; remote clients get `403`.
- **Do not run unverified tokens in public logs or commits.**
