"""Run one disjoint share of the Release UI suite on a GitHub-hosted Mac."""

import json
import os
from pathlib import Path
import subprocess
import sys


def select_tests(plan, shard, count):
    if plan["errors"] or not 1 <= shard <= count:
        raise ValueError(f"Invalid test plan or shard {shard}/{count}: {plan['errors']}")
    tests = sorted(
        test["identifier"].removesuffix("()")
        for value in plan["values"] for test in value["enabledTests"]
    )
    if len(tests) < count or len(set(tests)) != len(tests):
        raise ValueError("Expected at least one distinct test per shard")
    return tests[shard - 1::count]


def main(shard, count):
    temp = Path(os.environ["RUNNER_TEMP"])
    plan = temp / "tests.json"
    results = temp / "GettingBetter.xcresult"
    os.environ["TEST_RUNNER_GARDEN_FUZZ_SEED"] = os.environ["GARDEN_FUZZ_SEED"]
    os.environ["TEST_RUNNER_GARDEN_SKIP_TIMING"] = "1"
    # The app's first build phase also runs all model and fuzz checks on every Mac.
    build = [
        "xcodebuild", "-scheme", "GettingBetter", "-configuration", "Release",
        "-destination", "platform=iOS Simulator,name=iPhone 17 Pro,OS=latest",
        "-parallel-testing-enabled", "NO", "-derivedDataPath", str(temp / "SimulatorBuild"),
    ]
    subprocess.run(["xcodebuild", "-version"], check=True)
    subprocess.run([*build, "build-for-testing"], check=True)
    # Discover compiled tests so a newly added test is included without a workflow edit.
    run = [*build, "test-without-building"]
    subprocess.run([
        *run, "-enumerate-tests", "-test-enumeration-style", "flat",
        "-test-enumeration-format", "json", "-test-enumeration-output-path", str(plan),
    ], check=True)
    tests = select_tests(json.loads(plan.read_text()), shard, count)
    print(f"Shard {shard}/{count}, {len(tests)} tests", *tests, sep="\n", flush=True)
    subprocess.run([
        *run, "-resultBundlePath", str(results), *[f"-only-testing:{test}" for test in tests],
    ], check=True)
    summary = json.loads(subprocess.check_output([
        "xcrun", "xcresulttool", "get", "test-results", "summary", "--path", str(results),
    ]))
    if summary["passedTests"] != len(tests):
        sys.exit(f"Expected {len(tests)} passing tests, got {summary['passedTests']}")


if __name__ == "__main__":
    main(int(sys.argv[1]), int(sys.argv[2]))
