#!/usr/bin/env bash
# Report only the explicit test labels in GitHub's summary. Never upload raw BEP.
# Usage: run_bazel_with_summary.sh /path/to/bazel <test options and //targets>
set -euo pipefail
bazel="$1"
shift
if [[ -z "${GITHUB_STEP_SUMMARY:-}" ]]; then
    exec "$bazel" test "$@"
fi
labels=()
for arg in "$@"; do
    if [[ "$arg" == //* ]]; then labels+=("$arg"); fi
done
if [[ ${#labels[@]} -eq 0 ]]; then
    echo "Expected at least one explicit Bazel test label" >&2
    exit 2
fi
events="$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/kyogram-bep.XXXXXXXX")"
# Stream the original console output; keep only the precise pre-command fatal diagnostic.
startup_marker=""
trap 'rm -f -- "$events" ${startup_marker:+"$startup_marker"}' EXIT
startup_marker="$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/kyogram-startup.XXXXXXXX")"
set +e
"$bazel" test --build_event_json_file="$events" "$@" 2>&1 \
    | tee -a /dev/stderr \
    | LC_ALL=C grep -Ex "FATAL: couldn't connect to server \([0-9]+\) after 120 seconds\." > "$startup_marker"
pipeline_status=("${PIPESTATUS[@]}")
set -e
status="${pipeline_status[0]}"
# No invocation events means Bazel never started analysis or tests. Do not retry
# test failures, arbitrary internal errors, or a failure to observe the output.
if [[ "$status" == 37 && "${pipeline_status[1]}" == 0 && "${pipeline_status[2]}" == 0 && -s "$startup_marker" && ! -s "$events" ]]; then
    echo "Bazel did not connect to its server before test startup; retrying once." >&2
    status=0
    "$bazel" test --build_event_json_file="$events" "$@" || status=$?
fi
{
    printf '\n### Bazel test results (exit %s)\n\n' "$status"
    if ! python3 "$(dirname "$0")/summarize_bazel_tests.py" "$events" "${labels[@]}"; then
        printf 'Could not produce the test summary; see the original log.\n'
    fi
} >> "$GITHUB_STEP_SUMMARY" || echo 'Unable to write the GitHub step summary' >&2
exit "$status"
