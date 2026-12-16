"""Offline access test driven by the successful Terraform mock plan.

This exercises direct grants on the two new repositories. Real inherited permissions
and group membership are separate deployment checks.
"""

import json
import sys

from cutover import pair


def policies(stream):
    cases = {
        "split_registry": "openbao",
        "kms_grant": "gcp-kms",
        "enterprise_native": "github-native",
    }
    plans = {}
    for entry in map(json.loads, stream):
        if entry["type"] != "test_plan" or entry["@testrun"] not in cases:
            continue
        name = entry["@testrun"]
        if name in plans:
            raise ValueError("Repeated mock plan")
        plans[name] = entry["test_plan"]["resource_changes"]
    if plans.keys() != cases.keys():
        raise ValueError("Missing mock plan for a signing provider")
    return {
        provider: inspect(plans[name], provider) for name, provider in cases.items()
    }


def inspect(resources, provider):
    """Compare the generated cutover condition and direct grants with actual plan data."""
    filename = "publish-native.yml" if provider == "github-native" else "publish.yml"
    pin = (
        f"example-enterprise/platform-workflows/.github/workflows/{filename}@"
        + "b" * 40
    )
    expected = pair(
        "123", "10001", pin, adopter="example-enterprise", provider=provider
    )
    grants, conditions = {}, []
    for resource in resources:
        if resource["type"] == "google_artifact_registry_repository_iam_policy":
            record = resource["change"]["after"]
            grants[record["repository"]] = json.loads(record["policy_data"])["bindings"]
        if resource["type"] == "google_iam_workload_identity_pool_provider":
            conditions.append(resource["change"]["after"]["attribute_condition"])
    if conditions != [expected["condition"]]:
        raise ValueError("Federation and cutover disagree for " + provider)
    return grants


def exercise(grants, provider):
    def account(name):
        return f"serviceAccount:{name}@example-platform.iam.gserviceaccount.com"

    roles = {
        "reviewer": "group:review@example.invalid",
        "publisher": account("pf-candidate"),
        "signer": account("pf-signer"),
        "node": "serviceAccount:node@example-child.iam.gserviceaccount.com",
        "promoter": account("promote"),
        "outside": account("other"),
    }
    observed = {}
    for actor, member in roles.items():
        observed[actor] = {}
        for registry in ("pf-approved", "pf-candidates"):
            direct = {
                entry["role"]
                for entry in grants[registry]
                if member in entry["members"]
            }
            read = bool(
                direct
                & {"roles/artifactregistry.reader", "roles/artifactregistry.writer"}
            )
            write = "roles/artifactregistry.writer" in direct
            observed[actor][registry] = "write" if write else "read" if read else "none"
    expected = {
        "reviewer": {"pf-approved": "none", "pf-candidates": "read"},
        "publisher": {"pf-approved": "none", "pf-candidates": "write"},
        "signer": {
            "pf-approved": "none",
            "pf-candidates": "none" if provider == "github-native" else "read",
        },
        "node": {"pf-approved": "read", "pf-candidates": "none"},
        "promoter": {"pf-approved": "write", "pf-candidates": "read"},
        "outside": {"pf-approved": "none", "pf-candidates": "none"},
    }
    if observed != expected:
        raise ValueError("Unexpected direct grant")
    return observed


if __name__ == "__main__":
    plans = policies(sys.stdin)
    print(json.dumps({k: exercise(grants, k) for k, grants in plans.items()}, indent=2))
