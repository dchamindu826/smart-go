#!/usr/bin/env python3
"""Adds what Smart Go needs to the android/ and ios/ folders made by `flutter create`.

Safe to run more than once. Run from apps/mobile:
    flutter create --org lk.lumi --project-name smart_go --platforms android,ios .
    python3 tool/patch_platforms.py
"""
import os
import plistlib
import re
import sys
from pathlib import Path

APP_NAME = "Smart Go"
# Must match the App ID registered in the Apple Developer account and the app in App Store Connect.
BUNDLE_ID = os.environ.get("BUNDLE_ID", "lk.lumi.smartgo")
ROOT = Path(__file__).resolve().parent.parent

LOCATION_TEXT = (
    "Smart Go uses your location to find the halt you are at and show the buses "
    "and trains coming to you."
)


def patch_android() -> None:
    manifest = ROOT / "android/app/src/main/AndroidManifest.xml"
    if not manifest.exists():
        print("android: no manifest, skipped")
        return
    text = manifest.read_text()
    permissions = [
        "android.permission.INTERNET",
        "android.permission.ACCESS_FINE_LOCATION",
        "android.permission.ACCESS_COARSE_LOCATION",
    ]
    for name in permissions:
        if name not in text:
            text = text.replace(
                "<application",
                f'<uses-permission android:name="{name}" />\n    <application',
                1,
            )
    text = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', text, count=1)
    manifest.write_text(text)
    for gradle in [ROOT / "android/app/build.gradle.kts", ROOT / "android/app/build.gradle"]:
        if gradle.exists():
            g = gradle.read_text()
            g = re.sub(r'applicationId\s*=?\s*"[^"]*"', f'applicationId = "{BUNDLE_ID}"', g, count=1)
            gradle.write_text(g)
    print("android: manifest and applicationId patched")


def patch_ios() -> None:
    plist_path = ROOT / "ios/Runner/Info.plist"
    if not plist_path.exists():
        print("ios: no Info.plist, skipped")
        return
    with plist_path.open("rb") as f:
        plist = plistlib.load(f)
    plist["CFBundleDisplayName"] = APP_NAME
    plist["CFBundleName"] = APP_NAME
    plist["NSLocationWhenInUseUsageDescription"] = LOCATION_TEXT
    # The geolocator plugin also contains the "always" location API, so Apple asks for
    # this text too, even though the app only asks for location while it is open.
    plist["NSLocationAlwaysAndWhenInUseUsageDescription"] = LOCATION_TEXT
    # The app uses only standard HTTPS, so export compliance does not need extra documents.
    plist["ITSAppUsesNonExemptEncryption"] = False
    with plist_path.open("wb") as f:
        plistlib.dump(plist, f)
    pbx = ROOT / "ios/Runner.xcodeproj/project.pbxproj"
    if pbx.exists():
        p = pbx.read_text()
        # Main app target only; the RunnerTests ids end in ".RunnerTests".
        p = re.sub(
            r"PRODUCT_BUNDLE_IDENTIFIER = (?![A-Za-z0-9_.\-]*RunnerTests;)[A-Za-z0-9_.\-]+;",
            f"PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE_ID};",
            p,
        )
        p = re.sub(
            r"PRODUCT_BUNDLE_IDENTIFIER = [A-Za-z0-9_.\-]+\.RunnerTests;",
            f"PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE_ID}.RunnerTests;",
            p,
        )
        pbx.write_text(p)
    print("ios: Info.plist and bundle id patched")


if __name__ == "__main__":
    patch_android()
    patch_ios()
    sys.exit(0)
