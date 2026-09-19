import json
import unittest
from pathlib import Path
from beta_check import check

sample = json.loads((Path(__file__).resolve().parents[1] / 'examples/beta.json').read_text())


class BetaChecks(unittest.TestCase):
    def test_matching_targets(self):
        self.assertEqual(check(sample), "processed")

    def test_extension_drift(self):
        for key in ("share", "widget"):
            with self.assertRaises(ValueError):
                check(dict(sample, **{key: "41"}))

    def test_no_jump_to_install(self):
        with self.assertRaises(ValueError):
            check(dict(sample, installed=True))

    def test_validation_is_not_an_upload(self):
        self.assertEqual(check(dict(sample, processed=False, uploaded=False)), "validated")

    def test_no_unreviewed_metadata(self):
        for row in [dict(sample, notes="private"), dict(sample, installed="no")]:
            with self.assertRaises(ValueError):
                check(row)

    def test_installed_requires_all_steps(self):
        self.assertEqual(check(dict(sample, assigned=True, installed=True)), "installed")
