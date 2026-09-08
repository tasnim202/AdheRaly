#!/usr/bin/env python3
"""AdheRa-specific release preflight checks.

This script is intentionally small and dependency-free. It checks release blockers
that are especially important for AdheRa before the upstream app-store-compliance
guard runs.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, asdict
from pathlib import Path

FINAL_ANDROID_ID = "app.adhera.reminder"
BRAND = "AdheRa"

@dataclass
class Finding:
    status: str  # PASS, WARN, FAIL
    id: str
    message: str
    detail: str = ""


def read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="ignore")
    except Exception:
        return ""


def add(items, status, fid, message, detail=""):
    items.append(Finding(status, fid, message, detail))


def find_first(root: Path, patterns):
    for pattern in patterns:
        for p in root.glob(pattern):
            if p.is_file():
                return p
    return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("project", nargs="?", default=".")
    ap.add_argument("--json", action="store_true", dest="json_out")
    args = ap.parse_args()

    root = Path(args.project).expanduser().resolve()
    findings = []

    pubspec = root / "pubspec.yaml"
    pub_version = None
    if not pubspec.exists():
        add(findings, "FAIL", "PROJECT-NOT-FLUTTER", "pubspec.yaml was not found", str(root))
    else:
        add(findings, "PASS", "PROJECT-FLUTTER", "Flutter project detected")
        pub = read_text(pubspec)
        m = re.search(r"(?m)^version:\s*([^\s#]+)", pub)
        pub_version = m.group(1) if m else None
        add(findings, "PASS" if m else "WARN", "APP-VERSION", f"Version: {pub_version or 'not detected'}")

    # Keep the user-visible About version aligned with pubspec.yaml.
    support_config = root / "lib/app/app_support_config.dart"
    if pub_version and support_config.exists():
        support = read_text(support_config)
        vm = re.search(r"appVersion\s*=\s*['\"]([^'\"]+)['\"]", support)
        bm = re.search(r"buildNumber\s*=\s*['\"]([^'\"]+)['\"]", support)
        expected_version, _, expected_build = pub_version.partition("+")
        actual_version = vm.group(1) if vm else None
        actual_build = bm.group(1) if bm else None
        if actual_version == expected_version and actual_build == expected_build:
            add(findings, "PASS", "ABOUT-VERSION-SYNC", "About version matches pubspec.yaml")
        else:
            add(
                findings,
                "FAIL",
                "ABOUT-VERSION-SYNC",
                "About version is out of sync with pubspec.yaml",
                f"pubspec={pub_version}; About={actual_version or '?'}+{actual_build or '?'}",
            )
    elif pub_version:
        add(findings, "WARN", "ABOUT-VERSION-SYNC", "app_support_config.dart was not found")

    # Android application ID + release signing.
    gradle = find_first(root, ["android/app/build.gradle.kts", "android/app/build.gradle"])
    if not gradle:
        add(findings, "FAIL", "ANDROID-GRADLE-MISSING", "Android app Gradle file not found")
    else:
        g = read_text(gradle)
        m = re.search(r"applicationId\s*(?:=\s*)?[\"']([^\"']+)[\"']", g)
        app_id = m.group(1) if m else None
        if app_id == FINAL_ANDROID_ID:
            add(findings, "PASS", "ANDROID-APPLICATION-ID", f"Android Application ID is {FINAL_ANDROID_ID}")
        else:
            add(findings, "FAIL", "ANDROID-APPLICATION-ID", "Android Application ID is not the final AdheRa ID", f"Detected: {app_id or 'unknown'}; expected: {FINAL_ANDROID_ID}")

        debug_sign_patterns = [
            r"signingConfig\s*=\s*signingConfigs\.getByName\([\"']debug[\"']\)",
            r"signingConfig\s+signingConfigs\.debug",
            r"signingConfig\s*=\s*signingConfigs\[[\"']debug[\"']\]",
        ]
        if any(re.search(p, g) for p in debug_sign_patterns):
            add(findings, "FAIL", "ANDROID-RELEASE-SIGNING", "Release build appears to use the debug signing key", "Configure a private release keystore before Play upload.")
        elif "signingConfigs" in g:
            add(findings, "PASS", "ANDROID-RELEASE-SIGNING", "No explicit debug signing configuration detected")
        else:
            add(findings, "WARN", "ANDROID-RELEASE-SIGNING", "Release signing could not be confirmed from Gradle", "Verify the release AAB is signed with your production key.")

    manifest = root / "android/app/src/main/AndroidManifest.xml"
    if manifest.exists():
        man = read_text(manifest)
        label_m = re.search(r"android:label=\"([^\"]+)\"", man)
        label = label_m.group(1) if label_m else ""
        resolved_label = label
        if label.startswith("@string/"):
            key = label.split("/", 1)[1]
            strings = root / "android/app/src/main/res/values/strings.xml"
            sm = re.search(rf'<string\s+name=[\"\']{re.escape(key)}[\"\']>(.*?)</string>', read_text(strings), re.S)
            if sm:
                resolved_label = re.sub(r"<[^>]+>", "", sm.group(1)).strip()
        bad_labels = {"hypertension_reminder", "Hypertension Reminder", "hypertension reminder"}
        if resolved_label in bad_labels:
            add(findings, "FAIL", "ANDROID-APP-LABEL", "Android launcher name still exposes the medical condition", f"Detected: {resolved_label}")
        elif resolved_label and BRAND.lower() in resolved_label.lower():
            add(findings, "PASS", "ANDROID-APP-LABEL", f"Android app label is {resolved_label}")
        else:
            add(findings, "WARN", "ANDROID-APP-LABEL", "Android app label could not be confirmed as AdheRa", f"Manifest value: {label or 'not found'}")

        if re.search(r'android:usesCleartextTraffic\s*=\s*[\"\']true[\"\']', man, re.I):
            add(findings, "FAIL", "ANDROID-CLEARTEXT", "Cleartext HTTP traffic is enabled", "Disable it for release unless there is a narrowly scoped, justified network-security exception.")
        else:
            add(findings, "PASS", "ANDROID-CLEARTEXT", "No global cleartext-traffic opt-in detected")
    else:
        add(findings, "FAIL", "ANDROID-MANIFEST-MISSING", "AndroidManifest.xml not found")

    # iOS identity and privacy manifest.
    ios_dir = root / "ios"
    if ios_dir.exists():
        pbx = root / "ios/Runner.xcodeproj/project.pbxproj"
        if pbx.exists():
            text = read_text(pbx)
            ids = [x.strip() for x in re.findall(r"PRODUCT_BUNDLE_IDENTIFIER\s*=\s*([^;]+);", text)]
            production_ids = [x for x in ids if not re.search(r"Tests?$", x, re.I)]
            defaults = [x for x in production_ids if re.search(r"com\.example|org\.example|hypertension|tasnim", x, re.I)]
            if production_ids and not defaults:
                add(findings, "PASS", "IOS-BUNDLE-ID", f"iOS Bundle ID looks non-default: {production_ids[0]}")
            else:
                add(findings, "WARN" if production_ids else "FAIL", "IOS-BUNDLE-ID", "Verify the final iOS Bundle Identifier before first App Store upload", f"Detected: {production_ids[:3] or 'none'}")
        else:
            add(findings, "WARN", "IOS-PBXPROJ", "iOS Xcode project file not found")

        info = root / "ios/Runner/Info.plist"
        if info.exists():
            it = read_text(info)
            # Plist XML: key followed by string.
            dm = re.search(r"<key>CFBundleDisplayName</key>\s*<string>(.*?)</string>", it, re.S)
            display = dm.group(1).strip() if dm else ""
            if display and BRAND.lower() in display.lower():
                add(findings, "PASS", "IOS-DISPLAY-NAME", f"iOS display name is {display}")
            elif display in {"Hypertension Reminder", "hypertension_reminder"}:
                add(findings, "FAIL", "IOS-DISPLAY-NAME", "iOS display name exposes the medical condition", f"Detected: {display}")
            else:
                add(findings, "WARN", "IOS-DISPLAY-NAME", "Verify the iOS display name is AdheRa", f"Detected: {display or 'not explicit'}")
        else:
            add(findings, "FAIL", "IOS-INFOPLIST", "ios/Runner/Info.plist not found")

        privacy_files = list(ios_dir.rglob("PrivacyInfo.xcprivacy"))
        pub = read_text(pubspec)
        api_plugins = re.search(r"permission_handler|image_picker|geolocator|device_info_plus|package_info_plus|shared_preferences|sqflite|firebase_", pub)
        if api_plugins and not privacy_files:
            add(findings, "FAIL", "IOS-PRIVACY-MANIFEST", "Flutter plugins using required-reason APIs were detected but no PrivacyInfo.xcprivacy exists")
        elif privacy_files:
            add(findings, "PASS", "IOS-PRIVACY-MANIFEST", f"Privacy manifest found ({len(privacy_files)} file(s))")
        else:
            add(findings, "WARN", "IOS-PRIVACY-MANIFEST", "No app-level PrivacyInfo.xcprivacy detected; verify whether one is required")
    else:
        add(findings, "WARN", "IOS-TARGET", "No ios/ folder found; skip only if this build is Android-only")

    # Privacy/support surfaces. These are intentionally warnings because the final URL may live outside code.
    searchable = []
    for sub in [root / "lib", root / "docs"]:
        if sub.exists():
            for p in sub.rglob("*"):
                if p.is_file() and p.suffix.lower() in {".dart", ".md", ".txt", ".json", ".yaml", ".yml"}:
                    searchable.append(read_text(p))
    joined = "\n".join(searchable)
    if re.search(r"privacy policy|سياسة الخصوصية", joined, re.I):
        add(findings, "PASS", "PRIVACY-POLICY-SURFACE", "Privacy policy text/link reference found in project sources")
    else:
        add(findings, "WARN", "PRIVACY-POLICY-SURFACE", "Privacy policy could not be found in project sources", "A public reachable privacy policy is required for store submission; keep its contents aligned with actual local/SDK data behavior.")

    if re.search(r"support@|mailto:|الدعم|support", joined, re.I):
        add(findings, "PASS", "SUPPORT-SURFACE", "Support/contact surface detected")
    else:
        add(findings, "WARN", "SUPPORT-SURFACE", "Support/contact surface could not be confirmed")

    if args.json_out:
        print(json.dumps([asdict(x) for x in findings], ensure_ascii=False, indent=2))
    else:
        print("== AdheRa Release Preflight ==")
        print(f"Project: {root}\n")
        for f in findings:
            print(f"[{f.status:4}] {f.id:28} {f.message}")
            if f.detail:
                print(f"       {f.detail}")
        counts = {s: sum(1 for x in findings if x.status == s) for s in ("FAIL", "WARN", "PASS")}
        print(f"\nSummary: {counts['FAIL']} fail, {counts['WARN']} warning, {counts['PASS']} pass")

    return 2 if any(x.status == "FAIL" for x in findings) else 0


if __name__ == "__main__":
    sys.exit(main())

