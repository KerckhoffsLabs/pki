#!/usr/bin/env bash
# Tells a CI workflow whether its checks need to run, so that it can run on every pull request
# (its result job is a required status check) and still skip the work when nothing it covers
# changed.
#
# Usage: .github/scripts/changed-paths.sh <regex>
#
# Writes run=true to $GITHUB_OUTPUT when the run isn't for a pull request, or when a file the pull
# request changes matches <regex> (extended, against the repository-relative path); run=false
# otherwise. Needs the full history (actions/checkout with fetch-depth: 0) and, on pull requests,
# BASE_SHA and HEAD_SHA set to the pull request's base and head commits.
set -euo pipefail

[[ "$#" -eq 1 ]] || { echo "usage: $0 <regex>" >&2; exit 2; }
pattern=$1

if [[ "${GITHUB_EVENT_NAME:-}" != pull_request ]]; then
  echo "Not a pull request (${GITHUB_EVENT_NAME:-unknown event}): running every check."
  run=true
else
  # Three dots: the changes since the merge base, i.e. what the pull request itself changes.
  changed=$(git diff --name-only "${BASE_SHA:?}...${HEAD_SHA:?}")
  if matched=$(grep -E -- "$pattern" <<<"$changed"); then
    echo "Changed files this workflow covers:"
    echo "$matched"
    run=true
  else
    echo "No changed file matches $pattern: skipping the checks."
    run=false
  fi
fi

echo "run=$run" >>"${GITHUB_OUTPUT:?}"
