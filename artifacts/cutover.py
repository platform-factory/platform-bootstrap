"""Generate, compare and reverse exact trust pairs. Reads files and never applies IAM."""

import argparse
import json
import re
from pathlib import Path


def pair(owner, repository, pin):
    if not all(re.fullmatch(r"[1-9][0-9]{0,18}", i) for i in (owner, repository)):
        raise ValueError("Missing immutable organization or repository ID")
    if not re.fullmatch(
        r"platform-factory/platform-workflows/\.github/workflows/"
        r"publish(?:-hello-world)?\.yml@[a-f0-9]{40}",
        pin,
    ):
        raise ValueError("Unapproved reusable workflow")
    return {
        "repositoryId": repository,
        "uses": pin,
        "condition": f"assertion.repository_owner_id=='{owner}'&&"
        f"assertion.repository_id=='{repository}'&&"
        "assertion.ref=='refs/heads/main'&&assertion.event_name=='push'&&"
        f"assertion.job_workflow_ref=='{pin}'",
    }


def check(actual, expected):
    if actual != expected:
        raise ValueError(
            "Caller pin or exact federation condition differs from approval"
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for argument in ("owner", "repository", "previous", "next"):
        parser.add_argument(argument)
    parser.add_argument("--readback", type=Path)
    args = parser.parse_args()
    previous = pair(args.owner, args.repository, args.previous)
    target = pair(args.owner, args.repository, args.next)
    if args.readback:
        check(json.loads(args.readback.read_text()), target)
    print(json.dumps({"next": target, "reverse": previous}, indent=2))
