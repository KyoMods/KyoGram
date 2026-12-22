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


if __name__ == "__main__":
    unittest.main()
