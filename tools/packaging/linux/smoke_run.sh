#!/usr/bin/env bash
# Starts a myDex executable (bundle binary or AppImage) without network
# access in a virtual display and checks that it is still running after a
# few seconds – the offline Dex must come up without internet.
#
#   tools/packaging/linux/smoke_run.sh <executable> [seconds]
#
# SMOKE_HOME=<dir> runs in that home directory and keeps it (to check a real
# user profile); otherwise a temporary home is used and removed.
set -euo pipefail
exe="$(readlink -f "$1")"; seconds="${2:-12}"
if [[ -n "${SMOKE_HOME:-}" ]]; then
  home="$SMOKE_HOME"
  log="$(mktemp)"
  trap 'rm -f "$log"' EXIT
else
  home="$(mktemp -d)"
  log="$home/log"
  trap 'rm -rf "$home"' EXIT
fi

# No network namespace with interfaces: only loopback, which is down.
run=(unshare --net --map-root-user)
# Without isolation the check would prove nothing: fail instead.
if ! "${run[@]}" true 2>/dev/null; then
  echo "FAILED: no network namespace (unshare --net) here – cannot prove an offline start" >&2
  exit 1
fi

set +e
start=$SECONDS
HOME="$home" XDG_DATA_HOME="$home/.local/share" APPIMAGE_EXTRACT_AND_RUN=1 \
  timeout --preserve-status -s TERM "$seconds" \
  xvfb-run -a "${run[@]}" "$exe" > "$log" 2>&1
status=$?
elapsed=$((SECONDS - start))
set -e
# 143 = still running when the timeout sent SIGTERM: success. 0 is only
# accepted when the app ran until the timeout and then exited cleanly on
# TERM – an early clean exit is a failed start.
if [[ $status -ne 143 && $status -ne 0 ]]; then
  cat "$log" >&2
  echo "FAILED: $exe exited with $status" >&2
  exit 1
fi
if (( elapsed < seconds - 1 )); then
  cat "$log" >&2
  echo "FAILED: $exe ended after ${elapsed}s, before the ${seconds}s check" >&2
  exit 1
fi
if [[ ! -d "$home/.local/share/io.github.josunlp.mydex_app" ]]; then
  cat "$log" >&2
  echo "FAILED: no data directory created – the app did not get far" >&2
  exit 1
fi
echo "OK: $exe ran ${seconds}s offline"
