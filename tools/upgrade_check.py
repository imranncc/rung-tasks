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
    state = record["after"]
    if type(state) is not dict or set(state) != {"scope", "rows", "pending"}:
        raise ValueError("missing store observation")
    if state["scope"] != "shared":
        return "stop-store-scope"
    rows = state["rows"]
    if type(rows) is not list or any(type(r) is not dict or set(r) != {"id", "done", "stamp"}
                                     or type(r["done"]) is not bool or type(r["stamp"]) is not int
                                     or r["id"] not in ("lens", "dome") for r in rows):
        raise ValueError("fixture rows")
    if len(rows) != 2 or {r["id"]: (r["done"], r["stamp"]) for r in rows} != {
        "lens": (True, 100), "dome": (False, 0)
    }:
        return "stop-store-drift"
    if state["pending"] != ["dome~60"]:
        return "stop-reminders"
    return "fixture-preserved"


if __name__ == "__main__":
    try:
        result = assess(json.loads(Path(sys.argv[1]).read_text(encoding="utf-8")))
    except (IndexError, OSError, ValueError, TypeError):
        sys.exit("Invalid fictional upgrade record")
    print(result)
    sys.exit(0 if result == "fixture-preserved" else 1)
