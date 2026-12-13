#!/usr/bin/env bash
# No cloud APIs. Initialise the two roots with -backend=false before running.
set -euo pipefail
cd "$(dirname "$0")"

terraform fmt -check -recursive
for root in core gitops; do
  terraform -chdir="$root" validate -no-color
  terraform -chdir="$root" test -no-color
done

# Exercise both seed modes with synthetic values and no kubeconfig.
"${PYTHON:-python3}" - <<'PY'
import os
import subprocess
import yaml

helm = os.environ.get("HELM", "helm")
chart = "gitops/charts/management-root"
values = {
    "managementProject": "pf-managed-example",
    "kccEmail": "pf-management-kcc@pf-managed-example.iam.gserviceaccount.com",
    "installerEmail": "pf-child-installer@pf-managed-example.iam.gserviceaccount.com",
}
for sync in (False, True):
    rendered = subprocess.check_output(
        [helm, "template", "management-root", chart, "--namespace", "argocd", "--values", "-"],
        input=yaml.safe_dump(dict(values, autoSync=sync)), text=True,
    )
    namespace, app = yaml.safe_load_all(rendered)
    assert namespace["kind"] == "Namespace" and namespace["metadata"]["name"] == "environments"
    assert namespace["metadata"]["annotations"]["helm.sh/resource-policy"] == "keep"
    assert app["kind"] == "Application" and app["metadata"]["namespace"] == "argocd"
    assert "finalizers" not in app["metadata"]
    spec = app["spec"]
    source = spec["source"]
    assert source["repoURL"] == "https://github.com/platform-factory/platform-management.git"
    assert source["path"] == "apps" and source["targetRevision"] == "main"
    assert source["helm"]["valuesObject"] == values
    assert spec["destination"]["server"] == "https://kubernetes.default.svc"
    if sync:
        assert spec["syncPolicy"]["automated"] == {"prune": False, "selfHeal": True}
    else:
        assert "syncPolicy" not in spec
    print(f"Management seed validated with autoSync={sync}")
PY
