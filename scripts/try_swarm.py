"""Run a private four-process contestant smoke test from the repo root."""
import json
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time
from contextlib import ExitStack


def main():
    cmd = [sys.executable, "-m", "arena"]
    with tempfile.TemporaryDirectory() as tmp, ExitStack() as stack:
        run = Path(tmp) / "match"
        subprocess.run(cmd + ["init", str(run), "--split-team", "blue"], check=True)
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]

        def launch(*args):
            proc = stack.enter_context(subprocess.Popen(cmd + list(args)))
            stack.callback(proc.kill)
            return proc

        host = launch("serve", str(run), "--port", str(port), "--epoch-seconds", "20")
        for _ in range(150):
            if host.poll() is not None:
                raise RuntimeError("server exited")
            try:
                with socket.create_connection(("127.0.0.1", port), timeout=.2):
                    break
            except OSError:
                time.sleep(.1)
        else:
            raise TimeoutError("server startup")
        workers = [launch("worker", "--url", f"http://127.0.0.1:{port}/mcp",
                          "--token-file", str(path)) for path in sorted(run.glob("*.token"))]
        for worker in workers:
            if worker.wait(timeout=60):
                raise RuntimeError("worker failed")
        frames = [json.loads(line) for line in (run / "replay.jsonl").read_text().splitlines()]
        if len(workers) != 4 or not frames[-1]["state"]["done"] or any(
                f["timed_out"] for f in frames[1:]):
            raise RuntimeError("incomplete match or missing seat")
        subprocess.run(cmd + ["verify-replay", str(run / "replay.jsonl")], check=True)
        host.terminate()
        host.wait(timeout=5)


if __name__ == "__main__":
    main()
