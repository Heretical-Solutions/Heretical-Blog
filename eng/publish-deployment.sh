#!/usr/bin/env bash
#
# Manually authorized static publication of the blog to gh-pages.
#
# Usage: eng/publish-deployment.sh <source-ref>
#
# <source-ref> is required and is never defaulted. The working tree must be clean and
# checked out at that revision, so the payload is provably built from reviewed source.
#
# This command runs the same restore, production build, and full validation as the
# preparation path, stages the generated static payload plus .nojekyll into the
# deployment-only gh-pages worktree, records the exact source revision, commits the
# payload, and pushes gh-pages. It is the publication step itself.
#
# It is intended to run ONLY from the manual Woodpecker publication pipeline
# (.woodpecker/publish-deployment.yaml), which supplies the repository-scoped
# GITHUB_TOKEN and GITHUB_ACTOR secrets. Running it locally requires the same
# credentials in the environment and is an explicitly authorized operator action.
#
#   --deploy-dir PATH
#               deployment worktree location. It must live OUTSIDE this working tree:
#               a worktree nested under an ignored directory such as artifacts/ inherits
#               the repository ignore rules, so the payload would stage as nothing and
#               Git would consider the worktree prunable.
#
# Generated HTML is staged outside the source working tree. It never becomes source on
# the master branch.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

DEPLOY_BRANCH="gh-pages"
DEPLOY_DIR="${BLOG_DEPLOY_DIR:-${BLOG_TMPDIR:-${TMPDIR:-/tmp}/heretical-blog}/heretical-blog-gh-pages}"

ref=""

while (($#)); do
  case "$1" in
  --deploy-dir)
    DEPLOY_DIR="$2"
    shift 2
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  -*)
    die "unknown option: $1"
    ;;
  *)
    [[ -z "$ref" ]] || die "only one source revision may be selected; got '$ref' and '$1'"
    ref="$1"
    shift
    ;;
  esac
done

[[ -n "$ref" ]] || die "an explicit <source-ref> is required; this helper never infers what to deploy"

# Credentials come only from the manual publication pipeline's repository-scoped secrets.
: "${GITHUB_TOKEN:?Provide the protected gh-pages push credential as GITHUB_TOKEN}"
: "${GITHUB_ACTOR:?Provide the publishing GitHub account as GITHUB_ACTOR}"

git rev-parse --is-inside-work-tree >/dev/null 2>&1 ||
  die "this repository must be a Git checkout to record deployment provenance"
git_dir="$(git rev-parse --absolute-git-dir)"

requested_dir="$DEPLOY_DIR"
case "$requested_dir" in
/*) ;;
*) requested_dir="$BLOG_ROOT/$requested_dir" ;;
esac
reject_nested() {
  case "$1/" in
  "$BLOG_ROOT"/*)
    die "the deployment worktree must not live inside the source working tree ($1). A worktree under an ignored path inherits the repository ignore rules, so the payload would stage as nothing. Use --deploy-dir or BLOG_DEPLOY_DIR."
    ;;
  esac
}
reject_nested "$requested_dir"
mkdir -p "$requested_dir"
DEPLOY_DIR="$(cd "$requested_dir" && pwd -P)"
reject_nested "$DEPLOY_DIR"
log "deployment worktree: $DEPLOY_DIR"

for op in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG; do
  [[ -e "$git_dir/$op" ]] && die "an in-progress Git operation was detected ($git_dir/$op); resolve it first"
done

log "resolving selected source revision: $ref"
source_sha="$(git rev-parse --verify --quiet "${ref}^{commit}")" || die "cannot resolve '$ref' to a commit"

head_sha="$(git rev-parse HEAD)"
[[ "$head_sha" == "$source_sha" ]] ||
  die "HEAD ($head_sha) is not the selected revision ($source_sha); check out the revision you intend to deploy"

dirty="$(git status --porcelain=v1 -uall)"
[[ -z "$dirty" ]] || die "working tree is not clean; commit or discard these changes before deploying:
$dirty"

# A source revision carries site configuration. This rejects a gh-pages payload commit.
git cat-file -e "${source_sha}:_config.yml" 2>/dev/null ||
  die "$source_sha has no _config.yml; it is a deployment payload, not a blog source revision"

baseurl="$(site_baseurl)"
log "selected source revision: $source_sha"
log "project Pages base path:  $baseurl"

log "restoring locked dependencies"
eng/restore.sh

log "running production build and full validation"
eng/validate.sh

[[ -d "$SITE_DIR" ]] || die "validation did not leave a payload at $SITE_DIR"

short_sha="$(git rev-parse --short=12 "$source_sha")"
manifest_rel="artifacts/deployment-manifest-${short_sha}.txt"
(
  cd "$SITE_DIR"
  find . -type f -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum
) >"$manifest_rel"
payload_files="$(wc -l <"$manifest_rel")"
payload_bytes="$(du -sb "$SITE_DIR" | cut -f1)"

MESSAGE_PATH="artifacts/deployment-commit-message.txt"
cat >"$MESSAGE_PATH" <<MSG
Publish static site from ${source_sha}

Source revision: ${source_sha}
Base path:       ${baseurl}
Build:           eng/build.sh (JEKYLL_ENV=production, drafts excluded)
Validation:      eng/validate.sh
Payload:         ${payload_files} files, ${payload_bytes} bytes
Manifest:        ${manifest_rel} (SHA-256 per file, sorted by path)
Published by:    Woodpecker manual publication pipeline
MSG

log "prepared payload: $payload_files files, $payload_bytes bytes; manifest $manifest_rel"

stage_payload() {
  local target="$1"
  # /.git is the linked worktree's gitfile. Protect it from --delete so the
  # deployment worktree keeps its Git metadata.
  rsync -a --delete --exclude '/.git' "$SITE_DIR/" "$target/"
  : >"$target/.nojekyll"
}

# Resolve the deployment worktree's registration state to exactly one token:
# "registered", "prunable", or empty when this directory is not registered at all.
registered_entry="$(git worktree list --porcelain | awk -v dir="$DEPLOY_DIR" '
  $0 == "worktree " dir { found = 1; next }
  found && $1 == "prunable" { print "prunable"; done = 1; exit }
  found && $0 == "" { print "registered"; done = 1; exit }
  END { if (found && !done) print "registered" }
')"

if [[ "$registered_entry" == "prunable" ]]; then
  die "the registered $DEPLOY_BRANCH worktree at $DEPLOY_DIR is marked prunable (its directory or .git link is gone). Repair without touching history: restore the worktree if the directory still exists, otherwise run 'git worktree prune' and re-run publication, which re-attaches to the existing $DEPLOY_BRANCH branch. Do not delete, recreate, or rewrite $DEPLOY_BRANCH."
fi

if [[ "$registered_entry" == "registered" ]]; then
  [[ -e "$DEPLOY_DIR/.git" ]] ||
    die "$DEPLOY_DIR is registered as the $DEPLOY_BRANCH worktree but has no .git link; repair it rather than treating it as a plain directory"
  log "reusing the registered ${DEPLOY_BRANCH} worktree at $DEPLOY_DIR"
else
  # Woodpecker's clone fetches only the pipeline branch, so the local clone may not
  # carry a remote-tracking ref for the deployment branch even when it exists on the
  # remote. Query the remote authoritatively before deciding which path to take; a
  # stale local-only view would otherwise send an existing branch down the orphan
  # bootstrap path and its push would be rejected as non-fast-forward.
  remote_sha="$(git -c credential.helper='!f() { echo "username=$GITHUB_ACTOR"; echo "password=$GITHUB_TOKEN"; }; f' \
    ls-remote --heads origin "$DEPLOY_BRANCH" 2>/dev/null | awk '{print $1}')"
  if [[ -n "$remote_sha" ]]; then
    # The branch exists on the remote. Fetch it so the worktree can be attached to it.
    git -c credential.helper='!f() { echo "username=$GITHUB_ACTOR"; echo "password=$GITHUB_TOKEN"; }; f' \
      fetch origin "$DEPLOY_BRANCH:refs/remotes/origin/$DEPLOY_BRANCH" 2>/dev/null || \
      git fetch origin "$DEPLOY_BRANCH:refs/remotes/origin/$DEPLOY_BRANCH"
    [[ -n "$(ls -A "$DEPLOY_DIR" 2>/dev/null)" ]] &&
      die "$DEPLOY_DIR is not empty and is not a registered ${DEPLOY_BRANCH} worktree; inspect and clear it manually"
    log "fetching the existing ${DEPLOY_BRANCH} branch from origin and attaching a worktree"
    git worktree add --track -b "$DEPLOY_BRANCH" "$DEPLOY_DIR" "origin/$DEPLOY_BRANCH"
  elif git rev-parse --verify --quiet "refs/heads/${DEPLOY_BRANCH}" >/dev/null; then
    [[ -n "$(ls -A "$DEPLOY_DIR" 2>/dev/null)" ]] &&
      die "$DEPLOY_DIR is not empty and is not a registered ${DEPLOY_BRANCH} worktree; inspect and clear it manually"
    log "attaching a worktree to the existing local ${DEPLOY_BRANCH} branch"
    git worktree add "$DEPLOY_DIR" "$DEPLOY_BRANCH"
  else
    [[ -n "$(ls -A "$DEPLOY_DIR" 2>/dev/null)" ]] &&
      die "$DEPLOY_DIR is not empty and ${DEPLOY_BRANCH} does not exist; inspect and clear it manually"
    # Bootstrap the deployment-only branch in the source checkout instead of
    # `git worktree add --orphan`, which requires Git >= 2.42 and is absent from the
    # pinned CI image (Git 2.39). The working tree was verified clean at the selected
    # revision above, so the switch is safe; the branch is pushed and the checkout is
    # restored before the worktree attaches to it.
    log "${DEPLOY_BRANCH} does not exist; creating an orphan deployment branch"
    orig_branch="$(git symbolic-ref --short HEAD)"
    git switch --orphan "$DEPLOY_BRANCH"
    git rm -rq --cached . 2>/dev/null || true
    # The CI container has no configured Git identity, and the deployment worktree's
    # identity is only configured later; supply it explicitly for this bootstrap commit.
    GIT_AUTHOR_NAME="$GITHUB_ACTOR" GIT_AUTHOR_EMAIL="${GITHUB_ACTOR}@users.noreply.github.com" \
    GIT_COMMITTER_NAME="$GITHUB_ACTOR" GIT_COMMITTER_EMAIL="${GITHUB_ACTOR}@users.noreply.github.com" \
    git commit --allow-empty -qm "Initial empty commit"
    # The deployment worktree's credential helper is only configured after this branch
    # exists, so the bootstrap push needs the same env-backed helper inline; the token
    # never appears in a remote URL, log, or tracked file.
    git -c credential.helper='!f() { echo "username=$GITHUB_ACTOR"; echo "password=$GITHUB_TOKEN"; }; f' \
      push origin "$DEPLOY_BRANCH"
    git switch -q "$orig_branch"
    git worktree add "$DEPLOY_DIR" "$DEPLOY_BRANCH"
  fi
fi

stage_payload "$DEPLOY_DIR"

# Prove the payload is actually stageable. An inherited ignore rule or an empty
# staging area would otherwise produce an empty deployment commit silently.
pending="$(git -C "$DEPLOY_DIR" status --porcelain=v1 -uall)"
[[ -n "$pending" ]] ||
  die "the deployment worktree reports nothing to stage. Check its ignore configuration; refusing to continue with an empty payload."
if git -C "$DEPLOY_DIR" check-ignore --quiet index.html 2>/dev/null; then
  die "index.html is ignored inside the deployment worktree; the payload would not be committed"
fi

log "payload prepared in $DEPLOY_DIR for branch $DEPLOY_BRANCH"

# Configure the deployment worktree's commit identity and the push credential.
# The credential is passed through a credential helper that reads the environment,
# so the token never appears in a remote URL, log, or tracked file.
git -C "$DEPLOY_DIR" config user.name "$GITHUB_ACTOR"
git -C "$DEPLOY_DIR" config user.email "${GITHUB_ACTOR}@users.noreply.github.com"
git -C "$DEPLOY_DIR" config credential.helper \
  '!f() { echo "username=$GITHUB_ACTOR"; echo "password=$GITHUB_TOKEN"; }; f'

git -C "$DEPLOY_DIR" add -A
git -C "$DEPLOY_DIR" commit -F "$BLOG_ROOT/$MESSAGE_PATH"
deploy_sha="$(git -C "$DEPLOY_DIR" rev-parse HEAD)"
log "deployment commit: $deploy_sha"

git -C "$DEPLOY_DIR" push origin "$DEPLOY_BRANCH"
log "pushed $DEPLOY_BRANCH at $deploy_sha"

log "published static site from source revision $source_sha"
log "master is untouched: $(git -C "$BLOG_ROOT" status --porcelain=v1 -uall | wc -l) change(s) in the source working tree"