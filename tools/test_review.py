import unittest
from review import compare


class ResultChecks(unittest.TestCase):
    def test_boolean_is_not_count(self):
        case = {"events": [["outbox", "phone"]], "expect": False}
        self.assertFalse(compare(case))

    def test_boolean_is_not_revision(self):
        case = {"events": [["save", "mac", "lens", True]], "expect": "invalid"}
        self.assertTrue(compare(case))

    def test_wrong_control_fails(self):
        case = {"events": [["outbox", "mac"]], "expect": "invalid"}
        self.assertFalse(compare(case))
