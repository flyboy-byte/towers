"""arena.local_general: what it reads from a small model, what it falls back to, where it may connect."""
import asyncio
import unittest

from arena import local_general as lg
from arena.fightroom import SAME, FightRoom

LAND = {"map": "ford", "half_width": 30, "half_depth": 30, "features": []}


def brief(credits=1000, same=False, siege=""):
    room = FightRoom(credits=credits)
    if same:
        room.allowed = {s: dict(SAME["the raiders"]) for s in ("red", "blue")}
    land = {**LAND, "siege": {"role": siege, "your_z": [3, 12], "purse_times": 1.2 if siege == "attack" else 1}} if siege else LAND
    room.set_land({"red": land, "blue": land})
    return room, room.briefing("red")


class LocalGeneral(unittest.TestCase):
    def test_every_opening_is_legal(self):
        for case in ({}, {"credits": 200}, {"credits": 5000}, {"same": True}, {"siege": "attack"}, {"siege": "defend"}):
            room, told = brief(**case)
            for number in range(len(lg.OPENINGS)):
                for extra in ["none", *lg.extras(told["your_army"])]:
                    for side in ("left", "right"):
                        room.submit_plan("red", lg.build_plan(told, number, side, "bold", extra, "x" * 90, "y\x1b" * 200))

    def test_reads_prose_and_broken_answers(self):
        offer = brief()[1]["your_army"]
        got = lg.read_plan('<think>PLAN: 3</think>Sure!\n**PLAN:** 2\n{"SIDE": "Left side", "NAME": "Osric", "SAY": "Run, now",', offer)
        self.assertEqual((got["number"], got["side"], got["name"], got["words"]), (1, "left", "Osric", "Run, now"))
        self.assertIsNone(lg.read_plan("I like them all: 1, 2 and 3.", offer))
        for reply, want in (("CHOICE: 2\nSAY: 40 men!", 2), ("I would choose option 1.", 1), ("3", 3), ("{\"choice\": 0}", 0),
                            ("CHOICE: 99", None), ("either 1 or 2", None), ("banana {{", None), ("<think>1", None)):
            self.assertEqual(lg.parse_choice(reply, 3), want, reply)

    def test_refusal_goes_back_once_then_a_legal_plan(self):
        room, _ = brief()
        sent, asked = [], []

        async def post(messages):
            asked.append(messages[-1]["content"])
            return {"choices": [{"message": {"content": "PLAN: 2"}}]}

        async def call(tool, **args):
            if tool == "briefing":
                return room.briefing("red")
            sent.append(args["plan"])
            if len(sent) < 3:
                raise lg.Refused("that army costs too much")
            return room.submit_plan("red", args["plan"])

        model = lg.Model(post)
        asyncio.run(lg.draft(call, model))
        self.assertEqual((len(sent), len(asked), model.fallbacks), (3, 2, 1))
        self.assertIn("that army costs too much", asked[1])
        self.assertTrue(room.plans["red"])

    def test_a_dead_model_is_dropped_and_the_budget_holds(self):
        async def post(messages):
            await asyncio.sleep(1)

        async def ask(model, times):
            return [await model.ask("?") for _ in range(times)]

        model = lg.Model(post, timeout=0.01)
        self.assertEqual(asyncio.run(ask(model, 5)), [None] * 5)
        self.assertEqual((model.calls, model.timeouts, model.stopped), (3, 3, "dead"))

        async def fine(messages):
            return {"choices": [{"message": {"content": "1"}}]}

        model = lg.Model(fine, max_calls=2)
        asyncio.run(ask(model, 4))
        self.assertEqual(model.calls, 2)
        self.assertIn("tokens unknown", model.account())

    def test_only_near_addresses_and_the_seat_line(self):
        for url in ("http://127.0.0.1:11434/v1", "http://192.168.1.20:8080", "http://[::1]:1234/v1", "http://localhost:1/v1"):
            lg.check_address(url)
        for url in ("https://8.8.8.8/v1", "http://100.64.0.1/v1", "ftp://127.0.0.1", "http://me:pw@127.0.0.1/v1"):
            with self.assertRaises(ValueError):
                lg.check_address(url)
        lg.check_address("https://8.8.8.8/v1", allow_remote=True)
        line = 'claude mcp add --transport http towers-red http://127.0.0.1:8020/mcp --header "Authorization: Bearer abc_DEF-0123456789xyz"'
        self.assertEqual(lg.parse_join(line), ("http://127.0.0.1:8020/mcp", "abc_DEF-0123456789xyz"))
        with self.assertRaises(ValueError):
            lg.parse_join("http://127.0.0.1:8020/mcp")


if __name__ == "__main__":
    unittest.main()
