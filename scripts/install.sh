#!/bin/bash
# Builds Mullion (see scripts/build.sh for signing) and installs it in /Applications. Quits a running
# Mullion first and opens the new one afterwards.
#
#   scripts/install.sh
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/build.sh

if pgrep -xq Mullion; then
  osascript -e 'tell application id "io.target1m.mullion" to quit' || true
  for _ in $(seq 1 50); do pgrep -xq Mullion || break; sleep 0.1; done
fi
rm -rf /Applications/Mullion.app
ditto build/Mullion.app /Applications/Mullion.app
echo "Installed /Applications/Mullion.app"
open /Applications/Mullion.app
