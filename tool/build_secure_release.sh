#!/usr/bin/env bash
set -euo pipefail

PROJECT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT"

TARGET="${1:-android}"
VERSION="$(awk '/^version:/ {print $2; exit}' pubspec.yaml | tr '+/' '__')"
STAMP="$(date +%Y%m%d-%H%M%S)"
SYMBOL_ROOT="${ADHERA_SYMBOL_DIR:-$HOME/AdheRa-release-symbols}/${VERSION}-${STAMP}"
mkdir -p "$SYMBOL_ROOT"
chmod 700 "$SYMBOL_ROOT" 2>/dev/null || true

case "$TARGET" in
  android|aab)
    mkdir -p "$SYMBOL_ROOT/android"
    flutter build appbundle --release \
      --obfuscate \
      --split-debug-info="$SYMBOL_ROOT/android"
    echo "AAB: $PROJECT/build/app/outputs/bundle/release/app-release.aab"
    echo "Symbols: $SYMBOL_ROOT/android"
    ;;
  apk)
    mkdir -p "$SYMBOL_ROOT/android"
    flutter build apk --release \
      --obfuscate \
      --split-debug-info="$SYMBOL_ROOT/android"
    echo "APK: $PROJECT/build/app/outputs/flutter-apk/app-release.apk"
    echo "Symbols: $SYMBOL_ROOT/android"
    ;;
  ios|ipa)
    mkdir -p "$SYMBOL_ROOT/ios"
    flutter build ipa --release \
      --obfuscate \
      --split-debug-info="$SYMBOL_ROOT/ios"
    echo "IPA output: $PROJECT/build/ios/ipa"
    echo "Symbols: $SYMBOL_ROOT/ios"
    ;;
  *)
    echo "Usage: $0 [android|aab|apk|ios|ipa]" >&2
    exit 2
    ;;
esac

echo "IMPORTANT: Back up the matching symbol directory; it is needed to symbolize obfuscated crash traces."
