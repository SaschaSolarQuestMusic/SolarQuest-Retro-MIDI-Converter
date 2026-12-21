#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
/bin/bash Installieren.command --dmg
if [[ -z "${CI:-}" ]]; then open "$PWD/Build"; fi
