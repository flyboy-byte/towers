"""Focused tests for arena.realmroom save/restore continuity."""
import json
import random
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from arena.realmroom import SAVE_VERSION, RealmRoom


class RealmroomSaveTests(unittest.TestCase):
    def test_save_restore_preserves_rng_legacy_fallback_and_fresh_tokens(self):
        with TemporaryDirectory() as folder:
            path = Path(folder) / "war.json"
            a = RealmRoom(lords=2, seed=11, save=path)
            raw_text = path.read_text()
            saved = json.loads(raw_text)
            self.assertEqual(saved["version"], SAVE_VERSION)
            self.assertIsInstance(saved["rng_state"], list)
            self.assertNotIn("tokens", saved)
            for token in a.tokens.values():
                self.assertNotIn(token, raw_text)

            b = RealmRoom(resume=True, save=path)
            self.assertTrue(set(a.tokens.values()).isdisjoint(b.tokens.values()))
            for room in (a, b):
                for lord in room.realm.alive():
                    room._bot_council(lord)
            self.assertEqual(a.realm.orders, b.realm.orders)
            self.assertEqual(a.realm.letters, b.realm.letters)
            self.assertEqual(a.realm.pledges, b.realm.pledges)
            self.assertEqual(a.realm.owner, b.realm.owner)
            self.assertEqual(a.realm.spared, b.realm.spared)
            self.assertEqual(a.realm.events, b.realm.events)
            self.assertEqual(a.realm.seq_id, b.realm.seq_id)

            # Legacy saves without version / rng_state fall back to seed + season.
            legacy = {k: v for k, v in saved.items() if k not in ("version", "rng_state")}
            legacy_path = Path(folder) / "legacy.json"
            legacy_path.write_text(json.dumps(legacy))
            c = RealmRoom(resume=True, save=legacy_path)
            self.assertEqual(c.realm.rng.getstate(), random.Random(f"{c.seed} {c.realm.season}").getstate())
