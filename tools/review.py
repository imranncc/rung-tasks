"""Run every fixture and counterexample with strict result types."""
import json
from pathlib import Path
from replay import replay


def compare(case):
    expected = case["expect"]
    try:
        result = replay(case["events"])
    except ValueError:
        return expected == "invalid"
    return type(result) is type(expected) and result == expected


def review(folder):
    paths = sorted(folder.glob("*.json"))
    if not paths:
        raise ValueError("no examples")
    total = 0
    for path in paths:
        fixture = json.loads(path.read_text(encoding="utf-8"))
        if not fixture["controls"] or not compare(fixture):
            raise ValueError(path.stem)
        for i, control in enumerate(fixture["controls"], 1):
            if not compare(control):
                raise ValueError(f"{path.stem} control {i}")
            total += 1
    return len(paths), total


if __name__ == "__main__":
    examples, controls = review(Path(__file__).resolve().parents[1] / "examples" / "traces")
    print(f"{examples} traces and {controls} controls passed")
