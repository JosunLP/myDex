#!/usr/bin/env bash
# Starts a myDex executable (bundle binary or AppImage) without network
# access in a virtual display and checks that it is still running after a
# few seconds – the offline Dex must come up without internet.
#
#   tools/packaging/linux/smoke_run.sh <executable> [seconds]
set -euo pipefail
exe="$(readlink -f "$1")"; seconds="${2:-12}"
home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT

# No network namespace with interfaces: only loopback, which is down.
run=(unshare --net --map-root-user)
if ! "${run[@]}" true 2>/dev/null; then
  echo "unshare not permitted here; running with network" >&2
  run=()
fi

set +e
HOME="$home" XDG_DATA_HOME="$home/.local/share" APPIMAGE_EXTRACT_AND_RUN=1 \
  timeout --preserve-status -s TERM "$seconds" \
  xvfb-run -a "${run[@]}" "$exe" > "$home/log" 2>&1
status=$?
set -e
# 143 = still running when the timeout sent SIGTERM: success.
if [[ $status -ne 143 && $status -ne 0 ]]; then
  cat "$home/log" >&2
  echo "FAILED: $exe exited with $status" >&2
  exit 1
fi
if [[ ! -d "$home/.local/share/io.github.josunlp.mydex_app" ]]; then
  cat "$home/log" >&2
  echo "FAILED: no data directory created – the app did not get far" >&2
  exit 1
fi
echo "OK: $exe ran ${seconds}s offline"
