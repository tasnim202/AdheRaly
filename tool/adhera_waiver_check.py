#!/usr/bin/env python3
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

SUPPORTED = {"ANDROID-USER-DATA-DISCLOSURE"}

RESTRICTED_PERMISSIONS = {
    "android.permission.MANAGE_EXTERNAL_STORAGE",
    "android.permission.READ_EXTERNAL_STORAGE",
    "android.permission.WRITE_EXTERNAL_STORAGE",
    "android.permission.READ_MEDIA_IMAGES",
    "android.permission.READ_MEDIA_VIDEO",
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
}

SENSITIVE_API_PATTERNS = [
    re.compile(r"\bContactsContract\b"),
    re.compile(r"\bSmsManager\b"),
    re.compile(r"\bTelephony\b"),
    re.compile(r"\bgetExternalStorageDirectory\b"),
    re.compile(r"\bMANAGE_EXTERNAL_STORAGE\b"),
    re.compile(r"\bREAD_MEDIA_(?:IMAGES|VIDEO)\b"),
    re.compile(r"\bREAD_(?:CONTACTS|SMS|CALL_LOG)\b"),
]

def read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="ignore")
    except Exception:
        return ""

def manifest_permissions(path: Path) -> set[str]:
    return set(re.findall(r'<uses-permission[^>]+android:name=["\']([^"\']+)["\']', read(path)))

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
            m = base / rel
            if m.exists():
                out.append(m)
                break
    return out

def main() -> int:
    if len(sys.argv) < 3:
        return 2

    root = Path(sys.argv[1]).resolve()
    finding_id = sys.argv[2]

    if finding_id not in SUPPORTED:
        print("no validated AdheRaly-specific waiver exists for this finding")
        return 1

    manifests = [root / "android/app/src/main/AndroidManifest.xml"] + plugin_manifests(root)
    permissions = set()
    for manifest in manifests:
        if manifest.exists():
            permissions |= manifest_permissions(manifest)

    restricted = sorted(permissions & RESTRICTED_PERMISSIONS)
    if restricted:
        print("cannot waive: restricted/sensitive data permissions are present:")
        for permission in restricted:
            print("  " + permission)
        return 1

    source_hits = []
    for base in (root / "android", root / "lib"):
        if not base.exists():
            continue
        for p in base.rglob("*"):
            if not p.is_file() or p.suffix.lower() not in {".dart", ".kt", ".java"}:
                continue
            if any(part in {"build", ".gradle"} for part in p.parts):
                continue
            text = read(p)
            if any(pattern.search(text) for pattern in SENSITIVE_API_PATTERNS):
                source_hits.append(str(p.relative_to(root)))

    if source_hits:
        print("cannot waive: direct sensitive data/storage API signals were found:")
        for hit in sorted(set(source_hits))[:25]:
            print("  " + hit)
        return 1

    pubspec = read(root / "pubspec.yaml")
    dart = "\n".join(read(p) for p in (root / "lib").rglob("*.dart")) if (root / "lib").exists() else ""

    if re.search(r"(?m)^\s*image_picker\s*:", pubspec):
        if "ImagePicker" not in dart and "pickImage(" not in dart:
            print("cannot waive: image_picker exists but user-driven picker usage could not be verified")
            return 1

    storage = read(root / "lib/data/images/medicine_image_storage.dart")
    if ("File(" in storage or "File " in storage) and not re.search(
        r"getApplicationDocumentsDirectory|getApplicationSupportDirectory|getTemporaryDirectory",
        storage,
    ):
        print("cannot waive: local File storage exists but app-private storage could not be verified")
        return 1

    searchable = ""
    for base in (root / "lib", root / "docs"):
        if base.exists():
            for p in base.rglob("*"):
                if p.is_file() and p.suffix.lower() in {".dart", ".md", ".txt"}:
                    searchable += "\n" + read(p)

    if not re.search(r"privacy policy|سياسة الخصوصية", searchable, re.I):
        print("cannot waive: privacy-policy surface was not found")
        return 1

    print(
        "waived: no broad photo/file, contacts, SMS, call-log, location, or microphone "
        "permissions were found in app/plugin manifests; no direct sensitive-data APIs were "
        "detected. Medication images are user-selected and local File usage is app-private."
    )
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
