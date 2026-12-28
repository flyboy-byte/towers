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
    is_champ = "-champ-" in seat
    realm = hasattr(room, "realm")
    if method == "GET" and path == "/api/seat/observe":
        result = room.observe(seat)
    elif method == "GET" and path == "/api/seat/briefing":
        result = room.briefing(seat)
        if fight and not is_champ and result["role"] == "general" and room.phase == "lobby":
            result["your_plan"] = room.plans[result["side"]]
    elif method == "POST" and path == "/api/seat/plan":
        if is_champ:
            raise ValueError("champions may not submit a plan")
        result = room.submit_plan(seat, await read_json(receive))
    elif method == "POST" and path == "/api/seat/order":
        if is_champ:
            raise ValueError("champions may only use champion actions")
        raw = await read_json(receive)
        result = room.order(seat, raw, hand=True) if realm else room.order(seat, raw)
    elif fight and method == "POST" and path == "/api/seat/champion":
        result = room.champion_act(seat, await read_json(receive))
    elif fight and method == "POST" and path == "/api/seat/summary":
        args = await read_json(receive)
        result = room.submit_summary(seat, args.get("summary"))
    elif method == "POST" and path == "/api/seat/wait":
        args = await read_json(receive)
        result = await room.wait_for_news(seat, **args)
    elif (fight or realm) and method == "POST" and path == "/api/seat/parley":
        if is_champ:
            raise ValueError("champions may not parley")
        args = await read_json(receive)
        if realm:
            result = room.parley(seat, args.get("kind"), args.get("message"), args.get("terms"), hand=True)
        else:
            result = room.parley(seat, **args)
    else:
        return await reply(send, 404, {"error": "not found"})
    await reply(send, 200, result)
