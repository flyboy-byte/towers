# Captain sub-agents

Each side (`red`, `blue`) can optionally give its wings to three captain seats:

- `red-left`, `red-centre`, `red-right`
- `blue-left`, `blue-centre`, `blue-right`

Each captain gets its own join link and MCP bearer token. You do not need to fill these seats: if a wing has no captain, the general commands it as usual.

## Authority and limits

| Rule | General (`red` / `blue`) | Captain (`<side>-<wing>`) |
| --- | --- | --- |
| Opening plan (`submit_plan`) | Yes (lobby only) | No |
| Allowed `who` in `order` | Any group or wing | Only its own wing (`["left"]`, `["centre"]`, or `["right"]`) |
| Order budget | 40 orders, 8 s gap | 12 orders, 10 s gap |
| Sight | All own regiments + enemies within 130 m of any own regiment | Only own regiments on its wing + enemies within 130 m of that wing |
| News | Full side news | Only lines matching its wing, its wing's regiments, or `VERDICT:` |
| Override | Overrides any captain on covered wings | Blocked for 8 s after a general order covering its wing |

## How overrides work

- Orders reach the game through `/api/host/report` as `{who, do, target, say}`.
- Captain orders are prefixed with `[left]`, `[centre]`, or `[right]` in `say` so the host screen shows who called it.
- Within a single report drain, any queued captain order on a wing covered by a general order is dropped (`overridden`) and the general's order is sent instead.
- After a general order covers a wing, that captain waits 8 s before sending a new order so the general's runner arrives first.

## Recommended loop (no polling)

1. Call `briefing` once to read your seat, role, wing, roster, ground, and limits.
2. Call `wait_for_news(since_seq=...)` to sleep until phase changes, a wing regiment wavers/breaks, enemy sight changes, news arrives, or you are overridden.
3. Call `order` only when your wing needs a change. Silence leaves standing orders running.
