"""Official MCP SDK transport; runner is intentionally single-process, loopback."""
import asyncio
import json
import time
from pathlib import Path
from .core import Arena, make_seats
from .engine import GridEngine
from .security import AuthGate, principal


def build_app(arena, hashes):
    from mcp.server.fastmcp import FastMCP
    from mcp.server.transport_security import TransportSecuritySettings
    if set(hashes) != set(arena.seats) or len(set(hashes.values())) != len(hashes):
        raise ValueError("auth registry does not match unique seats")
    mcp = FastMCP("Towers", host="127.0.0.1", stateless_http=True,
                  json_response=True, max_request_body_size=32768,
                  transport_security=TransportSecuritySettings(
                      enable_dns_rebinding_protection=True,
                      allowed_hosts=["127.0.0.1:*", "localhost:*"], allowed_origins=[]))

    def identity():
        seat = principal.get()
        if seat not in arena.seats:
            raise ValueError("No authenticated seat")
        return seat

    @mcp.tool()
    async def get_game_rules() -> dict:
        """Read rules and your immutable unit grant."""
        return arena.rules(identity())

    @mcp.tool()
    async def observe() -> dict:
        """See your team's filtered game state and current epoch."""
        return arena.observe(identity())

    @mcp.tool()
    async def submit_orders(epoch: int, orders: list[dict]) -> dict:
        """Commit one batch for this epoch. Each order names a controlled unit."""
        return arena.submit(identity(), epoch, orders)

    return AuthGate(mcp.streamable_http_app(), hashes)


async def serve(run: Path, seconds: float, port: int, lobby_seconds: float = 120):
    import uvicorn
    config = json.loads((run / "match.json").read_text())
    engine = GridEngine(config["seed"])
    arena = Arena(engine, make_seats(engine, config["split"], split_team=config.get("split_team")), run / "replay.jsonl")
    hashes = json.loads((run / "auth.json").read_text())
    app = build_app(arena, hashes)
    server = uvicorn.Server(uvicorn.Config(app, host="127.0.0.1", port=port,
                                          access_log=False, log_level="warning"))

    async def clock():
        # Epoch zero begins only when server is listening.
        while not server.started and not server.should_exit:
            await asyncio.sleep(.05)
        lobby_deadline = time.monotonic() + lobby_seconds
        while not server.should_exit and len(arena.seen) < len(arena.seats) and time.monotonic() < lobby_deadline:
            await asyncio.sleep(.1)
        arena.started_at = time.monotonic()
        while not server.should_exit:
            if not arena.engine.done:
                arena.advance(force=time.monotonic() - arena.started_at >= seconds)
            await asyncio.sleep(.1)

    task = asyncio.create_task(clock())
    try:
        await server.serve()
    finally:
        task.cancel()
        await asyncio.gather(task, return_exceptions=True)
