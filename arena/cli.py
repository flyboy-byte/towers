import argparse
import asyncio
import json
from pathlib import Path
from .engine import GridEngine
from .core import Arena, make_seats
from .security import issue, private_write
from .worker import baseline


def main():
    p = argparse.ArgumentParser(prog="towers")
    sub = p.add_subparsers(dest="command", required=True)
    init = sub.add_parser("init", help="create private single-use match and seat tokens")
    init.add_argument("run", type=Path)
    init.add_argument("--seed", type=int, default=1)
    grouping = init.add_mutually_exclusive_group()
    grouping.add_argument("--split-team", choices=["red", "blue"], help="three squad seats against one commander")
    grouping.add_argument("--split", action="store_true", help="six independently authorized squad seats")
    serve = sub.add_parser("serve", help="serve on loopback; connect via SSH tunnel")
    serve.add_argument("run", type=Path)
    serve.add_argument("--epoch-seconds", type=float, default=30)
    serve.add_argument("--port", type=int, default=8765)
    serve.add_argument("--lobby-seconds", type=float, default=120)
    demo = sub.add_parser("demo", help="offline scripted match; no MCP or model dependency")
    demo.add_argument("--seed", type=int, default=1)
    demo.add_argument("--replay", type=Path, default=Path(".run/demo.jsonl"))
    bench = sub.add_parser("benchmark", help="offline paired-seed baseline benchmark")
    bench.add_argument("--seeds", type=int, default=30)
    verify = sub.add_parser("verify-replay", help="recompute recorded grid-v1 states")
    verify.add_argument("path", type=Path)
    proxy = sub.add_parser("proxy", help="stdio MCP bridge to a remote authenticated seat")
    proxy.add_argument("--url", default="http://127.0.0.1:8765/mcp")
    proxy.add_argument("--token-file")
    worker = sub.add_parser("worker", help="join via MCP from any machine")
    worker.add_argument("--url", default="http://127.0.0.1:8765/mcp")
    worker.add_argument("--token-file")
    worker.add_argument("--driver", choices=["baseline", "ollama"], default="baseline")
    worker.add_argument("--model")
    worker.add_argument("--ollama-url", default="http://127.0.0.1:11434")
    worker.add_argument("--timeout", type=float, default=20)
    worker.add_argument("--max-calls", type=int, default=24)
    a = p.parse_args()
    if a.command == "init":
        seats = make_seats(GridEngine(a.seed), a.split, split_team=a.split_team)
        issue(a.run, seats)
        private_write(a.run / "match.json", json.dumps({"seed": a.seed, "split": a.split, "split_team": a.split_team}) + "\n")
        print(f"Created {a.run}; seats: {', '.join(s.name for s in seats)}. Share only assigned token.")
    elif a.command == "serve":
        if not 1 <= a.epoch_seconds <= 3600 or not 1024 <= a.port <= 65535 or not 0 <= a.lobby_seconds <= 3600:
            p.error("invalid deadline or port")
        from .mcp_server import serve as start
        asyncio.run(start(a.run, a.epoch_seconds, a.port, a.lobby_seconds))
    elif a.command == "demo":
        engine = GridEngine(a.seed)
        arena = Arena(engine, make_seats(engine), a.replay)
        while not engine.done:
            for seat in arena.seats:
                arena.submit(seat, engine.epoch, baseline(arena.observe(seat)))
            arena.advance()
        print(json.dumps({"winner": engine.winner, "scores": engine.scores,
                          "epochs": engine.epoch, "replay": str(a.replay)}))
    elif a.command == "benchmark":
        from .benchmark import benchmark
        print(json.dumps(benchmark(a.seeds), indent=2))
    elif a.command == "verify-replay":
        from .benchmark import verify_replay
        print(json.dumps(verify_replay(a.path), indent=2))
    elif a.command == "proxy":
        from .stdio_proxy import run_proxy
        from .worker import load_token
        run_proxy(a.url, load_token(a.token_file))
    elif a.command == "worker":
        if a.timeout <= 0 or a.max_calls < 0:
            p.error("invalid model allowance")
        from .worker import run_worker, load_token
        asyncio.run(run_worker(a.url, load_token(a.token_file), a.driver, a.model,
                               a.ollama_url, a.timeout, a.max_calls))


if __name__ == "__main__":
    main()
