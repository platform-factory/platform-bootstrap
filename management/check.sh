#!/usr/bin/env bash
# No cloud APIs. Initialise the three roots with -backend=false before running.
set -euo pipefail
cd "$(dirname "$0")"

terraform fmt -check -recursive
for root in core gitops; do
  terraform -chdir="$root" validate -no-color
  terraform -chdir="$root" test -no-color
done
# This one describes what already exists, so only its real plan can test it.
terraform -chdir=admin validate -no-color

# Exercise both seed modes with synthetic values and no kubeconfig.
"${PYTHON:-python3}" - <<'PY'
import os
import subprocess
import tempfile
from pathlib import Path

import yaml

helm = os.environ.get("HELM", "helm")
chart = "gitops/charts/management-root"
if not __debug__:
    raise RuntimeError("Run the seed checks without Python optimization")

def render(settings):
    return subprocess.run(
        [helm, "template", "management-root", chart, "--namespace", "argocd", "--values", "-"],
        input=yaml.safe_dump(settings), text=True, capture_output=True,
    )

values = {
    "managementProject": "pf-managed-example",
    "kccEmail": "pf-management-kcc@pf-managed-example.iam.gserviceaccount.com",
    "installerEmail": "pf-child-installer@pf-managed-example.iam.gserviceaccount.com",
}
for owner, revision, sync in (("example-3", "1" * 40, False), ("example-org", "a" * 40, True)):
    settings = dict(values, githubOwner=owner, managementRevision=revision)
    if sync:
        settings["autoSync"] = True
    rendered = render(settings)
    assert rendered.returncode == 0, rendered.stderr
    namespace, app = yaml.safe_load_all(rendered.stdout)
    assert namespace["kind"] == "Namespace" and namespace["metadata"]["name"] == "environments"
    assert namespace["metadata"]["annotations"]["helm.sh/resource-policy"] == "keep"
    assert app["kind"] == "Application" and app["metadata"]["namespace"] == "argocd"
    assert "finalizers" not in app["metadata"]
    spec = app["spec"]
    source = spec["source"]
    assert source["repoURL"] == f"https://github.com/{owner}/platform-management.git"
    assert source["path"] == "apps" and source["targetRevision"] == revision
    assert source["helm"]["valuesObject"] == dict(values, gitOwner=owner)
    assert spec["destination"]["server"] == "https://kubernetes.default.svc"
    if sync:
        assert spec["syncPolicy"]["automated"] == {"prune": False, "selfHeal": True}
    else:
        assert "syncPolicy" not in spec
    print(f"Management seed validated with autoSync={sync}")
for field, invalid in {
    "githubOwner": [None, "Example", "3-example", "example/org", "-org", "org--1", "a" * 40],
    "managementRevision": [None, "main", "abc1234", "A" * 40, "0" * 40],
    "autoSync": ["false"],
}.items():
    for value in invalid:
        candidate = dict(settings, **{field: value})
        if value is None:
            del candidate[field]
        result = render(candidate)
        assert result.returncode != 0 and field in result.stderr, candidate
print("Invalid or missing management source inputs refused")

job = yaml.safe_load(Path("../.github/workflows/management.yml").read_text())["jobs"]["deploy"]
env = job["env"]
assert env["TF_VAR_management_revision"] == "${{ vars.MANAGEMENT_REVISION }}"
assert env["TF_VAR_auto_sync"] == "${{ vars.MANAGEMENT_AUTO_SYNC || 'false' }}"
step = job["steps"][0]
assert step["if"] == "inputs.component == 'gitops'"
assert step["env"]["OWNER"] == "${{ github.repository_owner }}"
for owner, revision, sync, allowed in (
    ("Example-Org", "a" * 40, "false", True),
    ("Example-Org", "1" * 40, "true", True),
    ("Platform-Factory", "a" * 40, "false", False),
    ("3-example", "a" * 40, "false", False),
    ("Example-Org", "main", "false", False),
    ("Example-Org", "", "false", False),
    ("Example-Org", "a" * 40, "yes", False),
):
    with tempfile.NamedTemporaryFile() as output:
        check = subprocess.run(["bash", "-c", step["run"]], capture_output=True, env={
            "PATH": os.environ["PATH"], "OWNER": owner, "GITHUB_ENV": output.name,
            "TF_VAR_management_revision": revision, "TF_VAR_auto_sync": sync,
        })
        assert check.returncode == (0 if allowed else 1), check.stderr
        assert output.read().decode() == (f"TF_VAR_github_owner={owner.lower()}\n" if allowed else "")
print("Management workflow source preflight validated")
guard = job["steps"][1]
assert guard["name"].startswith("Recheck the installation")
import hashlib
import time
expected = {
    "GITHUB_REPOSITORY_OWNER_ID":"145", "GITHUB_REPOSITORY_ID":"420",
    "TF_VAR_project_id":"acme-mgmt", "TF_VAR_state_bucket":"acme-mgmt-state",
    "DEPLOYER":"pf-deployer@acme-mgmt.iam.gserviceaccount.com", "PROVIDER":"provider-id",
    "TF_VAR_management_revision":"a"*40, "TF_VAR_auto_sync":"false",
    "COMPONENT":"gitops", "APPLY":"true", "EXPIRES":str(int(time.time())+600),
}
target = hashlib.sha256("".join(v+"\n" for v in expected.values()).encode()).hexdigest()
env = dict(expected, PATH=os.environ["PATH"], GITHUB_REF="refs/heads/main", PRIVATE_REPO="true", GITHUB_RUN_ATTEMPT="1",
           GITHUB_SHA="b"*40, EXPECTED_HEAD="b"*40, REQUEST_ID="c"*32, EXPECTED_TARGET=target)
for delta in [{}, *[{name:"changed"} for name in env if name!="PATH"]]:
    proc = subprocess.run(["bash","-c", guard["run"]], env={**env,**delta},capture_output=True)
    assert (proc.returncode==0)==(not delta), (delta,proc.stderr)
print("Management workflow rejected mismatched target, caller, commit and operation")
PY
