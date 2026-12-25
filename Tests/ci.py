"""Run one share of the functional UI and accessibility tests, locally or on CI."""

import json
import os
from pathlib import Path
import subprocess
import sys


def select_tests(plan, shard, count):
    if plan["errors"] or not 1 <= shard <= count:
        raise ValueError(f"Invalid test plan or shard {shard}/{count}: {plan['errors']}")
    all_tests = sorted(
        test["identifier"].removesuffix("()")
        for value in plan["values"] for test in value["enabledTests"]
    )
    # Leave the benchmark and frame/scene workloads for the full release run.
    tests = [name for name in all_tests if not name.endswith(
        ("/testPerformanceBudgets", "/testGardenStaysLightToDraw", "At120")
    )]
    if len(tests) < count or len(set(tests)) != len(tests):
        raise ValueError("Expected at least one distinct test per shard")
    return tests[shard - 1::count]


def main(shard, count):
    temp = Path(os.environ["RUNNER_TEMP"])
    plan = temp / "tests.json"
    results = temp / "GettingBetter.xcresult"
    os.environ["TEST_RUNNER_GARDEN_FUZZ_SEED"] = os.environ["GARDEN_FUZZ_SEED"]
    os.environ["TEST_RUNNER_GARDEN_SKIP_TIMING"] = "1"
    device = os.environ.get("GARDEN_SIMULATOR_ID")
    target = f"id={device}" if device else "name=iPhone 17 Pro,OS=latest"
    build = [
        "xcodebuild", "-scheme", "GettingBetter", "-configuration", "Release",
        "-destination", f"platform=iOS Simulator,{target}",
        "-parallel-testing-enabled", "NO",
        "-derivedDataPath", os.environ.get("REVIEW_DERIVED_DATA", str(temp / "SimulatorBuild")),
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
