"""Generate, compare and reverse exact trust pairs. Reads files and never applies IAM."""

import argparse
import json
import re
from pathlib import Path

WORKFLOWS = {
    "gcp-kms": "publish.yml",
    "openbao": "publish.yml",
    "github-native": "publish-native.yml",
    "legacy-preview": "publish-hello-world.yml",
}


def pair(owner, repository, pin, *, adopter, provider):
    if not all(re.fullmatch(r"[1-9][0-9]{0,18}", i) for i in (owner, repository)):
        raise ValueError("Missing immutable organization or repository ID")
    if len(adopter) > 39 or not re.fullmatch("[a-z][a-z0-9]*(-[a-z0-9]+)*", adopter):
        raise ValueError("Missing adopter login")
    if provider not in WORKFLOWS:
        raise ValueError("Unknown signing provider")
    prefix = f"{adopter}/platform-workflows/.github/workflows/{WORKFLOWS[provider]}@"
    target = re.fullmatch(re.escape(prefix) + r"([a-f0-9]{40})", pin)
    if not target or target[1] == "0" * 40:
        raise ValueError("Unapproved reusable workflow")
    legacy = provider == "legacy-preview"
    if legacy and adopter != "platform-factory":
        raise ValueError("Legacy preview is confined to its original owner")
    parts = [] if legacy else [f"assertion.repository_owner=='{adopter}'"]
    parts += [
        f"assertion.repository_owner_id=='{owner}'",
        f"assertion.repository_id=='{repository}'",
    ]
    if not legacy:
        parts += [
            "assertion.repository_visibility=='private'",
            "assertion.runner_environment=='github-hosted'",
        ]
    parts += ["assertion.ref=='refs/heads/main'", "assertion.event_name=='push'"]
    if not legacy:
        parts.append(f"assertion.job_workflow_sha=='{target[1]}'")
    parts.append(f"assertion.job_workflow_ref=='{pin}'")
    return {
        "repositoryId": repository,
        "uses": pin,
        "provider": provider,
        "condition": "&&".join(parts),
    }


def check(actual, expected):
    if actual != expected:
        raise ValueError(
            "Caller pin, provider or exact federation condition differs from approval"
        )


def unique(fields):
    if len(fields) != len(dict(fields)):
        raise ValueError("Duplicate field in cutover record")
    return dict(fields)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for argument in ("owner", "repository", "previous", "next"):
        cli.add_argument(argument)
    cli.add_argument("--adopter", required=True)
    cli.add_argument("--previous-provider", required=True, choices=WORKFLOWS)
    cli.add_argument("--next-provider", required=True, choices=WORKFLOWS)
    cli.add_argument("--readback", type=Path)
    args = cli.parse_args()
    previous = pair(
        args.owner,
        args.repository,
        args.previous,
        adopter=args.adopter,
        provider=args.previous_provider,
    )
    target = pair(
        args.owner,
        args.repository,
        args.next,
        adopter=args.adopter,
        provider=args.next_provider,
    )
    if args.readback:
        check(json.loads(args.readback.read_text(), object_pairs_hook=unique), target)
    print(json.dumps({"next": target, "reverse": previous}, indent=2))
