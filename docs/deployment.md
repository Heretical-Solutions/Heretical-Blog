# Deployment

Woodpecker performs ongoing validation and non-publishing deployment-preparation dry runs.
Publication runs through the manual-only Woodpecker publication pipeline
(`.woodpecker/publish-deployment.yaml`), which invokes `eng/publish-deployment.sh` with
repository-scoped secrets; it is never a consequence of validation, pushes, or PRs. This
document is the authoritative procedure; no GitHub Actions workflow is added for this blog.

## Output identity

| Field | Value |
|---|---|
| Artifact | Prebuilt static site: HTML, CSS, JS, images, feeds, sitemap, license texts |
| Branch | `gh-pages` (deployment-only; contains no source) |
| Host | GitHub project Pages |
| URL | `https://heretical-solutions.github.io/Heretical-Blog/` |
| Serving path | Payload root == `/Heretical-Blog/` |
| Processing | Disabled: `.nojekyll` at the payload root, so GitHub performs no Jekyll build |

There is no custom domain, CNAME, DNS record, or certificate to manage. GitHub issues and
renews the `github.io` certificate.

## Prerequisites

- A clean, reviewed `master` source revision that is **pushed and canonically available**.
  Never deploy a commit that exists only locally.
- Git `>= 2.39` for `git switch --orphan` (the deployment-branch bootstrap) and `git worktree`.
- Network reachability to RubyGems for restore. No deployment credentials participate in
  building or validating.
- Push permission to `gh-pages` and Pages administration rights in the repository settings,
  held by the user.

## Woodpecker validation, dry run, and publication

`.woodpecker/restore-validate.yaml` runs `eng/restore.sh --clean` and `eng/validate.sh`.
`.woodpecker/prepare-deployment.yaml` runs
`eng/prepare-deployment.sh --dry-run "${CI_COMMIT}"`. Both target only the `local-checks`
agent and manual/cron triggers while GitHub webhooks are disabled. The dry run builds and
validates the exact pipeline checkout and records its payload manifest, but never commits
or pushes `gh-pages`. `.woodpecker/publish-deployment.yaml` is the publication pipeline:
manual event only, it runs `eng/publish-deployment.sh "${CI_COMMIT}"` with the
repository-scoped `GITHUB_TOKEN` and `GITHUB_ACTOR` secrets, and publishes the reviewed
payload to `gh-pages`. Live Woodpecker execution is pending repository/agent acceptance;
local command validation is not represented as a remote pipeline result.

## Procedure

### 1. Build and validate the candidate revision

```sh
git fetch origin
git checkout <reviewed-master-sha>       # detached is fine
git status --porcelain -uall             # must be empty
eng/restore.sh --clean
eng/validate.sh
```

`eng/validate.sh` must pass, including the draft-exclusion proof and payload hygiene.

### 2. Prepare the deployment payload

```sh
eng/prepare-deployment.sh --dry-run <reviewed-master-sha>   # optional rehearsal
eng/prepare-deployment.sh <reviewed-master-sha>
```

What it does:

- Refuses unless the working tree is clean and checked out at the selected revision, and
  unless that revision contains `_config.yml` (which rejects a `gh-pages` payload commit).
- Re-runs restore, the production build, and the full validation.
- Writes a per-file SHA-256 manifest and a commit-message template into `artifacts/`.
- Creates or reuses the `gh-pages` worktree **outside** this working tree — default
  `${BLOG_TMPDIR:-${TMPDIR:-/tmp}/heretical-blog}/heretical-blog-gh-pages`, override with `--deploy-dir` or
  `BLOG_DEPLOY_DIR` — and stages only the payload plus `.nojekyll`, protecting the
  worktree's `.git` file during staging.
- Asserts the staged payload is actually stageable, then prints the source SHA, the commit
  message, and the worktree status.
- **Stops.** It commits nothing and pushes nothing.

A registered worktree must also be usable. Preparation resolves the deployment directory's
registration state to exactly one of `registered`, `prunable`, or unset, and refuses to reuse a
`prunable` one; a missing `.git` link reports as `prunable`, so it is covered by the same check.
Reusing a broken registration would run `git -C` against a plain directory that is no longer a
worktree, where the payload stages as nothing and the deployment branch can be overwritten from
an unverified index.

Repair without touching the deployment history. If the directory still exists, restore its `.git`
pointer to the repository's registered worktree metadata and refresh its index. If the directory
is gone — for example after an ephemeral `/tmp` is reaped — run `git worktree prune` and re-run
preparation, which re-attaches the worktree to the existing `gh-pages` branch. Do not delete or
recreate `gh-pages`, and do not replace its history, to work around the error.

The refusal applies only to the reuse path. A first publication has no deployment directory yet,
and creating the orphan worktree is what establishes it, so an unconditional `.git` assertion
would break the bootstrap case.

### 3. Review, then obtain authorization

Inspect the printed status and confirm:

- Only generated content: HTML pages, `assets/`, `feed.xml`, `sitemap.xml`, `robots.txt`,
  `404.html`, the product `LICENSE`, `licenses/`, and `.nojekyll`.
- No `docs/`, `eng/`, `Gemfile*`, `README.md`, `AGENTS.md`, `THIRD_PARTY_NOTICES.md`,
  `_drafts/`, `vendor/`, or `.bundle/`.
- The recorded source SHA matches the reviewed `master` commit.

Publication authorization is separate from source authorization.

### 4. Commit and push the deployment

Preferred path: run the manual-only Woodpecker publication pipeline
(`.woodpecker/publish-deployment.yaml`), which executes `eng/publish-deployment.sh
"${CI_COMMIT}"` with the repository-scoped secrets. It re-runs the same restore, build,
and validation gates, stages the payload, commits it with the recorded source revision, and
pushes `gh-pages`.

The local equivalent, for an explicitly authorized operator action with the same
credentials in the environment:

```sh
eng/publish-deployment.sh <reviewed-master-sha>
```

Manual equivalent without the script:

```sh
git -C <deploy-dir> status --short -uall
git -C <deploy-dir> add -A
git -C <deploy-dir> commit -F <source-checkout>/artifacts/deployment-commit-message.txt
git push origin gh-pages
```

The commit message records the exact source revision, base path, build and validation
commands, payload size, and manifest path, so every deployment stays traceable to a source
commit.

### 5. Configure Pages (user action, once)

Repository **Settings → Pages → Source → Deploy from a branch**, branch `gh-pages`,
directory `/ (root)`, save. GitHub then serves
`https://heretical-solutions.github.io/Heretical-Blog/`.

## Smoke tests after publication

- Home page renders at the project URL with sidebar title and tagline.
- The approved post opens at `/Heretical-Blog/posts/<slug>/`.
- Navigation: About, Categories, Tags, Archives.
- Search returns the approved post; categories and tag pages resolve.
- Atom feed at `/Heretical-Blog/feed.xml` and `sitemap.xml` use the full project URL.
- Assets load (no 404 in the network panel); code blocks are highlighted; TOC anchors work.
- Light/dark toggle and responsive layout behave; no browser-console errors where practical.
- `/Heretical-Blog/licenses/jekyll-theme-chirpy-LICENSE.txt`,
  `/Heretical-Blog/licenses/chirpy-starter-LICENSE.txt`, and
  `/Heretical-Blog/licenses/bootstrap-LICENSE.txt` are reachable.
- Draft content and the sentinel string are absent from the live site.

These checks require the live URL and cannot be completed from a source checkout. Record them
as pending until someone runs them.

## Traceability

| Direction | Mechanism |
|---|---|
| Deployment → source | Source SHA in the deployment commit message and manifest file name |
| Source → deployment | `git log gh-pages -- <path>` and the manifest's per-file hashes |
| Reproduce | Check out the recorded source SHA, run `eng/restore.sh --clean && eng/build.sh`, compare against `artifacts/deployment-manifest-<sha>.txt` |

The superproject gitlink must point at the blog **source** commit on `master`, never at a
`gh-pages` deployment commit.

## Rollback

Rollback is a `gh-pages` history operation; `master` is unaffected.

```sh
git -C <deploy-dir> log --oneline            # find the last known-good deployment
git -C <deploy-dir> reset --hard <deployment-sha>
git push --force-with-lease origin gh-pages
```

Because GitHub Pages serves the branch tip, the previous site returns once propagation
finishes. `--force-with-lease` is mandatory; a plain force-push can clobber an unseen
deployment.

Preferred forward fix when the source is at fault: revert or correct `master`, re-run this
procedure, and record the new source SHA. Immediate mitigation when the payload is at fault:
roll `gh-pages` back first, then fix forward.

Backup: the payload is fully reproducible from any source revision, so no separate artifact
store is required. Keep the deployment history on `gh-pages` as the operational record.

## Secrets and permissions

- No credential, token, or secret participates in restore, build, validation, or staging.
- The publication pipeline receives `GITHUB_TOKEN` (a classic PAT with push permission to
  this repository's `gh-pages` branch, manual event only) and `GITHUB_ACTOR` through
  repository-scoped Woodpecker secrets. `eng/publish-deployment.sh` passes the credential
  through a credential helper that reads the environment, so the token never appears in a
  remote URL, log, or tracked file.
- Remote URLs must be credential-free. Never use a token-bearing remote.
- No GitHub Actions secrets, deployment environments, protected environments, or webhooks
  exist in this phase. Woodpecker validation and preparation require no repository secret;
  only the manual publication pipeline consumes the publication credential.
- Push and Pages-settings rights remain with the user.

## Explicitly not deployed

No `.github/workflows/`, automatic publication on merge or push, automatic draft
generation, custom domain, analytics, comment system, PWA/service-worker registration, or
self-hosted third-party front-end assets. Woodpecker validates and prepares; publication
runs only through the manual-only publication pipeline, which is an authorized action, not
a side effect. Event-driven drafts remain a separate operation requiring their own approval.
