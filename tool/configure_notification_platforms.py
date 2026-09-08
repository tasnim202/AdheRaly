#!/usr/bin/env python3
"""Applies the Android and iOS setup required by local notifications."""

from __future__ import annotations

from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def insert_after(text: str, marker: str, addition: str) -> str:
    if addition.strip() in text:
        return text
    index = text.find(marker)
    if index < 0:
        raise RuntimeError(f"Could not find required marker: {marker}")
    index += len(marker)
    return text[:index] + addition + text[index:]


def configure_manifest() -> None:
    path = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    if not path.exists():
        print("AndroidManifest.xml not found; skipped Android manifest setup.")
        return
    text = path.read_text(encoding="utf-8")
    manifest_end = text.find(">", text.find("<manifest"))
    if manifest_end < 0:
        raise RuntimeError("Invalid AndroidManifest.xml")
    required_permissions = (
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.VIBRATE",
        "android.permission.RECEIVE_BOOT_COMPLETED",
        "android.permission.SCHEDULE_EXACT_ALARM",
    )
    missing_permissions = [
        permission
        for permission in required_permissions
        if permission not in text
    ]
    if missing_permissions:
        permissions = "".join(
            "\n    <uses-permission "
            f'android:name="{permission}" />'
            for permission in missing_permissions
        )
        text = text[: manifest_end + 1] + permissions + text[manifest_end + 1 :]

    receivers = """
        <receiver
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"
            android:exported="false" />
        <receiver
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver"
            android:exported="false">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
"""
    if "ScheduledNotificationReceiver" not in text:
        text = text.replace("    </application>", receivers + "    </application>")
    path.write_text(text, encoding="utf-8")
    print(f"Configured {path.relative_to(ROOT)}")


def configure_gradle_kts(path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    text = text.replace("JavaVersion.VERSION_11", "JavaVersion.VERSION_17")
    if "isCoreLibraryDesugaringEnabled = true" not in text:
        text = insert_after(
            text,
            "compileOptions {",
            "\n        isCoreLibraryDesugaringEnabled = true",
        )
    if "multiDexEnabled = true" not in text:
        text = insert_after(
            text,
            "defaultConfig {",
            "\n        multiDexEnabled = true",
        )
    dependency = (
        'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")'
    )
    if dependency not in text:
        if "dependencies {" in text:
            text = insert_after(text, "dependencies {", f"\n    {dependency}")
        else:
            text += f"\n\ndependencies {{\n    {dependency}\n}}\n"
    path.write_text(text, encoding="utf-8")
    print(f"Configured {path.relative_to(ROOT)}")


def configure_gradle_groovy(path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    text = text.replace("JavaVersion.VERSION_11", "JavaVersion.VERSION_17")
    if "coreLibraryDesugaringEnabled true" not in text:
        text = insert_after(
            text,
            "compileOptions {",
            "\n        coreLibraryDesugaringEnabled true",
        )
    if "multiDexEnabled true" not in text:
        text = insert_after(text, "defaultConfig {", "\n        multiDexEnabled true")
    dependency = (
        "coreLibraryDesugaring "
        "'com.android.tools:desugar_jdk_libs:2.1.4'"
    )
    if dependency not in text:
        if "dependencies {" in text:
            text = insert_after(text, "dependencies {", f"\n    {dependency}")
        else:
            text += f"\n\ndependencies {{\n    {dependency}\n}}\n"
    path.write_text(text, encoding="utf-8")
    print(f"Configured {path.relative_to(ROOT)}")


def configure_gradle() -> None:
    kotlin = ROOT / "android" / "app" / "build.gradle.kts"
    groovy = ROOT / "android" / "app" / "build.gradle"
    if kotlin.exists():
        configure_gradle_kts(kotlin)
    elif groovy.exists():
        configure_gradle_groovy(groovy)
    else:
        print("Android app Gradle file not found; skipped Gradle setup.")


def configure_ios() -> None:
    path = ROOT / "ios" / "Runner" / "AppDelegate.swift"
    if not path.exists():
        print("AppDelegate.swift not found; skipped iOS setup.")
        return
    text = path.read_text(encoding="utf-8")
    if "import UserNotifications" not in text:
        text = text.replace(
            "import UIKit",
            "import UIKit\nimport UserNotifications",
            1,
        )
    delegate = (
        "UNUserNotificationCenter.current().delegate = "
        "self as? UNUserNotificationCenterDelegate"
    )
    if "UNUserNotificationCenter.current().delegate" not in text:
        registration_marker = "GeneratedPluginRegistrant.register(with: self)"
        return_marker = "return super.application("
        if registration_marker in text:
            text = text.replace(
                registration_marker,
                f"{delegate}\n    {registration_marker}",
                1,
            )
        elif return_marker in text:
            text = text.replace(
                return_marker,
                f"{delegate}\n    {return_marker}",
                1,
            )
        else:
            raise RuntimeError(
                "Could not find the iOS launch method in AppDelegate.swift"
            )
    path.write_text(text, encoding="utf-8")
    print(f"Configured {path.relative_to(ROOT)}")


def main() -> None:
    configure_manifest()
    configure_gradle()
    configure_ios()
    print("Notification platform setup completed.")


if __name__ == "__main__":
    main()
