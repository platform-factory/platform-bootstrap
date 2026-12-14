"""Offline access test driven by the successful Terraform mock plan.

This exercises direct grants on the two new repositories. Real inherited permissions
and group membership are separate deployment checks.
"""

import json
import sys


def policies(stream):
    plans = [
        entry["test_plan"]
        for entry in map(json.loads, stream)
        if entry["type"] == "test_plan" and entry["@testrun"] == "split_registry"
    ]
    if len(plans) != 1:
        raise ValueError("Expected the isolated split_registry plan")
    grants = {}
    for resource in plans[0]["resource_changes"]:
        if resource["type"] == "google_artifact_registry_repository_iam_policy":
            record = resource["change"]["after"]
            grants[record["repository"]] = json.loads(record["policy_data"])["bindings"]
    return grants


def exercise(grants):
    def account(name):
        return f"serviceAccount:{name}@example-platform.iam.gserviceaccount.com"

    roles = {
        "reviewer": "group:review@example.invalid",
        "publisher": account("pf-candidate"),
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
        "node": {"pf-approved": "read", "pf-candidates": "none"},
        "promoter": {"pf-approved": "write", "pf-candidates": "read"},
        "outside": {"pf-approved": "none", "pf-candidates": "none"},
    }
    if observed != expected:
        raise ValueError("Unexpected direct grant")
    return observed


if __name__ == "__main__":
    print(json.dumps(exercise(policies(sys.stdin)), indent=2))
