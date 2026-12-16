#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# Reuse production models without loading SwiftUI, CoreBluetooth or a vehicle.
{
  echo 'import Foundation'
  sed -n '/^enum ELMCommand:/,/^}/p' Transport/Link.swift
  sed -n '/^enum Metric:/,$p' Core/Diagnostics.swift
  sed '/^extension AdapterLink/,$d' Core/LiveSession.swift
  sed '/^@MainActor/,$d' Core/Journal.swift
} > "$tmp/Models.swift"
xcrun --sdk macosx clang -std=c11 -c Transport/Signals.c -o "$tmp/Signals.o"
MACOSX_DEPLOYMENT_TARGET=14.0 xcrun --sdk macosx swiftc -swift-version 5 -D JOURNAL_REPLAY \
  -import-objc-header Transport/Signals.h "$tmp/Models.swift" Tests/Replay/main.swift "$tmp/Signals.o" -o "$tmp/replay"
(cd "$tmp" && ./replay)
