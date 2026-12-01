#!/usr/bin/env bash
# Squash the history of the gh-pages branch to ONE commit with the current tree. Every preview push adds a
# commit of tens of MB (pr-<n>/ is rewritten on each push), so the branch grows without bound; the
# tree itself stays small because pages-publish.sh/sweep remove closed folders.
#
# Safety, in order of importance:
#   1. The only ref this script ever writes on the remote is refs/heads/gh-pages. The branch name is a
#      constant, not an input; no other branch, no tag, no --all/--mirror.
#   2. The push is a compare-and-swap: --force-with-lease=refs/heads/gh-pages:<the sha the squash was
#      built from>. A deploy, remove or sweep that pushed after our fetch makes the lease fail, nothing is
#      overwritten and the script exits 1 (run it again). pages-publish.sh pushes are never forced and
#      are retried on top of the new tip, so after a squash the next deploy simply fetches the new tip.
#   3. Nothing is deleted from the tree except, with PRUNE_CLOSED=true, pr-<n>/ folders whose PR the API
#      says is closed. Open PRs, PRs whose state cannot be read, the root (index, .nojekyll, the main
#      preview) and any other entry are kept.
#   4. DRY_RUN=true (default) builds the squash locally and prints what it would push; it never pushes.
# Env: GITHUB_REPOSITORY, GH_TOKEN (only for the push and, with PRUNE_CLOSED, `gh api`).
# Optional env: DRY_RUN (true), PRUNE_CLOSED (false), REMOTE_URL, WORK_DIR (default $RUNNER_TEMP or /tmp).
# Exit: 0 ok (or dry run); 1 lease lost, branch missing or fetch failed; 2 bad usage or env.
set -euo pipefail

readonly BRANCH="gh-pages"
readonly REF="refs/heads/$BRANCH"
DRY_RUN="${DRY_RUN:-true}"
PRUNE_CLOSED="${PRUNE_CLOSED:-false}"
for n in DRY_RUN PRUNE_CLOSED; do
  case "${!n}" in true | false) ;; *) echo "$n must be true or false" >&2; exit 2 ;; esac
done
REPO="${GITHUB_REPOSITORY:?}"
REMOTE_URL="${REMOTE_URL:-https://github.com/${REPO}.git}"
SITE="${WORK_DIR:-${RUNNER_TEMP:-/tmp}}/gh-pages-squash"
trap 'rm -rf "${SITE:?}"' EXIT # the clone holds the token in its git config

site_git() { git -C "$SITE" "$@"; }

rm -rf "${SITE:?}"
git init -q -b scratch "$SITE"
site_git config user.name "github-actions[bot]"
site_git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
site_git config commit.gpgsign false
if [ -n "${GH_TOKEN:-}" ]; then
  b64="$(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')"
  echo "::add-mask::$b64"
  site_git config http.https://github.com/.extraheader "AUTHORIZATION: basic $b64"
fi
site_git remote add origin "$REMOTE_URL"

site_git ls-remote --exit-code --heads origin "$BRANCH" >/dev/null || {
  echo "::error::$BRANCH does not exist on the remote" >&2
  exit 1
}
site_git fetch -q --depth 1 origin "$BRANCH" || { echo "::error::fetch of $BRANCH failed" >&2; exit 1; }
expected="$(site_git rev-parse FETCH_HEAD)"
site_git checkout -q -B "$BRANCH" FETCH_HEAD
echo "squashing $BRANCH from ${expected:0:7}"

if [ "$PRUNE_CLOSED" = true ]; then
  re='^pr-([1-9][0-9]*)$'
  for d in "$SITE"/pr-*/; do
    [ -d "$d" ] || continue
    name="$(basename "$d")"
    [[ "$name" =~ $re ]] || continue
    n="${BASH_REMATCH[1]}"
    state="$(gh api "repos/$REPO/pulls/$n" --jq .state 2>/dev/null)" || state=""
    if [ "$state" = closed ]; then
      echo "pruning $name/ (PR #$n is closed)"
      rm -rf "${SITE:?}/$name"
    else
      echo "keeping $name/ (state: ${state:-unreadable})"
    fi
  done
fi

touch "$SITE/.nojekyll"
site_git checkout -q --orphan squashed
site_git add -A
site_git commit -q -m "preview: squash history (tree of ${expected:0:7})"
echo "squashed tree: $(site_git ls-tree --name-only HEAD | tr '\n' ' ')"

if [ "$DRY_RUN" = true ]; then
  echo "dry run: would force-push $(site_git rev-parse --short HEAD) to $REF, leased on ${expected:0:7}"
  exit 0
fi

if ! site_git push -q --force-with-lease="$REF:$expected" origin "HEAD:$REF"; then
  echo "::error::$BRANCH moved since ${expected:0:7} (a deploy pushed) or the push was refused; nothing was overwritten, run again" >&2
  exit 1
fi
echo "$BRANCH is now one commit"
# Pages deploys only what pages-deploy.yml uploads (B19): dispatch it on main.
gh api -X POST "repos/$REPO/actions/workflows/pages-deploy.yml/dispatches" --raw-field ref=main >/dev/null 2>&1 ||
  echo "::warning::could not dispatch pages-deploy.yml"
