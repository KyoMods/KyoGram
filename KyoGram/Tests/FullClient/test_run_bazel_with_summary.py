import os
from pathlib import Path
import subprocess
import tempfile
import unittest

WRAPPER = Path(__file__).with_name("run_bazel_with_summary.sh")


class StepSummaryTests(unittest.TestCase):
    def test_records_test_outcome_and_preserves_exit_code(self):
        for result, status, exit_code in [("PASSED", "Passed", 0), ("FAILED", "Test failed", 3)]:
            with self.subTest(result=result), tempfile.TemporaryDirectory() as d:
                root = Path(d)
                command = root / "fake-bazel"
                command.write_text(
                    "#!/bin/sh\n"
                    "test \"$1\" = test || exit 99\n"
                    "for arg in \"$@\"; do\n"
                    "case \"$arg\" in --build_event_json_file=*) file=${arg#*=};; esac\n"
                    "done\n"
                    "printf '%s\\n' '{\"id\":{\"testSummary\":{\"label\":\"//kyo:chosen\"}},\"testSummary\":{\"overallStatus\":\"" + result + "\",\"logs\":[\"unpublished-private-path\"]}}' > \"$file\"\n"
                    f"exit {exit_code}\n"
                )
                command.chmod(0o755)
                summary = root / "summary.md"
                env = dict(os.environ, GITHUB_STEP_SUMMARY=str(summary), RUNNER_TEMP=d)
                proc = subprocess.run(["bash", str(WRAPPER), str(command), "--jobs=2", "//kyo:chosen", "//kyo:missing"], env=env)
                self.assertEqual(proc.returncode, exit_code)
                content = summary.read_text()
                self.assertIn(f"| `//kyo:chosen` | {status} |", content)
                self.assertIn("| `//kyo:missing` | No result |", content)
                self.assertNotIn("unpublished-private-path", content)
                self.assertEqual(list(root.glob("kyogram-bep.*")), [])

    def test_only_pre_command_connection_timeout_is_retried_once(self):
        fatal = "FATAL: couldn't connect to server (4821) after 120 seconds."
        # (output, exit, emitted BEP, retry exit, expected calls, final exit)
        cases = [
            (fatal, 37, False, 0, 2, 0),
            (fatal, 37, False, 3, 2, 3),
            (fatal, 37, False, 37, 2, 37),
            (fatal, 37, True, 0, 1, 37),
            (fatal, 3, False, 0, 1, 3),
            ("FATAL: other internal error", 37, False, 0, 1, 37),
            ("test fixture output: " + fatal, 37, False, 0, 1, 37),
        ]
        for message, code, with_event, second_code, calls, expected in cases:
            with self.subTest(case=(message, code, with_event, second_code)), tempfile.TemporaryDirectory() as d:
                root = Path(d)
                command = root / "fake-bazel"
                command.write_text(
                    "#!/bin/sh\n"
                    'printf "call\\n" >> "$RUNNER_TEMP/calls"\n'
                    'if [ "$(wc -l < "$RUNNER_TEMP/calls")" -gt 1 ]; then\n'
                    '  printf "%s\\n" "$MESSAGE" >&2; exit "$SECOND_CODE"\n'
                    "fi\n"
                    'if [ "$EMIT_EVENT" = yes ]; then\n'
                    '  for arg in "$@"; do case "$arg" in --build_event_json_file=*) '
                    'printf "%s" "event" > "${arg#*=}";; esac; done\n'
                    "fi\n"
                    'printf "%s\\n" "$MESSAGE" >&2; exit "$FIRST_CODE"\n'
                )
                command.chmod(0o755)
                env = dict(os.environ, GITHUB_STEP_SUMMARY=str(root / "summary.md"), RUNNER_TEMP=d,
                           MESSAGE=message, FIRST_CODE=str(code), SECOND_CODE=str(second_code),
                           EMIT_EVENT="yes" if with_event else "no")
                proc = subprocess.run(["bash", str(WRAPPER), str(command), "//kyo:chosen"],
                                      env=env, capture_output=True, text=True)
                self.assertEqual(proc.returncode, expected, proc.stderr)
                self.assertEqual(len((root / "calls").read_text().splitlines()), calls)
                self.assertIn(f"(exit {expected})", (root / "summary.md").read_text())
                self.assertIn(message, proc.stderr + proc.stdout)
                self.assertEqual(list(root.glob("kyogram-*")), [])

if __name__ == "__main__":
    unittest.main()
