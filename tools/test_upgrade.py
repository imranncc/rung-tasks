import json
import unittest
from pathlib import Path
from upgrade_check import assess


class UpgradeChecks(unittest.TestCase):
    def setUp(self):
        path = Path(__file__).resolve().parents[1] / "examples" / "upgrade.json"
        self.row = json.loads(path.read_text(encoding="utf-8"))

    def test_old_widget_on_new_app(self):
        self.row["observed"]["widget"] = "41"
        self.assertEqual(assess(self.row), "stop-build-mismatch")

    def test_assigned_without_install(self):
        self.row["candidate"]["installed"] = False
        with self.assertRaises(ValueError):
            assess(self.row)
        self.row.update(observed=None, after=None)
        self.assertEqual(assess(self.row), "waiting-assigned")

    def test_same_binary(self):
        self.row["before"] = self.row["candidate"].copy()
        with self.assertRaises(ValueError):
            assess(self.row)

    def test_unrequested_identity(self):
        self.row["tester"] = "fictional"
        with self.assertRaises(ValueError):
            assess(self.row)

    def test_store_fallback(self):
        self.row["after"]["scope"] = "fallback"
        self.assertEqual(assess(self.row), "stop-store-scope")

    def test_completion_stamp_lost(self):
        self.row["after"]["rows"][0]["stamp"] = 0
        self.assertEqual(assess(self.row), "stop-store-drift")

    def test_duplicate_owner(self):
        rows = self.row["after"]["rows"]
        rows.append(rows[0])
        self.assertEqual(assess(self.row), "stop-store-drift")

    def test_stale_reminder(self):
        self.row["after"]["pending"].append("lens~60")
        self.assertEqual(assess(self.row), "stop-reminders")

    def test_order_is_irrelevant(self):
        self.row["after"]["rows"].reverse()
        self.assertEqual(assess(self.row), "fixture-preserved")
