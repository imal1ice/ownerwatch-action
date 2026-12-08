#!/usr/bin/env bash
# run-with-retry.sh against a stand-in ownerwatch: exit 2 is tried once more, anything else is final,
# and only the last run's output is passed on, byte for byte.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d)
cat > "$T/ownerwatch" <<'STUB'
#!/usr/bin/env bash
n=$(cat "$COUNT" 2>/dev/null || echo 0); n=$((n+1)); echo "$n" > "$COUNT"
if [ "$n" -le "${FAIL_TIMES:-0}" ]; then echo "partial output that must not be kept"; echo "error: could not read chain state" >&2; exit 2; fi
printf 'line one\n\nline three\n\n'; exit "${FINAL_RC:-0}"
STUB
chmod +x "$T/ownerwatch"
check() {   # fail_times final_rc want_exit want_runs want_notices
  rm -f "$T/count"; rc=0
  PATH="$T:$PATH" COUNT="$T/count" OWNERWATCH_RETRY_WAIT=0 FAIL_TIMES="$1" FINAL_RC="$2" "$here/run-with-retry.sh" probe x > "$T/out" 2> "$T/err" || rc=$?
  runs=$(cat "$T/count"); notices=$(grep -c '::notice::' "$T/err" || true)
  if [ "$rc" != "$3" ] || [ "$runs" != "$4" ] || [ "$notices" != "$5" ]; then
    echo "FAIL fail_times=$1 final_rc=$2: exit $rc (want $3), runs $runs (want $4), notices $notices (want $5)"; exit 1
  fi
  if [ "$rc" != 2 ]; then printf 'line one\n\nline three\n\n' | cmp -s - "$T/out" || { echo "FAIL output changed"; exit 1; }; fi
}
check 0 0 0 1 0     # works first time
check 1 0 0 2 1     # one failed read, then fine
check 2 0 2 2 1     # two failed reads: still an error
check 0 1 1 1 0     # a mismatch is an answer, not a failed read
check 1 1 1 2 1     # a failed read, then a mismatch
echo "retry: ok"
