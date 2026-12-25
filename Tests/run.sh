#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
TMPDIR_TESTS="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_TESTS"' EXIT
OUT="$TMPDIR_TESTS/toamax-tests"
SOURCES=(
  Sources/Localization.swift
  Sources/Model.swift
  Sources/DropCardModel.swift
  Sources/DownloadEngine.swift
  Sources/XService.swift
)
if [ -f Sources/TikTokService.swift ]; then
  SOURCES+=(Sources/TikTokService.swift)
fi
swiftc -O -sdk "$(xcrun --show-sdk-path)" \
  "${SOURCES[@]}" Tests/main.swift -o "$OUT"
"$OUT"
