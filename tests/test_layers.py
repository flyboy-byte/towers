import unittest

from arena.engine import GridEngine
from arena.core import Arena, ArenaError, make_seats
from arena.worker import baseline


class Layers(unittest.TestCase):
    def test_mirrored_swarm(self):
        for side in ("red", "blue"):
            e = GridEngine(42)
            a = Arena(e, make_seats(e, split_team=side))
            self.assertEqual(len(a.seats), 4)
            self.assertEqual(sum(len(s.units) for s in a.seats.values()), 6)
            with self.assertRaises(ArenaError):
                a.submit(side + "-1", 0, [{"unit": side + "-2", "action": "hold"}])
            while not e.done:
                for name in a.seats:
                    a.submit(name, e.epoch, baseline(a.observe(name)))
                self.assertTrue(a.advance())
            self.assertEqual(e.winner, "draw")

    def test_bad_topology(self):
        for split, team in [(False, "unknown"), (True, "red")]:
            with self.assertRaises(ArenaError):
                make_seats(GridEngine(), split, split_team=team)

    def test_game_specific_order_never_bypasses_ownership(self):
        class RestGame(GridEngine):
            def validate_order(self, order):
                if set(order) != {"unit", "action"} or order["action"] != "rest":
                    raise ValueError("rest only")

            def advance(self, orders):
                self.rested = set(orders)
                self.epoch += 1

        e = RestGame()
        a = Arena(e, make_seats(e))
        with self.assertRaises(ArenaError):
            a.submit("red", 0, [{"unit":"blue-1", "action":"rest"}])
        with self.assertRaises(ArenaError):
            a.submit("red", 0, [{"unit":"red-1", "action":"move", "x":1, "y":1}])
        a.submit("red", 0, [{"unit":"red-1", "action":"rest"}])
        a.advance(force=True)
        self.assertEqual(e.rested, {"red-1"})
