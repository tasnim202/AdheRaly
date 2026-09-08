#!/usr/bin/env python3
from __future__ import annotations

import json
import plistlib
import re
import sys
from pathlib import Path

def read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="ignore")
    except Exception:
        return ""

def load_plist(path: Path) -> dict:
    try:
        with path.open("rb") as f:
            value = plistlib.load(f)
        return value if isinstance(value, dict) else {}
    except Exception:
        return {}

def manifest_permissions(path: Path) -> set[str]:
    text = read(path)
    return set(re.findall(r'<uses-permission[^>]+android:name=["\']([^"\']+)["\']', text))

def plugin_manifests(root: Path):
    dep = root / ".flutter-plugins-dependencies"
    if not dep.exists():
        return []
    try:
        data = json.loads(read(dep))
    except Exception:
        return []
    out = []
    for item in data.get("plugins", {}).get("android", []):
        raw = item.get("path") or item.get("rootUri")
        if not raw:
            continue
        base = Path(raw)
        for rel in ("android/src/main/AndroidManifest.xml", "android/AndroidManifest.xml"):
            p = base / rel
            if p.exists():
                out.append(p)
                break
    return out

def status(label: str, finding_id: str, text: str):
    print(f"[{label:<13}] {finding_id:<36} {text}")

def main() -> int:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    pub = read(root / "pubspec.yaml")
    dart = "\n".join(read(p) for p in (root / "lib").rglob("*.dart")) if (root / "lib").exists() else ""

    print("== AdheRa High / Medium Triage v2 ==")
    print(f"Project: {root}\n")

    privacy_path = root / "ios/Runner/PrivacyInfo.xcprivacy"
    privacy = load_plist(privacy_path)
    collected = privacy.get("NSPrivacyCollectedDataTypes")
    tracking = privacy.get("NSPrivacyTracking")
    accessed = privacy.get("NSPrivacyAccessedAPITypes")

    network_deps = [
        "http:",
        "dio:",
        "firebase_",
        "supabase",
        "sentry",
        "amplitude",
        "mixpanel",
        "appsflyer",
        "facebook_app_events",
        "graphql",
        "web_socket",
        "socket_io",
    ]
    present_network_deps = [x for x in network_deps if x.lower() in pub.lower()]
    direct_network_signals = [
        r"\bhttp\.(get|post|put|delete|patch)\s*\(",
        r"\bDio\s*\(",
        r"\bFirebase\w*",
        r"\bSupabase\b",
        r"\bSentry\b",
        r"\bAmplitude\b",
        r"\bMixpanel\b",
    ]
    network_code_hits = [pat for pat in direct_network_signals if re.search(pat, dart)]

    if collected == [] and tracking is False and not present_network_deps and not network_code_hits:
        status(
            "REVIEWED",
            "APPLE-PRIVACY-NUTRITION-LABELS",
            "App manifest declares zero collected data and no tracking; no app-side network/analytics SDK signal detected. This matches the current offline/local-data design.",
        )
    else:
        detail = [
            f"collected={collected!r}",
            f"tracking={tracking!r}",
        ]
        if present_network_deps:
            detail.append("network/analytics deps: " + ", ".join(present_network_deps))
        if network_code_hits:
            detail.append("network code signals detected")
        status("REVIEW", "APPLE-PRIVACY-NUTRITION-LABELS", "; ".join(detail))

    if accessed == []:
        status(
            "VERIFY",
            "APPLE-REQUIRED-REASON-APIS",
            "App-level Required-Reason API list is empty. This is valid only if Runner code itself uses none; every third-party SDK/plugin must declare its own required-reason APIs. Run tool/ios_privacy_dependency_audit.py.",
        )
    else:
        status(
            "REVIEW",
            "APPLE-REQUIRED-REASON-APIS",
            f"App-level manifest contains {len(accessed) if isinstance(accessed, list) else '?'} accessed API entries; confirm reasons match actual Runner use.",
        )

    manifests = [root / "android/app/src/main/AndroidManifest.xml"] + plugin_manifests(root)
    perms = set()
    for m in manifests:
        if m.exists():
            perms |= manifest_permissions(m)

    runtime_sensitive = {
        "android.permission.READ_CONTACTS",
        "android.permission.WRITE_CONTACTS",
        "android.permission.GET_ACCOUNTS",
        "android.permission.READ_SMS",
        "android.permission.RECEIVE_SMS",
        "android.permission.SEND_SMS",
        "android.permission.READ_CALL_LOG",
        "android.permission.WRITE_CALL_LOG",
        "android.permission.ACCESS_FINE_LOCATION",
        "android.permission.ACCESS_COARSE_LOCATION",
        "android.permission.RECORD_AUDIO",
        "android.permission.CAMERA",
        "android.permission.READ_MEDIA_IMAGES",
        "android.permission.READ_MEDIA_VIDEO",
        "android.permission.READ_EXTERNAL_STORAGE",
        "android.permission.MANAGE_EXTERNAL_STORAGE",
    }
    actual_sensitive = sorted(perms & runtime_sensitive)
    notification_perm = "android.permission.POST_NOTIFICATIONS" in perms
    strings = read(root / "lib/l10n/app_strings.dart").lower()
    has_notification_context = (
        ("notification" in strings or "الإشعار" in strings or "الإشعارات" in strings)
        and "requestPermissionsAndSynchronize" in dart
    )

    if not actual_sensitive and notification_perm and has_notification_context:
        status(
            "REVIEWED",
            "ANDROID-RUNTIME-PERMISSIONS",
            "Only notification-permission flow detected; reminders ask in context. No broad sensitive-data runtime permission detected.",
        )
    elif not actual_sensitive:
        status(
            "REVIEWED",
            "ANDROID-RUNTIME-PERMISSIONS",
            "No broad sensitive-data runtime permissions detected in app/plugin manifests.",
        )
    else:
        status("ACTION", "ANDROID-RUNTIME-PERMISSIONS", "Sensitive runtime permissions detected: " + ", ".join(actual_sensitive))

    gradle = read(root / "android/app/build.gradle.kts") + "\n" + read(root / "android/app/build.gradle")
    explicit_r8 = bool(re.search(r"(isMinifyEnabled|minifyEnabled)\s*=?\s*true", gradle))
    if explicit_r8:
        status("PASS", "ANDROID-R8-OPTIMIZATION-MISSING", "Release Gradle explicitly enables shrinking/optimization.")
    else:
        status(
            "FUTURE",
            "ANDROID-R8-OPTIMIZATION-MISSING",
            "Not a September 2026 blocker. Revisit Google code optimization before the February 2027 threshold.",
        )

    swift_files = [p for p in (root / "ios").rglob("*.swift") if "Pods" not in p.parts] if (root / "ios").exists() else []
    swift_content = "\n".join(read(p) for p in swift_files)
    native_ui_signals = bool(re.search(r"\b(SwiftUI|UIImageView|UIButton|UIViewController|Image\s*\()", swift_content))
    if not native_ui_signals:
        status(
            "MANUAL",
            "APPLE-ACCESSIBILITY-VOICEOVER",
            "Upstream rule is native Swift/UIKit-oriented; AdheRa UI is Flutter. Validate VoiceOver/TalkBack on real devices.",
        )
    else:
        status(
            "REVIEW",
            "APPLE-ACCESSIBILITY-VOICEOVER",
            "Native iOS UI signals detected; inspect native labels plus Flutter semantics.",
        )

    status(
        "MANUAL",
        "APPLE-ACCESSIBILITY-HAPTICS",
        "No requirement says every tap needs haptics. Keep haptics optional; manually test interaction/accessibility.",
    )
    status(
        "MANUAL",
        "APPLE-2.3-AGE-RATING-2026",
        "Complete the current App Store Connect age-rating questionnaire; source code cannot prove this.",
    )
    status(
        "SUPERSEDED",
        "GOOGLE-12-TESTER-RULE",
        "The 12-testers/14-days rule is for qualifying new Personal accounts. AdheRa's health-app production path requires an Organization account, so resolve account type first.",
    )
    status(
        "BLOCKER",
        "GOOGLE-HEALTH-ACCOUNT-TYPE",
        "Google Play requires Health/Medical apps to use an Organization account; organization onboarding requires D-U-N-S verification.",
    )

    print("\nInterpretation:")
    print("- Critical code gate: cleared if release_compliance.sh reports no unwaived critical blocker.")
    print("- App Privacy data collection: current offline/local design is consistent with zero app-side collection, assuming no hidden SDK telemetry.")
    print("- Required-Reason APIs: must be verified per plugin/SDK, not papered over in the app manifest.")
    print("- Android notification permission: reviewed.")
    print("- R8: future work.")
    print("- Accessibility and age rating: manual release checks.")
    print("- Google Play account type: current external blocker.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())

