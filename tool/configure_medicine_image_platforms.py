#!/usr/bin/env python3
"""Configure iOS photo-library disclosure for medication images."""

from __future__ import annotations

import plistlib
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]
INFO_PLIST = PROJECT_ROOT / "ios" / "Runner" / "Info.plist"
USAGE_DESCRIPTION = (
    "AdheRaly lets you choose a medication photo that stays privately on "
    "this device."
)


def main() -> None:
    if not INFO_PLIST.exists():
        raise SystemExit(
            "ios/Runner/Info.plist was not found. Run this script from the "
            "complete Flutter project after copying the update files."
        )

    with INFO_PLIST.open("rb") as source:
        values = plistlib.load(source)
    values["NSPhotoLibraryUsageDescription"] = USAGE_DESCRIPTION
    with INFO_PLIST.open("wb") as destination:
        plistlib.dump(values, destination, sort_keys=False)
    print("Configured iOS photo-library usage description.")
    print("Android requires no additional image-picker configuration.")


if __name__ == "__main__":
    main()
