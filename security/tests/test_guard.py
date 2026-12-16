import unittest

from guard import review

PROJECT = "example-security"


def plan(mode, actions, kind="google_project"):
    destination = "pf-audit" if mode == "managed" else "audit-events"
    after = {
        "google_project": {
            "project_id": PROJECT,
            "deletion_policy": "PREVENT",
            "auto_create_network": False,
        },
        "google_logging_folder_sink": {
            "destination": f"logging.googleapis.com/projects/{PROJECT}/locations/us-central1/buckets/{destination}",
            "folder": "123456",
            "include_children": True,
            "intercept_children": False,
        },
        "google_logging_project_bucket_config": {
            "location": "us-central1",
            "project": PROJECT,
            "bucket_id": destination,
            "retention_days": 365,
            "locked": False,
        },
        "google_storage_bucket": {
            "project": PROJECT,
            "name": PROJECT + "-pf-audit",
            "force_destroy": False,
            "public_access_prevention": "enforced",
            "uniform_bucket_level_access": True,
            "retention_policy": [{"is_locked": False, "retention_period": "220752000"}],
        },
    }[kind]
    return {
        "variables": {
            "managed": {"value": mode == "managed"},
            "security_project_id": {"value": PROJECT},
            "log_sources": {"value": {"folder": "123456", "location": "us-central1"}},
            "archive": {"value": True},
            "retention": {"value": {"audit": {"searchDays": 365, "totalDays": 2555}}},
            "supplied_destinations": {
                "value": {"audit": {"bucket": "audit-events", "archive": "audit-store"}}
            },
        },
        "resource_changes": [
            {
                "type": kind,
                "index": "audit",
                "name": "copy",
                "address": "protected",
                "mode": "managed",
                "change": {"actions": actions, "after": after},
            }
        ],
    }


class Custody(unittest.TestCase):
    def test_target_and_lock_values_must_be_known_and_safe(self):
        for kind, key, replacement in (
            ("google_project", "project_id", "other-project"),
            ("google_project", "deletion_policy", "DELETE"),
            ("google_logging_project_bucket_config", "locked", True),
            ("google_logging_project_bucket_config", "retention_days", 1),
            ("google_storage_bucket", "force_destroy", True),
            (
                "google_storage_bucket",
                "retention_policy",
                [{"is_locked": True, "retention_period": "220752000"}],
            ),
        ):
            with self.subTest(kind=kind, field=key):
                item = plan("managed", ["update"], kind)
                pins = {"project": PROJECT, "mode": "managed", "security_writer": True}
                self.assertEqual(review(item, **pins), ["protected"])
                change = item["resource_changes"][0]["change"]
                change["after_unknown"] = {key: True}
                with self.assertRaises(PermissionError):
                    review(item, **pins)
                change["after_unknown"] = {}
                change["after"][key] = replacement
                with self.assertRaises(PermissionError):
                    review(item, **pins)

    def test_sink_cannot_redirect_or_intercept(self):
        for mode in ("managed", "supplied"):
            pins = {"project": PROJECT, "mode": mode, "security_writer": True}
            for edits in (
                {
                    "destination": "logging.googleapis.com/projects/other/locations/us-central1/buckets/pf-audit"
                },
                {"folder": "654321"},
                {"intercept_children": True},
                {"include_children": False},
                {"disabled": True},
                {"exclusions": [{"name": "missing"}]},
            ):
                with self.subTest(mode=mode, change=edits):
                    item = plan(mode, ["update"], "google_logging_folder_sink")
                    item["resource_changes"][0]["change"]["after"].update(edits)
                    with self.assertRaises(PermissionError):
                        review(item, **pins)
            sink = plan(mode, ["create"], "google_logging_folder_sink")
            row = sink["resource_changes"][0]
            row["name"] = "archive"
            archive = PROJECT + "-pf-audit" if mode == "managed" else "audit-store"
            row["change"]["after"]["destination"] = "storage.googleapis.com/" + archive
            self.assertEqual(review(sink, **pins), ["protected"])
            row["change"]["after"]["destination"] = "storage.googleapis.com/other"
            with self.assertRaises(PermissionError):
                review(sink, **pins)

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
