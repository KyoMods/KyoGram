import json
import unittest

from summarize_bazel_tests import collect


class BazelTestSummaryTests(unittest.TestCase):
    def test_prefers_test_summary_and_distinguishes_build_failure(self):
        def event(kind, label, body, config="simulator"):
            payload = "completed" if kind == "targetCompleted" else kind
            return json.dumps({"id": {kind: {"label": label, "configuration": {"id": config}}}, payload: body})

        passed, failed, missing = "//kyo:passed", "//kyo:failed", "//kyo:missing"
        events = [
            event("testSummary", passed, {"overallStatus": "PASSED", "logs": ["unused private path"]}),
            event("targetCompleted", passed, {"success": True}),
            event("targetCompleted", failed, {}),
            event("testSummary", "//kyo:other", {"overallStatus": "PASSED"}),
            "{ truncated",
        ]
        self.assertEqual(collect(events, [passed, failed, missing]), ({
            passed: ["Passed"], failed: ["Failed to build"], missing: ["No result"],
        }, True))
        events.append(event("testSummary", passed, {"overallStatus": "FAILED"}, config="second"))
        self.assertEqual(collect(events, [passed])[0], {passed: ["Passed", "Test failed"]})

    def test_abort_without_result_cannot_look_like_a_pass(self):
        paused = "//kyo:aborted"
        self.assertEqual(collect([
            json.dumps({"id": {"testSummary": {"label": paused}}, "aborted": {"reason": "USER_INTERRUPTED"}})
        ], [paused]), ({paused: ["Aborted"]}, False))


if __name__ == "__main__":
    unittest.main()
