"""Compare fictional installation observations. No host, device or service calls."""
import json
import sys
from pathlib import Path
from beta_check import check


def assess(record):
    if type(record) is not dict or set(record) != {"before", "candidate", "observed", "after"}:
        raise ValueError("unexpected record")
    before, candidate = record["before"], record["candidate"]
    if not all(type(x) is dict for x in (before, candidate)):
        raise ValueError("build records")
    if check(before) != "installed":
        raise ValueError("missing baseline")
    phase = check(candidate)
    if int(candidate["app"]) <= int(before["app"]):
        raise ValueError("expected a newer build")
    observed = record["observed"]
    if phase != "installed":
        if observed is not None or record["after"] is not None:
            raise ValueError("premature observation")
        return "waiting-" + phase
    if type(observed) is not dict or set(observed) != {"app", "share", "widget"}:
        raise ValueError("check three installed targets")
    if any(observed[k] != candidate[k] for k in observed):
        return "stop-build-mismatch"
    return "targets-match"


if __name__ == "__main__":
    try:
        result = assess(json.loads(Path(sys.argv[1]).read_text(encoding="utf-8")))
    except (IndexError, OSError, ValueError, TypeError):
        sys.exit("Invalid fictional upgrade record")
    print(result)
    sys.exit(0 if result == "targets-match" else 1)
