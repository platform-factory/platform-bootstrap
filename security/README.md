# Security custody

This Terraform root requires a **separate security-controlled GCS backend bucket and runner identity**. Keep it outside platform teardown and workload automation. The enterprise must review project creation, location, funding, effective inherited permissions and project identity before configuring an installation. There is no apply workflow here.

| Principal | Responsibility | Exclusions |
|---|---|---|
| Security custodian | Own state, approved retention, access reviews and decommission procedure | No domain changes |
| Security writer | Plan and provision the approved destinations and routes | No approvals or domain deployments |
| Router service identity | Append selected records | No read, delete or retention control |
| Investigator | Read authorized views | No writes or routing changes |
| Management writer and domain teams | Supply reviewed event references | No security state or destination administration |

The default managed mode uses the approved permanent project ID. Security owns its folder and billing relationship. Explicit supplied mode reads the project and manages only approved source routes. Never flip mode in existing state. Confirm the prior project, storage, routes and retention are preserved before onboarding a replacement. Review effective permissions including folder inheritance and project owners.

Run offline checks with Terraform 1.10+ and the pinned Google provider.

```sh
terraform init -backend=false -lockfile=readonly
terraform validate
terraform test
python3 -B -m unittest discover -s tests -v
```

In a security-owned runner, inspect the saved plan with `terraform show -json` in protected ephemeral storage. Call `python3 guard.py PLAN.json APPROVED_PROJECT managed` (or `supplied`) against independently approved settings and review the changes before applying that exact plan. Keep plan files private. This structural check cannot authenticate its caller. Enforce runner identity, remote state separation and deletion restrictions through enterprise access controls. The project deletion policy and lifecycle guard add defense against errors. Do not rely on lifecycle alone when configuration is removed. No routine teardown path authorizes destruction or unlocking.

## Route approved copies

The plan guard compares proposed resource values with the selected project, destination and retention inputs. It rejects unknown target or lock settings, lock changes, disabled or intercepting routes, and destructive actions. Independently review the inputs, source filters, effective IAM and generated writer identities before using any plan. The guard cannot attest to those approvals.

Start with an empty project. Add `log_sources` to select one source folder, its exact project IDs, the security-owned writer project and a storage location. Use the route tests as examples. Both modes create non-intercepting folder sinks to keep source behavior unchanged. Cloud audit and GKE records use Admin Activity, System Event, Data Access and policy-denial log IDs. The separate security event writer sends redacted records to `pf-audit`, `pf-security` and `pf-authentication` through the trusted ingestion path in platform-management/security. Only approved writers should be able to write to this source. Verify routing and effective Data Access separately.

The illustrative retention map can be replaced by a reviewed enterprise `retention` input, for example platform-policies/examples/security/retention.tfvars.json. Without an archive the entire interval stays searchable. With an archive, the Logging bucket covers the initial period, and a separate private Storage bucket receives a copy at ingestion with the full retention period. Object age is measured from archive delivery and can exceed event age by the delivery lag. Review this difference, deletion and soft-delete windows against applicable limits. No resource sets a new immutable lock. Operational telemetry never uses these settings.

For existing destinations set `managed = false`, omit billing and folder ownership fields and provide `supplied_destinations`. Confirm project, location, retention, optional archive identity and effective grants independently. Verify each sink identity in `writer_readback` before authorizing write-only routing and checking end-to-end delivery. This mode does not mutate the destination or its IAM. Managed mode expects one folder router identity, a private destination project and optionally a security investigator group. Verify inherited permissions before relying on this separation.

A receipt outage must trigger the independent security route before archive delivery. See the platform-management security exercise. Reversing a route change requires maintaining the prior copy until the replacement is verified. Never destroy a bucket to reverse a retention change.
