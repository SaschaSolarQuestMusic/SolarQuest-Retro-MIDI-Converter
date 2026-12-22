#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
for test in tempo sid_trace; do
    "${CXX:-c++}" -std=c++17 "Tests/test_$test.cpp" -o "$temp/$test"
    "$temp/$test"
done
for file in *.command *.sh Tests/*.command Tests/*.sh; do bash -n "$file"; done
python3 -m compileall -q Paket.py Tests
python3 Tests/test_icon.py
python3 Tests/test_credits.py
