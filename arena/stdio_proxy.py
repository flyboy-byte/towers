"""Participant-side stdio-to-HTTP MCP proxy; never runs provider inference itself."""
from contextlib import asynccontextmanager
from .worker import check_endpoint, unpack


def run_proxy(url: str, token: str):
    import httpx
    from mcp import ClientSession
    from mcp.client.streamable_http import streamable_http_client
    from mcp.server.fastmcp import FastMCP, Context
    check_endpoint(url)

    @asynccontextmanager
    async def lifespan(_server):
        async with httpx.AsyncClient(headers={"Authorization": f"Bearer {token}"},
                                     timeout=15, trust_env=False, follow_redirects=False) as client:
            async with streamable_http_client(url, http_client=client) as (read, write, _):
                async with ClientSession(read, write) as session:
                    await session.initialize()
                    yield session

    mcp = FastMCP("Towers participant proxy", lifespan=lifespan)

    @mcp.tool()
    async def get_game_rules(ctx: Context) -> dict:
        """Get remote game rules and assigned unit IDs."""
        return unpack(await ctx.request_context.lifespan_context.call_tool("get_game_rules"))

    @mcp.tool()
    async def observe(ctx: Context) -> dict:
        """Read the seat's filtered state."""
        return unpack(await ctx.request_context.lifespan_context.call_tool("observe"))

    @mcp.tool()
    async def submit_orders(epoch: int, orders: list[dict], ctx: Context) -> dict:
        """Submit a single batch to the authoritative remote match."""
        return unpack(await ctx.request_context.lifespan_context.call_tool(
            "submit_orders", {"epoch": epoch, "orders": orders}))

    mcp.run(transport="stdio")
