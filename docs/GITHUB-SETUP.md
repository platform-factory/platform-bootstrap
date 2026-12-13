# GitHub-side setup, before step 1 of the stand-up

> **Earlier single-cluster setup.** This page belongs to the M5 cold-start test. For the domain architecture, use [management](../management/) and [its access guide](../management/access/). Never run the single-cluster teardown against management.

> **Status: a draft dated 2026-11-30, written from the repositories and from
> read-only GitHub API calls. No stand-up has been run from it, and none of
> the commands on this page has been run against a new organization.** Labels
> as in [STAND-UP.md](STAND-UP.md): **[C]** recorded as done, with a
> citation; **[I]** worked out by reading. Every `gh` command on this page is
> this page's own and is [I] unless it is cited. The build remains "meant to
> be read, argued with and copied in part, not installed"
> ([platform-factory `README.md:15-16`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/README.md#L15-L16)).
>
> *2026-12-01, evening:* corrected after a third cold read: the git
> credential and token scope for the first push, how to read the Actions
> settings, and deleting the plan test's team. Still nothing on this page has
> been run.
>
> *2026-12-01, later:* corrected after a second cold read: which plan to
> start on, `git rm -f` in section 3, the `platform` access loop, and the
> whole `svc-hello` ruleset file by one command. Still nothing on this page
> has been run.
>
> *2026-12-01:* corrected after a cold read of the three pages on that date.
> Changed in substance: which identity runs which command (sections 1 to 5
> and the plan test), a team `authors` that gives the author write access
> (sections 2 and 4), the commands that leave files out and commit before
> the first push (section 3), the plan test's delete, and citations. Still
> none of the commands on this page has been run.

This page is step 0 of [STAND-UP.md](STAND-UP.md). The values to edit while
you copy the repositories are in [VALUES-TO-CHANGE.md](VALUES-TO-CHANGE.md).

## Why the GitHub side matters here

The design's rule is that a change stays in the team's repository unless
someone outside the team must approve it, and the approvals "are enforced by
GitHub alone, where they are enforced at all"
([platform-factory `README.md:3-5`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/README.md#L3-L5), [platform-factory `README.md:8-10`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/README.md#L8-L10)). In `edge-config`
that is a rule of the repository's ruleset ([edge-config `README.md:19-24`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/README.md#L19-L24)). Nothing in the cluster
checks that a merged route was approved ([edge-config `README.md:141-145`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/README.md#L141-L145)). So a
stand-up that gets the rulesets wrong can still reach the target state and
prove nothing. The one approval the target state depends on is `security`'s
review of a file under `edge-config/external/`, given by someone other than
the author.

## The order on this page

1. Create the organization (section 1), then run the plan test in it.
2. Create the three teams.
3. Create the six repositories, edit the values, push `main` once, directly,
   without the target state's three files.
4. Give the teams access.
5. Apply the rulesets.
6. Check the Actions settings.

Rulesets go last because each one requires a pull request for every change
to `main` (live read, 2026-11-30, below); the first push has to land before
they exist.

## Open item: does your plan allow the path-scoped team review?

**Not known.** The reference organization is on GitHub Enterprise. The rule
the target state needs is the ruleset `pull_request` rule's
`required_reviewers` parameter: one approval from a team when a pull request
changes files matching a pattern. GitHub's docs page "Available rules for
rulesets" describes it ("require review or approval from specific teams when
a pull request changes certain files or directories", up to 15 teams, not on
user-owned repositories) and, when read on 2026-11-30, stated no plan
restriction for it
([docs.github.com, available rules](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets)).
The page "About rulesets", read the same day, ties rulesets that apply to
several repositories of an organization to the Team and Enterprise plans and
says nothing about this rule
([docs.github.com, about rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets)).
The design repo records the rule as "generally available 2026-02-17 [I;
re-read before the change]"
([platform-factory `docs/adr/0021-the-approval-boundary-on-the-config-connector-engine.md:245-247`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/adr/0021-the-approval-boundary-on-the-config-connector-engine.md#L245-L247)).
Neither page says the rule needs a paid plan, and neither says it does not.
This page states no plan requirement. Create the organization on the Free
plan (section 1) and run the test below. If it fails, upgrade the
organization to Team and run the test again before going on; whether Team
carries the rule is not confirmed either. Record which plan passed [I].

**The five-minute test** (this page's commands [I]). One throwaway public
repository, one team, one ruleset. It needs the organization of section 1,
with the author and the approver as members; the setup identity of section 1
runs the commands below, and the author is the one who opens the pull
requests. The setup identity becomes a maintainer of `plan-test-reviewers`
by creating it (section 1); that does not change the test, which needs only
the author outside the team and the approver inside it.

```
ORG=<your-org>
gh repo create $ORG/plan-test --public --add-readme
gh api orgs/$ORG/teams -f name=plan-test-reviewers -f privacy=closed
gh api -X PUT orgs/$ORG/teams/plan-test-reviewers/memberships/<approver-login> -f role=member
gh api -X PUT orgs/$ORG/teams/plan-test-reviewers/repos/$ORG/plan-test -f permission=push
# The author pushes the test branches, so it needs write here. It is already
# a member of the organization, so there is no invitation to accept.
gh api -X PUT repos/$ORG/plan-test/collaborators/<author-login> -f permission=push
TEAM_ID=$(gh api orgs/$ORG/teams/plan-test-reviewers --jq .id)
cat > /tmp/plan-test.json <<EOF
{"name":"plan-test","target":"branch","enforcement":"active",
 "conditions":{"ref_name":{"include":["~DEFAULT_BRANCH"],"exclude":[]}},
 "rules":[{"type":"pull_request","parameters":{
   "required_approving_review_count":0,"dismiss_stale_reviews_on_push":false,
   "require_code_owner_review":false,"require_last_push_approval":false,
   "required_review_thread_resolution":false,
   "required_reviewers":[{"minimum_approvals":1,"file_patterns":["external/**"],
     "reviewer":{"id":$TEAM_ID,"type":"Team"}}]}}],
 "bypass_actors":[]}
EOF
gh api -X POST repos/$ORG/plan-test/rulesets --input /tmp/plan-test.json
```

Then, as the author identity (not in the team), open a pull request that adds
`external/x.txt`, and a second that adds `other.txt`.

- **Pass:** the ruleset is created; `gh pr view <n> --json mergeStateStatus`
  reads `BLOCKED` for the first pull request and not for the second; after
  the approver approves the first, it can merge.
- **Fail:** the `POST` is refused with an error naming the plan or the
  parameter, or the first pull request is not blocked. Then the target
  state's approval cannot be enforced on your plan, and the stand-up cannot
  reach it as defined. Record the error text. On Free, upgrade to Team and
  run the test again; if it fails there too, stop.

Delete the test repository and the test team afterwards. Deleting the
repository needs the `delete_repo`
scope, which is not among the minimum scopes of `gh auth login` (`repo`,
`read:org`, `gist`), and `--yes` deletes without a prompt (`gh repo delete
--help` and `gh auth login --help`, gh 2.103.3):

```
gh auth refresh -s delete_repo
gh repo delete $ORG/plan-test --yes
gh api -X DELETE orgs/$ORG/teams/plan-test-reviewers
```

## Which repositories, and why the others are not needed

The six on the path, each read at the commit pinned in
[VALUES-TO-CHANGE.md](VALUES-TO-CHANGE.md):

| Repository | Why it is needed |
|---|---|
| `platform-bootstrap` | The four Terraform layers and `scripts/cycle.sh`. |
| `platform-roles` | The engine's permissions; a fifth Terraform root applied by hand ([platform-roles `README.md:60-63`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/README.md#L60-L63)). |
| `platform-config` | What Argo CD's root Application syncs: Config Connector, Kyverno, the Gateways, the ApplicationSets and the platform's charts ([platform-config `README.md:1-9`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L1-L9)). |
| `systems` | Tenant files; the `systems` ApplicationSet reads `tenants/*.yaml` ([platform-config `apps/systems.yaml:58`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/systems.yaml#L58)). |
| `edge-config` | Route files; one ApplicationSet per folder ([platform-config `README.md:200-212`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L200-L212)). |
| `svc-hello` | The service, its `k8s/` and its `claims.yaml`, which the tenant's two Applications read ([systems `README.md:162-171`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/README.md#L162-L171)). |

The eight left out, checked against each README:

| Repository | Not needed because |
|---|---|
| `factory-controls` | Machinery for milestone M4, dropped before its first agent pull request; kept as a record ([factory-controls `README.md:1-8`](https://github.com/platform-factory/factory-controls/blob/5fed19b3657845e5c9abf38fe80e3340eac6bfe1/README.md#L1-L8)). Nothing on the path names it. |
| `m4-probe` | A throwaway copy of `svc-hello` that M4's probes ran against; a record ([m4-probe `README.md:1-8`](https://github.com/platform-factory/m4-probe/blob/ffc697c9a9a087527f02d4e18b1d5d9eb39e1c9b/README.md#L1-L8)). Nothing on the path names it. |
| `platform-knowledge` | One M4 skill with its freshness check turned off; a record ([platform-knowledge `README.md:1-8`](https://github.com/platform-factory/platform-knowledge/blob/343dde30a47696bc534d0b39f7ef85acccef827a/README.md#L1-L8)). Nothing on the path names it. |
| `template-service` | An empty scaffold, never built ([template-service `README.md:1-5`](https://github.com/platform-factory/template-service/blob/e8c7f2ea5cf1c885faa597ea29d8a3720c48ab21/README.md#L1-L5)). Nothing on the path names it. |
| `svc-onboard` | The third tenant, offboarded in M2b; its name is retired ([svc-onboard `README.md:1-8`](https://github.com/platform-factory/svc-onboard/blob/56468b7a51ed27979cf6d0c75a73a6d7cde18fc4/README.md#L1-L8), [systems `retired.yaml:24-25`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/retired.yaml#L24-L25)). The name stays in `retired.yaml`, which is harmless; no tenant file points at the repo. |
| `svc-ledger` | The second tenant, a placeholder nginx with one database ([svc-ledger `README.md:1-8`](https://github.com/platform-factory/svc-ledger/blob/1404bd944c665fc3ee0574828d4eb1b094a0722f/README.md#L1-L8)). **It is still a live tenant in the reference `systems` repo** ([systems `tenants/svc-ledger.yaml:60`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-ledger.yaml#L60)); left in your copy, the platform would sync the reference organization's public `svc-ledger` and create its database and its `checkout@` grants. Step 0 leaves `tenants/svc-ledger.yaml` out of your copy; nothing else on the path needs the repo. |
| `.github` | The organization profile and the hand-kept ruleset records. Read here for evidence; nothing reads it at run time. Two workflow comments mention it ([edge-config `.github/workflows/check.yml:6-10`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/workflows/check.yml#L6-L10), [svc-hello `.github/workflows/validate.yml:25`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml#L25)). |
| `platform-factory` | The design seed, ADRs and build logs; cited by the READMEs and NOTICE files, read by nothing at run time ([platform-factory `README.md:15-16`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/README.md#L15-L16)). |

## 1. The organization [I]

Create a new organization on github.com in the web interface (an
organization cannot be created with the public REST API on github.com, as
far as this page's author knows [I]). Make the author and the approver
members. Keep a third identity, or the approver, as owner. An owner can edit
a ruleset, and the reference build's one external route merged because the
owner lifted the rule ([platform-factory `docs/build-log/m3-approval-boundary.md:441-448`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L441-L448));
the target state forbids that.

**Which identity does what** [I]. Three roles; each section below says
whose its commands are:

- **The setup identity** creates the organization in the web interface and
  so becomes its owner, invites the author and the approver as members, and
  runs every command of the plan test and of sections 2 to 5: the teams,
  the repositories and their first push, the team access and the rulesets.
  It may be the approver or a third identity. It must not be the author.
- **The author** accepts the invitation, then pushes branches and opens the
  pull requests: the plan test's, and those of STAND-UP steps 10b to 14.
- **The approver** accepts the invitation and approves; it is the only
  member of `security` once section 2 is done.

Why the setup identity must not be the author: whoever creates the
organization is its owner, and whoever creates a team through the API is
its maintainer. GitHub's REST documentation for "Create a team" (read
2026-12-01): "When you create a new team, you automatically become a team
maintainer without explicitly adding yourself to the optional array of
`maintainers`"
([docs.github.com, REST teams](https://docs.github.com/en/rest/teams/teams#create-a-team)). An author who ran this page would be an
owner, who can edit or lift any ruleset, as the reference build's owner did,
and a member of `security` and `plan-test-reviewers`. GitHub still would not
count the author's approval of their own pull request, but the conditions the
target state rests on (the author not in `security`, and the author unable
to lift the rule) would be false, and the stand-up would prove nothing.

## 2. The teams `platform` and `security` [I]

The names are fixed by CODEOWNERS ([`.github/CODEOWNERS:1`](../.github/CODEOWNERS#L1),
[edge-config `.github/CODEOWNERS:1-2`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/CODEOWNERS#L1-L2), [platform-roles `.github/CODEOWNERS:1-5`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/.github/CODEOWNERS#L1-L5)) and by the team id
in `edge-config`'s ruleset (below).

Run as the setup identity, once the author and the approver have accepted
their invitations to the organization:

```
gh api orgs/<org>/teams -f name=platform -f privacy=closed
gh api orgs/<org>/teams -f name=security -f privacy=closed
gh api orgs/<org>/teams -f name=authors -f privacy=closed
gh api -X PUT orgs/<org>/teams/platform/memberships/<approver-login> -f role=member
gh api -X PUT orgs/<org>/teams/security/memberships/<approver-login> -f role=member
gh api -X PUT orgs/<org>/teams/authors/memberships/<author-login> -f role=member
```

`authors` is this page's team for the author's write access (section 4); no
CODEOWNERS file and no ruleset names it, so it gives the author no place in
`security` or `platform`.

The setup identity is now a maintainer of all three teams, because it
created them (section 1). If the setup identity is not the approver, take it
out of `security`, then check that the approver is the only member:

```
gh api -X DELETE orgs/<org>/teams/security/memberships/<setup-login>
gh api orgs/<org>/teams/security/members --jq '.[].login'
```

The last command must print only `<approver-login>`. The setup identity's
place in `platform` and `authors` is harmless: no ruleset requires a
`platform` approval, and as owner it has write access anyway.

Who is in which team:

- **The approver:** `security` and `platform`.
- **The author:** not in `security`. Whether the author is in `platform` is
  your choice; nothing on the path requires a `platform` approval, because no
  ruleset turns on code-owner review (below). The author needs write access
  to the six repositories to push branches: this page gives it through the
  team `authors` (above, and section 4).
- **Nobody else in `security`** who might author an `external/` change. A
  required reviewer's approval does not count from the pull request's author.

This page could not read the reference organization's teams, members or team
access: the GitHub API refused the listing to the token used
(`403 Resource not accessible by personal access token`, 2026-11-30). In the
recorded rulesets, team 18810691 is `security`: the record's index names team
`security` for the step that added it ([.github `rulesets/README.md:13-20`](https://github.com/platform-factory/.github/blob/3b00f5fd6416984252a7218c95c214834d2bf940/rulesets/README.md#L13-L20)).
Team 18810690, the reviewer in `svc-hello`'s disabled `class-wall` ruleset,
is taken to be `platform` from `factory-controls`' description of that entry:
it names team `platform` for the first of two required-reviewers entries and
puts the second, the wall entry (`class-wall`), in its own ruleset because
GitHub refuses two such entries "for one team in one ruleset"
([factory-controls `README.md:59-71`](https://github.com/platform-factory/factory-controls/blob/5fed19b3657845e5c9abf38fe80e3340eac6bfe1/README.md#L59-L71)) [I]. Your ids will differ.

## 3. The six repositories: create fresh, edit, push once

**Create them fresh rather than forking** [I]. What this page expects to
break with forks, none of it tested:

- A fork's pull requests default to the parent repository as their base in
  the web interface and in `gh pr create`; a slip opens your pull request
  against the reference organization.
- Actions do not run on a fork until someone enables them in its Actions
  tab, and the required checks `route files` and `go-test` would never report.
- A fork carries every branch and tag of the parent, including
  `platform-config`'s `crossplane` branch ([platform-config `README.md:530-554`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L530-L554)); harmless,
  but not yours.
- Nothing on the path depends on the fork relation, so nothing is lost by
  not forking.

Before the first push, once, as the setup identity (this page's commands
[I]):

```
gh auth setup-git
gh auth refresh -s workflow
```

The first makes `git push` over HTTPS use the `gh` login. The second adds
the `workflow` scope to it: five of the six first pushes carry files under
`.github/workflows/` (all but `platform-bootstrap`), and GitHub's scope table
says `workflow` "Grants the ability to add and update GitHub Actions workflow
files. Workflow files can be committed without this scope if the same file
(with both the same path and contents) exists on another branch in the same
repository."
([docs.github.com, scopes for OAuth apps](https://docs.github.com/en/apps/oauth-apps/building-oauth-apps/scopes-for-oauth-apps), read 2026-12-01). Your new
repositories have no other branch. Whether a push without the scope is
refused there has not been observed.

For each of the six, as the setup identity (the author has no write access
until section 4), from one working directory:

```
ORG=<your-org>
R=<repo>
mkdir -p ~/aside            # the three files steps 11, 12 and 14 add back
gh repo create $ORG/$R --public
git clone https://github.com/platform-factory/$R
cd $R
# 1. Edit every value in VALUES-TO-CHANGE.md for this repo. You choose the
#    project id, the domain and the edge domain now, so none of them waits on
#    Google Cloud (only podSecurityVersion waits: STAND-UP step 10b).
# 2. Leave out this repo's files: run its line from the table below.
git add -A
git commit -m "Copy for $ORG: environment values changed, files left out"
git remote add mine https://github.com/$ORG/$R
git push mine main
cd ..
```

| Repository | Step 2 of the snippet |
|---|---|
| `platform-bootstrap`, `platform-roles`, `platform-config` | nothing to leave out |
| `systems` | `cp tenants/svc-hello.yaml ~/aside/ && git rm -f tenants/svc-hello.yaml tenants/svc-ledger.yaml` |
| `svc-hello` | `cp claims.yaml ~/aside/ && git rm claims.yaml` |
| `edge-config` | `cp external/svc-hello/hello-internal.yaml ~/aside/ && git rm external/svc-hello/hello-internal.yaml` |

`-f` in the `systems` line because step 1 of the snippet edited
`tenants/svc-hello.yaml` (its `repo:` line), and `git rm` refuses a file with
local modifications; the copy in `~/aside` carries your edit. The comments
in the three files kept aside still name the reference organization, project
and domain. Leave them as they are: they render nothing, and no row of
VALUES-TO-CHANGE lists them.

These are the four files of STAND-UP step 0 and of
[VALUES-TO-CHANGE.md](VALUES-TO-CHANGE.md#6-anything-else): `svc-ledger.yaml` is deleted for good, the
other three wait in `~/aside`. Before `git add -A`, `git status` should list
only your edits and these removals. If you have run `terraform init` in the
`platform-bootstrap` or `platform-roles` clone (the stand-up does not until
step 2), it has added hashes to the committed `.terraform.lock.hcl` files;
discard them first, as STAND-UP step 2 says:
`git checkout -- layers/*/.terraform.lock.hcl` in `platform-bootstrap`,
`git checkout -- terraform/.terraform.lock.hcl` in `platform-roles`.

This carries the reference history, which is harmless. Push only `main`.

**Leave out of the first push** (and keep aside for the stand-up steps that
add them by pull request): `systems/tenants/svc-hello.yaml` (step 11),
`svc-hello/claims.yaml` (step 12), `edge-config/external/svc-hello/hello-internal.yaml`
(step 14). Also delete `systems/tenants/svc-ledger.yaml` for good. Do it in
the first push, before the ruleset exists (the table above gives the
commands); after that, removing a tenant file needs its name in
`retired.yaml` ([systems `retired.yaml:9-17`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/retired.yaml#L9-L17)), and a retired name cannot be used
again until a person has deleted the last durable resource carrying it and
taken the name off the list: "A name comes off only after a person has
deleted the last durable resource carrying it" ([systems `retired.yaml:13-14`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/retired.yaml#L13-L14)), and until
then `charts/system` "refuses to render a System whose name is on it"
([systems `retired.yaml:16-17`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/retired.yaml#L16-L17)).

**Edit before the first push** ([VALUES-TO-CHANGE.md](VALUES-TO-CHANGE.md)):
every `platform-factory/` and `@platform-factory/` reference, every
`platform-factory-ref`, `ref.thecloudgeek.io` and `thecloudgeek.io` value
listed as must-change, and in `svc-hello` the image line's project
([svc-hello `k8s/deployment.yaml:204`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/k8s/deployment.yaml#L204)).

## 4. Team access to each repository [I]

The reference access levels could not be read (above). What the path needs:

| Repository | `platform` | `security` | Why |
|---|---|---|---|
| `platform-bootstrap` | write | read (public) | CODEOWNERS names `platform` ([`.github/CODEOWNERS:1`](../.github/CODEOWNERS#L1)). |
| `platform-roles` | read (public) | write | CODEOWNERS names `security` ([platform-roles `.github/CODEOWNERS:5`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/.github/CODEOWNERS#L5)). |
| `platform-config` | write | read (public) | CODEOWNERS names `platform` ([platform-config `.github/CODEOWNERS:1`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/.github/CODEOWNERS#L1)). |
| `systems` | write | read (public) | CODEOWNERS names `platform` ([systems `.github/CODEOWNERS:1`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/.github/CODEOWNERS#L1)). |
| `edge-config` | write | **write** | The required reviewer team needs write access for its approval to count ([platform-factory `docs/build-log/m3-approval-boundary.md:131-136`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L131-L136)); CODEOWNERS names both ([edge-config `.github/CODEOWNERS:1-2`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/CODEOWNERS#L1-L2)). |
| `svc-hello` | write | read (public) | CODEOWNERS names `platform` ([svc-hello `.github/CODEOWNERS:1`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/CODEOWNERS#L1)). |

As the setup identity:

```
for r in platform-bootstrap platform-config systems edge-config svc-hello; do
  gh api -X PUT orgs/<org>/teams/platform/repos/<org>/$r -f permission=push
done
gh api -X PUT orgs/<org>/teams/security/repos/<org>/edge-config -f permission=push
gh api -X PUT orgs/<org>/teams/security/repos/<org>/platform-roles -f permission=push
for r in platform-bootstrap platform-roles platform-config systems edge-config svc-hello; do
  gh api -X PUT orgs/<org>/teams/authors/repos/<org>/$r -f permission=push
done
```

The loop gives the author, through `authors`, write access to all six
repositories, so the author can push branches and merge the pull requests
that need no approval.

GitHub treats a CODEOWNERS entry whose team lacks write access as invalid
[I]; giving write access as above avoids that.

## 5. Rulesets

**Sources.** All six repositories' rulesets were read live on 2026-11-30
with `gh api repos/platform-factory/<repo>/rulesets/<id>`. For `edge-config`
and `svc-hello` the live JSON equals the latest recorded JSON in the
`.github` repo, compared rule by rule with `jq -S`:
[edge-config, record 10](https://github.com/platform-factory/.github/blob/3b00f5fd6416984252a7218c95c214834d2bf940/rulesets/edge-config/20261111T215153Z-10-after-workflow-reviewers.json)
and [svc-hello, record 04](https://github.com/platform-factory/.github/blob/3b00f5fd6416984252a7218c95c214834d2bf940/rulesets/svc-hello/20261115T234032Z-04-after-go-test-required.json).
`platform-bootstrap`, `platform-roles`, `platform-config` and `systems` have
no record in `.github` ([.github `rulesets/README.md:13-32`](https://github.com/platform-factory/.github/blob/3b00f5fd6416984252a7218c95c214834d2bf940/rulesets/README.md#L13-L32)); theirs come from the
live read only. What could not be read: the bypass list (the API returned
`null` to a non-admin token; the recorded JSON shows `"bypass_actors":[]`),
and the team ids' owners (the teams listing was refused).

| Repository | Ruleset (live id) | Rules |
|---|---|---|
| `platform-bootstrap` | `main-protection` (20204880) | pull request required, 0 approvals; no force push; no deletion |
| `platform-roles` | `main-protection` (24593897) | the same |
| `platform-config` | `main-protection` (20204885) | the same |
| `systems` | `main-protection` (20204886) | the same |
| `edge-config` | `main-protection` (20204888) | the same, plus one `security` approval on `external/**` and `.github/**`, plus required check `route files` |
| `svc-hello` | `main-protection` (20204893) | the same as the first four, plus required check `go-test` |
| `svc-hello` | `class-wall` (27338953), **disabled** | an M4 record ([.github `rulesets/README.md:22-32`](https://github.com/platform-factory/.github/blob/3b00f5fd6416984252a7218c95c214834d2bf940/rulesets/README.md#L22-L32)); not needed, do not create it |

`integration_id` 15368 in the status-check rules is the GitHub Actions app
as it appears in the reference JSON [I: identified from the recorded JSON's
context; the number is GitHub's, not the organization's].

**Look up your team id** (this page's command [I]):

```
SECURITY_ID=$(gh api orgs/<org>/teams/security --jq .id)
```

**The four plain repositories** (`platform-bootstrap`, `platform-roles`,
`platform-config`, `systems`). Save as `main-protection-plain.json`:

```json
{
  "name": "main-protection",
  "target": "branch",
  "enforcement": "active",
  "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
  "bypass_actors": [],
  "rules": [
    {"type": "pull_request", "parameters": {
      "required_approving_review_count": 0,
      "dismiss_stale_reviews_on_push": false,
      "required_reviewers": [],
      "require_code_owner_review": false,
      "dismissal_restriction": {"enabled": false, "allowed_actors": []},
      "require_last_push_approval": false,
      "required_review_thread_resolution": false,
      "require_extra_approval_for_unattributed_changes": true,
      "allowed_merge_methods": ["merge", "squash", "rebase"]}},
    {"type": "non_fast_forward"},
    {"type": "deletion"}
  ]
}
```

**`edge-config`.** Save as `main-protection-edge-config.json`;
`SECURITY_TEAM_ID` is where the recorded JSON has `18810691`:

```json
{
  "name": "main-protection",
  "target": "branch",
  "enforcement": "active",
  "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
  "bypass_actors": [],
  "rules": [
    {"type": "pull_request", "parameters": {
      "required_approving_review_count": 0,
      "dismiss_stale_reviews_on_push": false,
      "required_reviewers": [
        {"minimum_approvals": 1,
         "file_patterns": ["external/**", ".github/**"],
         "reviewer": {"id": SECURITY_TEAM_ID, "type": "Team"}}],
      "require_code_owner_review": false,
      "dismissal_restriction": {"enabled": false, "allowed_actors": []},
      "require_last_push_approval": false,
      "required_review_thread_resolution": false,
      "require_extra_approval_for_unattributed_changes": true,
      "allowed_merge_methods": ["merge", "squash", "rebase"]}},
    {"type": "non_fast_forward"},
    {"type": "deletion"},
    {"type": "required_status_checks", "parameters": {
      "strict_required_status_checks_policy": false,
      "do_not_enforce_on_create": false,
      "required_status_checks": [{"context": "route files", "integration_id": 15368}]}}
  ]
}
```

**`svc-hello`.** Save as `main-protection-svc-hello.json`: the plain JSON
with one more rule after `deletion`:

```json
    {"type": "required_status_checks", "parameters": {
      "strict_required_status_checks_policy": false,
      "do_not_enforce_on_create": false,
      "required_status_checks": [{"context": "go-test", "integration_id": 15368}]}}
```

Or build the whole file from the plain one (needs `jq`; this page's command
[I]):

```
jq '.rules += [{"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":false,"do_not_enforce_on_create":false,"required_status_checks":[{"context":"go-test","integration_id":15368}]}}]' main-protection-plain.json > main-protection-svc-hello.json
```

**Apply** (this page's commands [I]), as the setup identity, which owns the
organization and so may create rulesets:

```
ORG=<your-org>
for r in platform-bootstrap platform-roles platform-config systems; do
  gh api -X POST repos/$ORG/$r/rulesets --input main-protection-plain.json
done
sed "s/SECURITY_TEAM_ID/$SECURITY_ID/" main-protection-edge-config.json > /tmp/ec.json
gh api -X POST repos/$ORG/edge-config/rulesets --input /tmp/ec.json
gh api -X POST repos/$ORG/svc-hello/rulesets --input main-protection-svc-hello.json
gh api repos/$ORG/edge-config/rules/branches/main
```

The last command is the read the `edge-config` README uses
([edge-config `README.md:19-24`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/README.md#L19-L24)). If the API refuses a parameter (for example
`dismissal_restriction` or `require_extra_approval_for_unattributed_changes`,
which appear in the live read but are not discussed anywhere in the
repositories), note the error, drop that parameter and say so in your
record [I].

**What the rulesets do not do.** No repository requires an approval except
`edge-config` on `external/**` and `.github/**`. `platform-roles` declares
`security` as its approver in CODEOWNERS but does not enforce it
([platform-roles `.github/CODEOWNERS:1-5`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/.github/CODEOWNERS#L1-L5)). `platform-config` can change what `external/`
means with no security review ([edge-config `README.md:181-186`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/README.md#L181-L186)). These are the
reference build's choices; this page copies them, it does not fix them.

**Record your rulesets.** The reference build records each ruleset change
by hand in its `.github` repository as `gh api` returns it
([.github `rulesets/README.md:3-11`](https://github.com/platform-factory/.github/blob/3b00f5fd6416984252a7218c95c214834d2bf940/rulesets/README.md#L3-L11)). Doing the same in yours is optional for the
target state.

## CODEOWNERS

Eleven `CODEOWNERS` files across the fourteen reference repositories carry
twelve lines that name `@platform-factory/platform` or
`@platform-factory/security` (`edge-config`'s file holds two). Six files are
on the path; replace `@platform-factory/` with `@<org>/` in each:

| File | Line(s) |
|---|---|
| [`.github/CODEOWNERS:1`](../.github/CODEOWNERS#L1) | `* @platform-factory/platform` |
| [platform-roles `.github/CODEOWNERS:5`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/.github/CODEOWNERS#L5) | `* @platform-factory/security` |
| [platform-config `.github/CODEOWNERS:1`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/.github/CODEOWNERS#L1) | `* @platform-factory/platform` |
| [systems `.github/CODEOWNERS:1`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/.github/CODEOWNERS#L1) | `* @platform-factory/platform` |
| [edge-config `.github/CODEOWNERS:1-2`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/CODEOWNERS#L1-L2) | `* @platform-factory/platform`, `/external/ @platform-factory/security` |
| [svc-hello `.github/CODEOWNERS:1`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/CODEOWNERS#L1) | `* @platform-factory/platform` |

The other five (`m4-probe`, `platform-knowledge`, `svc-ledger`,
`svc-onboard`, `template-service`) are in repositories you do not copy.
CODEOWNERS requests reviews; it blocks nothing, because no ruleset sets
`require_code_owner_review` ([edge-config `README.md:28-30`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/README.md#L28-L30)).

## 6. Actions settings the workflows rely on [I]

Five workflows run on pull requests and on pushes to `main`, all with
`permissions: contents: read` and no secrets:

| Repository | Workflow | Actions used | Required by the ruleset |
|---|---|---|---|
| `platform-roles` | [platform-roles `.github/workflows/check.yml`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/.github/workflows/check.yml) | `actions/checkout@v4`, `hashicorp/setup-terraform@v3` | no |
| `platform-config` | [platform-config `.github/workflows/charts.yml`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/.github/workflows/charts.yml) | `actions/checkout@v4` | no |
| `systems` | [systems `.github/workflows/check.yml`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/.github/workflows/check.yml) | `actions/checkout@v4` | no |
| `edge-config` | [edge-config `.github/workflows/check.yml`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/workflows/check.yml) | `actions/checkout@v4` | `route files` |
| `svc-hello` | [svc-hello `.github/workflows/validate.yml`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml) | `actions/checkout@v4`, `actions/checkout@3d3c42e…` (pinned), `actions/setup-go@v5` | `go-test` |

What they need from the organization:

- **Actions enabled** for the five repositories that have workflows
  (`platform-bootstrap` has none). To read the setting: the organization's
  Settings, then Actions, then General; or
  `gh api orgs/<org>/actions/permissions`, whose answer names
  `enabled_repositories` and `allowed_actions`
  ([docs.github.com, REST Actions permissions](https://docs.github.com/en/rest/actions/permissions), read 2026-12-01; this page's
  command [I]). `all` for both is enough.
- **Allowed actions:** at least GitHub's own actions and
  `hashicorp/setup-terraform`. If you restrict to "actions created by
  GitHub", `platform-roles`' check fails at that step.
- **Cross-repository checkouts with no token.** Three workflows, with four
  checkout steps between them, check out another repository of your
  organization without a token, because the repositories are public:
  `edge-config`'s `check.yml` checks out `systems`
  ([edge-config `.github/workflows/check.yml:41-47`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/workflows/check.yml#L41-L47)), `platform-config`'s `charts.yml` checks
  out `systems` ([platform-config `.github/workflows/charts.yml:31-37`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/.github/workflows/charts.yml#L31-L37)), and `svc-hello`'s
  `validate.yml` checks out `platform-config` and `systems`
  ([svc-hello `.github/workflows/validate.yml:304-317`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml#L304-L317)). They break if a repository is
  private (assumption 1). The repository names in those `checkout` steps are
  must-change values.
- **The job names are the check names.** Renaming `route files` or `go-test`
  detaches the required check ([edge-config `.github/workflows/check.yml:12-15`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/workflows/check.yml#L12-L15)).
- **No image-building workflow and no cloud credential** exist on purpose
  ([svc-hello `Makefile:1-9`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L1-L9), [platform-roles `.github/workflows/check.yml:1-3`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/.github/workflows/check.yml#L1-L3)). Do not add one
  for the stand-up.
