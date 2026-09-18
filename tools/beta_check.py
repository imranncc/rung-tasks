import json
import sys
from pathlib import Path


def check(record):
    number = record.get("app")
    if not isinstance(number, str) or not number.isascii() or not number.isdigit():
        raise ValueError("Expected a numeric build string")
    if any(record.get(target) != number for target in ("share", "widget")):
        raise ValueError("Extension build mismatch")
    return "matched"


if __name__ == "__main__":
    print(check(json.loads(Path(sys.argv[1]).read_text())))
