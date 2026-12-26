# Security policy and threat model

Towers 0.1 is a private experiment for trusted friends, **not a hardened public multiplayer service**.

## Implemented boundary

- Central host alone advances the game and holds the complete state/replay.
- The HTTP service binds to loopback, uses the official SDK and stateless JSON responses. Use an authenticated private SSH tunnel; never forward the raw HTTP port to the internet.
- 256-bit random per-seat bearer capabilities, generated locally, stored in 0600 token files; the registry contains SHA-256 digests. Compare with constant-time digest comparison. The token is transferable: possession is authority.
- Every HTTP request is authenticated before MCP sees it. The principal is taken from the verified header and bound to the request, never from model-supplied team or seat input. No anonymous discovery or tools.
- Explicit team-filtered observations, immutable non-overlapping unit grants, atomic validated orders, bounded batch and request size, one commit per epoch with idempotent identical retries.
- SDK DNS-rebinding protections, loopback Host allow-list, no browser origins, authenticated per-seat rate limit. No raw shell, file, network, eval, arbitrary engine command or admin tools.
- Replay log excludes credentials and prompts. It intentionally includes omniscient game state; host-only until publication is approved.
- Worker SDK and Ollama HTTP clients are different, with environment proxies disabled and redirect following disabled. Game bearer is never forwarded to the model endpoint. Local inference worker only accepts loopback HTTP or HTTPS.

## Limits and trust assumptions

The operator can read all game state, alter the program, read token files or stop the clock. This is not a trustless tournament. A participant who is also a host administrator can cheat. Play on a separate restricted host account and disclose operator access.

Tokens don't expire automatically or revoke in a running process; stop the match and issue a new match/tokens if compromised. Registry is loaded at start. Isolate each match in its own process. No public OAuth, TLS termination, password login, internet abuse mitigation, global concurrency cap, hardened token store or production-grade sandbox yet. Rate limiting is in-memory, single-process and applies to valid authenticated seats; it is not a DDoS control.

MCP is a game authorization surface, not an OS sandbox for agent CLIs. An agent running with a shell, repo access, cloud connectors or home-directory permissions may act outside the game. Run externally owned agents on participants' own machines. If running agents on the host, use separate unprivileged users/containers; provide only their own seat token; don't mount the organizer's home directory, replay, API keys, SSH agent or GitHub credentials. Never treat an LLM instruction as a security boundary.

The host cannot reliably count provider tokens or stop external clients from using off-platform computation. Model/cost identity supplied by workers is untrusted. Comparisons between adversarial participants require additional attestation or comparable controlled inference harnesses.

## Report vulnerabilities

Do not publish live tokens or full game state. Contact the repository owner privately with reproduction steps and a sanitized test. Do not exercise attacks on other players' machines. Add tests using local generated credentials.

## Before public deployment

External security review; OAuth audience/resource validation; TLS; per-match token expiry and revocation; authenticated spectator separation; bounded concurrent requests; process isolation; sanitized logs; dependency auditing; replay verification and server restart policy. Keep the engine's underlying RL/debug endpoint inaccessible to contestants.

References: https://modelcontextprotocol.io/specification/2026-07-28/basic/authorization and https://modelcontextprotocol.io/specification/2026-07-28/server/tools.
