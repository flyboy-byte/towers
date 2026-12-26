# Security policy and threat model

Towers is a private experiment for trusted friends, **not a hardened public multiplayer service**.

## War room (`arena/warroom.py`, live playable)

- **Default bind is loopback (`127.0.0.1:8000`).** `--lan` binds `0.0.0.0` over **plain HTTP** (no TLS): use it only on a trusted private network.
- **Host-only control routes (`/api/host/*`):** require client IP `127.0.0.1`, loopback `Host` header (`127.0.0.1`/`localhost`), and `Content-Type: application/json` for `POST`.
- **Seat auth (`/api/seat/*` and `/mcp`):** 8 seats (`red`, `blue`, plus optional `left`/`centre`/`right` captains per side), each with a 128-bit URL-safe random bearer token (22 chars, short enough for phone links). Strict `Bearer ` prefix is required on both `/api/seat/*` and `/mcp`, compared with constant-time `compare_digest`. Friend links carry the token in the URL `#fragment` so it stays out of HTTP request lines.
- **Bounds and filtering:** `120 req/min` per-seat rate limit on both `/mcp` and `/api/seat/*`; request bodies capped (32 KiB MCP, 64 KiB JSON); non-finite JSON (`NaN`/`Infinity`), non-object roots, control characters, invalid `who`/`do`/`target`/`when`, and cross-wing captain orders are rejected. Wing captains see only their own wing, enemies within 130 m of it, and wing-relevant news; general orders override captains.
- **Fairness caveat:** The host's browser currently runs the simulation (variable frame step) and holds full game state. Tokens do not expire or revoke mid-process — restart the server to rotate them.

## Grid-v1 arena (`arena/mcp_server.py`, reference backend)

- Loopback-only HTTP MCP endpoint with 256-bit random per-seat bearer capabilities stored in `0600` token files and SHA-256 digests in the server registry. Use an authenticated SSH tunnel; never forward raw HTTP to the internet.
- Every request is authenticated before MCP sees it; identity comes from the verified header, never tool arguments. DNS-rebinding protection, loopback `Host` allow-list, no browser origins, per-seat rate limit.
- Replay JSONL excludes credentials and prompts, but intentionally includes omniscient game state (host-only until publication is approved).
- Worker SDK and Ollama HTTP clients are separate (proxies and redirects disabled; bearer never forwarded to model endpoints; Ollama worker accepts loopback HTTP or HTTPS only).

## Limits and trust assumptions

- The operator can read all game state, alter code, read tokens, or stop the clock. This is not a trustless tournament.
- MCP is a game authorization surface, **not an OS sandbox** for agent CLIs. Run externally owned agents on participants' own machines, or isolate host-run agents with separate unprivileged accounts/containers and no access to home directories, keys, or replays. Never treat an LLM prompt as a security boundary.
- The host cannot verify provider token usage or off-platform computation by external clients.

## Report vulnerabilities

Do not publish live tokens or full game state. Contact the repository owner privately with reproduction steps and a sanitized test. Use generated credentials only.

## Before public deployment

TLS, OAuth audience/resource validation, token expiry and revocation, host-authoritative fixed-step simulation with separated spectator view, bounded concurrent requests, process isolation, sanitized logs, dependency auditing, and replay verification. Keep any engine debug/eval interface inaccessible to contestants.

References: https://modelcontextprotocol.io/specification/2026-07-28/basic/authorization and https://modelcontextprotocol.io/specification/2026-07-28/server/tools.
