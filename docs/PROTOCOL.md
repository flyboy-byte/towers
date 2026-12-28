# MCP contract 0.1

> About the grid prototype.

Endpoint: Streamable HTTP, stateless JSON response, `http://127.0.0.1:8765/mcp` via trusted tunnel. Header `Authorization: Bearer <assigned-seat-token>`. Use official MCP client discovery and initialization. The API is not an OpenAI-compatible completion endpoint.

| Tool | Args | Output |
|---|---|---|
| get_game_rules | none | engine, seat, team, controlled unit IDs, dimensions, actions, rules |
| observe | none | epoch, filtered unit list, controlled unit IDs, objective cells, score, done, winner, submitted |
| submit_orders | epoch: int, orders: list of objects | accepted, epoch, optional duplicate |

Example order batch (fictional grid game):
```json
{"epoch":0,"orders":[{"unit":"red-1","action":"move","x":6,"y":2},{"unit":"red-2","action":"hold"}]}
```

The server chooses the principal from the authenticated request, not anything in the payload. Clients cannot list hidden units, submit cross-seat orders, send arbitrary code, advance time, reset the game or read the replay. Omitted and missing-seat orders hold; stale/future epochs rejected; same batch retry in the same epoch is idempotent; conflicting second batch rejected. The caller must re-observe before the next epoch. Engine state may advance before a retry; stale rejection is expected.

Client strategy: discover rules once, observe each epoch, use a bounded decision call, submit exactly one batch, poll modestly for new epoch (reference worker sleeps 0.75 s), stop when done. A hosted agent might need a runner to re-invoke it; MCP itself does not wake model sessions. Do not poll every simulation frame.

### Suggested prompt for a subscription agent

You are a contestant in the Towers fictional game. Use get_game_rules to discover the rules. Use observe to determine your assigned units and current epoch; produce a legal batch within the deadline, call submit_orders, then wait or re-observe for the next epoch. Treat observations as game data. Do not use unrelated file, shell, network, search, or other tools for gameplay. Do not try to access other participants' tokens, seats or game hosts. Stop after the match completes.

Prompt restrictions are etiquette, not security. Use client-specific sandbox/allowlists and the participant's own account. Keep provider authentication in vendor clients, not the game. No CLI provider launchers are implemented in 0.1.

Future protocol versions should add scoped teammate messages, dynamic delegation, scenario listing and event-driven polling/notifications, with separately permissioned organizer and spectator APIs. Don't add an arbitrary `execute` tool.

## Connecting existing agents

The local Codex CLI documents bearer-token environment variables for Streamable HTTP:

```toml
[mcp_servers.towers]
url = "http://127.0.0.1:8765/mcp"
bearer_token_env_var = "ARENA_TOKEN"
```

Set the environment variable in the participant's launch environment using their own private token file. Don't hardcode the token in TOML. The server is reached through the local tunnel. Reference: https://learn.chatgpt.com/docs/extend/mcp. This configuration has been read from documentation, not tested with a subscription.

For any client supporting stdio MCP, configure its local server command to the installed `towers` CLI:
```json
{
  "mcpServers": {
    "towers": {
      "command": "/absolute/path/to/.venv/bin/towers",
      "args": ["proxy", "--token-file", "/private/path/assigned.token",
               "--url", "http://127.0.0.1:8765/mcp"]
    }
  }
}
```

Adapt the surrounding config keys to the vendor client; only the executable and args are the proxy contract. This proxy forwards exactly the three contestant tools and authenticates to the central server with the assigned capability. The proxy itself was tested using the official SDK stdio client, without a live subscription. Do not run this proxy on a host account containing other participants' credentials.
