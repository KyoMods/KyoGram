#!/usr/bin/env python3
"""Print a small Markdown test summary from a local Bazel JSON event stream.

Only explicitly requested targets and recognized statuses are emitted. Keep
the original build log for compiler errors; never upload the raw event stream.
"""
import argparse
import json
from pathlib import Path

TEST_STATUS = {
    "PASSED": "Passed",
    "FLAKY": "Flaky",
    "TIMEOUT": "Test timed out",
    "FAILED": "Test failed",
    "INCOMPLETE": "Incomplete test",
    "REMOTE_FAILURE": "Remote execution failed",
    "FAILED_TO_BUILD": "Failed to build",
    "TOOL_HALTED_BEFORE_TESTING": "Tool stopped before testing",
}
SLOT_STATUS = ("testSummary", "targetCompleted")


def collect(lines, labels):
    records = {label: {} for label in labels}
    malformed = False
    for line in lines:
        if not line.strip():
            continue
        try:
            event = json.loads(line)
        except ValueError:
            malformed = True
            continue
        if not isinstance(event, dict) or not isinstance(event.get("id"), dict):
            continue
        for slot in SLOT_STATUS:
            key = event["id"].get(slot)
            if not isinstance(key, dict):
                continue
            label = key.get("label")
            if not isinstance(label, str) or label not in records:
                continue
            configuration = key.get("configuration")
            config_id = configuration.get("id", "") if isinstance(configuration, dict) else ""
            if not isinstance(config_id, str):
                continue
            state = records[label].setdefault(config_id, {})
            if "aborted" in event:
                state[slot] = "Aborted"
            elif slot == "testSummary" and isinstance(event.get(slot), dict):
                status = event[slot].get("overallStatus")
                if isinstance(status, str) and status in TEST_STATUS:
                    state[slot] = TEST_STATUS[status]
            elif slot == "targetCompleted" and isinstance(event.get("completed"), dict):
                # Protobuf JSON may omit the false default.
                state[slot] = "Built; no test result" if event["completed"].get("success") is True else "Failed to build"
    return {
        label: sorted({state.get("testSummary", state.get("targetCompleted", "No result"))
                       for state in configs.values()} or {"No result"})
        for label, configs in records.items()
    }, malformed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("event_file", type=Path)
    parser.add_argument("targets", nargs="+")
    args = parser.parse_args()
    if any(not label.startswith("//") or any(c in label for c in ("`", "|", "\n", "\r")) for label in args.targets):
        parser.error("targets must be literal Bazel labels")
    try:
        with args.event_file.open(encoding="utf-8", errors="replace") as stream:
            statuses, malformed = collect(stream, args.targets)
    except FileNotFoundError:
        print("No Bazel test event file was produced. Check the job log.")
        return
    print("| Target | Observed result |\n| --- | --- |")
    for label, results in statuses.items():
        print(f"| `{label}` | {', '.join(results)} |")
    if malformed:
        print("\nSome events could not be decoded; missing results are not passes.")


if __name__ == "__main__":
    main()
