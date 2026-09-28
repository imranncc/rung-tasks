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

    def test_keychain(self):
        self.files["RungWidget.entitlements"]["keychain-access-groups"] = self.files["RungShare.entitlements"]["keychain-access-groups"]
        with self.assertRaises(ValueError):
            check(self.files)

    def test_urgency(self):
        self.files["RungWidget.entitlements"]["com.apple.developer.usernotifications.time-sensitive"] = True
        with self.assertRaises(ValueError):
            check(self.files)

    def test_route(self):
        self.files["RungShare-Info.plist"]["NSExtension"]["NSExtensionPointIdentifier"] = "com.apple.widgetkit-extension"
        with self.assertRaises(ValueError):
            check(self.files)

    def test_offers(self):
        self.files["RungShare-Info.plist"]["NSExtension"]["NSExtensionAttributes"]["NSExtensionActivationRule"]["NSExtensionActivationSupportsImageWithMaxCount"] = 9
        with self.assertRaises(ValueError):
            check(self.files)

    def test_versions(self):
        self.files["RungShare-Info.plist"]["CFBundleVersion"] = "999"
        with self.assertRaises(ValueError):
            check(self.files)

    def test_defaults(self):
        self.files["PrivacyInfo.xcprivacy"]["NSPrivacyAccessedAPITypes"][0]["NSPrivacyAccessedAPITypeReasons"].remove("1C8F.1")
        with self.assertRaises(ValueError):
            check(self.files)
