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
{
  echo 'import Foundation'
  sed -n '/^enum ELMCommand:/,/^}/p' Transport/Link.swift
  sed -n '/^enum Metric:/,$p' Core/Diagnostics.swift
  cat Core/LiveSession.swift
  sed '/^@MainActor/,$d' Core/Journal.swift
  sed -n '/^extension AdapterLink/,$p' Core/Journal.swift | sed '/    func announce/,/^    }/d'
  sed -n '/^extension LiveSession {/,$p' Views/ParametersView.swift
  sed -n '/^private let faultGuide:/,/^struct FaultResults:/p' Views/LivePanel.swift | sed '$d'
  sed '/^extension URL /d' Tests/Replay/Stub.swift
} > "$tmp/Simulation.swift"
MACOSX_DEPLOYMENT_TARGET=14.0 xcrun --sdk macosx swiftc -swift-version 5 -D JOURNAL_REPLAY \
  -import-objc-header Transport/Signals.h "$tmp/Simulation.swift" Tests/Replay/Survey.swift "$tmp/Signals.o" -o "$tmp/survey"
(cd "$tmp" && ./survey)
