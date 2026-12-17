#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
swiftc -frontend -parse App/*.swift Core/*.swift Transport/*.swift Views/*.swift Island/*.swift
{
 echo 'import Foundation'
 echo 'typealias LocalizedStringResource = String'
 sed -n '/^enum ELMCommand:/,/^}/p' Transport/Link.swift
 sed -n '/^enum Metric:/,$p' Core/Diagnostics.swift
 cat Core/LiveSession.swift
 sed '/^@MainActor/,$d; /import AVFoundation/d' Core/Journal.swift
 sed -n '/^extension AdapterLink/,$p' Core/Journal.swift | sed '/    func announce/,/^    }/d'
 sed -n '/^extension LiveSession {/,$p' Views/ParametersView.swift
 sed -n '/^private let faultGuide:/,/^struct FaultResults:/p' Views/LivePanel.swift | sed '$d'
 cat Tests/Replay/Stub.swift
} > "$tmp/Models.swift"
cc -std=c11 -c Transport/Signals.c -o "$tmp/Signals.o"
swiftc -swift-version 5 -D JOURNAL_REPLAY -import-objc-header Transport/Signals.h "$tmp/Models.swift" Tests/Replay/main.swift "$tmp/Signals.o" -o "$tmp/replay"
(cd "$tmp" && ./replay)
swiftc -swift-version 5 -D JOURNAL_REPLAY -import-objc-header Transport/Signals.h "$tmp/Models.swift" Tests/Replay/Survey.swift "$tmp/Signals.o" -o "$tmp/survey"
(cd "$tmp" && ./survey)
set -eu
{
echo 'import Foundation
typealias LocalizedStringResource = String
@propertyWrapper struct Published<T> { var wrappedValue:T }
protocol ObservableObject {}
@MainActor class Shim:Channel {
 var event: ((LinkEvent)->Void)?
 func start(_ endpoint:Endpoint?) {}
 func write(_ data:Data) {}
 func close() {}
}
typealias WiFiChannel = Shim
typealias BLEChannel = Shim
extension URL { static var applicationSupportDirectory: URL { URL(fileURLWithPath:"/tmp") } }'
sed -n '/^enum Endpoint:/,$p' Core/Diagnostics.swift
sed '/import Combine/d' Transport/Link.swift Core/MonitorModel.swift
cat Core/LiveSession.swift
sed '/^@MainActor/,$d; /import AVFoundation/d' Core/Journal.swift
sed -n '/^extension AdapterLink/,$p' Core/Journal.swift | sed '/    func announce/,/^    }/c\    func announce(_ key:String) {}'
} >"$tmp/LinkCheck.swift"
swiftc -typecheck -swift-version 5 -import-objc-header Transport/ELM.h "$tmp/LinkCheck.swift"
