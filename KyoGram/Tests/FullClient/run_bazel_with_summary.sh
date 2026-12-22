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
trap 'rm -f -- "$events"' EXIT
status=0
"$bazel" test --build_event_json_file="$events" "$@" || status=$?
{
    printf '\n### Bazel test results (exit %s)\n\n' "$status"
    if ! python3 "$(dirname "$0")/summarize_bazel_tests.py" "$events" "${labels[@]}"; then
        printf 'Could not produce the test summary; see the original log.\n'
    fi
} >> "$GITHUB_STEP_SUMMARY" || echo 'Unable to write the GitHub step summary' >&2
exit "$status"
