"""Validate the application produced by the TestIPA target before publishing."""
import os
import plistlib
import stat
import sys
import zipfile
from pathlib import Path

def check(ok, message):
    if not ok:
        raise ValueError(message)

def package(app, output):
    check(app.name == "DPFInsight.app" and app.is_dir(), "App bundle missing")
    info = plistlib.loads((app / "Info.plist").read_bytes())
    for key, value in {
        "CFBundleExecutable": "DPFInsight",
        "CFBundlePackageType": "APPL",
        "CFBundleIdentifier": "pl.dpfinsight.preview",
        "DTPlatformName": "iphoneos",
    }.items():
        check(info.get(key) == value, "Invalid " + key)
    for key in ("NSBluetoothAlwaysUsageDescription", "NSLocalNetworkUsageDescription"):
        check(info.get(key), "Missing " + key)
    check("iPhoneOS" in info.get("CFBundleSupportedPlatforms", []), "Device target required")
    check(info.get("NSSupportsLiveActivities") is True, "Missing ActivityKit flag")
    check("bluetooth-central" in info.get("UIBackgroundModes",[]), "Missing background BLE")
    widget = app / "PlugIns/DPFIsland.appex"
    extension = plistlib.loads((widget / "Info.plist").read_bytes())
    check(extension.get("CFBundleIdentifier") == info["CFBundleIdentifier"] + ".island", "Widget ID")
    check(extension.get("NSExtension",{}).get("NSExtensionPointIdentifier") == "com.apple.widgetkit-extension", "Widget type")
    check(extension.get("CFBundleVersion")==info.get("CFBundleVersion"), "Widget version")
    check(os.access(widget / "DPFIsland", os.X_OK), "Widget executable")
    binary = app / info["CFBundleExecutable"]
    check(os.access(binary, os.X_OK) and binary.stat().st_size > 0, "Executable missing")
    check(not (app / "embedded.mobileprovision").exists(), "Unexpected provisioning profile")
    check(not (app / "_CodeSignature").exists(), "Unexpected bundle signature")
    check((app / "PrivacyInfo.xcprivacy").is_file(), "Privacy manifest missing")
    for lang in "pl en de fr es it pt nl cs uk".split():
        for table in ("Localizable.strings", "InfoPlist.strings"):
            check((app / (lang+".lproj") / table).is_file(), "Missing "+lang+"/"+table)
    base = "Payload/" + app.name + "/"
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as z:
        for path in sorted(app.rglob("*")):
            check(not path.is_symlink(), "Unexpected symbolic link")
            if path.is_file():
                z.write(path, base + path.relative_to(app).as_posix())
    with zipfile.ZipFile(output) as z:
        check(z.testzip() is None, "CRC check failed")
        check(z.getinfo(base + binary.name).external_attr >> 16 & stat.S_IXUSR, "Execution bit missing")
        print("IPA OK:", output, len(z.namelist()), "files")

if __name__ == "__main__":
    package(Path(sys.argv[1]), Path(sys.argv[2]))
