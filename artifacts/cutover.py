"""Generate, compare and reverse exact trust pairs. Reads files and never applies IAM."""

import argparse
import json
import re
from pathlib import Path


def pair(owner, repository, pin, *, adopter):
    if not all(re.fullmatch(r"[1-9][0-9]{0,18}", i) for i in (owner, repository)):
        raise ValueError("Missing immutable organization or repository ID")
    if len(adopter) > 39 or not re.fullmatch("[a-z][a-z0-9]*(-[a-z0-9]+)*", adopter):
        raise ValueError("Missing adopter login")
    target = re.fullmatch(
        re.escape(adopter) + r"/platform-workflows/\.github/workflows/"
        r"(publish(?:-hello-world)?)\.yml@([a-f0-9]{40})",
        pin,
    )
    if not target or target[2] == "0" * 40:
        raise ValueError("Unapproved reusable workflow")
    legacy = target[1] == "publish-hello-world"
    if legacy and adopter != "platform-factory":
        raise ValueError("Legacy preview is confined to its original owner")
    parts = [
        f"assertion.repository_owner_id=='{owner}'",
        f"assertion.repository_id=='{repository}'",
        "assertion.ref=='refs/heads/main'",
        "assertion.event_name=='push'",
    ]
    if not legacy:
        parts.insert(0, f"assertion.repository_owner=='{adopter}'")
        parts.append(f"assertion.job_workflow_sha=='{target[2]}'")
    parts.append(f"assertion.job_workflow_ref=='{pin}'")
    return {"repositoryId": repository, "uses": pin, "condition": "&&".join(parts)}


def check(actual, expected):
    if actual != expected:
        raise ValueError(
            "Caller pin or exact federation condition differs from approval"
        )


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for argument in ("owner", "repository", "previous", "next"):
        cli.add_argument(argument)
    cli.add_argument("--adopter", required=True)
    cli.add_argument("--readback", type=Path)
    args = cli.parse_args()
    previous = pair(args.owner, args.repository, args.previous, adopter=args.adopter)
    target = pair(args.owner, args.repository, args.next, adopter=args.adopter)
    if args.readback:
        check(json.loads(args.readback.read_text()), target)
    print(json.dumps({"next": target, "reverse": previous}, indent=2))
