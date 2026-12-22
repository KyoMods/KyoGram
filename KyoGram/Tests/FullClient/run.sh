#!/usr/bin/env bash
# From the repository root, after the loginless build configuration is prepared.
set -euo pipefail
: "${KYO_BAZEL:?Set KYO_BAZEL to the pinned Bazel executable}"
: "${KYO_VISUAL_SIM:?Set KYO_VISUAL_SIM to a freshly created, booted KyoGramVisual-* iPhone simulator UDID}"

# Never select "booted" or an existing developer simulator. This suite is for initial launch only.
python3 - "$KYO_VISUAL_SIM" <<'PY'
import json
import subprocess
import sys
import uuid

udid = str(uuid.UUID(sys.argv[1])).lower()
devices = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]
if not any(
    ".iOS-" in runtime
    and device["udid"].lower() == udid
    and device["name"].startswith("KyoGramVisual-")
    and ".iPhone-" in device.get("deviceTypeIdentifier", "")
    and device["state"] == "Booted"
    for runtime, entries in devices.items() for device in entries
):
    raise SystemExit("Full-client tests require the booted disposable KyoGramVisual-* iPhone")
PY

unset REUSE_GLOBAL_SIMULATOR
exec bash "$(dirname "$0")/run_bazel_with_summary.sh" "$KYO_BAZEL" \
    --ios_multi_cpus=sim_arm64 --local_test_jobs=1 --jobs=3 \
    --//Telegram:disableProvisioningProfiles --define=wr_engine_jsc=1 \
    --repository_cache="$HOME/astrogram-repository-cache" \
    --nocache_test_results --test_output=errors \
    --test_arg="--destination=platform=ios_simulator,id=$KYO_VISUAL_SIM" \
    //KyoGram/Tests/FullClient:LoggedOutUITests
