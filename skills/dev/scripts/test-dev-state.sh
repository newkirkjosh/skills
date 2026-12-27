#!/usr/bin/env bash
# Offline routing fixtures; git and gh pass deny-write fakes, and any wt call fails.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
status=0
python3 -I "$here/test-dev-state.py" "$here/dev-state.sh" || status=$?
python3 -I "$here/test-dev-state-real.py" "$here/dev-state.sh" || status=$?
exit "$status"
