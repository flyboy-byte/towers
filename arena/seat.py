"""Browser seats. The war room authenticates and rate-limits before dispatch."""
from pathlib import Path

PAGE = Path(__file__).with_name("seat")
ASSETS = {
    "/seat/": ("index.html", "text/html; charset=utf-8"),
    "/seat/seat.css": ("seat.css", "text/css; charset=utf-8"),
    "/seat/seat.js": ("seat.js", "text/javascript; charset=utf-8"),
}


async def serve(path, send, reply):
    filename, kind = ASSETS[path]
    await reply(send, 200, (PAGE / filename).read_bytes(), kind)


async def respond(room, seat, method, path, receive, send, read_json, reply, fight):
    if method == "GET" and path == "/api/seat/observe":
        result = room.observe(seat)
    elif method == "GET" and path == "/api/seat/briefing":
        result = room.briefing(seat)
        if fight and result["role"] == "general" and room.phase == "lobby":
            result["your_plan"] = room.plans[result["side"]]
    elif method == "POST" and path == "/api/seat/plan":
        result = room.submit_plan(seat, await read_json(receive))
    elif method == "POST" and path == "/api/seat/order":
        result = room.order(seat, await read_json(receive))
    elif method == "POST" and path == "/api/seat/wait":
        args = await read_json(receive)
        result = await room.wait_for_news(seat, **args)
    elif fight and method == "POST" and path == "/api/seat/parley":
        args = await read_json(receive)
        result = room.parley(seat, **args)
    else:
        return await reply(send, 404, {"error": "not found"})
    await reply(send, 200, result)
