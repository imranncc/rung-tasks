"""Replay synthetic observations. This module never opens the application store."""
import json
import sys
from pathlib import Path


def replay(events):
    """Apply a finite trace in observation order. Return a public status only."""
    if type(events) is not list or not events or len(events) > 256:
        raise ValueError("trace length")
    state = {}
    for event in events:
        if type(event) is not list or not event or type(event[0]) is not str:
            raise ValueError("event format")
        action, *args = event
        operation = OPERATIONS.get(action)
        if operation is None:
            raise ValueError("unknown action")
        handler, signature = operation
        if len(signature) != len(args):
            raise ValueError("event shape")
        for value, rule in zip(args, signature):
            if rule is int:
                if type(value) is not int or not 0 <= value <= 2**31 - 1:
                    raise ValueError("integer range")
            elif type(value) is not str or value not in rule:
                raise ValueError("unknown label")
        state["result"] = handler(state, *args)
    return state["result"]


DEVICES = ("phone", "mac")
TASKS = ("lens", "dome", "chart")
OPERATIONS = {}


def operation(name, *signature):
    def register(handler):
        OPERATIONS[name] = handler, signature
        return handler
    return register


@operation("save", DEVICES, TASKS, int)
def save(s, device, task, revision):
    if not revision:
        raise ValueError("revision")
    key = device, task
    if revision <= s.setdefault("local", {}).get(key, 0):
        return "stale"
    previous = s["local"].get(key)
    marker = s.get("completion", {}).get(key)
    stamp = None
    if marker and marker[0] == previous:
        stamp = marker[1]
    elif previous and s.get("received", {}).get(key) == previous:
        stamp = s.get("payload", {}).get(task)
    if stamp:
        s.setdefault("completion", {})[key] = revision, stamp
    s["local"][key] = revision
    s.setdefault("pending", {})[key] = revision
    return "local-only"


def _base_export(s, device, task, revision):
    key = device, task
    if s.get("pending", {}).get(key) != revision:
        return "unmatched"
    existing = s.setdefault("remote", {}).get(task)
    if existing and existing[1] >= revision:
        return "conflict"
    s["remote"][task] = key[0], revision
    del s["pending"][key]
    return "exported"


@operation("receive", DEVICES, TASKS, int)
def receive(s, device, task, revision):
    if s.get("stores") and scope(s) != "comparable":
        return "blocked-scope"
    if s.get("network", {}).get(device) == "down":
        return "offline"
    remote = s.get("remote", {}).get(task)
    if remote is None or remote[1] != revision or remote[0] == device:
        return "unconfirmed"
    key = device, task
    if key in s["pending"]:
        return "conflict"
    if s["local"].get(key, 0) >= revision:
        return "already-seen"
    s["local"][key] = revision
    s.setdefault("received", {})[key] = revision
    if s.get("payload", {}).get(task):
        silence(s, device, task)
    else:
        restore(s, device, task)
    return "received"


@operation("outbox", DEVICES)
def outbox(s, device):
    return sum(owner == device for owner, _ in s.get("pending", {}))


@operation("inspect", TASKS)
def inspect(s, task):
    pending = [d for d in DEVICES if (d, task) in s.get("pending", {})]
    if len(pending) == 2:
        return "diverged"
    remote = s.get("remote", {}).get(task)
    if pending and remote and remote[0] != pending[0]:
        if s.get("received", {}).get((pending[0], task)) != remote[1]:
            return "diverged"
    if pending:
        return "unsent"
    if not remote:
        return "absent"
    return "matched" if all(s["local"].get((d, task)) == remote[1] for d in DEVICES) else "awaiting-peer"


def guarded_export(s, device, task, revision):
    if inspect(s, task) == "diverged":
        return "conflict"
    return _base_export(s, device, task, revision)


@operation("restart", DEVICES)
def restart(s, device):
    for name in ("local", "pending", "received"):
        rows = [[d, task, rev] for (d, task), rev in s.get(name, {}).items()]
        restored = json.loads(json.dumps(rows))
        s[name] = {(d, task): rev for d, task, rev in restored}
    s.get("watching", {}).pop(device, None)
    s.get("waits", {}).pop(device, None)
    return "reopened"


@operation("watch", DEVICES)
def watch(s, device):
    s.setdefault("watching", {})[device] = True
    return "watching"


@operation("drain", DEVICES, TASKS)
def drain(s, device, task):
    if not s.get("watching", {}).get(device):
        return "observer-absent"
    revision = s.get("pending", {}).get((device, task))
    if revision is None:
        return "idle"
    return publish(s, device, task, revision)


ENV = ("development", "production")


@operation("field", ENV, ("flag", "stamp"), ("boolean", "date", "text"))
def field(s, environment, column, kind):
    s.setdefault("schema", {}).setdefault(environment, {})[column] = kind
    return schema(s, environment)


@operation("schema", ENV)
def schema(s, environment):
    table = s.get("schema", {}).get(environment, {})
    for name, expected in (("flag", "boolean"), ("stamp", "date")):
        if table.get(name) != expected:
            return "check-" + name
    return "ready"


@operation("complete", DEVICES, TASKS, int, int)
def complete(s, device, task, revision, stamp):
    key = device, task
    if key not in s.get("local", {}) or not stamp:
        return "invalid-completion"
    if save(s, device, task, revision) == "stale":
        return "stale"
    s.setdefault("completion", {})[key] = revision, stamp
    silence(s, device, task)
    return "completed-locally"


@operation("publish", DEVICES, TASKS, int)
@operation("export", DEVICES, TASKS, int)
def publish(s, device, task, revision):
    if s.get("stores") and scope(s) != "comparable":
        return "blocked-scope"
    if s.get("network", {}).get(device) == "down":
        return "offline"
    marker = s.get("completion", {}).get((device, task))
    if marker and marker[0] == revision and schema(s, s.get("stores", {}).get(device, (None, "production"))[1]) != "ready":
        return "partial-failure"
    result = guarded_export(s, device, task, revision)
    if result == "exported":
        s.setdefault("payload", {})[task] = marker[1] if marker and marker[0] == revision else None
    return result


@operation("witness", DEVICES, TASKS, int, ("open", "done"), int)
def witness(s, device, task, revision, flag, stamp):
    key = device, task
    remote = s.get("remote", {}).get(task)
    if not remote or remote[0] == device or remote[1] != revision:
        return "no-peer"
    if s.get("received", {}).get(key) != revision or s["local"].get(key) != revision:
        return "unread"
    if inspect(s, task) != "matched":
        return "superseded"
    payload = s.get("payload", {})
    if task not in payload:
        return "no-payload"
    expected = payload[task]
    return "verified" if (flag, stamp) == (("done", expected) if expected else ("open", 0)) else "mismatch"


@operation("undo", DEVICES, TASKS, int)
def undo(s, device, task, revision):
    key = device, task
    if not s.get("payload", {}).get(task) or inspect(s, task) != "matched":
        return "not-synchronized"
    if save(s, device, task, revision) != "local-only":
        return "stale"
    s.get("completion", {}).pop(key, None)
    restore(s, device, task)
    return "reopened-locally"


@operation("flush", DEVICES)
def flush(s, device):
    snapshot = list(s.get("pending", {}).items())
    outcomes = [publish(s, d, t, rev) for (d, t), rev in snapshot if d == device]
    if not outcomes:
        return "idle"
    if all(value == "exported" for value in outcomes):
        return "complete"
    return "partial" if "exported" in outcomes else "blocked"


@operation("network", DEVICES, ("up", "down"))
def network(s, device, status):
    s.setdefault("network", {})[device] = status
    return status


@operation("catchup", DEVICES, TASKS)
def catchup(s, device, task):
    remote = s.get("remote", {}).get(task)
    if not remote:
        return "no-record"
    return receive(s, device, task, remote[1])


DIRECTIONS = ("send", "receive")


@operation("event", DEVICES, DIRECTIONS, int, ("ok", "quota", "schema", "running"))
def event(s, device, direction, time, outcome):
    lane = s.setdefault("lanes", {}).setdefault((device, direction), {})
    if outcome == "running":
        return "unfinished"
    if time < lane.get("end", -1) or (lane.get("end") == time and lane.get("error") and outcome == "ok"):
        return "ignored"
    lane["end"] = time
    lane["error"] = None if outcome == "ok" else outcome
    if outcome == "ok":
        lane["success"] = time
    return outcome


@operation("health", DEVICES, DIRECTIONS)
def health(s, device, direction):
    lane = s.get("lanes", {}).get((device, direction), {})
    return lane.get("error") or ("ok" if "success" in lane else "unknown")


@operation("resend", DEVICES)
def resend(s, device):
    if s.get("network", {}).get(device) == "down":
        return "offline"
    if s.get("stores") and scope(s) != "comparable":
        return "verify-stores"
    if health(s, device, "receive") != "ok":
        return "need-import"
    if health(s, device, "send") not in ("ok", "unknown"):
        return "send-error"
    if any(inspect(s, t) == "diverged" for t in TASKS):
        return "review-conflict"
    return "review-only"


@operation("wait", DEVICES, int)
def wait(s, device, now):
    if device in s.setdefault("waits", {}):
        return "busy"
    lane = s.get("lanes", {}).get((device, "send"), {})
    s["waits"][device] = now, lane.get("end", -1)
    return "waiting"


@operation("poll", DEVICES, int)
def poll(s, device, now):
    pending = s.get("waits", {}).get(device)
    if not pending:
        return "no-wait"
    start, previous = pending
    if now < start:
        raise ValueError("clock")
    lane = s.get("lanes", {}).get((device, "send"), {})
    end = lane.get("end", -1)
    if end > previous and start <= end <= min(now, start + 30):
        result = "failed" if lane["error"] else "export-observed"
    elif now - start >= 30:
        result = "timeout"
    else:
        return "waiting"
    del s["waits"][device]
    return result


@operation("cancel", DEVICES)
def cancel(s, device):
    return "stopped-waiting" if s.get("waits", {}).pop(device, None) else "idle"


@operation("store", DEVICES, ("local", "shared", "fallback"), ENV)
def store(s, device, mode, environment):
    stores = s.setdefault("stores", {})
    if stores.get(device) == (mode, environment):
        return "configured"
    if device in stores or s.get("local"):
        raise ValueError("start a new trace")
    stores[device] = mode, environment
    return "configured"


@operation("scope")
def scope(s):
    stores = s.get("stores", {})
    if len(stores) != len(DEVICES):
        return "unknown"
    if any(mode != "shared" for mode, env in stores.values()):
        return "isolated"
    return "comparable" if len(set(stores.values())) == 1 else "environment-split"


@operation("diagnose", DEVICES, TASKS)
def diagnose(s, device, task):
    if scope(s) != "comparable":
        return "verify-stores"
    if s.get("network", {}).get(device) == "down":
        return "reconnect"
    if inspect(s, task) == "diverged":
        return "preserve-both"
    if (device, task) in s.get("pending", {}):
        return "inspect-send"
    return "check-receiver"


@operation("probe", DEVICES, ("present", "unknown"), int)
def probe(s, device, status, count):
    readings = s.setdefault("probes", {})
    prior = readings.get(device)
    if status == "unknown":
        if count:
            raise ValueError("unknown count")
        readings.pop(device, None)
        return "unavailable"
    readings[device] = count
    if prior is None:
        return "baseline"
    if prior == count:
        return "unchanged"
    return "draining" if count < prior else "growing"


@operation("cause", DEVICES, ("schema", "quota", "network", "unknown"))
def cause(s, device, reason):
    ledger = s.setdefault("causes", {}).setdefault(device, {})
    ledger[reason] = ledger.get(reason, 0) + 1
    return "counted"


@operation("summary", DEVICES)
def summary(s, device):
    ledger = s.get("causes", {}).get(device, {})
    return " ".join(f"{key}={ledger[key]}" for key in sorted(ledger)) or "none"


@operation("bootstrap", DEVICES, int, int)
def bootstrap(s, device, started, now):
    if now < started:
        raise ValueError("clock")
    lane = s.get("lanes", {}).get((device, "receive"), {})
    if started <= lane.get("success", -1) <= min(now, started + 8):
        return "imported"
    return "fallback" if now >= started + 8 else "waiting"


@operation("rung", DEVICES, TASKS, int, int)
def rung(s, device, task, due, offset):
    if not due:
        raise ValueError("due")
    alarms = s.setdefault("alarms", {})
    key = device, task
    if key not in alarms or alarms[key][0] != due:
        alarms[key] = due, set()
    alarms[key][1].add(offset)
    return "scheduled"


@operation("window", DEVICES, int, int)
def window(s, device, now, budget):
    candidates = [(due - offset, task, offset)
                  for (d, task), (due, offsets) in s.get("alarms", {}).items()
                  if d == device for offset in offsets if due - offset > now]
    return " ".join(f"{task}@{fire}" for fire, task, _ in sorted(candidates)[:min(budget, 60)]) or "empty"


@operation("deliver", DEVICES, TASKS, int)
def deliver(s, device, task, when):
    alarm = s.get("alarms", {}).get((device, task))
    if not alarm or alarm[0] - when not in alarm[1]:
        return "unexpected"
    s.setdefault("delivered", set()).add((device, task, when))
    return "visible"


def silence(s, device, task):
    key = device, task
    old = s.get("alarms", {}).pop(key, None)
    if old:
        s.setdefault("suppressed", {})[key] = old
    s["delivered"] = {row for row in s.get("delivered", set()) if row[:2] != key}


@operation("visible", DEVICES)
def visible(s, device):
    return sum(d == device for d, task, when in s.get("delivered", set()))


def restore(s, device, task):
    key = device, task
    old = s.get("suppressed", {}).pop(key, None)
    if old:
        s.setdefault("alarms", {}).setdefault(key, old)


@operation("roll", DEVICES, TASKS, int)
def roll(s, device, task, next_due):
    key = device, task
    prior = s.get("alarms", {}).get(key)
    if not prior or next_due <= prior[0]:
        return "no-advance"
    silence(s, device, task)
    s["alarms"][key] = next_due, prior[1]
    s["suppressed"].pop(key, None)
    return "advanced"


@operation("tick", TASKS, int)
def tick(s, task, time):
    s.setdefault("ticks", {})[task] = time
    return "checked"


@operation("shown", ("list", "widget", "hidden"), int)
def shown(s, surface, time):
    period = {"list": 700, "widget": 4000, "hidden": 0}[surface]
    return " ".join(sorted(t for t, start in s.get("ticks", {}).items()
                           if 0 <= time - start < period)) or "none"


@operation("expire", TASKS, int, int)
def expire(s, task, ticket, now):
    if s.get("ticks", {}).get(task) != ticket:
        return "superseded"
    if now < ticket + 700:
        return "early"
    del s["ticks"][task]
    return "expired"


@operation("capture", DEVICES)
def capture(s, device):
    s.setdefault("capture", set()).add(device)
    return "requested"


@operation("activate", DEVICES)
def activate(s, device):
    requests = s.setdefault("capture", set())
    if device not in requests:
        return "no-sheet"
    requests.remove(device)
    return "add-sheet"


@operation("share", int, int)
def share(s, offered, loaded):
    if loaded > offered:
        raise ValueError("unexpected item")
    if not loaded:
        return "close-empty"
    return "review-missing" if loaded < offered else "fresh-draft"

















if __name__ == "__main__":
    try:
        fixture = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
        result = replay(fixture["events"])
        print(result)
        sys.exit(0 if result == fixture["expect"] else 1)
    except (IndexError, OSError, ValueError, TypeError, KeyError):
        sys.exit("Invalid trace")
