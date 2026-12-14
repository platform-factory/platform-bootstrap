import unittest

from cutover import check, pair


class Migration(unittest.TestCase):
    def test_no_wildcard_or_partial_transition(self):
        path = "platform-factory/platform-workflows/.github/workflows/"
        old = pair("1", "2", path + "publish-hello-world.yml@" + "a" * 40)
        new = pair("1", "2", path + "publish.yml@" + "b" * 40)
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
            pair("1", "2", path + "publish.yml@main")
