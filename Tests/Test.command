#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
xcrun --sdk macosx swiftc -swift-version 5 -parse-as-library -typecheck -target "$(uname -m)-apple-macosx15.0" App/RetroApp.swift
/bin/bash BuildEngine.sh "$temp/retro-engine"
python3 Tests/test_engine.py "$temp/retro-engine" --require-sid
xcrun clang++ -std=c++17 Tests/test_sid_trace.cpp -o "$temp/sid-trace"
"$temp/sid-trace"
python3 Tests/test_monitor.py "$temp/retro-engine"
python3 Tests/test_auto.py "$temp/retro-engine"
python3 Tests/test_meters.py "$temp/retro-engine"
python3 Tests/test_stems.py "$temp/retro-engine"
xcrun clang++ -std=c++17 Tests/test_tempo.cpp -o "$temp/tempo"
"$temp/tempo"
python3 Tests/test_rates.py "$temp/retro-engine"
python3 Tests/test_grid.py
python3 Tests/test_endpoints.py "$temp/retro-engine"
