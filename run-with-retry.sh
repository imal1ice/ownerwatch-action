#!/usr/bin/env bash
# Run ownerwatch with the given arguments and pass its output and exit code through.
# Exit 2 means a read failed: a rate limit, or a block one backend of the endpoint has not seen yet. Nothing was
# established about the contracts either way, so it is run once more after a pause. Any other exit code is final.
set -uo pipefail
wait_s="${OWNERWATCH_RETRY_WAIT:-20}"
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
rc=0
ownerwatch "$@" > "$tmp" || rc=$?
if [ "$rc" -eq 2 ]; then
  echo "::notice::ownerwatch could not read the chain (exit 2). Trying once more in ${wait_s} seconds." >&2
  sleep "$wait_s"
  rc=0
  ownerwatch "$@" > "$tmp" || rc=$?
fi
cat "$tmp"
exit "$rc"
