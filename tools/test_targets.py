import unittest
from target_check import check, load


class TargetTests(unittest.TestCase):
    def setUp(self):
        self.files = load()
        check(self.files)

    def test_groups(self):
        self.files["RungWidget-macOS.entitlements"]["com.apple.security.application-groups"].append("extra")
        with self.assertRaises(ValueError):
            check(self.files)
