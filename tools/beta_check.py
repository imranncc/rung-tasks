import json
import sys
from pathlib import Path


def check(record):
    number = record.get("app")
    if not isinstance(number, str) or not number.isascii() or not number.isdigit():
        raise ValueError("Expected a numeric build string")
    if any(record.get(target) != number for target in ("share", "widget")):
        raise ValueError("Extension build mismatch")
    phases = ("validated", "uploaded", "processed", "assigned", "installed")
    if set(record) != {"app", "share", "widget", *phases}:
        raise ValueError("Unexpected or missing fields")
    state = "matched"
    pending = False
    for key in phases:
        value = record[key]
        if type(value) is not bool or (value and pending):
            raise ValueError("Invalid evidence sequence at " + key)
        if value:
            state = key
        else:
            pending = True
    return state


if __name__ == "__main__":
    print(check(json.loads(Path(sys.argv[1]).read_text())))
