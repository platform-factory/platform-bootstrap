"""Produce Terraform input from an independently signed candidate-access review."""

import argparse
import hashlib
import json
from base64 import b64decode
from datetime import UTC, datetime
from pathlib import Path

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey


def canonical(data):
    return json.dumps(
        data, sort_keys=True, separators=(",", ":"), allow_nan=False
    ).encode()


def unique(pairs):
    row = dict(pairs)
    if len(row) != len(pairs):
        raise ValueError("Duplicate access-review field")
    return row


def reviewed(receipt, key, project, nodes, *, now):
    """The trusted installer supplies the key, clock, project and complete node list."""
    if set(receipt) != {"body", "signature"}:
        raise ValueError("Unexpected receipt fields")
    body = receipt["body"]
    try:
        key.verify(b64decode(receipt["signature"], validate=True), canonical(body))
    except InvalidSignature as exc:
        raise ValueError("Invalid access review signature") from exc
    expected = f"projects/{project}/locations/us-central1/repositories/pf-candidates"
    if (
        set(body)
        != {"purpose", "repository", "node_download", "observedAt", "expiresAt"}
        or body["purpose"] != "candidate-effective-download/v1"
        or body["repository"] != expected
        or not nodes
        or body["node_download"] != dict.fromkeys(nodes, "denied")
        or not body["observedAt"].endswith("Z")
        or not body["expiresAt"].endswith("Z")
        or not datetime.fromisoformat(body["observedAt"])
        <= now
        < datetime.fromisoformat(body["expiresAt"])
    ):
        raise ValueError("Missing, stale or unsafe effective-access review")
    return {
        "candidate_access_review": {
            "repository": expected,
            "node_download": body["node_download"],
            "receipt_digest": "sha256:"
            + hashlib.sha256(canonical(receipt)).hexdigest(),
        }
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("receipt", type=Path)
    parser.add_argument(
        "public_key", type=Path, help="Trusted raw Ed25519 public key in Base64"
    )
    parser.add_argument("project")
    parser.add_argument("nodes", nargs="+")
    args = parser.parse_args()
    key = Ed25519PublicKey.from_public_bytes(
        b64decode(args.public_key.read_bytes().strip(), validate=True)
    )
    receipt = json.loads(args.receipt.read_bytes(), object_pairs_hook=unique)
    print(
        json.dumps(
            reviewed(receipt, key, args.project, args.nodes, now=datetime.now(UTC)),
            indent=2,
        )
    )
