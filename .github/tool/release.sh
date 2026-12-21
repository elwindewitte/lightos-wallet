#!/usr/bin/env bash
# Tags a merged PR's commit and dates its changelog heading on main, in one push.
# Env: TITLE, SHA (the merge commit), MERGED_AT (ISO, UTC). Safe to run again.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

version="$(title_version "$TITLE")"
if [[ -z "$version" ]]; then
  echo "The title doesn't start with a version; nothing to release."
  exit 0
fi
day="${MERGED_AT:0:10}"
[[ "$day" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || fail "no usable merge date in '$MERGED_AT'"
SHA="$(git rev-parse --verify "$SHA^{commit}")"
require_version "$SHA" "$version"
tag="$(tag_name "$SHA" "$version")"
label="$(toml_value "$SHA" label)"
dated="$(mktemp)"
trap 'rm -f "$dated"' EXIT

git fetch -q origin main
for attempt in 1 2 3 4 5; do
  base="$(git rev-parse origin/main)"
  git merge-base --is-ancestor "$SHA" "$base" || fail "$SHA isn't on main"
  git checkout -q --detach "$base"
  refs=()

  # Any spelling of "unreleased" gets the date; a heading with neither stops the release.
  awk -v version="$version" -v day="$day" '
    /<!--/ { c = 1 } /-->/ { c = 0 }
    !c && !seen && $1 == "##" && $2 == version {
      seen = 1
      if (tolower($0) ~ /unreleased/) $0 = "## " version " — " day
      if ($0 !~ /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][ \t\r]*$/) bad = 1
    }
    { print }
    END { exit (bad || !seen) }' CHANGELOG.md > "$dated" ||
    fail "CHANGELOG.md on main has no '## $version — unreleased' (or dated) heading"
  if ! cmp -s "$dated" CHANGELOG.md; then
    cat "$dated" > CHANGELOG.md
    git commit -qm "Date $version" -- CHANGELOG.md
    refs+=("HEAD:refs/heads/main")
  fi

  tagged="$(remote_tag_commit "$tag")"
  if [[ -z "$tagged" ]]; then
    git tag -f -a "$tag" "$SHA" -m "$label $version" > /dev/null
    refs+=("refs/tags/$tag")
  elif [[ "$tagged" != "$SHA" ]]; then
    fail "$tag is already on $tagged; $version shipped twice"
  fi

  if (( ${#refs[@]} == 0 )); then
    echo "$version is already tagged and dated."
    exit 0
  fi
  if git push -q --atomic origin "${refs[@]}"; then
    echo "Released $version: $tag on $SHA, dated on main."
    exit 0
  fi
  # Only a race is worth another try: main or the tag changed under us.
  git fetch -q origin main
  if [[ "$(git rev-parse origin/main)" == "$base" && "$(remote_tag_commit "$tag")" == "$tagged" ]]; then
    fail "GitHub refused the push and nothing had moved; see git's message above (permissions, branch rules?)"
  fi
  echo "Push $attempt lost a race, trying again on the newest main."
  sleep "${RETRY_SECONDS:-3}"
done
fail "main kept moving; couldn't push after 5 tries"
