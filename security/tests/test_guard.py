import unittest

from guard import review


def plan(mode, actions, kind="google_project"):
    return {
        "variables": {
            "managed": {"value": mode == "managed"},
            "security_project_id": {"value": "example-security"},
        },
        "resource_changes": [
            {
                "type": kind,
                "address": "protected",
                "mode": "managed",
                "change": {"actions": actions},
            }
        ],
    }


class Custody(unittest.TestCase):
    def test_platform_retirement_and_independent_custody(self):
        for mode in ("supplied", "managed"):
            pins = {
                "project": "example-security",
                "mode": mode,
                "security_writer": True,
            }
            kind = (
                "google_logging_folder_sink" if mode == "supplied" else "google_project"
            )
            self.assertEqual(
                review(plan(mode, ["create"], kind), **pins), ["protected"]
            )
            self.assertEqual(review(plan(mode, ["no-op"], kind), **pins), [])
            for actions in [
                ["delete"],
                ["create", "delete"],
                ["delete", "create"],
                ["forget"],
            ]:
                with self.assertRaises(PermissionError):
                    review(plan(mode, actions, kind), **pins)
            with self.assertRaises(PermissionError):
                review(
                    plan(mode, ["create"], kind), **dict(pins, security_writer=False)
                )
            with self.assertRaises(ValueError):
                review(plan(mode, ["create"], kind), **dict(pins, project="different"))
            print(
                mode,
                "retirement diff: protected resource retained, ordinary writer denied",
            )

    def test_supplied_project_never_managed(self):
        with self.assertRaises(PermissionError):
            review(
                plan("supplied", ["update"]),
                project="example-security",
                mode="supplied",
                security_writer=True,
            )
