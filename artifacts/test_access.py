import unittest
from base64 import b64encode
from datetime import datetime

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from access import canonical, reviewed


class CandidateAccess(unittest.TestCase):
    def test_signed_node_inventory_and_expiry(self):
        signer = Ed25519PrivateKey.generate()
        key = signer.public_key()
        node = "node@example-child.iam.gserviceaccount.com"
        body = {
            "purpose": "candidate-effective-download/v1",
            "repository": "projects/example-platform/locations/us-central1/repositories/pf-candidates",
            "node_download": {node: "denied"},
            "observedAt": "2026-12-14T00:00:00Z",
            "expiresAt": "2026-12-14T01:00:00Z",
        }

        def signed(**changes):
            row = body | changes
            return {
                "body": row,
                "signature": b64encode(signer.sign(canonical(row))).decode(),
            }

        def check(receipt, when=body["observedAt"], nodes=(node,), reader=key):
            return reviewed(
                receipt,
                reader,
                "example-platform",
                nodes,
                now=datetime.fromisoformat(when),
            )

        result = check(signed())["candidate_access_review"]
        self.assertEqual(result["node_download"], {node: "denied"})
        self.assertTrue(result["receipt_digest"].startswith("sha256:"))
        for receipt in (
            signed(repository="another"),
            signed(node_download={node: "allowed"}),
            signed(node_download={node: "unknown"}),
            signed() | {"body": body | {"expiresAt": "2027-01-01T00:00:00Z"}},
        ):
            with self.assertRaises(ValueError):
                check(receipt)
        with self.assertRaises(ValueError):
            check(signed(), when=body["expiresAt"])
        with self.assertRaises(ValueError):
            check(signed(), nodes=(node, "additional"))
        with self.assertRaises(ValueError):
            check(signed(), reader=Ed25519PrivateKey.generate().public_key())
