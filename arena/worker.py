"""External worker owns model inference. Arena sees only submitted game actions."""
import asyncio
import json
import os
from pathlib import Path
from urllib.parse import urlparse


def baseline(obs):
    """Deterministic baseline: each controlled squad moves to an assigned objective."""
    orders = []
    for u in obs["units"]:
        if u["id"] not in obs["controlled_units"]:
            continue
        idx = int(u["id"].split("-")[-1]) - 1
        x, y = obs["objectives"][idx % len(obs["objectives"])]
        orders.append({"unit": u["id"], "action": "move", "x": x, "y": y})
    return orders


def check_endpoint(url):
    p = urlparse(url)
    if p.username or p.password or p.fragment or p.query:
        raise ValueError("endpoint must not contain credentials/query/fragment")
    if p.scheme != "https" and not (p.scheme == "http" and p.hostname in ("localhost", "127.0.0.1", "::1")):
        raise ValueError("use a loopback SSH tunnel or verified HTTPS endpoint")
    if not p.hostname:
        raise ValueError("missing endpoint host")


async def ollama_orders(client, model, endpoint, rules, obs):
    # No game bearer, provider secret, tools or shell passed to a local model.
    response = await client.post(endpoint.rstrip("/") + "/api/chat", json={
        "model": model, "stream": False, "format": "json", "options": {"temperature": 0},
        "messages": [
            {"role": "system", "content": "Play the fictional grid game using the given rules. "
                  "Return only a JSON object with key orders, a list of move/hold objects. "
                  "A move has unit, action=move, x, y. A hold has unit, action=hold. "
                  "Only order controlled living units. No other keys."},
            {"role": "user", "content": json.dumps({"rules": rules, "observation": obs}, separators=(",", ":"))}
        ]})
    response.raise_for_status()
    data = json.loads(response.json()["message"]["content"])
    if not isinstance(data, dict) or set(data) != {"orders"} or not isinstance(data["orders"], list):
        raise ValueError("invalid model output")
    return data["orders"]


def unpack(result):
    if result.isError:
        raise ValueError("MCP tool rejected request: " + " ".join(
            getattr(c, "text", "") for c in result.content)[:300])
    structured = result.structuredContent
    if structured is not None:
        return structured.get("result", structured)
    return json.loads(result.content[0].text)


async def run_worker(url, token, driver, model, ollama_url, timeout, max_calls):
    import httpx
    from mcp import ClientSession
    from mcp.client.streamable_http import streamable_http_client
    check_endpoint(url)
    if driver == "ollama":
        check_endpoint(ollama_url)
        if not model:
            raise ValueError("--model is required")
    # Distinct clients prevent sending arena auth to Ollama. Disable environment proxy use.
    async with httpx.AsyncClient(headers={"Authorization": f"Bearer {token}"},
                                 timeout=15, trust_env=False, follow_redirects=False) as game_http:
        async with httpx.AsyncClient(timeout=timeout, trust_env=False,
                                     follow_redirects=False) as model_http:
            async with streamable_http_client(url, http_client=game_http) as (read, write, _):
                async with ClientSession(read, write) as session:
                    await session.initialize()
                    rules = unpack(await session.call_tool("get_game_rules"))
                    print(f"Connected as {rules['seat']} ({driver})", flush=True)
                    seen = None
                    calls = 0
                    while True:
                        obs = unpack(await session.call_tool("observe"))
                        if obs["done"]:
                            print(f"Winner: {obs['winner']} | scores: {obs['scores']}", flush=True)
                            return
                        if obs["epoch"] == seen or obs["submitted"]:
                            await asyncio.sleep(.75)
                            continue
                        seen = obs["epoch"]
                        orders = baseline(obs)
                        if driver == "ollama":
                            orders = []
                            if calls < max_calls:
                                calls += 1
                                try:
                                    async with asyncio.timeout(timeout):
                                        orders = await ollama_orders(model_http, model, ollama_url, rules, obs)
                                except (ValueError, KeyError, TimeoutError, httpx.HTTPError) as e:
                                    print(f"Model failed ({type(e).__name__}); hold", flush=True)
                        result = await session.call_tool("submit_orders", {"epoch": seen, "orders": orders})
                        if result.isError:
                            # Do not retry with another inference. Deadline/stale/invalid batch holds.
                            print(f"Epoch {seen}: rejected; no further inference", flush=True)
                        else:
                            print(f"Epoch {seen}: committed; model calls {calls}", flush=True)
                        await asyncio.sleep(.75)


def load_token(path=None):
    token = Path(path).read_text().strip() if path else os.getenv("ARENA_TOKEN", "")
    if not token:
        raise ValueError("provide --token-file or ARENA_TOKEN")
    return token
