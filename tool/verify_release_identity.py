#!/usr/bin/env python3
"""Verifies AdheRaly's store-facing name, identifiers, icons, and signing setup."""

from __future__ import annotations

import plistlib
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
APP_ID = "app.adhera.reminder"


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def verify_android() -> None:
    gradle = read("android/app/build.gradle.kts")
    manifest = read("android/app/src/main/AndroidManifest.xml")

    assert f'namespace = "{APP_ID}"' in gradle
    assert f'applicationId = "{APP_ID}"' in gradle
    assert 'signingConfig = signingConfigs.getByName("release")' in gradle
    assert 'signingConfig = signingConfigs.getByName("debug")' not in gradle
    assert 'android:label="AdheRaly"' in manifest
    assert 'android:icon="@mipmap/ic_launcher"' in manifest
    assert 'android:roundIcon="@mipmap/ic_launcher_round"' in manifest
    for permission in (
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.VIBRATE",
        "android.permission.RECEIVE_BOOT_COMPLETED",
        "android.permission.SCHEDULE_EXACT_ALARM",
    ):
        assert permission in manifest
    assert "ScheduledNotificationReceiver" in manifest
    assert "ScheduledNotificationBootReceiver" in manifest

    activity = (
        ROOT
        / "android/app/src/main/kotlin/app/adhera/reminder/MainActivity.kt"
    )
    assert activity.is_file()
    assert f"package {APP_ID}" in activity.read_text(encoding="utf-8")
    assert not (
        ROOT
        / "android/app/src/main/kotlin/com/tasnimelkhoja/"
        "hypertension_reminder/MainActivity.kt"
    ).exists()

    for density in ("mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"):
        folder = ROOT / f"android/app/src/main/res/mipmap-{density}"
        for filename in (
            "ic_launcher.png",
            "ic_launcher_round.png",
            "ic_launcher_foreground.png",
        ):
            assert (folder / filename).is_file()


def verify_ios() -> None:
    with (ROOT / "ios/Runner/Info.plist").open("rb") as source:
        info = plistlib.load(source)

    assert info["CFBundleDisplayName"] == "AdheRaly"
    assert info["CFBundleName"] == "AdheRaly"
    assert info["NSPhotoLibraryUsageDescription"].startswith("AdheRaly")
    assert info["ITSAppUsesNonExemptEncryption"] is False

    privacy_manifest = ROOT / "ios/Runner/PrivacyInfo.xcprivacy"
    assert privacy_manifest.is_file()
    assert "NSPrivacyAccessedAPICategoryFileTimestamp" in privacy_manifest.read_text(
        encoding="utf-8"
    )

    project = read("ios/Runner.xcodeproj/project.pbxproj")
    assert "PrivacyInfo.xcprivacy in Resources" in project
    assert project.count(f"PRODUCT_BUNDLE_IDENTIFIER = {APP_ID};") == 3
    assert project.count(
        f"PRODUCT_BUNDLE_IDENTIFIER = {APP_ID}.tests;"
    ) == 3

    icon = (
        ROOT
        / "ios/Runner/Assets.xcassets/AppIcon.appiconset/"
        "Icon-App-1024x1024@1x.png"
    ).read_bytes()
    assert icon.startswith(b"\x89PNG\r\n\x1a\n")
    assert icon[24] == 8  # Eight-bit channels.
    assert icon[25] == 2  # RGB, with no alpha channel (App Store rule).


def verify_common() -> None:
    pubspec = read("pubspec.yaml")
    assert "version: 0.26.1+41" in pubspec
    assert (ROOT / "assets/branding/adhera_app_icon_1024.png").is_file()
    assert not (ROOT / "android/key.properties").exists()
    assert not list(ROOT.rglob("*.jks"))
    assert not list(ROOT.rglob("*.keystore"))


def main() -> None:
    verify_android()
    verify_ios()
    verify_common()
    print(
        "AdheRaly release identity verified: app.adhera.reminder, branded "
        "icons, and non-debug Android release signing configuration."
    )


if __name__ == "__main__":
    main()
