"""Check the unsigned example configuration before generating an Xcode project."""
from pathlib import Path
import plistlib


def load():
    config = Path(__file__).resolve().parents[1] / "Config"
    return {p.name: plistlib.loads(p.read_bytes()) for p in config.iterdir()
            if p.suffix in (".entitlements", ".plist", ".xcprivacy")}


TARGETS = ("Rung", "Rung-macOS", "RungShare", "RungWidget", "RungWidget-macOS")


def check(files):
    for name in TARGETS:
        row = files[name + ".entitlements"]
        if row.get("com.apple.security.application-groups") != ["group.com.example.Rung"]:
            raise ValueError("group mismatch")
        if (row.get("com.apple.developer.icloud-container-identifiers") != ["iCloud.com.example.Rung"]
                or row.get("com.apple.developer.icloud-services") != ["CloudKit"]):
            raise ValueError("cloud access")
        environment = row.get("com.apple.developer.icloud-container-environment")
        if environment != ("Development" if name.endswith("-macOS") else None):
            raise ValueError("unexpected environment")
        expected = None if name.startswith("RungWidget") else ["$(AppIdentifierPrefix)com.example.Rung"]
        if row.get("keychain-access-groups") != expected:
            raise ValueError("credential scope")
        urgent = row.get("com.apple.developer.usernotifications.time-sensitive", False)
        if urgent is not (name in ("Rung", "Rung-macOS")):
            raise ValueError("notification privilege")
    share = files["RungShare-Info.plist"]["NSExtension"]
    widget = files["RungWidget-Info.plist"]["NSExtension"]
    if (share.get("NSExtensionPointIdentifier") != "com.apple.share-services"
            or share.get("NSExtensionPrincipalClass") != "$(PRODUCT_MODULE_NAME).ShareViewController"
            or widget.get("NSExtensionPointIdentifier") != "com.apple.widgetkit-extension"):
        raise ValueError("extension route")
    rule = share["NSExtensionAttributes"]["NSExtensionActivationRule"]
    expected = {"ImageWithMaxCount": 8, "FileWithMaxCount": 4, "Text": True, "WebURLWithMaxCount": 1}
    keys = {"NSExtensionActivationSupports" + k: v for k, v in expected.items()}
    if rule != keys or any(type(rule[k]) is not type(v) for k, v in keys.items()):
        raise ValueError("activation rule")
    for field in ("CFBundleVersion", "CFBundleShortVersionString"):
        value = files["RungShare-Info.plist"].get(field)
        if not value or value != files["RungWidget-Info.plist"].get(field):
            raise ValueError("extension version")
    declarations = files["PrivacyInfo.xcprivacy"]["NSPrivacyAccessedAPITypes"]
    reasons = [r["NSPrivacyAccessedAPITypeReasons"] for r in declarations
               if r["NSPrivacyAccessedAPIType"] == "NSPrivacyAccessedAPICategoryUserDefaults"]
    if len(reasons) != 1 or set(reasons[0]) != {"CA92.1", "1C8F.1"}:
        raise ValueError("defaults declaration")

if __name__ == "__main__":
    check(load())
    print("Example configuration matched")
