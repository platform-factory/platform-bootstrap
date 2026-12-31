# Platform Factory bootstrap

This repository builds the management cluster, which then builds every other environment. It runs first and rarely changes.

Terraform creates the management network, Google Kubernetes Engine (GKE) cluster, and controller identities, and then installs Argo CD. The management root requires your GitHub organization and an approved commit of your `platform-management` repository. Automatic sync starts off. Each workload cluster runs its own Argo CD.

A separate Terraform folder, [`management/admin`](management/README.md#owner-only-access), records the rights that only an owner can change. An owner runs it with their own login.

Start with the [management guide](management/) and the [keyless access guide](management/access/). The following table lists where to start for each task:

| Task | Start here |
|---|---|
| Verify management setup without deploying | [Offline checks](management/README.md#verify-offline) |
| Review deployment and image publication identities | [Federated access](management/access/) |
| Change what the clusters' machines can do, or who can upload service images | [`platform-access` repository](https://github.com/platform-factory/platform-access) |
| Understand the first deployment and manual steps | [Pilot log](https://github.com/platform-factory/platform-factory/blob/main/docs/build-log/development-pilot.md) |
| Change which workload version runs | [How a release moves](https://github.com/platform-factory/platform-factory/blob/main/docs/design/workload-delivery.md#how-a-release-moves) |

Before you apply, check the intended project and state bucket.

[Platform Factory](https://github.com/platform-factory/platform-factory) · [Apache 2.0](LICENSE) · [Attribution](NOTICE) · [Citation](CITATION.cff)
