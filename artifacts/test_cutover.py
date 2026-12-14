import unittest

from cutover import check, pair


class Migration(unittest.TestCase):
    def test_no_wildcard_or_partial_transition(self):
        path = "platform-factory/platform-workflows/.github/workflows/"
        old = pair(
            "1",
            "2",
            path + "publish-hello-world.yml@" + "a" * 40,
            adopter="platform-factory",
        )
        new = pair(
            "1", "2", path + "publish.yml@" + "b" * 40, adopter="platform-factory"
        )
        check(new, new)
        check(old, old)
        for tamper in (
            {"uses": old["uses"]},
            {"repositoryId": "3"},
            {"condition": new["condition"] + " || true"},
        ):
            with self.assertRaises(ValueError):
                check(new | tamper, new)
        with self.assertRaises(ValueError):
            pair("1", "2", path + "publish.yml@main", adopter="platform-factory")

    def test_adopter_issuer_exact_owner_and_sha(self):
        path = "example-enterprise/platform-workflows/.github/workflows/"
        pin = path + "publish.yml@" + "b" * 40
        actual = pair("123", "10001", pin, adopter="example-enterprise")
        self.assertIn(
            "assertion.repository_owner=='example-enterprise'", actual["condition"]
        )
        self.assertIn(
            "assertion.job_workflow_sha=='" + "b" * 40 + "'", actual["condition"]
        )
        self.assertIn("assertion.job_workflow_ref=='" + pin + "'", actual["condition"])
        for wrong in (
            pin.replace("example-enterprise", "other"),
            pin.replace("publish.", "publish-hello-world."),
            pin.replace("b" * 40, "0" * 40),
        ):
            with self.assertRaises(ValueError):
                pair("123", "10001", wrong, adopter="example-enterprise")
