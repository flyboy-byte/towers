"""Real SDK over loopback, not a mocked MCP protocol."""
import asyncio
import importlib.util
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time
import unittest

AVAILABLE = all(importlib.util.find_spec(x) is not None for x in ("mcp","httpx","uvicorn"))


@unittest.skipUnless(AVAILABLE, "install network extra")
class MCPIntegration(unittest.TestCase):
    def test_authenticated_two_clients(self):
        import httpx
        from mcp import ClientSession
        from mcp.client.streamable_http import streamable_http_client
        from arena.worker import unpack
        with tempfile.TemporaryDirectory() as d:
            run = Path(d) / "match"
            subprocess.run([sys.executable, "-m", "arena", "init", str(run)], check=True,
                           capture_output=True)
            with socket.socket() as sock:
                sock.bind(("127.0.0.1", 0))
                port = sock.getsockname()[1]
            url = f"http://127.0.0.1:{port}/mcp"
            process = subprocess.Popen([sys.executable, "-m", "arena", "serve", str(run),
                                        "--port", str(port), "--epoch-seconds", "30"],
                                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            try:
                for _ in range(100):
                    try:
                        r = httpx.get(url, timeout=.3, trust_env=False)
                        if r.status_code == 401:
                            break
                    except httpx.HTTPError:
                        pass
                    if process.poll() is not None:
                        self.fail("server exited: " + process.stdout.read())
                    time.sleep(.05)
                else:
                    self.fail("server did not listen")
                self.assertEqual(httpx.get(url, headers={"Authorization":"Bearer invalid"},
                                            trust_env=False).status_code, 401)
                red = (run/"red.token").read_text().strip()
                blue = (run/"blue.token").read_text().strip()
                self.assertEqual(httpx.post(url, headers={"Authorization":"Bearer "+red,
                    "Origin":"https://evil.invalid","Accept":"application/json, text/event-stream"},
                    json={}, trust_env=False).status_code, 403)
                async def exchange():
                    from mcp import StdioServerParameters
                    from mcp.client.stdio import stdio_client
                    params = StdioServerParameters(command=sys.executable, args=["-m","arena","proxy",
                        "--url",url,"--token-file",str(run/"red.token")])
                    async with stdio_client(params) as (sr,sw):
                        async with ClientSession(sr,sw) as stdio:
                            await stdio.initialize()
                            self.assertEqual(unpack(await stdio.call_tool("get_game_rules"))["seat"],"red")
                            self.assertEqual(unpack(await stdio.call_tool("observe"))["team"],"red")
                            invalid = await stdio.call_tool("submit_orders",{"epoch":0,
                                "orders":[{"unit":"blue-1","action":"hold"}]})
                            self.assertTrue(invalid.isError)
                    async with httpx.AsyncClient(headers={"Authorization":"Bearer "+red},trust_env=False) as rhttp:
                        async with httpx.AsyncClient(headers={"Authorization":"Bearer "+blue},trust_env=False) as bhttp:
                            async with streamable_http_client(url,http_client=rhttp) as (rr,rw,_):
                                async with streamable_http_client(url,http_client=bhttp) as (br,bw,_):
                                    async with ClientSession(rr,rw) as r, ClientSession(br,bw) as b:
                                        await asyncio.gather(r.initialize(),b.initialize())
                                        names = {t.name for t in (await r.list_tools()).tools}
                                        self.assertEqual(names, {"observe","submit_orders","get_game_rules"})
                                        red_obs, blue_obs = await asyncio.gather(
                                            r.call_tool("observe"), b.call_tool("observe"))
                                        ro, bo = unpack(red_obs), unpack(blue_obs)
                                        self.assertEqual((ro["team"],bo["team"]),("red","blue"))
                                        self.assertTrue(all(u["team"]=="red" for u in ro["units"]))
                                        self.assertTrue(all(u["team"]=="blue" for u in bo["units"]))
                                        illegal = await r.call_tool("submit_orders",{"epoch":0,
                                            "orders":[{"unit":"blue-1","action":"hold"}]})
                                        self.assertTrue(illegal.isError)
                                        ra, ba = await asyncio.gather(
                                            r.call_tool("submit_orders",{"epoch":0,"orders":[]}),
                                            b.call_tool("submit_orders",{"epoch":0,"orders":[]}))
                                        self.assertTrue(unpack(ra)["accepted"])
                                        self.assertTrue(unpack(ba)["accepted"])
                                        for _ in range(20):
                                            if unpack(await r.call_tool("observe"))["epoch"] == 1:
                                                break
                                            await asyncio.sleep(.1)
                                        else:
                                            self.fail("clock did not advance")
                asyncio.run(exchange())
                replay = (run/"replay.jsonl").read_text()
                self.assertNotIn(red, replay)
                self.assertNotIn(blue, replay)
                self.assertEqual(json.loads(replay.splitlines()[-1])["state"]["epoch"], 1)
            finally:
                process.terminate()
                try:
                    process.communicate(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.communicate()
