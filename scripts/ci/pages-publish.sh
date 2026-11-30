#!/usr/bin/env bash
# PR web preview on the gh-pages branch (Pages "deploy from a branch", path /).
#   publish  copy build/web/ to gh-pages:pr-<n>/ (never forced; retried when another push won)
#   comment  create or update ONE sticky PR comment and wait until the build is live;
#            exits 1 when pr-<n>/build.txt does not return HEAD_SHA in time: LIVE_TIMEOUT s, pushed
#            out while Pages makes progress (B12). Each push to gh-pages starts a Pages build that
#            cancels the one in progress, so a burst of preview pushes finishes no build until it
#            ends; our folder is in every later gh-pages commit and goes live with the first build
#            that finishes. At the deadline, a build that is still running and started after our
#            wait began moves the deadline to LIVE_TIMEOUT s past its start, never past
#            LIVE_TIMEOUT_MAX s.
#            Every BUILD_REQUEST_AFTER s of waiting it asks for a Pages build, but only when none
#            is running and none covers the current gh-pages head: a new Pages build cancels the
#            one in progress, so blind requests from several waiting PRs kept restarting it.
#   skip     a documentation-only PR (preview.yml asks scripts/ci/docs-only.sh): create or update
#            the sticky comment to say no preview is built and main's preview applies; never
#            touches gh-pages and starts no Pages build (CI1)
#   remove   delete gh-pages:pr-<n>/ and update the comment
#   sweep    remove every pr-<n>/ on gh-pages whose PR is closed (one commit) and update their
#            comments; reconciles runs of `remove` that never started (a PR closed with a merge
#            conflict starts no pull_request run) or failed. Needs no PR. A folder whose PR state
#            cannot be read is kept and the sweep exits 1 after doing the rest.
# Env: PR, HEAD_SHA (publish, comment and skip), GH_TOKEN, GITHUB_REPOSITORY. Untrusted event data must
# reach this script only through env, never through ${{ }} inside run:.
# Optional env: BUILD_DIR (build/web), MARKER, PAGES_URL, REMOTE_URL, LIVE_TIMEOUT (900 s),
#   LIVE_TIMEOUT_MAX (2700 s; preview.yml's deploy timeout of 65 min leaves room for the export),
#   POLL_INTERVAL (15 s), BUILD_REQUEST_AFTER (90 s), PUSH_ATTEMPTS (6), PUSH_RETRY_SLEEP (5 s),
#   DRY_RUN (sweep only: true lists what would be removed and changes nothing; default false).
# Exit: 0 ok; 1 failed (push, build dir, PR state lookup or preview not live); 2 bad usage or env.
set -euo pipefail

cmd="${1:?usage: pages-publish.sh publish|comment|skip|remove|sweep}"
if [ "$cmd" = sweep ]; then
  PR=0 # the sweep covers every PR; it sets PR for each sticky comment
  DRY_RUN="${DRY_RUN:-false}"
  case "$DRY_RUN" in true | false) ;; *) echo "DRY_RUN must be true or false" >&2; exit 2 ;; esac
else
  [[ "${PR:-}" =~ ^[0-9]+$ ]] || { echo "PR must be a number" >&2; exit 2; }
fi
REPO="${GITHUB_REPOSITORY:?}"
OWNER_LC="$(printf '%s' "${REPO%%/*}" | tr '[:upper:]' '[:lower:]')"
PAGES_URL="${PAGES_URL:-https://${OWNER_LC}.github.io/${REPO#*/}/pr-${PR}/}"
REMOTE_URL="${REMOTE_URL:-https://github.com/${REPO}.git}"
SITE="${RUNNER_TEMP:-/tmp}/gh-pages-site"
BUILD_DIR="${BUILD_DIR:-build/web}"
MARKER="${MARKER:-<!-- rts-mobile-web-preview -->}"
DIR="pr-${PR}"
LIVE_TIMEOUT="${LIVE_TIMEOUT:-900}"
LIVE_TIMEOUT_MAX="${LIVE_TIMEOUT_MAX:-2700}"
POLL_INTERVAL="${POLL_INTERVAL:-15}"
BUILD_REQUEST_AFTER="${BUILD_REQUEST_AFTER:-90}"
PUSH_ATTEMPTS="${PUSH_ATTEMPTS:-6}"
PUSH_RETRY_SLEEP="${PUSH_RETRY_SLEEP:-5}"
for n in LIVE_TIMEOUT LIVE_TIMEOUT_MAX POLL_INTERVAL BUILD_REQUEST_AFTER PUSH_ATTEMPTS PUSH_RETRY_SLEEP; do
  [[ "${!n}" =~ ^[0-9]+$ ]] || { echo "$n must be a non-negative integer" >&2; exit 2; }
done

PUSHED=0
SWEPT=""         # sweep: PR numbers whose folder the last change removed
SWEEP_FAILED=0   # sweep: 1 when a PR state could not be read
# The site clone holds the token in its git config while it exists; always remove it.
trap 'rm -rf "${SITE:?}"' EXIT

site_git() { git -C "$SITE" "$@"; }

# Retries a command up to 3 times (the GitHub API fails now and then).
retry() {
  local n=0
  until "$@"; do
    n=$((n + 1))
    if [ "$n" -ge 3 ]; then return 1; fi
    sleep $((n * 2))
  done
}

prepare_site() {
  rm -rf "${SITE:?}"
  git init -q -b scratch "$SITE"
  site_git config user.name "github-actions[bot]"
  site_git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
  site_git config commit.gpgsign false
  if [ -n "${GH_TOKEN:-}" ]; then
    local b64
    b64="$(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')"
    echo "::add-mask::$b64"
    site_git config http.https://github.com/.extraheader "AUTHORIZATION: basic $b64"
  fi
  site_git remote add origin "$REMOTE_URL"
}

put_build() {
  rm -rf "${SITE:?}/$DIR"
  mkdir -p "$SITE/$DIR"
  cp -R "$BUILD_DIR/." "$SITE/$DIR/"
}

drop_build() { rm -rf "${SITE:?}/$DIR"; }

# One attempt to read a PR's state. The output is captured first, so a failed attempt prints nothing
# to the stdout that `retry` hands on (gh may print the error body there).
pr_state() {
  local out
  out="$(gh api "repos/$REPO/pulls/$1" --jq .state)" || return 1
  printf '%s\n' "$out"
}

# Change function of `sweep`: removes every pr-<n>/ folder whose PR is closed (merged counts as
# closed). Everything else stays: open PRs, PRs whose state cannot be read (never delete on a
# failed lookup) and entries not named pr-<n>. It runs again on every push retry, so a PR that was
# reopened meanwhile (its deploy pushed first) keeps its folder.
drop_closed_builds() {
  local re='^pr-([1-9][0-9]*)$' d name n state
  SWEPT=""
  SWEEP_FAILED=0
  for d in "$SITE"/pr-*/; do
    [ -d "$d" ] || continue
    name="$(basename "$d")"
    [[ "$name" =~ $re ]] || continue
    n="${BASH_REMATCH[1]}"
    state="$(retry pr_state "$n")" || state=""
    if [ "$state" = closed ]; then
      if [ "$DRY_RUN" = true ]; then
        echo "dry run: would remove $name/ (PR #$n is closed)"
      else
        echo "removing $name/ (PR #$n is closed)"
        rm -rf "${SITE:?}/$name"
        SWEPT="$SWEPT $n"
      fi
    elif [ "$state" != open ]; then
      echo "::warning::cannot read the state of PR #$n; keeping $name/"
      SWEEP_FAILED=1
    fi
  done
}

# Re-reads origin/gh-pages, applies "$1", commits and pushes. Never forces: a failed ls-remote or
# fetch (network) and a rejected push (another PR pushed first) are retried on top of the current
# gh-pages, up to PUSH_ATTEMPTS times.
# "$3" = create: also create gh-pages (with .nojekyll) when the branch does not exist yet.
# Sets PUSHED=1 when a commit reached the remote.
update_branch() {
  local change="$1" msg="$2" mode="$3" attempt=0 rc
  PUSHED=0
  while [ "$attempt" -lt "$PUSH_ATTEMPTS" ]; do
    attempt=$((attempt + 1))
    rc=0
    site_git ls-remote --exit-code --heads origin gh-pages >/dev/null || rc=$?
    if [ "$rc" -eq 0 ]; then
      # The depth-1 fetch moves the whole gh-pages tip (tens of MB), so it is the call most likely
      # to hit a transient network error. Retry it like ls-remote; checkout and clean are local.
      if ! site_git fetch -q --depth 1 origin gh-pages; then
        echo "fetch of gh-pages failed (attempt $attempt of $PUSH_ATTEMPTS)" >&2
        if [ "$attempt" -lt "$PUSH_ATTEMPTS" ]; then sleep $((attempt * PUSH_RETRY_SLEEP)); fi
        continue
      fi
      site_git checkout -q -B gh-pages FETCH_HEAD
      site_git clean -q -f -d -x
    elif [ "$rc" -eq 2 ]; then
      if [ "$mode" != "create" ]; then
        echo "gh-pages does not exist; nothing to do"
        return 0
      fi
      echo "gh-pages does not exist yet; creating it"
      site_git symbolic-ref HEAD "refs/heads/init-$attempt"
      site_git read-tree --empty
      site_git clean -q -f -d -x
    else
      echo "cannot reach origin (ls-remote exit $rc, attempt $attempt of $PUSH_ATTEMPTS)" >&2
      if [ "$attempt" -lt "$PUSH_ATTEMPTS" ]; then sleep $((attempt * PUSH_RETRY_SLEEP)); fi
      continue
    fi
    "$change"
    touch "$SITE/.nojekyll"
    site_git add -A
    if site_git diff --cached --quiet; then
      echo "gh-pages already up to date"
      return 0
    fi
    site_git commit -q -m "$msg"
    if site_git push -q origin HEAD:refs/heads/gh-pages; then
      PUSHED=1
      return 0
    fi
    echo "push rejected (attempt $attempt of $PUSH_ATTEMPTS); retrying on top of the new gh-pages"
    if [ "$attempt" -lt "$PUSH_ATTEMPTS" ]; then sleep $((attempt * PUSH_RETRY_SLEEP)); fi
  done
  echo "::error::could not update gh-pages after $PUSH_ATTEMPTS attempts" >&2
  return 1
}

# Prints the id of the sticky comment (the first github-actions[bot] comment that starts with
# MARKER), or nothing.
sticky_id() {
  gh api --paginate "repos/$REPO/issues/$PR/comments?per_page=100" |
    jq -r --arg m "$MARKER" '.[] | select(.user.login == "github-actions[bot]" and (.body | startswith($m))) | .id' |
    sed -n 1p
}

# Usage: upsert_comment BODY [update-only]
upsert_comment() {
  local body="$MARKER"$'\n'"$1" id
  id="$(retry sticky_id)" || return 1
  if [ -n "$id" ]; then
    retry gh api -X PATCH "repos/$REPO/issues/comments/$id" -f body="$body" >/dev/null
  elif [ "${2:-}" != "update-only" ]; then
    retry gh api -X POST "repos/$REPO/issues/$PR/comments" -f body="$body" >/dev/null
  fi
}

# Pushes with GITHUB_TOKEN may not start a Pages build; ask for one. Never fatal.
# A new build cancels the one in progress, so ask only when it helps. The signal is the newest
# workflow run on gh-pages ("pages build and deployment"; needs `actions: read`): skip when its
# status is not `completed` (queued, in_progress, waiting, ...: a build is running), or when it
# completed with conclusion `success` for the current gh-pages head. Otherwise POST.
# When the run or the head cannot be read it POSTs anyway and sets READ_FAILED=1, so the waiter
# can fall back to the old single request instead of asking again every BUILD_REQUEST_AFTER s.
READ_FAILED=0
request_pages_build() {
  local run status conclusion run_sha head
  READ_FAILED=0
  if run="$(gh api "repos/$REPO/actions/runs?branch=gh-pages&per_page=1" \
    --jq '.workflow_runs[0] | [.status // "-", .conclusion // "-", .head_sha // "-"] | @tsv' 2>/dev/null)" &&
    IFS=$'\t' read -r status conclusion run_sha <<<"$run" && [ "$status" != "-" ] && [ -n "$run_sha" ]; then
    if [ "$status" != completed ]; then
      echo "a Pages build is $status; not requesting another (it would cancel it)"
      return 0
    fi
    if [ "$conclusion" = success ] &&
      head="$(gh api "repos/$REPO/git/ref/heads/gh-pages" --jq .object.sha 2>/dev/null)" &&
      [ -n "$head" ] && [ "$run_sha" = "$head" ]; then
      echo "the latest Pages build already covers gh-pages ${head:0:7}; not requesting another"
      return 0
    fi
  else
    READ_FAILED=1
    echo "::warning::cannot read the latest Pages build run; requesting a build anyway"
  fi
  gh api -X POST "repos/$REPO/pages/builds" >/dev/null ||
    echo "::warning::Pages build request failed (is Pages enabled for gh-pages /?)"
}

# The epoch second at which the newest gh-pages Pages run was created, when it is not completed;
# nothing and status 1 when it is completed or cannot be read (then the deadline stays).
running_build_since() {
  local line status created
  line="$(gh api "repos/$REPO/actions/runs?branch=gh-pages&per_page=1" \
    --jq '.workflow_runs[0] | [.status // "-", .created_at // "-"] | @tsv' 2>/dev/null)" || return 1
  IFS=$'\t' read -r status created <<<"$line"
  [ "$status" != completed ] && [ "$status" != "-" ] && [ "$created" != "-" ] || return 1
  date -u -d "$created" +%s 2>/dev/null
}

is_live() {
  local got
  got="$(curl -fsS --max-time 10 "${PAGES_URL}build.txt?t=$(date +%s)" 2>/dev/null | tr -d '[:space:]')" || true
  [ "$got" = "$HEAD_SHA" ]
}

require_head_sha() {
  [[ "${HEAD_SHA:-}" =~ ^[0-9a-f]{40}$ ]] || { echo "HEAD_SHA must be a commit SHA" >&2; exit 2; }
}

case "$cmd" in
  publish)
    require_head_sha
    for f in index.html index.js index.wasm index.pck build.txt; do
      [ -s "$BUILD_DIR/$f" ] || { echo "::error::$BUILD_DIR/$f is missing or empty"; exit 1; }
    done
    if [ "$(tr -d '[:space:]' < "$BUILD_DIR/build.txt")" != "$HEAD_SHA" ]; then
      echo "::error::$BUILD_DIR/build.txt does not hold HEAD_SHA"
      exit 1
    fi
    prepare_site
    update_branch put_build "preview: PR #$PR at ${HEAD_SHA:0:7}" create
    ;;
  comment)
    require_head_sha
    short="${HEAD_SHA:0:7}"
    upsert_comment "Web preview for \`$short\` is deploying (1-3 min): $PAGES_URL" ||
      echo "::warning::could not post the deploying comment"
    waited=0
    started="$(date +%s)" # after our push (publish ran before this step)
    deadline="$LIVE_TIMEOUT"
    next_request="$BUILD_REQUEST_AFTER"
    while true; do
      if is_live; then
        upsert_comment "**Web preview** for \`$short\`: $PAGES_URL"$'\n\n'"Open it on the phone; it turns with the phone. A PR that changes layout says which orientation to try. Pages caches files for up to 10 min; the build id served at ${PAGES_URL}build.txt must be \`$HEAD_SHA\`."
        exit 0
      fi
      if [ "$waited" -ge "$deadline" ]; then
        # Progress: a build that started after our wait began is still running (B12).
        if since="$(running_build_since)" && [ "$since" -gt "$started" ]; then
          moved=$((since - started + LIVE_TIMEOUT))
          if [ "$moved" -gt "$LIVE_TIMEOUT_MAX" ]; then moved="$LIVE_TIMEOUT_MAX"; fi
          if [ "$moved" -gt "$deadline" ]; then
            echo "a Pages build that started $((since - started)) s into the wait is running; waiting until ${moved} s"
            deadline="$moved"
          fi
        fi
        if [ "$waited" -ge "$deadline" ]; then break; fi
      fi
      # GITHUB_TOKEN pushes may not start a Pages build, or a build may have ended before our head
      # landed; re-check every BUILD_REQUEST_AFTER s. request_pages_build skips while a build runs.
      if [ "$waited" -ge "$next_request" ]; then
        request_pages_build
        next_request=$((waited + BUILD_REQUEST_AFTER))
        # API trouble must not become a request every BUILD_REQUEST_AFTER s: ask only once.
        if [ "$READ_FAILED" -eq 1 ]; then next_request=$((LIVE_TIMEOUT_MAX + 1)); fi
      fi
      sleep "$POLL_INTERVAL"
      waited=$((waited + POLL_INTERVAL))
    done
    upsert_comment "Web preview for \`$short\` was pushed but is **not live (timed out)** after ${waited} s: $PAGES_URL (see the pages-build-deployment run in Actions)." ||
      echo "::warning::could not post the timeout comment"
    echo "::error::preview not live after ${waited} s: ${PAGES_URL}build.txt never returned $HEAD_SHA"
    exit 1
    ;;
  skip)
    require_head_sha
    upsert_comment "No web preview for \`${HEAD_SHA:0:7}\`: this pull request changes documentation only, so no build is made; main's preview applies." ||
      echo "::warning::could not post the docs-only comment"
    ;;
  remove)
    prepare_site
    update_branch drop_build "preview: remove PR #$PR" keep
    if [ "$PUSHED" -eq 1 ]; then request_pages_build; fi
    upsert_comment "Web preview removed (PR closed)." update-only ||
      echo "::warning::could not update the preview comment"
    ;;
  sweep)
    prepare_site
    update_branch drop_closed_builds "preview: remove folders of closed PRs" keep
    if [ "$PUSHED" -eq 1 ]; then request_pages_build; fi
    for n in $SWEPT; do
      PR="$n"
      upsert_comment "Web preview removed (PR closed)." update-only ||
        echo "::warning::could not update the preview comment of PR #$n"
    done
    if [ "$SWEEP_FAILED" -ne 0 ]; then
      echo "::error::the state of some PRs could not be read; their folders were kept (see warnings)"
      exit 1
    fi
    ;;
  *)
    echo "unknown command: $cmd" >&2
    exit 2
    ;;
esac
