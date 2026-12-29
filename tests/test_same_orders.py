"""A person at the panel has every order and every shape an AI general has."""
import re
import unittest
from pathlib import Path

from arena.fightroom import FORMS, MOMENTS, ORDERS, PARLEY

PANEL = "\n".join((Path(__file__).parent.parent / "fight" / f"{name}.gd").read_text() for name in ("reins", "order_panel"))


class SameOrders(unittest.TestCase):
    def test_nothing_is_for_the_ai_alone(self):
        shapes = set(re.findall(r'"(\w+)"', re.search(r"const SHAPES := \[(.*?)\]", PANEL).group(1)))
        self.assertEqual(set(FORMS) - shapes, set())
        for order in ORDERS:
            self.assertRegex(PANEL, rf'"do": "{order}"|_arm\("{order}"\)', order)
        for moment in set(MOMENTS) - {"time"}:
            self.assertIn(f'{{"{moment}":', PANEL)
        for word in set(PARLEY) - {"talk"}:
            self.assertIn(f'"{word}"', PANEL)
