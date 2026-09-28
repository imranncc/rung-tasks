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

    def test_container(self):
        self.files["RungShare.entitlements"].pop("com.apple.developer.icloud-services")
        with self.assertRaises(ValueError):
            check(self.files)

    def test_environment(self):
        self.files["RungWidget-macOS.entitlements"]["com.apple.developer.icloud-container-environment"] = "Production"
        with self.assertRaises(ValueError):
            check(self.files)
