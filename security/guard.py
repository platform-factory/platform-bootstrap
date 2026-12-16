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
}


def _require(condition):
    if not condition:
        raise PermissionError("unknown or unsafe custody resource settings")


def _check_target(item, settings, project, managed):
    """Check the proposed resource itself, independently of its variable declarations."""
    change = item["change"]
    after = change.get("after")
    unknown = change.get("after_unknown", {})
    _require(isinstance(after, dict) and isinstance(unknown, dict))

    def matches(**expected):
        for key, value in expected.items():
            _require(
                key in after
                and after[key] == value
                and type(after[key]) is type(value)
                and not unknown.get(key)
            )

    kind = item["type"]
    if kind == "google_project":
        matches(
            project_id=project, deletion_policy="PREVENT", auto_create_network=False
        )
    elif kind == "google_project_service":
        matches(project=project, disable_on_destroy=False)
    elif kind == "google_project_iam_member":
        matches(project=project, role="roles/logging.bucketWriter")
    else:
        stream = item.get("index")
        _require(stream in {"security", "authentication", "audit"})
        source = settings.get("log_sources")
        _require(isinstance(source, dict))
        location = source["location"]
        name = "pf-" + stream
        bucket = project + "-" + name
        if kind == "google_logging_folder_sink":
            archive = item["name"] == "archive"
            _require(item["name"] in {"archive", "copy"})
            if not managed:
                external = settings["supplied_destinations"][stream]
                bucket, name = external.get("archive"), external["bucket"]
            if archive:
                _require(settings.get("archive") is True and bucket)
                destination = f"storage.googleapis.com/{bucket}"
            else:
                destination = (
                    f"logging.googleapis.com/projects/{project}/locations/{location}"
                    f"/buckets/{name}"
                )
            matches(
                destination=destination,
                folder=source["folder"],
                include_children=True,
                intercept_children=False,
            )
            _require(
                after.get("disabled") in (False, None)
                and not unknown.get("disabled")
                and not after.get("exclusions")
                and not unknown.get("exclusions")
            )
        elif kind == "google_logging_log_view_iam_member":
            matches(
                parent=f"projects/{project}",
                bucket=name,
                location=location,
                name="_AllLogs",
                role="roles/logging.viewAccessor",
                member="group:" + settings["investigator_group"],
            )
        elif kind == "google_logging_project_bucket_config":
            retention = settings["retention"][stream]
            days = retention["searchDays" if settings["archive"] else "totalDays"]
            matches(
                project=project,
                bucket_id=name,
                location=location,
                retention_days=days,
                locked=False,
            )
            _require(not (change.get("before") or {}).get("locked"))
        elif kind == "google_storage_bucket_iam_member":
            matches(bucket=bucket, role="roles/storage.objectCreator")
        elif kind == "google_storage_bucket":
            matches(
                project=project,
                name=bucket,
                force_destroy=False,
                public_access_prevention="enforced",
                uniform_bucket_level_access=True,
            )
            retention = after.get("retention_policy")
            pending = unknown.get("retention_policy", [])
            previous = (change.get("before") or {}).get("retention_policy") or []
            _require(
                settings.get("archive") is True
                and isinstance(retention, list)
                and len(retention) == 1
                and retention[0].get("is_locked") is False
                and str(retention[0].get("retention_period"))
                == str(settings["retention"][stream]["totalDays"] * 86400)
                and isinstance(pending, list)
                and not any(pending)
                and not any(row.get("is_locked") for row in previous)
            )


def review(plan, *, project, mode, security_writer):
    """Inputs must come from a protected job identity and independently pinned settings."""
    if security_writer is not True or mode not in ("managed", "supplied"):
        raise PermissionError("custody requires the security writer")
    if plan.get("errored") or plan.get("complete") is False:
        raise ValueError("incomplete plan")
    if plan["variables"]["security_project_id"]["value"] != project or (
        plan["variables"]["managed"]["value"] is not (mode == "managed")
    ):
        raise ValueError("security target differs from the approved pin")
    settings = {name: entry["value"] for name, entry in plan["variables"].items()}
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
        if item["mode"] != "managed" or (
            kind not in ROUTING and (mode != "managed" or kind not in CUSTODY)
        ):
            raise PermissionError("unexpected resource for custody mode")
        _check_target(item, settings, project, mode == "managed")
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
