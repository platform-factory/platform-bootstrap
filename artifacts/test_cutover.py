import json
import unittest

from cutover import check, pair, unique


class Migration(unittest.TestCase):
    def test_no_wildcard_or_partial_transition(self):
        path = "platform-factory/platform-workflows/.github/workflows/"
        old = pair(
            "1",
            "2",
            path + "publish-hello-world.yml@" + "a" * 40,
            adopter="platform-factory",
            provider="legacy-preview",
        )
        new = pair(
            "1",
            "2",
            path + "publish.yml@" + "b" * 40,
            adopter="platform-factory",
            provider="openbao",
        )
        check(new, new)
        check(old, old)
        for tamper in (
            {"uses": old["uses"]},
            {"repositoryId": "3"},
            {"provider": "gcp-kms"},
            {"condition": new["condition"] + " || true"},
        ):
            with self.assertRaises(ValueError):
                check(new | tamper, new)
        with self.assertRaises(ValueError):
            pair(
                "1",
                "2",
                path + "publish.yml@main",
                adopter="platform-factory",
                provider="gcp-kms",
            )

    def test_adopter_issuer_exact_owner_and_sha(self):
        path = "example-enterprise/platform-workflows/.github/workflows/"
        pin = path + "publish.yml@" + "b" * 40
        actual = pair(
            "123", "10001", pin, adopter="example-enterprise", provider="gcp-kms"
        )
        self.assertIn(
            "assertion.repository_owner=='example-enterprise'", actual["condition"]
        )
        self.assertIn(
            "assertion.job_workflow_sha=='" + "b" * 40 + "'", actual["condition"]
        )
        self.assertIn("assertion.job_workflow_ref=='" + pin + "'", actual["condition"])
        self.assertIn(
            "assertion.runner_environment=='github-hosted'", actual["condition"]
        )
        self.assertIn("assertion.repository_visibility=='private'", actual["condition"])
        for wrong in (
            pin.replace("example-enterprise", "other"),
            pin.replace("publish.", "publish-hello-world."),
            pin.replace("b" * 40, "0" * 40),
        ):
            with self.assertRaises(ValueError):
                pair(
                    "123",
                    "10001",
                    wrong,
                    adopter="example-enterprise",
                    provider="gcp-kms",
                )

    def test_require_exact_workflow_for_provider(self):
        path = "example-team/platform-workflows/.github/workflows/"
        managed = path + "publish.yml@" + "a" * 40
        native = path + "publish-native.yml@" + "a" * 40
        preview = path + "publish-hello-world.yml@" + "a" * 40
        for provider, pin in (
            ("openbao", managed),
            ("gcp-kms", managed),
            ("github-native", native),
        ):
            self.assertEqual(
                pair("1", "2", pin, adopter="example-team", provider=provider)[
                    "provider"
                ],
                provider,
            )
            for other in {managed, native, preview} - {pin}:
                with self.assertRaises(ValueError):
                    pair("1", "2", other, adopter="example-team", provider=provider)
        for provider in ("legacy-preview", "unknown"):
            with self.assertRaises(ValueError):
                pair("1", "2", preview, adopter="example-team", provider=provider)

    def test_reject_ambiguous_readback(self):
        with self.assertRaises(ValueError):
            json.loads(
                '{"provider":"openbao","provider":"gcp-kms"}', object_pairs_hook=unique
            )
