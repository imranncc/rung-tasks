import json
import unittest
from pathlib import Path
from beta_check import check

sample = json.loads((Path(__file__).resolve().parents[1] / 'examples/beta.json').read_text())


class BetaChecks(unittest.TestCase):
    def test_matching_targets(self):
        self.assertEqual(check(sample), "matched")

    def test_extension_drift(self):
        for key in ("share", "widget"):
            with self.assertRaises(ValueError):
                check(dict(sample, **{key: "41"}))
