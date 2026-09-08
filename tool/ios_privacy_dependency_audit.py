#!/usr/bin/env python3
from __future__ import annotations

import json
import plistlib
import re
import sys
from pathlib import Path

SOURCE_EXTS = {".swift", ".m", ".mm", ".h", ".c", ".cc", ".cpp"}
REQUIRED_REASON_SIGNALS = {
    "UserDefaults": re.compile(r"\b(?:UserDefaults|NSUserDefaults)\b"),
    "SystemBootTime": re.compile(r"\b(?:systemUptime|mach_absolute_time|mach_continuous_time)\b"),
    "FileTimestamp": re.compile(r"\b(?:stat|fstat|lstat|getattrlist|getattrlistbulk|fileModificationDate|contentModificationDateKey|creationDateKey)\b"),
    "DiskSpace": re.compile(r"\b(?:volumeAvailableCapacity|volumeAvailableCapacityForImportantUsage|volumeAvailableCapacityForOpportunisticUsage|systemFreeSize|systemSize)\b"),
    "ActiveKeyboard": re.compile(r"\bactiveInputModes\b"),
}

def read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="ignore")
    except Exception:
        return ""

def load_plist(path: Path) -> dict:
    try:
        with path.open("rb") as f:
            x = plistlib.load(f)
        return x if isinstance(x, dict) else {}
    except Exception:
        return {}

def plugin_roots(root: Path):
    dep = root / ".flutter-plugins-dependencies"
    if not dep.exists():
        return []
    try:
        data = json.loads(read(dep))
    except Exception:
        return []

    rows = []
    seen = set()
    for platform in ("ios", "macos"):
        for item in data.get("plugins", {}).get(platform, []):
            name = item.get("name") or "unknown"
            raw = item.get("path") or item.get("rootUri")
            if not raw:
                continue
            key = (name, raw)
            if key in seen:
                continue
            seen.add(key)
            rows.append((name, Path(raw)))
    return rows

def source_signals(base: Path):
    hits = {}
    if not base.exists():
        return hits
    candidates = []
    for sub in ("ios", "darwin", "macos"):
        d = base / sub
        if d.exists():
            candidates.append(d)
    if not candidates:
        candidates = [base]
    for d in candidates:
        for p in d.rglob("*"):
            if not p.is_file() or p.suffix.lower() not in SOURCE_EXTS:
                continue
            text = read(p)
            for name, pat in REQUIRED_REASON_SIGNALS.items():
                if pat.search(text):
                    hits.setdefault(name, []).append(str(p))
    return hits

def summarize_manifest(path: Path):
    d = load_plist(path)
    accessed = d.get("NSPrivacyAccessedAPITypes", [])
    collected = d.get("NSPrivacyCollectedDataTypes", [])
    tracking = d.get("NSPrivacyTracking")
    return d, accessed, collected, tracking

def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    print("== AdheRa iOS Privacy Dependency Audit ==")
    print(f"Project: {root}\n")

    app_manifest = root / "ios/Runner/PrivacyInfo.xcprivacy"
    if app_manifest.exists():
        _, accessed, collected, tracking = summarize_manifest(app_manifest)
        print(f"[APP] {app_manifest.relative_to(root)}")
        print(f"      tracking={tracking!r} collected_entries={len(collected) if isinstance(collected, list) else '?'} accessed_api_entries={len(accessed) if isinstance(accessed, list) else '?'}")
    else:
        print("[APP][FAIL] Runner PrivacyInfo.xcprivacy missing")

    runner_signals = source_signals(root / "ios/Runner")
    if runner_signals:
        print("[APP][VERIFY] Runner native code contains possible Required-Reason API signals:")
        for cat, files in runner_signals.items():
            print(f"      {cat}: {len(files)} file(s)")
    else:
        print("[APP][PASS] No heuristic Required-Reason API signal found in ios/Runner native source")

    plugins = plugin_roots(root)
    print(f"\nResolved Apple-platform Flutter plugins: {len(plugins)}")
    issues = 0

    for name, base in sorted(plugins):
        manifests = sorted(
            [p for p in base.rglob("PrivacyInfo.xcprivacy") if ".git" not in p.parts]
        ) if base.exists() else []
        signals = source_signals(base)

        if manifests:
            print(f"\n[PLUGIN][MANIFEST] {name}")
            for m in manifests:
                d, accessed, collected, tracking = summarize_manifest(m)
                print(f"  - {m}")
                print(f"    tracking={tracking!r} collected_entries={len(collected) if isinstance(collected, list) else '?'} accessed_api_entries={len(accessed) if isinstance(accessed, list) else '?'}")
                if isinstance(accessed, list):
                    for entry in accessed:
                        if not isinstance(entry, dict):
                            continue
                        api_type = entry.get("NSPrivacyAccessedAPIType")
                        reasons = entry.get("NSPrivacyAccessedAPITypeReasons")
                        print(f"      {api_type}: {reasons}")
            if signals:
                print("    source signals:", ", ".join(sorted(signals)))
        else:
            if signals:
                issues += 1
                print(f"\n[PLUGIN][VERIFY] {name} has possible Required-Reason API source signals but no PrivacyInfo.xcprivacy was found")
                print("    signals:", ", ".join(sorted(signals)))
                print(f"    plugin root: {base}")
            else:
                print(f"\n[PLUGIN][NO-SIGNAL] {name}: no manifest found, and no heuristic Required-Reason API signal found")

    pods = root / "ios/Pods"
    pod_manifests = sorted(pods.rglob("PrivacyInfo.xcprivacy")) if pods.exists() else []
    print(f"\nPrivacy manifests present under ios/Pods: {len(pod_manifests)}")

    symlinks = root / "ios/.symlinks/plugins"
    symlink_manifests = sorted(symlinks.rglob("PrivacyInfo.xcprivacy")) if symlinks.exists() else []
    print(f"Privacy manifests present under ios/.symlinks/plugins: {len(symlink_manifests)}")

    print("\nResult:")
    if issues:
        print(f"[VERIFY] {issues} plugin(s) need closer review because source signals were found without a plugin privacy manifest.")
        print("Do not add guessed reason codes to the app manifest. Verify the plugin version/source or update the plugin.")
        return 1
    print("[PASS] No unresolved plugin Required-Reason API manifest gap found by this audit.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())

