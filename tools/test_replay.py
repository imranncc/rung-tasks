import json
import unittest
from pathlib import Path
from replay import replay


class TraceChecks(unittest.TestCase):
    def case(self, name):
        path = Path(__file__).resolve().parents[1] / "examples" / "traces" / (name + ".json")
        fixture = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(replay(fixture["events"]), fixture["expect"])
        for control in fixture["controls"]:
            if control["expect"] == "invalid":
                with self.assertRaises(ValueError):
                    replay(control["events"])
            else:
                self.assertEqual(replay(control["events"]), control["expect"])

    def test_local(self):
        self.case("local")

    def test_export(self):
        self.case("export")

    def test_receive(self):
        self.case("receive")

    def test_outbox(self):
        self.case("outbox")

    def test_simultaneous(self):
        self.case("simultaneous")

    def test_overwrite(self):
        self.case("overwrite")

    def test_relaunch(self):
        self.case("relaunch")

    def test_observer(self):
        self.case("observer")

    def test_schema(self):
        self.case("schema")

    def test_blocked_completion(self):
        self.case("blocked_completion")

    def test_witness(self):
        self.case("witness")

    def test_undo(self):
        self.case("undo")

    def test_partial(self):
        self.case("partial")

    def test_transport(self):
        self.case("transport")

    def test_catchup(self):
        self.case("catchup")

    def test_lane(self):
        self.case("lane")

    def test_resend(self):
        self.case("resend")

    def test_retry(self):
        self.case("retry")

    def test_cancel(self):
        self.case("cancel")

    def test_scope(self):
        self.case("scope")

    def test_recovery(self):
        self.case("recovery")

    def test_queue(self):
        self.case("queue")

    def test_failure(self):
        self.case("failure")

    def test_timeout_seed(self):
        self.case("timeout_seed")

    def test_reminders(self):
        self.case("reminders")

    def test_delivered(self):
        self.case("delivered")

    def test_restore(self):
        self.case("restore")

    def test_roll(self):
        self.case("roll")

    def test_expiry(self):
        self.case("expiry")

    def test_ticket(self):
        self.case("ticket")

    def test_capture(self):
        self.case("capture")

    def test_batch(self):
        self.case("batch")

    def test_sandbox(self):
        self.case("sandbox")

    def test_retain(self):
        self.case("retain")

    def test_isolation(self):
        self.case("isolation")

    def test_receipt(self):
        self.case("receipt")

    def test_offline_retry(self):
        self.case("offline_retry")
