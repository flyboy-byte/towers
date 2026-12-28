"""Lets the start screen open a whole war: a second war room beside this one, stopped with it."""
import atexit
import http.client
import json
import socket
import subprocess
import sys
import time

LEADERS = ("me", "computer", "agent", "sol", "sonnet", "opus")
SIZES = ("small", "medium", "large")


def saved():
    from .realmroom import SAVE
    try:
        old = json.loads(SAVE.read_text())
        realm = old["realm"]
        names = old["names"]
        owner = realm.get("owner", {})
        who = old.get("who", {})
        length = realm.get("length", "long")
        seasons = realm.get("max_seasons", 5 if length == "short" else 10)
        places = {n: sum(1 for v in owner.values() if v == n) for n in names}
        return {
            "season": realm["season"],
            "seasons": seasons,
            "length": length,
            "lords": len(names),
            "names": names,
            "places": places,
            "who": who,
        }
    except (OSError, ValueError, KeyError):
        return None


class WarHost:
    def __init__(self, lan=False):
        self.lan, self.run = lan, None
        atexit.register(self.stop)

    def start(self, data):
        """Only these choices, never a command: {"resume": true} or {"who": [2 to 4 leaders], "size"}."""
        self.stop()
        with socket.socket() as s:
            s.bind(("0.0.0.0" if self.lan else "127.0.0.1", 0))
            port = s.getsockname()[1]
        line = [sys.executable, "-m", "arena.warroom", "--port", str(port), "--with-parent"]
        if data.get("resume") is True:
            old = saved()
            if not old:
                raise ValueError("there is no saved war to go on with")
            line += ["--realm", str(old["lords"]), "--resume"]
        else:
            who, size = data.get("who"), data.get("size", "medium")
            if not isinstance(who, list) or not 2 <= len(who) <= 4 or any(w not in LEADERS for w in who) or size not in SIZES:
                raise ValueError(f"who is 2 to 4 of {LEADERS}, size one of {SIZES}")
            line += ["--realm", str(len(who)), "--size", size, "--led", ",".join(who)]
        if self.lan:
            line.append("--lan")
        self.run = subprocess.Popen(line, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
        until = time.monotonic() + 10
        while time.monotonic() < until and self.run.poll() is None:
            ask = http.client.HTTPConnection("127.0.0.1", port, timeout=1)
            try:
                ask.request("GET", "/api/seat/observe")
                if ask.getresponse().status == 401:
                    return {"url": f"http://127.0.0.1:{port}"}
            except OSError:
                time.sleep(0.1)
            finally:
                ask.close()
        self.stop()
        raise ValueError("the war did not start")

    def stop(self):
        run, self.run = self.run, None
        if run and run.poll() is None:
            run.terminate()
            try:
                run.wait(6)
            except subprocess.TimeoutExpired:
                run.kill()
