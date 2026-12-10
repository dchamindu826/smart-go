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
BACKGROUND_LOCATION_TEXT = (
    "When you share your location as a bus, Smart Go keeps sending it while the "
    "screen is locked so passengers can see where the bus is."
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
        # Bus mode keeps sharing with the screen locked, as a foreground service.
        "android.permission.FOREGROUND_SERVICE",
        "android.permission.FOREGROUND_SERVICE_LOCATION",
        "android.permission.WAKE_LOCK",
        # Shows the "Sharing this bus location" notification on Android 13 and later.
        "android.permission.POST_NOTIFICATIONS",
        # Lets bus mode ask to be left out of battery saving, so sharing does not stop with the screen off.
        "android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS",
    ]
    for name in permissions:
        if f'"{name}"' not in text:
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


# Deep blue behind the app while it starts, matching the splash screen (no white flash).
SPLASH_HEX = "#06102E"


def patch_launch_colours() -> None:
    android_res = ROOT / "android/app/src/main/res"
    if android_res.exists():
        values = android_res / "values"
        values.mkdir(parents=True, exist_ok=True)
        (values / "splash_colors.xml").write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
            f'    <color name="splash_background">{SPLASH_HEX}</color>\n</resources>\n'
        )
        for folder in ["drawable", "drawable-v21"]:
            launch = android_res / folder / "launch_background.xml"
            if launch.exists():
                launch.write_text(
                    '<?xml version="1.0" encoding="utf-8"?>\n'
                    '<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
                    '    <item android:drawable="@color/splash_background" />\n'
                    '</layer-list>\n'
                )
        # Android 12 and later draw their own start screen: give it the same colour.
        v31 = android_res / "values-v31"
        v31.mkdir(parents=True, exist_ok=True)
        (v31 / "splash_styles.xml").write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
            '    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">\n'
            '        <item name="android:windowSplashScreenBackground">@color/splash_background</item>\n'
            '        <item name="android:windowBackground">@drawable/launch_background</item>\n'
            '    </style>\n</resources>\n'
        )
        print("android: launch colour patched")
    board = ROOT / "ios/Runner/Base.lproj/LaunchScreen.storyboard"
    if board.exists():
        r, g, b = (int(SPLASH_HEX[i:i + 2], 16) / 255 for i in (1, 3, 5))
        colour = (f'<color key="backgroundColor" red="{r:.4f}" green="{g:.4f}" blue="{b:.4f}" '
                  'alpha="1" colorSpace="custom" customColorSpace="sRGB"/>')
        text, n = re.subn(r'<color key="backgroundColor"[^>]*/>', colour, board.read_text())
        board.write_text(text)
        print(f"ios: launch colour patched ({n} views)")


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
    # Required by App Store Connect because the location plugin can ask for "Always" (ITMS-90683).
    plist["NSLocationAlwaysAndWhenInUseUsageDescription"] = BACKGROUND_LOCATION_TEXT
    # Bus mode keeps sending its location while the screen is locked.
    modes = plist.get("UIBackgroundModes", [])
    if "location" not in modes:
        modes.append("location")
    plist["UIBackgroundModes"] = modes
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
    patch_launch_colours()
    sys.exit(0)
