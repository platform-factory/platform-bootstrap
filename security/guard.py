"""Reject custody changes in a saved JSON plan before approval. No cloud access."""

import argparse
import json

ROUTING = {"google_logging_folder_sink"}
CUSTODY = {
    "google_project",
    "google_project_service",
    "google_project_iam_member",
    "google_logging_project_bucket_config",
    "google_logging_log_view_iam_member",
    "google_storage_bucket",
    "google_storage_bucket_iam_member",
    "google_logging_metric",
    "google_monitoring_alert_policy",
}


def review(plan, *, project, mode, security_writer):
    """Inputs must come from a protected job identity and independently pinned settings."""
    if not security_writer or mode not in ("managed", "supplied"):
        raise PermissionError("custody requires the security writer")
    if plan.get("errored") or plan.get("complete") is False:
        raise ValueError("incomplete plan")
    if plan["variables"]["security_project_id"]["value"] != project or (
        plan["variables"]["managed"]["value"] is not (mode == "managed")
    ):
        raise ValueError("security target differs from the approved pin")
    changes = []
    for item in plan["resource_changes"]:
        if item["mode"] == "data":
            continue
        actions = item["change"]["actions"]
        kind = item["type"]
        if actions not in (["create"], ["update"], ["no-op"]):
            raise PermissionError(
                "no deletion, replacement or state removal in routine custody"
            )
        if kind not in ROUTING and (mode != "managed" or kind not in CUSTODY):
            raise PermissionError("unexpected resource for custody mode")
        if actions != ["no-op"]:
            changes.append(item["address"])
    return changes


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("plan", type=argparse.FileType("r"))
    cli.add_argument("project")
    cli.add_argument("mode", choices=("managed", "supplied"))
    args = cli.parse_args()
    # This command checks plan shape only. Storage ACLs and IAM enforce actual identity.
    print(
        json.dumps(
            review(
                json.load(args.plan),
                project=args.project,
                mode=args.mode,
                security_writer=True,
            )
        )
    )
